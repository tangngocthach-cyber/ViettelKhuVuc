import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/screens/den_pin_screen.dart';
import 'package:vinhhung_app/screens/la_ban_screen.dart';
import 'package:vinhhung_app/utils/field_tools.dart';

void main() {
  test('Khởi tạo từ số đo đầu, lọc qua Bắc và xoay theo cung ngắn', () {
    expect(Bearing.smooth(null, -45), 315);
    expect(Bearing.smooth(359, 1), closeTo(359.56, .001));
    expect(Bearing.smooth(1, 359), closeTo(.44, .001));
    expect(Bearing.display(359.6), 0);
    expect(Bearing.turn(350, 5), 15);
    expect(Bearing.turn(5, 350), -15);
    expect(Bearing.name(51), 'Đông Bắc');
    expect(Bearing.name(-90), 'Tây');
    expect(Bearing.name(338), 'Bắc');
    for (var angle = -720; angle <= 720; angle++) {
      final d = angle.toDouble();
      expect(Bearing.display(d), inInclusiveRange(0, 359));
      expect(Bearing.turn(d, 17).abs(), lessThanOrEqualTo(180));
    }
  });

  test('Sai số la bàn theo độ, không coi sai số chưa rõ là số âm', () {
    expect(Bearing.error(-1), isNull);
    expect(Bearing.error(double.nan), isNull);
    expect(Bearing.weak(15), isFalse);
    expect(Bearing.weak(30), isFalse);
    expect(Bearing.weak(45), isTrue);
  });

  test('Thước thủy bỏ dữ liệu không hợp lệ, đo hai trục độc lập', () {
    expect(Tilt.read(0, 0, 0), isNull);
    expect(Tilt.read(double.nan, 0, 1), isNull);
    expect(Tilt.read(0, 0, 9.8)!.flat, isTrue);
    expect(Tilt.read(7, 0, 7)!.x, closeTo(45, .001));
    expect(Tilt.read(0, -7, 7)!.y, closeTo(-45, .001));
  });

  test('Dừng khi đang bật LED vẫn tắt phần cứng sau khi lệnh bật hoàn tất', () async {
    final started = Completer<void>();
    final finish = Completer<void>();
    final writes = <bool>[];
    final output = TorchOutput((value) async {
      writes.add(value);
      if (value) {
        started.complete();
        await finish.future;
      }
    });
    final playing = output.play(
      LightPattern.sos,
      onStarted: () => fail('Không được khởi động lại'),
      onError: (_) => fail('Đã hủy'),
    );
    await started.future;
    final stopping = output.stop();
    finish.complete();
    await playing;
    expect(await stopping, isTrue);
    expect(writes, [true, false]);
  });

  test('Lỗi khi bật hủy nhịp nháy và không báo tắt thành công giả', () async {
    final writes = <bool>[];
    final output = TorchOutput((on) async {
      writes.add(on);
      throw StateError('Camera busy');
    });
    bool? recovered;
    await output.play(
      LightPattern.fast,
      onStarted: () => fail('Không được báo đã bật'),
      onError: (off) => recovered = off,
    );
    expect(recovered, isFalse);
    expect(writes, [true, false]);
    expect(await output.stop(), isFalse);
    expect(writes, [true, false, false, false]);
  });

  testWidgets('Lệnh bật quá hạn trả về muộn vẫn tắt lại LED', (tester) async {
    final lateEnable = Completer<void>();
    final writes = <bool>[];
    final output = TorchOutput((on) async {
      writes.add(on);
      if (on) await lateEnable.future;
    }, timeout: const Duration(seconds: 2));
    bool? recovered;
    final playing = output.play(
      LightPattern.slow,
      onStarted: () => fail('Lệnh quá hạn'),
      onError: (off) => recovered = off,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await playing;
    expect(recovered, isTrue);
    expect(writes, [true, false]);
    lateEnable.complete();
    await tester.pump();
    expect(writes, [true, false, false]);
  });

  testWidgets('Nhịp SOS và dừng ngay giữa hai xung', (tester) async {
    final sequence = <bool>[];
    final output = TorchOutput((on) async { sequence.add(on); });
    await output.play(LightPattern.sos, onStarted: () {}, onError: (_) => fail('Lỗi LED'));
    expect(sequence, [true]);
    await tester.pump(const Duration(milliseconds: 250));
    expect(sequence, [true, false]);
    expect(await output.stop(), isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(sequence, [true, false]);
    final morse = LightPattern.sos.intervals;
    expect([for (var i = 0; i < morse.length; i += 2) morse[i] ~/ 250],
        [1, 1, 1, 3, 3, 3, 1, 1, 1]);
  });

  testWidgets('Hẹn giờ LED tự tắt, rời màn hình không phát xung mới', (tester) async {
    final writes = <bool>[];
    await tester.pumpWidget(MaterialApp(home: DenPinScreen(
      available: () async => true,
      output: TorchOutput((value) async { writes.add(value); }),
    )));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('torch.toggle'));
    final preset = find.text('1 phút');
    await tester.ensureVisible(preset);
    await tester.pumpAndSettle();
    await tester.tap(preset);
    await tester.pumpAndSettle();
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pump();
    expect(writes, [true]);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(writes, [true, false]);
    await tester.tap(toggle);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(writes, [true, false, true, false]);
  });

  testWidgets('Không có LED vẫn dùng được ánh sáng màn hình', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: DenPinScreen(
        available: () async => false,
        output: TorchOutput((_) async => fail('Không gọi LED')),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('torch.toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);
    await tester.tap(find.text('Tắt đèn'));
    await tester.pumpAndSettle();
    expect(find.text('Bật đèn màn hình'), findsOneWidget);
  });

  testWidgets('La bàn nhỏ, khóa hướng, mất dữ liệu vẫn cho xem GPS', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 650);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final headings = StreamController<HeadingSample>.broadcast();
    final gravity = StreamController<GravitySample>.broadcast();
    await tester.pumpWidget(MaterialApp(home: LaBanScreen(
      compass: () => headings.stream, gravity: () => gravity.stream,
    )));
    headings.add((heading: 51.0, accuracy: 15.0));
    gravity.add((x: 0.0, y: 0.0, z: 9.8));
    await tester.pump();
    await tester.pump();
    expect(find.text('51°'), findsOneWidget);
    expect(find.text('Đông Bắc'), findsOneWidget);
    expect(find.text('Cân bằng'), findsOneWidget);
    await tester.tap(find.text('Khóa hướng'));
    await tester.pump();
    expect(find.textContaining('Mục tiêu 51°'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pump();
    expect(find.textContaining('Chưa nhận được tín hiệu'), findsOneWidget);
    expect(find.text('Vị trí GPS'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await headings.close();
    await gravity.close();
  });

  testWidgets('Không có cảm biến, chữ lớn, máy ngang', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 320);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    for (final page in <Widget>[
      LaBanScreen(compass: () => null, gravity: () => null),
      DenPinScreen(available: () async => false),
    ]) {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.65)),
          child: page,
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
