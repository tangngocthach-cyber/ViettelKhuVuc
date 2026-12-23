import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/appearance.dart';
import 'package:vinhhung_app/icon_collection.dart';
import 'package:vinhhung_app/theme.dart';

import 'theme_picker_test.dart' show by, launch, press;

void main() {
  final packs = IconCollection.values
      .where((pack) => pack != IconCollection.classic)
      .toList();

  test('Mười bộ biểu tượng riêng và cấu hình từ bản cũ', () {
    expect(packs, hasLength(10));
    expect(packs.map((p) => p.label.trim()).toSet(), hasLength(10));
    expect(packs.every((p) => p.label.trim().isNotEmpty), isTrue);
    final before = Appearance.preset(
      Scene.tide,
      motion: false,
    ).copyWith(colorValue: 0xff27775f, radius: 16);
    final legacy = Map<String, dynamic>.from(before.toMap())
      ..remove('collection');
    expect(Appearance.fromMap(legacy), before);
    for (final invalid in [null, 42, 'unknown', <String>[]]) {
      expect(
        Appearance.fromMap({...legacy, 'collection': invalid}).collection,
        IconCollection.classic,
      );
    }
    final variants = <Appearance>{before};
    for (final pack in packs) {
      final chosen = before.copyWith(collection: pack);
      variants.add(chosen);
      final data =
          jsonDecode(jsonEncode(chosen.toMap())) as Map<String, dynamic>;
      expect(data['collection'], pack.name);
      final restored = Appearance.fromMap(data);
      expect(restored.collection, pack);
      expect(restored.iconLabel, pack.label);
      expect(restored, chosen);
      expect(restored.copyWith(collection: IconCollection.classic), before);
      for (final mode in Brightness.values) {
        final theme = AppTheme.compose(restored, mode);
        final applied = theme.extension<Appearance>()!;
        expect(applied.collection, pack);
        expect(applied.dark, mode == Brightness.dark);
        expect(
          pack.ink(Icons.home_outlined, applied.dark),
          pack.ink(Icons.home_rounded, applied.dark),
        );
        final background = theme.colorScheme.surface.computeLuminance();
        for (final icon in [Icons.home, Icons.forum, Icons.person, Icons.map]) {
          final ink = pack.ink(icon, applied.dark).computeLuminance();
          final ratio = (ink + .05) / (background + .05);
          expect(
            ratio > 1 ? ratio : 1 / ratio,
            greaterThanOrEqualTo(3),
            reason: '${pack.label} · ${mode.name}',
          );
        }
      }
    }
    expect(variants, hasLength(11));
  });

  testWidgets('Vẽ các bộ biểu tượng nhỏ ở cả nền sáng và tối', (t) async {
    for (final dark in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: Scaffold(
            body: Wrap(
              children: [
                for (final pack in packs)
                  for (final icon in [
                    Icons.home_rounded,
                    Icons.forum_outlined,
                    Icons.grid_view,
                    Icons.person,
                  ])
                    SizedBox.square(
                      dimension: 26,
                      child: pack.badge(icon, size: 26, dark: dark),
                    ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Bỏ chọn và hủy xem trước giữ nguyên tùy chỉnh cũ', (t) async {
    await launch(t, const Size(390, 812));
    final prefs = await SharedPreferences.getInstance();
    await press(t, 'jump-icons');
    await press(t, 'pack-line');
    await press(t, 'tile-soft');
    await press(t, 'collection-honey');
    await press(t, 'scene-tide');
    expect(
      Appearance.of(t.element(by('apply-theme'))).collection,
      IconCollection.honey,
    );
    await press(t, 'collection-classic');
    await press(t, 'pack-line');
    await press(t, 'tile-soft');
    await press(t, 'collection-ruby');
    await press(t, 'collection-classic');
    final reverted = Appearance.of(t.element(by('apply-theme')));
    expect(reverted.icons, IconPack.line);
    expect(reverted.iconLabel, IconPack.line.label);
    expect(reverted.tile, IconTile.soft);
    await press(t, 'collection-orbit');
    await t.tap(find.text('Hủy'));
    await t.pumpAndSettle();
    expect(themeController.appearance, const Appearance());
    expect(prefs.containsKey(ThemeController.storageKey), isFalse);
  });

  for (final size in [const Size(320, 568), const Size(1280, 800)]) {
    testWidgets('Thử từng bộ, chỉ lưu sau khi áp dụng ở $size', (t) async {
      await launch(
        t,
        size,
        textScale: size.width == 320 ? 1.2 : 1,
        reduce: true,
      );
      final prefs = await SharedPreferences.getInstance();
      final initial = themeController.appearance;
      final saved = prefs.get(ThemeController.storageKey);
      for (final pack in packs) {
        await press(t, 'collection-${pack.name}');
        final preview = Appearance.of(t.element(by('apply-theme')));
        expect(preview.collection, pack);
        expect(preview.scene, initial.scene);
        expect(themeController.appearance, initial);
        expect(prefs.get(ThemeController.storageKey), saved);
      }
      await press(t, 'apply-theme');
      expect(themeController.appearance.collection, packs.last);
      final reopened = ThemeController();
      addTearDown(reopened.dispose);
      await reopened.khoiTao();
      expect(reopened.appearance.collection, packs.last);
      expect(reopened.appearance.scene, initial.scene);
    });
  }
}
