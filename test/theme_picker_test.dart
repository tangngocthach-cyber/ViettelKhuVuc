import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:vinhhung_app/screens/account_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/appearance.dart';
import 'package:vinhhung_app/screens/appearance_screen.dart';
import 'package:vinhhung_app/screens/login_screen.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/studio_icon.dart';

const entry = Key('entry');
Finder by(String name) => find.byKey(ValueKey(name));

Future<void> press(WidgetTester t, String name) async {
  final found = by(name);
  expect(found, findsOneWidget);
  await t.ensureVisible(found);
  await t.pumpAndSettle();
  await t.tap(found);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> launch(
  WidgetTester t,
  Size size, {
  bool login = false,
  double textScale = 1,
  bool reduce = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  await themeController.khoiTao();
  await t.pumpWidget(
    ListenableBuilder(
      listenable: themeController,
      builder:
          (context, _) => MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeController.themeMode,
            builder:
                (ctx, child) => MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(
                    textScaler: TextScaler.linear(textScale),
                    disableAnimations: reduce,
                  ),
                  child: child!,
                ),
            home:
                login
                    ? const LoginScreen()
                    : Scaffold(
                      body: Builder(
                        builder:
                            (context) => TextButton(
                              key: entry,
                              onPressed:
                                  () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const AppearanceScreen(),
                                    ),
                                  ),
                              child: const StudioIcon(Icons.home),
                            ),
                      ),
                    ),
          ),
    ),
  );
  await t.pumpAndSettle();
  if (!login) await press(t, 'entry');
}

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(390, 812),
    const Size(740, 330),
    const Size(1280, 800),
  ]) {
    testWidgets('Đổi chủ đề và hoàn tác xem thử tại $size', (t) async {
      await launch(t, size, textScale: size.width == 320 ? 1.2 : 1);
      for (final scene in Scene.values) {
        await press(t, 'scene-${scene.name}');
        final local = Appearance.of(t.element(by('apply-theme')));
        expect(local, Appearance.preset(scene));
        expect(themeController.appearance, const Appearance());
      }
      await press(t, 'mode-dark');
      expect(Appearance.of(t.element(by('apply-theme'))).dark, isTrue);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byKey(entry), findsOneWidget);
      expect(themeController.appearance, const Appearance());
      expect(themeController.themeMode, ThemeMode.system);
      expect(
        (await SharedPreferences.getInstance()).containsKey(
          ThemeController.storageKey,
        ),
        isFalse,
      );
    });
  }
  testWidgets('Phối màu, kiểu nền, nét biểu tượng và khôi phục bộ cá nhân', (
    t,
  ) async {
    await launch(t, const Size(390, 812));
    for (final key in [
      'scene-tide',
      'mode-dark',
      'pack-sharp',
      'tile-soft',
      'theme-motion',
      'custom-color',
    ]) {
      await press(t, key);
    }
    await t.enterText(by('theme-hex'), '#zzzzzz');
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(by('pick-color')).onPressed, isNull);
    await t.enterText(by('theme-hex'), '#9e235c');
    await t.pumpAndSettle();
    await press(t, 'pick-color');
    expect(themeController.mine, isNull);
    await press(t, 'apply-theme');
    expect(find.byType(AppearanceScreen), findsNothing);
    final expected = Appearance.preset(Scene.tide, motion: false).copyWith(
      icons: IconPack.sharp,
      tile: IconTile.soft,
      colorValue: 0xff9e235c,
    );
    expect(themeController.mine, expected);
    expect(themeController.themeMode, ThemeMode.dark);
    expect(
      Appearance.of(t.element(find.byKey(entry))),
      expected.copyWith(dark: true),
    );
    await themeController.khoiTao();
    expect(themeController.appearance, expected);
    await press(t, 'entry');
    await press(t, 'theme-reset');
    await press(t, 'apply-theme');
    expect(themeController.appearance, const Appearance());
    await press(t, 'entry');
    await press(t, 'restore-mine');
    await press(t, 'apply-theme');
    expect(themeController.appearance, expected.copyWith(motion: true));
  });
  testWidgets(
    'Đổi từ màn hình đăng nhập giữ nguyên nội dung và tôn trọng giảm chuyển động',
    (t) async {
      await launch(t, const Size(390, 812), login: true, reduce: true);
      await t.enterText(find.byType(TextField).first, 'tester@example.invalid');
      await t.tap(find.byTooltip('Giao diện'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Xem lại hiệu ứng'), findsNothing);
      await press(t, 'scene-cosmos');
      await press(t, 'apply-theme');
      expect(themeController.appearance.scene, Scene.cosmos);
      expect(find.text('tester@example.invalid'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );
    },
  );

  testWidgets('Mở thẻ Giao diện trong Tài khoản và giữ trạng thái hồ sơ', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'che_do_giao_dien': 'light'});
    FlutterSecureStorage.setMockInitialValues({
      'user_id': '1',
      'user_name': 'Thành viên thử',
      'user_email': 'tester@example.invalid',
    });
    await themeController.khoiTao();
    PackageInfo.setMockInitialValues(
      appName: 'Viettel Khu Vực',
      packageName: 'demo',
      version: '1.4.1',
      buildNumber: '26',
      buildSignature: '',
    );
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (call) async =>
          call.method == 'getAvailableBiometrics'
              ? <String>['fingerprint', 'face']
              : false,
    );

    await t.pumpWidget(
      ListenableBuilder(
        listenable: themeController,
        builder:
            (_, __) => MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: themeController.themeMode,
              home: const TaiKhoanTab(),
            ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Giao diện'), findsOneWidget);
    await t.tap(find.text('Giao diện'));
    await t.pumpAndSettle();
    await press(t, 'scene-grove');
    await press(t, 'pack-line');
    await press(t, 'apply-theme');
    expect(find.byType(TaiKhoanTab), findsOneWidget);
    expect(find.textContaining('Ngọc bích'), findsWidgets);
    expect(find.textContaining('Nét mảnh'), findsWidgets);
    expect(find.textContaining('Thành viên thử'), findsWidgets);
  });
}
