import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/chat_models.dart';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../main.dart';
import '../screens/chat/chat_detail_screen.dart';
import 'auth_service.dart';
import 'chat_service.dart';
import '../screens/webview_screen.dart';
import 'access_status.dart';
import 'bang_tin_service.dart';
import 'notice_route.dart';
import 'workspace_access.dart';

/// Xử lý thông báo khi app đang ở NỀN (background) hoặc ĐÃ TẮT - BẮT BUỘC là
/// hàm cấp cao nhất (top-level), không được đặt trong class, theo đúng yêu
/// cầu của Firebase Messaging.
@pragma('vm:entry-point')
Future<void> fcmXuLyNenNgam(RemoteMessage message) async {
  // Không cần làm gì thêm ở đây - hệ điều hành Android TỰ hiện thông báo hệ
  // thống khi app ở nền (dựa vào phần "notification" trong payload FCM).
}

/// Quản lý Thông báo đẩy (Push Notification) qua Firebase Cloud Messaging.
class FcmService {
  static Future<bool> ready = Future.value(false);
  static final _localNotif = FlutterLocalNotificationsPlugin();

  // SỬA LỖI: hàm khoiTaoSauDangNhap() được gọi MỖI LẦN mở app và MỖI LẦN
  // đăng nhập - trước đây mỗi lần gọi lại ĐĂNG KÝ THÊM 1 bộ lắng nghe, nên
  // sau khi đăng xuất/đăng nhập lại 1 tin nhắn hiện 2-3 thông báo trùng.
  static bool _daLangNghe = false;

  // SỬA LỖI BẢO MẬT: bấm thông báo khi app đang KHÓA vân tay (hoặc chưa vào
  // tới Trang chủ) trước đây mở thẳng khung Chat CHỒNG LÊN màn khóa - xem
  // được tin nhắn mà không cần xác thực. Nay giữ lại thông báo, chỉ mở khi
  // Trang chủ đã sẵn sàng (đã qua màn khóa).
  static bool _sanSangMoThongBao = false;
  static RemoteMessage? _thongBaoDangCho;

  /// HomeScreen gọi true khi hiển thị (đã qua khóa), false khi bị khóa lại
  /// hoặc đóng (đăng xuất).
  static void datSanSangMoThongBao(bool sanSang) {
    _sanSangMoThongBao = sanSang;
    final cho = _thongBaoDangCho;
    if (sanSang && cho != null) {
      _thongBaoDangCho = null;
      _moTuThongBao(cho);
    }
  }

  /// Gọi 1 lần sau khi đăng nhập thành công - xin quyền, lấy token, đăng ký
  /// với backend, và lắng nghe thông báo khi app đang MỞ (foreground).
  static Future<void> khoiTaoSauDangNhap() async {
    if (!await ready || await AuthService.getToken() == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      final token = await messaging.getToken();
      if (token != null) await _dangKyToken(token);

      if (_daLangNghe)
        return; // đã gắn bộ lắng nghe ở lần trước, không gắn trùng
      _daLangNghe = true;

      // Token có thể tự đổi (VD app cài lại) - tự đăng ký lại token mới
      messaging.onTokenRefresh.listen(_dangKyToken);

      // App đang MỞ (foreground): FCM KHÔNG tự hiện thông báo hệ thống, phải
      // tự hiện bằng flutter_local_notifications (dùng lại kênh đã có cho
      // tính năng Nhắc hẹn để không phải khai báo kênh mới).
      FirebaseMessaging.onMessage.listen((message) {
        final id = int.tryParse('${message.data['conversation_id']}');
        if (id != null) ChatService.notifyMessage(id);
        final tieuDe = message.notification?.title ?? 'Thông báo mới';
        final noiDung = message.notification?.body ?? '';
        _localNotif.show(
          DateTime.now().microsecondsSinceEpoch % 2147483647,
          tieuDe,
          noiDung,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'nhac_hen_channel',
              'Nhắc hẹn',
              channelDescription: 'Thông báo nhắc hẹn từ Chat nội bộ',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          payload: jsonEncode({
            'vkvPush': 1,
            for (final key in const ['type', 'ngay', 'customer_id', 'conversation_id'])
              if (message.data.containsKey(key)) key: message.data[key],
          }),
        );
      });
    } catch (e) {
      // Lỗi thiết lập thông báo đẩy KHÔNG được làm crash cả app - bỏ qua, app
      // vẫn dùng được bình thường, chỉ là chưa nhận được thông báo đẩy.
    }
  }

