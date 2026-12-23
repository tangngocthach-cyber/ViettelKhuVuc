import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/appearance.dart';
import 'package:vinhhung_app/theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

Future<ThemeController> _load() async {
  final controller = ThemeController();
  addTearDown(controller.dispose);
  await controller.khoiTao();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final personal = Appearance.preset(Scene.cosmos, motion: false).copyWith(
    colorValue: 0xff015bfb,
    radius: 15.5,
    icons: IconPack.sharp,
    tile: IconTile.soft,
  );

  test('Mười lăm mẫu lưu đủ thông số và không lưu độ sáng tức thời', () {
    expect(Scene.values, hasLength(15));
    expect(Scene.values.map((e) => e.seed).toSet(), hasLength(15));
    expect(Scene.values.map((e) => e.label).toSet(), hasLength(15));
    expect(Scene.values.take(5).map((e) => e.name).toList(), [
      'silk',
      'tide',
      'grove',
      'cosmos',
      'amber',
    ]);
    for (final scene in Scene.values) {
      final value = Appearance.preset(scene, motion: false);
      expect(value.custom, isFalse);
      expect(value.icons, scene.iconPack);
      expect(value.tile, scene.tile);
      expect(value.radius, scene.radius);
      final restored = Appearance.fromMap(value.copyWith(dark: true).toMap());
      expect(restored, value);
      expect(restored.hashCode, value.hashCode);
      expect(restored.wallpaperId, scene.wallpaper);
    }
    expect(Appearance.preset(Scene.silk), const Appearance());
    expect(personal.custom, isTrue);
    expect(personal.copyWith(clearColor: true).seed, Color(Scene.cosmos.seed));
  });

  test('Sửa trường sai kiểu, giới hạn góc bo và bỏ độ trong suốt của màu', () {
    expect(
      Appearance.fromMap({
        'scene': 'tide',
        'icons': 'unknown',
        'tile': 1,
        'radius': double.infinity,
        'color': 0x100000000,
        'motion': 'false',
      }),
      Appearance.preset(Scene.tide),
    );
    expect(
      Appearance.fromMap({'scene': [], 'color': -1, 'radius': '12'}),
      const Appearance(),
    );
    expect(Appearance.fromMap({'radius': -1}).radius, 8);
    expect(Appearance.fromMap({'radius': 99}).radius, 28);
    expect(Appearance.fromMap({'color': 0x00112233}).colorValue, 0xff112233);
  });

  test('Bộ đỏ Viettel và sắc nắng giữ độ tương phản của nhãn và nút', () {
    for (final scene in Scene.values.skip(5)) {
      final value = Appearance.preset(scene);
      final red = scene.index < 10;
      if (red) {
        expect((scene.seed >> 16) & 255, greaterThanOrEqualTo(230));
        expect((scene.seed >> 8) & 255, lessThan(25));
      }
      for (final bg in value.colors) {
        expect(
          _contrast(Colors.white, bg),
          greaterThanOrEqualTo(4.5),
          reason: scene.name,
        );
      }
      for (final mode in Brightness.values) {
        final t = AppTheme.compose(value, mode);
        final scheme = t.colorScheme;
        final button = t.filledButtonTheme.style!;
        for (final ratio in [
          _contrast(
            button.backgroundColor!.resolve({})!,
            button.foregroundColor!.resolve({})!,
          ),
          _contrast(scheme.onSurface, t.scaffoldBackgroundColor),
          _contrast(scheme.primary, scheme.onPrimary),
          _contrast(scheme.primary, scheme.surface),
        ]) {
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${scene.name} ${mode.name}',
          );
        }
      }
    }
  });
  test('Màu tùy chọn giữ chữ và nút dễ đọc khi sáng và tối', () {
    for (final color in const [
      0xffffffff,
      0xff000000,
      0xfffefefe,
      0xffffff00,
      0xff00ff00,
      0xff00ffff,
      0xffff00ff,
      0xff777777,
      0xffee0033,
      0xff0000ff,
    ]) {
      final value = personal.copyWith(colorValue: color);
      for (final brightness in Brightness.values) {
        final theme = AppTheme.compose(value, brightness);
        final scheme = theme.colorScheme;
        final actual = theme.extension<Appearance>()!;
        expect(actual, value.copyWith(dark: brightness == Brightness.dark));
        expect(scheme.primary, actual.accent);
        final button = theme.filledButtonTheme.style!;
        for (final ratio in [
          _contrast(
            button.backgroundColor!.resolve({})!,
            button.foregroundColor!.resolve({})!,
          ),
          _contrast(scheme.primary, scheme.onPrimary),
          _contrast(scheme.primary, scheme.surface),
          _contrast(scheme.onSurface, theme.scaffoldBackgroundColor),
          for (final stop in actual.colors) _contrast(Colors.white, stop),
        ]) {
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${value.seed} • ${brightness.name}',
          );
        }
      }
    }
  });

  test(
    'Giữ chế độ cũ qua nâng cấp và ưu tiên lựa chọn mới sau khi lưu',
    () async {
      for (final mode in ThemeMode.values) {
        SharedPreferences.setMockInitialValues({'che_do_giao_dien': mode.name});
        final original = await _load();
        expect(original.themeMode, mode);
        expect(original.appearance, const Appearance());
        expect(original.mine, isNull);
        final next = mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
        await original.doiCheDo(next);
        final restored = await _load();
        expect(restored.themeMode, next);
        expect(restored.mine, isNull);
      }
    },
  );

  test(
    'Khôi phục chế độ cũ khi bản ghi mới hỏng và cho phép lưu lại',
    () async {
      for (final raw in <Object>[false, '{', '[]', '{"active":false}']) {
        SharedPreferences.setMockInitialValues({
          ThemeController.legacyKey: 'dark',
          ThemeController.storageKey: raw,
        });
        final controller = await _load();
        expect(controller.themeMode, ThemeMode.dark);
        expect(controller.appearance, const Appearance());
        expect(controller.mine, isNull);
        expect(await controller.save(personal, ThemeMode.light), isTrue);
        expect((await _load()).appearance, personal);
      }
    },
  );

  test(
    'Chế độ lạ về hệ thống và mẫu riêng được dựng từ cấu hình đang dùng',
    () async {
      SharedPreferences.setMockInitialValues({
        ThemeController.storageKey: jsonEncode({
          'active': personal.toMap(),
          'mode': 'invalid',
          'mine': 42,
        }),
      });
      final restored = await _load();
      expect(restored.appearance, personal);
      expect(restored.mine, personal);
      expect(restored.themeMode, ThemeMode.system);
    },
  );

  test('Giữ mẫu riêng sau khi đổi mẫu, cập nhật, mở lại và đặt lại', () async {
    final controller = await _load();
    expect(controller.themeMode, ThemeMode.system);
    expect(
      await controller.save(personal.copyWith(dark: true), ThemeMode.dark),
      isTrue,
    );
    final preset = Appearance.preset(Scene.grove);
    expect(await controller.save(preset, ThemeMode.system), isTrue);
    final reopened = await _load();
    expect(reopened.appearance, preset);
    expect(reopened.mine, personal);
    expect(reopened.themeMode, ThemeMode.system);

    final edited = reopened.mine!.copyWith(icons: IconPack.line);
    expect(await reopened.save(edited, ThemeMode.light), isTrue);
    await reopened.doiCheDo(ThemeMode.dark);
    final restored = await _load();
    expect(restored.mine, edited);
    expect(restored.appearance, edited);
    expect(restored.themeMode, ThemeMode.dark);

    expect(
      await restored.save(
        const Appearance(),
        ThemeMode.system,
        forgetMine: true,
      ),
      isTrue,
    );
    final reset = await _load();
    expect(reset.mine, isNull);
    expect(reset.appearance, const Appearance());
    expect(reset.themeMode, ThemeMode.system);
  });

  test(
    'Lần đọc cũ và hai lần bấm lưu liên tiếp chỉ cập nhật một lần',
    () async {
      final controller = ThemeController();
      addTearDown(controller.dispose);
      var updates = 0;
      controller.addListener(() => updates++);
      final pendingRead = controller.khoiTao();
      final first = controller.save(personal, ThemeMode.dark);
      final second = controller.save(const Appearance(), ThemeMode.light);
      await pendingRead;
      expect(await first, isTrue);
      expect(await second, isFalse);
      expect(updates, 1);
      expect(controller.appearance, personal);
      expect((await _load()).appearance, personal);
    },
  );

  testWidgets('Theo hệ thống đổi độ sáng mà giữ màu, mẫu và bộ biểu tượng', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    final controller = await _load();
    await controller.save(personal, ThemeMode.system);
    const target = Key('appearance-probe');

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.compose(controller.appearance, Brightness.light),
          darkTheme: AppTheme.compose(controller.appearance, Brightness.dark),
          themeMode: controller.themeMode,
          themeAnimationDuration: Duration.zero,
          home: const SizedBox(key: target),
        ),
      ),
    );

    Appearance current() => Appearance.of(tester.element(find.byKey(target)));
    expect(current(), personal);
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(current(), personal.copyWith(dark: true));

    await controller.doiCheDo(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(current(), personal);
    await controller.doiCheDo(ThemeMode.dark);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(current(), personal.copyWith(dark: true));
    await controller.doiCheDo(ThemeMode.system);
    await tester.pumpAndSettle();
    expect(current(), personal);
    expect(controller.mine, personal);
  });
}
