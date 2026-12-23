import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/screens/dong_ho_bam_gio_screen.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/utils/clock_session.dart';

void main() {
  test('Bấm giờ tạm dừng, tiếp tục, đặt lại và không chạy hai lần', () {
    final run = ClockRun()..start(100)..start(200);
    expect(run.elapsed(500), 400);
    run.pause(520);
    expect(run.elapsed(800), 420);
    run.start(850);
    expect(run.elapsed(1000), 570);
    run.reset();
    expect(run.active, isFalse);
    expect(run.elapsed(99999), 0);
  });

  test('Khôi phục phiên đang chạy và phiên tạm dừng', () {
    final first = ClockRun()..start(100);
    final active = first.snapshot(300, 20000);
    final restored = ClockRun()..restore(active, 400, 23000);
    expect(restored.elapsed(500), 3300);
    restored.pause(500);
    final paused = restored.snapshot(520, 23200);
    restored.restore(paused, 0, 80000);
    expect(restored.running, isFalse);
    expect(restored.elapsed(400000), 3300);
    restored.restore(active, 0, 19999);
    expect(restored.elapsed(0), 200);
    restored.restore([1, 'x'], 0, 0);
    expect(restored.active, isFalse);
  });

  test('Đếm ngược không hiển thị 00:00 sớm', () {
    expect(formatClock(-1), '00:00');
    expect(formatClock(1), '00:01');
    expect(formatClock(999), '00:01');
    expect(formatClock(60000), '01:00');
    expect(formatClock(3599999), '01:00:00');
    expect(formatClock(3599999, fractions: true), '59:59.99');
    expect(formatClock(3600000, fractions: true), '01:00:00.00');
  });

  test('Bỏ qua nhiều pha khi máy ngủ, không thêm nghỉ sau hiệp cuối', () {
    const plan = IntervalPlan(rounds: 5, work: 30, rest: 15);
    expect(plan.total, 210000);
    expect(plan.at(29999).left, 1);
    expect(plan.at(30000).resting, isTrue);
    expect(plan.at(45000).round, 2);
    expect(plan.at(45000).left, 30000);
    expect(plan.at(179500).round, 4);
    expect(plan.at(179500).resting, isTrue);
    expect(plan.at(179500).left, 500);
    expect(plan.at(209999).done, isFalse);
    expect(plan.at(210000).done, isTrue);
    expect(plan.at(2599999).left, 0);
  });

  test('Một hiệp hoặc không nghỉ', () {
    const one = IntervalPlan(rounds: 1);
    expect(one.total, 30000);
    expect(one.at(30000).done, isTrue);
    const continuous = IntervalPlan(rounds: 3, work: 15, rest: 0);
    expect(continuous.at(15000).round, 2);
    expect(continuous.at(15000).resting, isFalse);
    expect(continuous.at(45000).done, isTrue);
  });

  test('Xóa vòng cập nhật chênh lệch, tổng và thứ tự CSV', () {
    final laps = ClockLaps()..add(1000)..add(2500)..add(5000)..add(5000);
    expect(laps.count, 3);
    expect(laps.splitAt(2), 2500);
    laps.remove(1);
    expect(laps.splitAt(1), 4000);
    expect(laps.last, 5000);
    expect(laps.csv(), endsWith('1,00:01.00,00:01.00\r\n2,00:04.00,00:05.00\r\n'));
    laps.clear();
    expect(laps.last, 0);
  });

  Future<void> launch(WidgetTester t, Size size, String saved) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'vkv.clock.v1': saved});
    await t.pumpWidget(MaterialApp(
      theme: size.width < 360 ? AppTheme.dark : AppTheme.light,
      home: const DongHoBamGioScreen(),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  for (final size in [const Size(320, 568), const Size(740, 330)]) {
    testWidgets('Ba chế độ, màn hình nhỏ và dữ liệu cũ bị hỏng $size', (t) async {
      await launch(t, size, '{bad');
      expect(find.text('00:00.00'), findsOneWidget);
      await t.tap(find.text('Hẹn giờ'));
      await t.pumpAndSettle();
      expect(find.text('05:00'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.text('Ngắt quãng'));
      await t.pumpAndSettle();
      expect(find.text('03:30'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Mở lại đồng hồ, sửa mốc vòng, xác nhận đặt lại', (t) async {
    await launch(t, const Size(390, 840), jsonEncode({
      'watch': [4500, 0],
      'laps': [1000, 3500],
    }));
    expect(find.text('00:04.50'), findsOneWidget);
    expect(find.text('2 vòng'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Xóa vòng 2'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Xóa vòng 2'));
    await t.pumpAndSettle();
    expect(find.text('1 vòng'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Đặt lại'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Đặt lại'));
    await t.pumpAndSettle();
    await t.tap(find.text('Đặt lại'));
    await t.pumpAndSettle();
    expect(find.text('00:00.00'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Đặt thời gian, chặn giá trị sai và giữ lựa chọn qua các thẻ', (t) async {
    await launch(t, const Size(390, 840), '{}');
    await t.tap(find.text('Hẹn giờ'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Tùy chỉnh thời gian'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tùy chỉnh thời gian'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), '0');
    await t.tap(find.text('Áp dụng'));
    await t.pumpAndSettle();
    expect(find.textContaining('ít nhất 1 giây'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '60');
    await t.tap(find.text('Áp dụng'));
    await t.pumpAndSettle();
    expect(find.textContaining('0 đến 59'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '15');
    await t.tap(find.text('Áp dụng'));
    await t.pumpAndSettle();
    expect(find.text('00:15'), findsOneWidget);
    await t.tap(find.text('Bấm giờ'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hẹn giờ'));
    await t.pumpAndSettle();
    expect(find.text('00:15'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Tiếp tục phiên bấm giờ, ghi vòng, tạm dừng và lưu mốc', (t) async {
    await launch(t, const Size(390, 840), jsonEncode({
      'watch': [1234, 0],
    }));
    await t.tap(find.text('Tiếp tục'));
    await t.pump();
    await t.tap(find.byTooltip('Ghi vòng'));
    await t.pump();
    await t.tap(find.text('Tạm dừng'));
    await t.pumpAndSettle();
    expect(find.text('1 vòng'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final data = jsonDecode(prefs.getString('vkv.clock.v1')!);
    expect(data['watch'][1], 0);
    expect(data['laps'][0], greaterThanOrEqualTo(1234));
    expect(t.takeException(), isNull);
  });

  testWidgets('Mở lại hẹn giờ đã hết khi ứng dụng ở nền', (t) async {
    await launch(t, const Size(390, 840), jsonEncode({
      'tab': 1,
      'timer': [0, DateTime.now().millisecondsSinceEpoch - 30000],
      'limit': 10000,
    }));
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('Lặp lại'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('vkv.clock.v1')!)['timer'], [10000, 0]);
    expect(t.takeException(), isNull);
  });
}
