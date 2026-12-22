import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:vinhhung_app/screens/login_screen.dart';
import 'package:vinhhung_app/services/auth_service.dart';
import 'package:vinhhung_app/services/biometric_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Khuôn mặt, vân tay và mức xác thực không xác định', () {
    expect(KieuMoKhoa.phanLoai([BiometricType.face]), KieuMoKhoa.face);
    expect(KieuMoKhoa.phanLoai([BiometricType.fingerprint]), KieuMoKhoa.fingerprint);
    expect(KieuMoKhoa.phanLoai([BiometricType.face, BiometricType.fingerprint]), KieuMoKhoa.system);
    expect(KieuMoKhoa.phanLoai([BiometricType.strong]), KieuMoKhoa.system);
    expect(KieuMoKhoa.phanLoai([BiometricType.weak]), KieuMoKhoa.system);
    expect(KieuMoKhoa.phanLoai([]).sanSang, isFalse);
    expect(KieuMoKhoa.windows.moTa, contains('PIN'));
    expect(BiometricService.giaiThich('PermanentlyLockedOut'), contains('khóa'));
  });

  for (final on in [true, false]) {
    test('Đăng xuất khi khóa được đặt thành $on', () async {
      // Không có token nên không gửi bất kỳ yêu cầu mạng nào.
      FlutterSecureStorage.setMockInitialValues({
        'nho_email': 'example@example.invalid',
        'nho_dang_nhap': 'true',
        'nho_mat_khau': 'fixture',
        'sinh_trac_hoc_bat': '$on',
      });
      await AuthService.logout();
      final saved = await AuthService.thongTinGhiNho();
      expect(saved.email, 'example@example.invalid');
      expect(saved.matKhau, on ? isEmpty : equals('fixture'));
      expect(saved.bat, !on);
      expect(await AuthService.isBiometricEnabled(), isFalse);
    });
  }

  for (final size in const [Size(320, 568), Size(740, 330), Size(1366, 768)]) {
    testWidgets('Đăng nhập tại ${size.width} × ${size.height}', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: size.width == 320 ? ThemeData.dark() : ThemeData.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(size.width == 320 ? 1.35 : 1)),
            child: child!,
          ),
          home: const LoginScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      expect(tester.widget<TextField>(find.byType(TextField).last).obscureText, isTrue);
      final submit = find.byType(FilledButton);
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.textContaining('Vui lòng nhập đầy đủ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
