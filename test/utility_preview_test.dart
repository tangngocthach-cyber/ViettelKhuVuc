import 'package:vinhhung_app/icon_collection.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/screens/calculator_screen.dart';
import 'package:vinhhung_app/screens/den_pin_screen.dart';
import 'package:vinhhung_app/screens/dong_ho_bam_gio_screen.dart';
import 'package:vinhhung_app/screens/la_ban_screen.dart';
import 'package:vinhhung_app/screens/lich_screen.dart';
import 'package:vinhhung_app/screens/so_ghi_chu_screen.dart';
import 'package:vinhhung_app/theme.dart';

void main() {
  const capture = bool.fromEnvironment('VKV_PREVIEW');
  testWidgets('Mở sáu tiện ích và cả hai trang máy tính', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final boundary = GlobalKey();
    if (capture) {
      await t.runAsync(() async {
        final root = Platform.environment['FLUTTER_ROOT'];
        final dir = Directory('$root/bin/cache/artifacts/material_fonts');
        if (dir.existsSync()) {
          for (final family in ['Roboto', 'MaterialIcons']) {
            final loader = FontLoader(family);
            for (final file in dir.listSync().whereType<File>()) {
              final name = file.uri.pathSegments.last;
              if (name.startsWith('$family-') &&
                  !name.contains('Italic') &&
                  (name.endsWith('.ttf') || name.endsWith('.otf'))) {
                loader.addFont(
                  Future.value(ByteData.sublistView(file.readAsBytesSync())),
                );
              }
            }
            await loader.load();
          }
        }
      });
    }

    Future<void> open(Widget page, {bool dark = false}) async {
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark : AppTheme.light,
            home: page,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    Future<void> save(String name) async {
      if (!capture) return;
      final view =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await view.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/utility-preview')
          ..createSync(recursive: true);
        File(
          '${dir.path}/$name.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    await open(SoGhiChuScreen(loadNotes: () async => []));
    expect(find.text('Tạo nhanh'), findsOneWidget);
    await save('01-Ghi-chu');
    await open(const DongHoBamGioScreen());
    expect(find.text('00:00.00'), findsOneWidget);
    await save('02-Dong-ho');
    await open(const CalculatorScreen());
    for (final key in ['2', '5', '0', '0', '0', '0', '+', '8', '%', '=']) {
      await t.tap(find.byKey(ValueKey('calc-key-$key')));
      await t.pumpAndSettle();
    }
    await save('03-May-tinh');
    await t.tap(find.text('Chuyển đổi'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('converted-result')), findsOneWidget);
    await save('04-Chuyen-doi');
    await open(DenPinScreen(available: () async => true), dark: true);
    await save('05-Den-pin');
    await open(
      LichScreen(
        initialDay: DateTime.utc(2026, 12, 23),
        loadNotes: () async => [],
      ),
    );
    await save('06-Lich');
    final headings = StreamController<HeadingSample>.broadcast();
    final level = StreamController<GravitySample>.broadcast();
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          home: LaBanScreen(
            compass: () => headings.stream,
            gravity: () => level.stream,
          ),
        ),
      ),
    );
    headings.add((heading: 51.0, accuracy: 15.0));
    level.add((x: .1, y: .1, z: 9.8));
    await t.pump();
    await t.pumpAndSettle();
    expect(find.text('51°'), findsOneWidget);
    await save('07-La-ban');
    await t.pumpWidget(const SizedBox.shrink());
    await headings.close();
    await level.close();
    if (capture) {
      const samples = [
        Icons.wifi_outlined,
        Icons.grid_view_rounded,
        Icons.forum_rounded,
        Icons.person,
        Icons.map,
        Icons.shopping_bag_outlined,
      ];
      t.view.physicalSize = const Size(640, 805);
      for (final dark in [false, true]) {
        final textColor = dark ? Colors.white : const Color(0xff102039);
        await open(
          Scaffold(
            backgroundColor: dark
                ? const Color(0xff0e1523)
                : const Color(0xfff3f5fa),
            body: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'VIETTEL KHU VỰC    /    GIAO DIỆN',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xffe90036),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '10 bộ biểu tượng',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 30,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final style in IconCollection.values.skip(1))
                        Container(
                          width: 292,
                          height: 118,
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                          decoration: BoxDecoration(
                            color: dark
                                ? const Color(0xff1b273c)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${style.index.toString().padLeft(2, "0")}   ${style.label}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                  fontSize: 17,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  for (final icon in samples)
                                    style.badge(icon, size: 38, dark: dark),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          dark: dark,
        );
        await save(dark ? '09-Icon-Toi' : '08-Icon-Sang');
      }
      await t.pumpWidget(const SizedBox.shrink());
    }
  });
}
