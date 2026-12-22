import 'dart:io';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class KetQuaXacThuc {
  final bool thanhCong;
  final String? lyDoLoi;
  const KetQuaXacThuc({required this.thanhCong, this.lyDoLoi});
}

/// 'strong' và 'weak' chỉ nói về mức xác thực, không xác định loại cảm biến.
enum KieuMoKhoa {
  face,
  fingerprint,
  system,
  windows,
  unenrolled,
  unavailable;

  bool get sanSang => this != unenrolled && this != unavailable;
  String get ten => switch (this) {
    KieuMoKhoa.face => Platform.isIOS ? 'Face ID' : 'Khuôn mặt',
    KieuMoKhoa.fingerprint => Platform.isIOS ? 'Touch ID' : 'Vân tay',
    KieuMoKhoa.windows => 'Windows Hello',
    _ => Platform.isWindows ? 'Windows Hello' : 'Khuôn mặt hoặc vân tay',
  };

  String get moTa => switch (this) {
    KieuMoKhoa.windows => 'Windows Hello có thể dùng khuôn mặt, vân tay hoặc mã PIN của máy.',
    KieuMoKhoa.unenrolled => 'Hãy đăng ký khuôn mặt hoặc vân tay trong cài đặt máy rồi kiểm tra lại.',
    KieuMoKhoa.unavailable =>
      Platform.isWindows
          ? 'Hãy thiết lập Windows Hello trong Cài đặt tài khoản rồi kiểm tra lại.'
          : 'Thiết bị chưa cho phép xác thực sinh trắc học. Kiểm tra cài đặt máy.',
    KieuMoKhoa.system => 'Thiết bị tự chọn phương thức sinh trắc học đã đăng ký và được hỗ trợ.',
    _ => 'Dùng $ten đã đăng ký trên thiết bị để mở ứng dụng.',
  };

  static KieuMoKhoa phanLoai(Iterable<BiometricType> types) {
    if (types.isEmpty) return unenrolled;
    final hasFace = types.contains(BiometricType.face);
    final hasFinger = types.contains(BiometricType.fingerprint);
    if (hasFace && !hasFinger) return face;
    if (hasFinger && !hasFace) return fingerprint;
    return system;
  }
}

/// Chỉ hệ điều hành xử lý dữ liệu sinh trắc học. Ứng dụng chỉ nhận kết quả.
class BiometricService {
  static final _auth = LocalAuthentication();
  static bool _dangHoi = false;

  static Future<KieuMoKhoa> kiemTra() async {
    try {
      if (Platform.isWindows) {
        return await _auth.isDeviceSupported() ? KieuMoKhoa.windows : KieuMoKhoa.unavailable;
      }
      if (!await _auth.canCheckBiometrics) return KieuMoKhoa.unavailable;
      return KieuMoKhoa.phanLoai(await _auth.getAvailableBiometrics());
    } on PlatformException catch (e) {
      return e.code.toLowerCase().contains('notenrolled') ? KieuMoKhoa.unenrolled : KieuMoKhoa.unavailable;
    } catch (_) {
      return KieuMoKhoa.unavailable;
    }
  }

  static Future<bool> coSanSang() async => (await kiemTra()).sanSang;

  static Future<KetQuaXacThuc> xacThuc({String lyDo = 'Mở khóa Viettel Khu Vực'}) async {
    if (_dangHoi)
      return const KetQuaXacThuc(thanhCong: false, lyDoLoi: 'Hãy hoàn tất yêu cầu xác thực đang mở.');
    _dangHoi = true;
    try {
      final ok = await _auth.authenticate(
        localizedReason: lyDo,
        // Windows Hello luôn tự chọn phương thức, có thể cho nhập PIN.
        options: AuthenticationOptions(
          biometricOnly: !Platform.isWindows,
          stickyAuth: true,
          useErrorDialogs: false,
        ),
      );
      return KetQuaXacThuc(
        thanhCong: ok,
        lyDoLoi: ok ? null : 'Đã hủy hoặc chưa nhận diện được. Hãy thử lại.',
      );
    } on PlatformException catch (e) {
      return KetQuaXacThuc(thanhCong: false, lyDoLoi: giaiThich(e.code));
    } catch (_) {
      return KetQuaXacThuc(thanhCong: false, lyDoLoi: KieuMoKhoa.unavailable.moTa);
    } finally {
      _dangHoi = false;
    }
  }

  static String giaiThich(String code) {
    final ma = code.toLowerCase();
    if (ma.contains('lockedout')) {
      return 'Xác thực tạm khóa. Hãy mở khóa thiết bị bằng mật mã rồi thử lại.';
    }
    if (ma.contains('passcodenotset')) return 'Cần đặt mã khóa màn hình trong cài đặt máy.';
    if (ma.contains('notenrolled') && !Platform.isWindows) return KieuMoKhoa.unenrolled.moTa;
    if (ma.contains('cancel')) return 'Đã hủy xác thực. Hãy thử lại khi sẵn sàng.';
    return KieuMoKhoa.unavailable.moTa;
  }
}
