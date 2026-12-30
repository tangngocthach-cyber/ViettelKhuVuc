import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ảnh xem trước giao diện cho CI (dữ liệu giả, không có khách hàng thật).
const chupAnh = bool.fromEnvironment('VKV_PREVIEW');

Future<void> napPhong(WidgetTester t) async {
  if (!chupAnh) return;
  await t.runAsync(() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    final dir = Directory('$root/bin/cache/artifacts/material_fonts');
    if (!dir.existsSync()) return;
    for (final family in ['Roboto', 'MaterialIcons']) {
      final loader = FontLoader(family);
      for (final file in dir.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (name.startsWith('$family-') &&
            !name.contains('Italic') &&
            (name.endsWith('.ttf') || name.endsWith('.otf'))) {
          loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        }
      }
      await loader.load();
    }
  });
}

Future<void> luuAnh(WidgetTester t, GlobalKey khung, String ten) async {
  if (!chupAnh) return;
  final view = khung.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await view.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('build/utility-preview')..createSync(recursive: true);
    File('${dir.path}/$ten.png').writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}