  static Future<void> _dangKyToken(String token) async {
    try {
      final authToken = await AuthService.getToken();
      if (authToken == null) return;
      await http
          .post(
            Uri.parse(AppConfig.apiFcmRegisterToken),
            headers: {
              'Authorization': 'Bearer $authToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'fcm_token': token}),
          )
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      // Lỗi mạng tạm thời - bỏ qua, token sẽ tự đăng ký lại lần mở app kế tiếp
    }
  }

  /// Hủy đăng ký thiết bị - PHẢI gọi khi đăng xuất, nếu không thiết bị vẫn
  /// tiếp tục nhận thông báo Chat dù đã đăng xuất (rủi ro lộ thông tin nếu
  /// máy được giao cho người khác dùng).
  static Future<void> huyDangKy() async {
    _thongBaoDangCho = null;
    _sanSangMoThongBao = false;
    if (!await ready || await AuthService.getToken() == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      final authToken = await AuthService.getToken();
      if (token == null || authToken == null) return;
      await http
          .post(
            Uri.parse(AppConfig.apiFcmUnregisterToken),
            headers: {
              'Authorization': 'Bearer $authToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'fcm_token': token}),
          )
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      // Lỗi mạng - bỏ qua, không được chặn việc đăng xuất chỉ vì lỗi này
    }
  }

  /// Gọi 1 lần trong main() - xử lý khi người dùng BẤM vào thông báo (cả lúc
  /// app đang nền lẫn lúc app đã tắt hẳn rồi mở lên từ thông báo) để tự động
  /// mở ĐÚNG cuộc trò chuyện liên quan, không cần tự tìm lại thủ công.
  static void thietLapXuLyBamThongBao() {
    // App đang chạy NỀN, người dùng bấm thông báo để mở lại lên trên
    FirebaseMessaging.onMessageOpenedApp.listen(_moTuThongBao);
    // App ĐÃ TẮT HẲN, mở lên CHÍNH TỪ việc bấm thông báo (kiểm tra ngay khi khởi động)
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) _moTuThongBao(message);
    });
  }

  static void openLocal(String? raw) {
    if (raw == null) return;
    try {
      final data = jsonDecode(raw);
      if (data is Map<String, dynamic> && data['vkvPush'] == 1) {
        _moTuThongBao(RemoteMessage(data: data));
      }
    } catch (_) {
      // Bỏ qua thông báo cũ hoặc payload không hợp lệ.
    }
  }

  static void _baoLoi(String message) {
    final context = navigatorKey.currentContext;
    if (_sanSangMoThongBao && context != null && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  static int _notice = 0;

  static Future<void> _moTuThongBao(RemoteMessage message) async {
    if (!_sanSangMoThongBao) {
      _thongBaoDangCho = message; // chờ qua màn khóa / vào Trang chủ rồi mới mở
      return;
    }
    final notice = ++_notice;
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return;
      if (message.data.containsKey('customer_id')) {
        final user = await AuthService.getCurrentUser();
        if (user['id'] != '${message.data['customer_id']}' ||
            (int.tryParse(user['id'] ?? '') ?? 0) <= 0) {
          _baoLoi('Thông báo này không thuộc tài khoản đang đăng nhập.');
          return;
        }
      }
      final target = NoticeRoute.parse(message.data);
      if (target != null) {
        AccessStatus status;
        if (target.feature == 'news') {
          status = await BangTinService.check();
        } else {
          final access = await WorkspaceAccess.load();
          status = access.status;
          if (status == AccessStatus.ok && !access.allows(target.feature)) {
            status = AccessStatus.denied;
          }
        }
        if (await AuthService.getToken() != token || !_sanSangMoThongBao ||
            notice != _notice) return;
        if (status != AccessStatus.ok) {
          _baoLoi(status.message);
          return;
        }
        navigatorKey.currentState?.push(MaterialPageRoute(
          builder: (_) => WebViewScreen(url: target.url, title: target.title),
        ));
        return;
      }
      final conversationId = int.tryParse('${message.data['conversation_id']}');
      if (conversationId == null || conversationId <= 0) return;
      final dsHoiThoai = await ChatService.getConversations();
      if (await AuthService.getToken() != token || !_sanSangMoThongBao ||
          notice != _notice) return;
      final hoiThoai = dsHoiThoai.where((c) => c.id == conversationId).toList();
      if (hoiThoai.isEmpty) {
        // v3: hộp thư OA (khách nhắn / OA trả lời) không nằm trong danh sách -> mở thẳng theo id,
        // máy chủ tự kiểm tra quyền (khách chủ hộp thư hoặc nhân viên trực OA).
        final oa = dsHoiThoai.where((c) => c.laOa).toList();
        final laHopThuCuaToi =
            oa.isNotEmpty && oa.first.oaHotroId == conversationId;
        final laNhanVien = ChatService.thongTinDs['la_nv_oa'] == true;
        if (!laHopThuCuaToi && !laNhanVien) {
          _baoLoi('Không tìm thấy hội thoại hoặc bạn không còn quyền xem.');
          return;
        }
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => ChatDetailScreen(
              conversation: ChatConversation(
                id: conversationId,
                ten: laHopThuCuaToi ? oa.first.ten : 'Khách nhắn OA',
                loai: 'oa_hotro',
                soTinChuaDoc: 0,
                soThanhVien: 2,
                khachId: laHopThuCuaToi ? null : 0,
              ),
            ),
          ),
        );
        return;
      }
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => ChatDetailScreen(conversation: hoiThoai.first),
        ),
      );
    } catch (e) {
      _baoLoi('Không thể mở thông báo. Hãy kiểm tra kết nối và thử lại.');
    }
  }
}
