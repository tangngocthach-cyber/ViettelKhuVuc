import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/screens/chat/chat_photo_editor.dart';

void main() {
  testWidgets('Cắt, xoay, vẽ và hoàn tác giữ nguyên ảnh gốc', (tester) async {
    final root = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('vkv_photo_');
      final rec = ui.PictureRecorder();
      Canvas(rec).drawColor(Colors.yellow, BlendMode.src);
      final picture = rec.endRecording();
      final img = await picture.toImage(160, 120);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '${dir.path}/input.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      img.dispose();
      picture.dispose();
      return dir;
    });
    addTearDown(() => root!.delete(recursive: true));
    final input = File('${root!.path}/input.png');
    final before = input.readAsBytesSync();
    File? sent;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async {
              sent = await editChatPhoto(ctx, input);
            },
            child: const Text('Ảnh'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ảnh'));
    final photo = find.byKey(const ValueKey('photo-surface'));
    for (var i = 0; i < 60 && photo.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
    expect(photo, findsOneWidget);
    final w = tester.getSize(photo).aspectRatio;
    expect(w, closeTo(4 / 3, .01));
    await tester.tap(find.byTooltip('Xoay phải'));
    await tester.pump();
    expect(tester.getSize(photo).aspectRatio, closeTo(.75, .01));
    await tester.tap(find.byTooltip('Cắt ảnh'));
    await tester.pump();
    await tester.dragFrom(
      tester.getTopLeft(photo) + const Offset(20, 20),
      const Offset(130, 140),
    );
    await tester.pump();
    await tester.tap(find.text('Áp dụng'));
    await tester.pumpAndSettle();
    expect(tester.getSize(photo).aspectRatio, closeTo(130 / 140, .05));
    await tester.drag(photo, const Offset(32, 32));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Hoàn tác'));
      await tester.pump();
    }
    expect(tester.getSize(photo).aspectRatio, closeTo(w, .01));
    await tester.tap(find.text('Gửi'));
    await tester.pumpAndSettle();
    expect(sent?.path, input.path);
    expect(input.readAsBytesSync(), before);
  });
}
