import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../appearance.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';
import '../services/version_service.dart';
import '../widgets/access_brand.dart';
import '../widgets/studio_backdrop.dart';
import 'biometric_lock_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'update_dialog.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _loi = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _khoiDong());
  }

  Future<void> _khoiDong() async {
    if (!mounted) return;
    if (_loi) setState(() => _loi = false);
    try {
      // Dịch vụ cập nhật hiện trả về APK. Không mở trên iOS hoặc Windows.
      final banMoi =
          Platform.isAndroid ? VersionService.checkForUpdate() : null;
      final daDangNhap = await AuthService.validateSession();
      final versionInfo = banMoi == null ? null : await banMoi;
      if (!mounted) return;
      if (versionInfo != null) {
        await showDialog<void>(
          context: context,
          barrierDismissible: !versionInfo.forceUpdate,
          builder: (_) => UpdateDialog(info: versionInfo),
        );
      }
      if (!mounted) return;
      final khoa = daDangNhap && await AuthService.isBiometricEnabled();
      if (!mounted) return;
      if (daDangNhap && !khoa) FcmService.khoiTaoSauDangNhap();
      final Widget manDich =
          !daDangNhap
              ? const LoginScreen()
              : khoa
              ? const BiometricLockScreen()
              : const HomeScreen();
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => manDich));
    } catch (_) {
      // Không mở Trang chủ khi không đọc được trạng thái khóa từ kho bảo mật.
      if (mounted) setState(() => _loi = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final reduce =
        !a.motion ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: StudioBackdrop(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 410),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduce ? 1.0 : 0.0, end: 1.0),
                    duration:
                        reduce
                            ? Duration.zero
                            : const Duration(milliseconds: 560),
                    curve: Curves.easeOutCubic,
                    builder:
                        (_, value, child) => Transform.translate(
                          offset: Offset(0, (1 - value) * 16),
                          child: Opacity(
                            opacity: .45 + .55 * value,
                            child: child,
                          ),
                        ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AccessMark(size: 134),
                        const SizedBox(height: 22),
                        const AccessTitle(size: 32),
                        const SizedBox(height: 28),
                        if (_loi) ...[
                          const Text(
                            'Chưa đọc được phiên đăng nhập. Hãy mở khóa thiết bị rồi thử lại.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _khoiDong,
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: a.primary,
                            ),
                            child: const Text('Thử lại'),
                          ),
                        ] else
                          Semantics(
                            liveRegion: true,
                            child: const Text(
                              'Đang khởi động…',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
