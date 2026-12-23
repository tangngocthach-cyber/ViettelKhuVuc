import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/ghi_chu_tu_do.dart';
import 'package:vinhhung_app/screens/lich_screen.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/utils/am_lich.dart';
import 'package:vinhhung_app/utils/lich_viet.dart';

void main() {
  test('Ngày Việt Nam chuyển lúc 17h UTC', () {
    expect(LichViet.homNay(DateTime.utc(2026, 12, 31, 16, 59)), DateTime.utc(2026, 12, 31));
    expect(LichViet.homNay(DateTime.utc(2026, 12, 31, 17)), DateTime.utc(2027));
  });
  test('Tháng 6 nhuận, Tết và Giao thừa tháng thiếu', () {
    expect(AmLich.duongSangAm(23, 12, 2026), [15, 11, 2026, 0]);
    expect(AmLich.duongSangAm(17, 2, 2026), [1, 1, 2026, 0]);
    expect(LichViet.tim(1, 6, 2025, am: true), DateTime.utc(2025, 6, 25));
    expect(LichViet.tim(1, 6, 2025, am: true, nhuan: true), DateTime.utc(2025, 7, 25));
    expect(LichViet.tim(30, 6, 2025, am: true, nhuan: true), isNull);
    expect(LichViet.tim(29, 2, 2025), isNull);
    expect(LichViet.tim(29, 2, 2024), DateTime.utc(2024, 2, 29));
    expect(LichViet.ngayLe(DateTime.utc(2026, 2, 16), AmLich.duongSangAm(16, 2, 2026))
        .map((event) => event.ten), contains('Giao thừa'));
    expect(LichViet.ngayLe(DateTime.utc(2026, 3, 1), [15, 8, 2026, 1]), isEmpty);
  });
  test('Tra cứu ngược những ngày cuối tháng trong 15 năm', () {
    for (var y = 2020; y <= 2034; y++) {
      for (var m = 1; m <= 12; m++) {
        final d = DateTime.utc(y, m + 1, 0);
        final l = AmLich.duongSangAm(d.day, m, y);
        expect(LichViet.tim(l[0], l[1], l[2], am: true, nhuan: l[3] == 1), d);
      }
    }
  });
  for (final size in const [Size(320, 568), Size(390, 844), Size(740, 330)]) {
    testWidgets('Chuyển tháng, tra cứu âm và xem ghi chú tại $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final day = DateTime.utc(2026, 12, 23);
      await t.pumpWidget(MaterialApp(
        theme: size.width == 320 ? AppTheme.dark : AppTheme.light,
        builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(
          textScaler: TextScaler.linear(size.width == 320 ? 1.35 : 1)), child: child!),
        home: LichScreen(initialDay: day, loadNotes: () async => [
          GhiChuTuDo(id: 1, ngayTao: day, ngayCapNhat: day, tieuDe: 'Họp nhóm', ngayLich: '2026-12-23'),
        ]),
      ));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Họp nhóm'));
      await t.pumpAndSettle();
      expect(find.text('Họp nhóm').hitTestable(), findsOneWidget);
      await t.ensureVisible(find.byTooltip('Tháng sau'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Tháng sau'));
      await t.pumpAndSettle();
      expect(find.text('23/01/2027'), findsOneWidget);
      // Sau khi đổi tháng, vị trí cuộn có thể thay đổi do phần mô tả ngày.
      final previous = find.byTooltip('Tháng trước');
      await Scrollable.ensureVisible(t.element(previous), alignment: 0.5);
      await t.pumpAndSettle();
      expect(previous.hitTestable(), findsOneWidget);
      await t.tap(previous);
      await t.pumpAndSettle();
      expect(find.text('23/12/2026'), findsOneWidget);
      await t.tap(find.byTooltip('Đổi ngày âm và dương'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Âm lịch'));
      await t.tap(find.text('Âm lịch'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byType(TextField).first).controller!.text, '15');
      await t.tap(find.text('Xem ngày'));
      await t.pumpAndSettle();
      expect(find.text('23/12/2026'), findsOneWidget);
      final day24 = find.byKey(const ValueKey('day-2026-12-24'));
      await t.ensureVisible(day24);
      await t.pumpAndSettle();
      await t.tap(day24);
      await t.pumpAndSettle();
      expect(find.text('24/12/2026'), findsOneWidget);
      expect(find.text('Đêm Giáng sinh').first.hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
