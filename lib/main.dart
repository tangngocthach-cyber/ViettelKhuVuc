import 'appearance.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'theme.dart';
import 'screens/splash_screen.dart';
import 'services/reminder_notification_service.dart';
import 'services/auth_service.dart';
import 'services/fcm_service.dart';
import 'services/connectivity_service.dart';
import 'services/chon_tep_service.dart';

/// Khóa điều hướng TOÀN CỤC - cho phép mở màn hình từ NGOÀI cây widget (VD
/// khi người dùng bấm vào thông báo đẩy lúc app đang ở nền/đã tắt).
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ChonTepService.batTrinhChonAnhMoi(); // v1.3.5: chọn ảnh bằng Photo Picker của Android (mới nhất lên đầu)

  // Hiển thị splash ngay. Không chờ dịch vụ thông báo trên máy tính.
  if (Platform.isAndroid || Platform.isIOS) {
    FcmService.ready = _initMobile();
  }
  await themeController.khoiTao().timeout(
    const Duration(milliseconds: 650),
    onTimeout: () {},
  );
  unawaited(hoiDapBubbleController.khoiTao());
  connectivityService.khoiTao();
  // Đăng nhập lại ngầm sau khi phiên hết hạn: đăng ký lại thông báo đẩy.
  AuthService.khiLamMoiPhien = () => unawaited(FcmService.khoiTaoSauDangNhap());
  runApp(const VinhHungApp());
}

Future<bool> _initMobile() async {
  ReminderNotificationService.onOpen = FcmService.openLocal;
  unawaited(ReminderNotificationService.khoiTao().catchError((Object _) {}));
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 10));
    FirebaseMessaging.onBackgroundMessage(fcmXuLyNenNgam);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    FcmService.thietLapXuLyBamThongBao();
    return true;
  } catch (_) {
    return false;
  }
}

class VinhHungApp extends StatelessWidget {
  const VinhHungApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder:
          (context, _) => MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Viettel Khu Vực',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeController.themeMode,
            themeAnimationDuration:
                !themeController.appearance.motion ||
                        PlatformDispatcher
                            .instance
                            .accessibilityFeatures
                            .disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
            // Giới hạn hệ số phóng chữ tối đa để không vỡ layout trên máy có cài đặt
            // "cỡ chữ lớn" hệ thống, đặc biệt quan trọng khi hiển thị trên tablet
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              final goc = mq.textScaler.clamp(
                minScaleFactor: .9,
                maxScaleFactor: 1.2,
              );
              final co = themeController.appearance.textScale;
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: co == 1 ? goc : CoChuTheoYeuCau(goc, co),
                ),
                child: child!,
              );
            },
            home: const SplashScreen(),
          ),
    );
  }
}
