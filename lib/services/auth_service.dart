import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config.dart';

/// Quản lý phiên đăng nhập: lưu/đọc/xóa token, thông tin user hiện tại.
/// Dùng flutter_secure_storage (MÃ HÓA bằng Keystore của máy - Android
/// Keystore/iOS Keychain) - AN TOÀN HƠN SharedPreferences thường (không mã
/// hóa), đặc biệt quan trọng cho token đăng nhập.
class AuthService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static String get _thietBi => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'Flutter Android',
    TargetPlatform.iOS => 'Flutter iOS',
    TargetPlatform.windows => 'Flutter Windows',
    _ => 'Flutter ${defaultTargetPlatform.name}',
  };

  static const _keyToken = 'auth_token';
  static const _keyUserId = 'user_id';
  static const _keyUserName = 'user_name';
  static const _keyUserEmail = 'user_email';
  static const _keyUserPhone = 'user_phone';
  static const _keyChatAdmin = 'is_chat_admin';
  static const _keyHopCapAccess = 'hop_cap_gpon_access';
  static const _keyChamTuAccess = 'cham_tu_access';
  static const _keyChamTuAdmin = 'cham_tu_admin';
  static const _keyBiometricEnabled = 'sinh_trac_hoc_bat';
  static const _keyAvatar = 'user_avatar';
  // v1.3.1: GHI NHỚ ĐĂNG NHẬP – giữ lại khi đăng xuất/hết phiên để đăng nhập lại 1 chạm hoặc tự đăng nhập lại
  static const _keyNhoEmail = 'nho_email';
  static const _keyNhoMatKhau = 'nho_mat_khau';
  static const _keyNhoBat = 'nho_dang_nhap';

  static Future<({String email, String matKhau, bool bat})> thongTinGhiNho() async {
    final bat = (await _storage.read(key: _keyNhoBat)) != 'false';
    return (email: await _storage.read(key: _keyNhoEmail) ?? '', matKhau: bat ? (await _storage.read(key: _keyNhoMatKhau) ?? '') : '', bat: bat);
  }

  static Future<void> _luuGhiNho(String email, String matKhau, bool bat) async {
    await _storage.write(key: _keyNhoEmail, value: email);
    await _storage.write(key: _keyNhoBat, value: '$bat');
    if (bat) {
      await _storage.write(key: _keyNhoMatKhau, value: matKhau);
    } else {
      await _storage.delete(key: _keyNhoMatKhau);
    }
  }

  /// Ghi dữ liệu phiên đăng nhập trả về từ API (login / register dùng chung)
  static Future<void> _luuPhien(Map data) async {
    await _storage.write(key: _keyToken, value: data['token']);
    await _storage.write(key: _keyUserId, value: '${data['user']['id']}');
    await _storage.write(key: _keyUserName, value: data['user']['name'] ?? '');
    await _storage.write(key: _keyUserEmail, value: data['user']['email'] ?? '');
    await _storage.write(key: _keyUserPhone, value: data['user']['phone'] ?? '');
    await _dongBoQuyenTuServer(data['token']);
  }

  /// Đăng ký tài khoản mới (cùng bảng tài khoản với website) rồi đăng nhập luôn. Trả null nếu thành công.
  static Future<String?> register({required String name, required String email, String phone = '', required String password, bool ghiNho = true}) async {
    try {
      final res = await http
          .post(Uri.parse(AppConfig.apiDangKy), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'name': name, 'email': email, 'phone': phone, 'password': password, 'device_info': _thietBi}))
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        await _luuPhien(data);
        await _luuGhiNho(email, password, ghiNho);
        return null;
      }
      return data['message'] ?? 'Đăng ký chưa thành công, vui lòng thử lại.';
    } catch (e) {
      return 'Không thể kết nối máy chủ. Kiểm tra lại mạng Internet.';
    }
  }

  /// Đổi mật khẩu. Đang đăng nhập: dùng phiên hiện tại. Chưa đăng nhập (màn Đăng nhập): cần email + mật khẩu cũ.
  /// Trả về (null = thành công | câu lỗi, câu thông báo)
  static Future<(String?, String)> changePassword({String? email, required String matKhauCu, required String matKhauMoi}) async {
    try {
      final token = await getToken();
      final res = await http
          .post(
            Uri.parse(AppConfig.apiDoiMatKhau),
            headers: {'Content-Type': 'application/json', if (token != null && email == null) 'Authorization': 'Bearer $token'},
            body: jsonEncode({'email': email ?? '', 'current_password': matKhauCu, 'new_password': matKhauMoi}),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        final nho = await thongTinGhiNho();
        final emailDung = email ?? await _storage.read(key: _keyUserEmail) ?? '';
        if (nho.bat && emailDung.isNotEmpty) await _luuGhiNho(emailDung, matKhauMoi, true);
        return (null, '${data['message'] ?? 'Đổi mật khẩu thành công.'}');
      }
      return ('${data['message'] ?? 'Đổi mật khẩu chưa thành công.'}', '');
    } catch (e) {
      return ('Không thể kết nối máy chủ. Kiểm tra lại mạng Internet.', '');
    }
  }

  /// v3.1: ảnh đại diện hiện tại (URL đầy đủ) - đồng bộ với trang Tài khoản trên Website.
  /// Màn hình nào cần hiện ảnh thì lắng nghe notifier này để tự cập nhật khi đổi ảnh.
  static final ValueNotifier<String?> avatarUrl = ValueNotifier<String?>(null);

  static Future<String?> getAvatarUrl() async {
    final v = await _storage.read(key: _keyAvatar);
    final u = (v == null || v.isEmpty) ? null : v;
    if (avatarUrl.value != u) avatarUrl.value = u;
    return u;
  }

  static Future<void> _luuAvatar(dynamic url) async {
    final u = (url is String && url.isNotEmpty) ? url : null;
    await _storage.write(key: _keyAvatar, value: u ?? '');
    avatarUrl.value = u;
  }

  /// Tải ảnh đại diện mới lên máy chủ (dùng chung Web + App + Chat). Trả null nếu thành công, hoặc câu báo lỗi.
  static Future<String?> uploadAvatar(String filePath) async {
    final token = await getToken();
    if (token == null) return 'Bạn cần đăng nhập lại.';
    try {
      final req = http.MultipartRequest('POST', Uri.parse('${AppConfig.baseUrl}/api/auth/avatar.php'))
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(await http.MultipartFile.fromPath('avatar', filePath));
      final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 60)));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) { await _luuAvatar(data['avatar_url']); return null; }
      return data['message'] ?? 'Không cập nhật được ảnh đại diện.';
    } catch (e) {
      return 'Không thể kết nối máy chủ. Kiểm tra lại mạng Internet.';
    }
  }

  static Future<String?> removeAvatar() async {
    final token = await getToken();
    if (token == null) return 'Bạn cần đăng nhập lại.';
    try {
      final res = await http.post(Uri.parse('${AppConfig.baseUrl}/api/auth/avatar.php'), headers: {'Authorization': 'Bearer $token'}, body: {'xoa': '1'}).timeout(const Duration(seconds: 20));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) { await _luuAvatar(null); return null; }
      return data['message'] ?? 'Không gỡ được ảnh đại diện.';
    } catch (e) {
      return 'Không thể kết nối máy chủ. Kiểm tra lại mạng Internet.';
    }
  }

  /// Có đang BẬT đăng nhập vân tay/Face ID không - lưu CHUNG storage với token
  /// nên khi đăng xuất (deleteAll ở logout()) sẽ TỰ ĐỘNG tắt luôn, không cần
  /// xử lý riêng - đúng ý nghĩa bảo mật (đăng xuất thì vân tay cũng vô hiệu).
  static Future<bool> isBiometricEnabled() async {
    return (await _storage.read(key: _keyBiometricEnabled)) == 'true';
  }

  static Future<void> setBiometricEnabled(bool bat) async {
    await _storage.write(key: _keyBiometricEnabled, value: '$bat');
  }

  /// Đăng nhập - gọi ĐÚNG API dùng chung tài khoản web, KHÔNG tự tạo tài khoản
  /// riêng cho app. Trả về null nếu thành công, hoặc chuỗi lỗi để hiển thị.
  static const _loiMang = 'Không thể kết nối máy chủ. Kiểm tra lại mạng Internet.';

  static Future<String?> login(String email, String password, {bool ghiNho = true}) async {
    _biTuChoi = false;
    try {
      final res = await http
          .post(
            Uri.parse(AppConfig.apiLogin),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password, 'device_info': _thietBi}),
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        _khongTuDangNhap = false;
        await _luuGhiNho(email, password, ghiNho);
        await _storage.write(key: _keyToken, value: data['token']);
        await _storage.write(key: _keyUserId, value: '${data['user']['id']}');
        await _storage.write(key: _keyUserName, value: data['user']['name'] ?? '');
        await _storage.write(key: _keyUserEmail, value: data['user']['email'] ?? '');
        await _storage.write(key: _keyUserPhone, value: data['user']['phone'] ?? '');
        // KHÔNG lấy is_chat_admin/hop_cap_gpon_access từ API đăng nhập - API đó
        // có thể chưa trả đủ các trường quyền mới thêm sau này (lỗi thật đã
        // gặp: cấp quyền Bản đồ Hộp cáp trên web xong, đăng nhập lại app vẫn
        // không thấy vì bị API đăng nhập ghi đè về false). Luôn đồng bộ lại
        // NGAY từ api/auth/me.php - nguồn DUY NHẤT đáng tin cậy cho các quyền.
        await _dongBoQuyenTuServer(data['token']);
        return null;
      }
      // Lỗi máy chủ hoặc giới hạn tần suất là tạm thời, không coi là sai mật khẩu.
      _biTuChoi = res.statusCode < 500 && res.statusCode != 429;
      return data['message'] ?? 'Đăng nhập thất bại, vui lòng thử lại.';
    } catch (e) {
      return _loiMang;
    }
  }

  // ------------------------------------------------------------ Giữ đăng nhập lâu dài
  static Future<bool>? _dangLamMoi;
  static int _luotDangXuat = 0;
  /// Máy chủ đã từ chối mật khẩu ghi nhớ: không thử lại cho tới khi người dùng tự đăng nhập.
  static bool _khongTuDangNhap = false;
  /// Lần gọi login gần nhất bị máy chủ từ chối (khác với mất mạng).
  static bool _biTuChoi = false;

  /// Gọi sau khi đăng nhập lại thành công (để đăng ký lại thông báo đẩy).
  static void Function()? khiLamMoiPhien;

  /// Phiên hết hạn giữa chừng: đăng nhập lại thầm lặng bằng thông tin "Ghi nhớ đăng nhập".
  /// Nhiều nơi gọi cùng lúc chỉ đăng nhập một lần.
  static Future<bool> lamMoiPhien() =>
      _dangLamMoi ??= _lamMoi().whenComplete(() => _dangLamMoi = null);

  static Future<bool> _lamMoi() async {
    try {
      if (_khongTuDangNhap || await getToken() == null) return false;
      final nho = await thongTinGhiNho();
      if (!nho.bat || nho.email.isEmpty || nho.matKhau.isEmpty) return false;
      final luot = _luotDangXuat;
      final loi = await login(nho.email, nho.matKhau);
      // Người dùng bấm Đăng xuất trong lúc đang chờ: không được tự đăng nhập lại.
      if (luot != _luotDangXuat) {
        if (loi == null) await logout();
        return false;
      }
      if (loi != null) {
        if (_biTuChoi) _khongTuDangNhap = true;
        return false;
      }
      khiLamMoiPhien?.call();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Mở lại app sau một thời gian: nếu phiên đã hết hạn thì đăng nhập lại ngầm. Không bao giờ tự đăng xuất.
  static Future<void> kiemTraPhien() async {
    try {
      final token = await getToken();
      if (token == null) return;
      final res = await http.get(Uri.parse(AppConfig.apiMe), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 10));
      if (res.statusCode == 401) await lamMoiPhien();
    } catch (_) {
      // Mất mạng: giữ nguyên phiên.
    }
  }

  /// Đồng bộ lại các cờ quyền (Quản trị Chat, Bản đồ Hộp cáp GPON...) từ
  /// api/auth/me.php - dùng chung cho cả login() và validateSession() để chỉ
  /// có DUY NHẤT 1 nguồn sự thật, tránh lệch dữ liệu giữa 2 API khác nhau.
  static Future<void> _dongBoQuyenTuServer(String token) async {
    try {
      final res = await http.get(Uri.parse(AppConfig.apiMe), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true) {
          await _storage.write(key: _keyChatAdmin, value: '${data['user']['is_chat_admin'] ?? false}');
          await _storage.write(key: _keyHopCapAccess, value: '${data['user']['hop_cap_gpon_access'] ?? false}');
          await _storage.write(key: _keyChamTuAccess, value: '${data['user']['cham_tu_access'] ?? false}');
          await _storage.write(key: _keyChamTuAdmin, value: '${data['user']['cham_tu_admin'] ?? false}');
          await _luuAvatar(data['user']['avatar_url']);
        }
      }
    } catch (e) {
      // Lỗi mạng lúc đồng bộ quyền - không quan trọng bằng việc đăng nhập
      // thành công, giữ nguyên giá trị quyền cũ (nếu có) và bỏ qua.
    }
  }

  static Future<void> logout({bool forgetPassword = false}) async {
    _luotDangXuat++;
    final token = await getToken();
    if (token != null) {
      try {
        await http.post(Uri.parse(AppConfig.apiLogout), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 8));
      } catch (_) {
        // Lỗi mạng khi đăng xuất không quan trọng - vẫn xóa token cục bộ để đăng xuất trên máy
      }
    }
    // Tránh điền lại mật khẩu sau khi người đang cầm máy thoát khỏi màn khóa.
    final xoaMatKhau = forgetPassword || await isBiometricEnabled();
    final nho = await thongTinGhiNho();
    await _storage.deleteAll();
    avatarUrl.value = null;
    if (nho.email.isNotEmpty) {
      await _luuGhiNho(nho.email, xoaMatKhau ? '' : nho.matKhau,
          !xoaMatKhau && nho.bat && nho.matKhau.isNotEmpty);
    }
  }

  static Future<String?> getToken() async {
    return _storage.read(key: _keyToken);
  }

  static Future<bool> isLoggedIn() async => (await getToken()) != null;

  static Future<Map<String, String>> getCurrentUser() async {
    return {
      'id': await _storage.read(key: _keyUserId) ?? '0',
      'name': await _storage.read(key: _keyUserName) ?? '',
      'email': await _storage.read(key: _keyUserEmail) ?? '',
      'phone': await _storage.read(key: _keyUserPhone) ?? '',
    };
  }

  static Future<bool> isChatAdmin() async {
    return (await _storage.read(key: _keyChatAdmin)) == 'true';
  }

  /// Có quyền xem "Bản đồ Hộp cáp GPON" không - do Admin cấp riêng cho từng
  /// người, mặc định KHÔNG có quyền cho tới khi được cấp (an toàn hơn).
  static Future<bool> hasHopCapAccess() async {
    return (await _storage.read(key: _keyHopCapAccess)) == 'true';
  }

  /// Có quyền SỬ DỤNG tính năng "Chấm tủ đề xuất" không - do Admin cấp riêng,
  /// mặc định KHÔNG có quyền cho tới khi được cấp (an toàn hơn).
  static Future<bool> hasChamTuAccess() async {
    return (await _storage.read(key: _keyChamTuAccess)) == 'true';
  }

  /// Có phải Admin của module Chấm tủ không (duyệt/từ chối/sửa/xóa của
  /// người khác) - KHÁC hasChamTuAccess() (đó chỉ là quyền dùng cơ bản).
  static Future<bool> isChamTuAdmin() async {
    return (await _storage.read(key: _keyChamTuAdmin)) == 'true';
  }

  /// Kiểm tra token còn hiệu lực trên server hay không (gọi khi mở app) -
  /// nếu server báo hết hạn, TỰ ĐỘNG xóa token cục bộ để chuyển về màn Đăng nhập.
  /// Đồng thời ĐỒNG BỘ LẠI cờ Quản trị Chat mới nhất (phòng khi Admin vừa cấp/gỡ quyền).
  static Future<bool> validateSession() async {
    final token = await getToken();
    if (token == null) return false;
    try {
      final res = await http.get(Uri.parse(AppConfig.apiMe), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 10));
      if (res.statusCode == 401 || res.statusCode == 403) {
        // v1.3.1: phiên hết hạn/bị thu hồi (VD đổi mật khẩu ở máy khác) -> nếu có "Ghi nhớ đăng nhập" thì tự đăng nhập lại, không bắt gõ lại
        final nho = await thongTinGhiNho();
        if (res.statusCode == 401 && nho.bat && nho.email.isNotEmpty && nho.matKhau.isNotEmpty) {
          final loi = await login(nho.email, nho.matKhau);
          // Mạng chập chờn đúng lúc đăng nhập lại: giữ phiên, lần gọi sau thử tiếp.
          if (loi == null || !_biTuChoi) return true;
        }
        await logout();
        return false;
      }
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true) {
          await _storage.write(key: _keyChatAdmin, value: '${data['user']['is_chat_admin'] ?? false}');
          await _storage.write(key: _keyHopCapAccess, value: '${data['user']['hop_cap_gpon_access'] ?? false}');
          await _storage.write(key: _keyChamTuAccess, value: '${data['user']['cham_tu_access'] ?? false}');
          await _storage.write(key: _keyChamTuAdmin, value: '${data['user']['cham_tu_admin'] ?? false}');
          await _luuAvatar(data['user']['avatar_url']);
        }
      }
      // SỬA LỖI: máy chủ đang bảo trì/lỗi tạm (5xx) trước đây bị coi là
      // "hết phiên" -> đẩy về màn Đăng nhập dù token vẫn còn hiệu lực. Chỉ
      // 401/403 (token sai/hết hạn/tài khoản bị khóa) mới bắt đăng nhập lại.
      return true;
    } catch (e) {
      // Lỗi mạng: KHÔNG đăng xuất (tránh mất phiên chỉ vì mất mạng tạm thời) -
      // coi như vẫn còn đăng nhập, app dùng dữ liệu cache offline.
      return true;
    }
  }

  /// Xin 1 "vé" đăng nhập tạm (dùng 1 lần, sống 60 giây) để WebView tự động
  /// có phiên đăng nhập web thật - KHÔNG cần lưu mật khẩu trong app.
  static Future<String?> getWebTicket() async {
    final token = await getToken();
    if (token == null) return null;
    try {
      final res = await http.post(Uri.parse(AppConfig.apiWebTicket), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) return data['ticket'];
      return null;
    } catch (e) {
      return null;
    }
  }
}
