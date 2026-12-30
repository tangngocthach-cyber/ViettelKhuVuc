import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/appearance.dart';
import 'package:vinhhung_app/screens/appearance_screen.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/icon_grid_view.dart';
import 'package:vinhhung_app/widgets/ly_do_chua_thu_dialog.dart';

import 'xem_truoc.dart';

const lyDo = [
  (id: 1, lyDo: 'Khách hẹn thu sau'),
  (id: 2, lyDo: 'Khách đi làm xa, gia đình không có người thanh toán trong kỳ này'),
];
const lichSu = [
  {
    'nguoi_cap_nhat': 'CNKD Mẫu',
    'truong': 'Lý do chưa thu',
    'thoi_gian': '30/12/2026 09:15',
    'gia_tri_cu': 'Chưa ghi',
    'gia_tri_moi': 'Khách hẹn thu sau',
  },
];

Future<void> moHop(
  WidgetTester t,
  Size size,
  double scale,
  GlobalKey khung,
  void Function(LyDoDaChon?) xong, {
  int? dangChon,
  bool toi = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await napPhong(t);
  await t.pumpWidget(RepaintBoundary(
    key: khung,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: toi ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => xong(await showDialog<LyDoDaChon>(
              context: context,
              builder: (_) => HopLyDoChuaThu(
                tenKhachHang: 'NGUYỄN THỊ KHÁCH HÀNG MẪU CÓ TÊN RẤT DÀI ĐỂ KIỂM THỬ',
                dsLyDo: lyDo,
                lichSu: lichSu,
                lyDoId: dangChon,
                tenLyDoHienTai: 'Lý do cũ đã ẩn',
                moTa: 'Đã liên hệ 2 lần',
              ),
            )),
            child: const Text('mở'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('mở'));
  await t.pumpAndSettle();
}

void main() {
  for (final (ten, size, scale, toi) in [
    ('ly-do-390', const Size(390, 844), 1.0, false),
    ('ly-do-320-chu-lon', const Size(320, 640), 1.5, false),
    ('ly-do-toi', const Size(390, 844), 1.0, true),
  ]) {
    testWidgets('Hộp Lý do chưa thu không tràn: $ten', (t) async {
      final khung = GlobalKey();
      LyDoDaChon? ketQua;
      await moHop(t, size, scale, khung, (v) => ketQua = v, dangChon: 2, toi: toi);
      expect(t.takeException(), isNull);
      // Mọi phần nằm trọn trong bề ngang màn hình.
      for (final f in [find.byKey(const ValueKey('ly-do-chon')), find.byKey(const ValueKey('ly-do-luu'))]) {
        final r = t.getRect(f);
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
      }
      await luuAnh(t, khung, ten);
      await t.enterText(find.byKey(const ValueKey('ly-do-mo-ta')), '  Hẹn thứ Sáu  ');
      await t.tap(find.byKey(const ValueKey('ly-do-luu')));
      await t.pumpAndSettle();
      expect(ketQua, (lyDoId: 2, moTa: 'Hẹn thứ Sáu'));
    });
  }

  testWidgets('Lý do đã bị ẩn vẫn được giữ khi Lưu; Hủy không trả gì', (t) async {
    var goi = 0;
    LyDoDaChon? ketQua;
    void xong(LyDoDaChon? v) {
      goi++;
      ketQua = v;
    }
    await moHop(t, const Size(390, 844), 1, GlobalKey(), xong, dangChon: 9);
    expect(t.takeException(), isNull);
    await t.tap(find.byKey(const ValueKey('ly-do-luu')));
    await t.pumpAndSettle();
    expect(ketQua?.lyDoId, 9);
    await t.tap(find.text('mở'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ly-do-huy')));
    await t.pumpAndSettle();
    expect(goi, 2);
    expect(ketQua, isNull);
  });

  test('Ba cỡ hiển thị: lưu, đọc lại, chặn giá trị ngoài khoảng', () {
    const a = Appearance(textScale: 1.15, iconScale: 1.3, tileScale: .9);
    expect(Appearance.fromMap(a.toMap()), a);
    expect(a.custom, isTrue);
    final cu = Appearance.fromMap(const Appearance().toMap()
      ..remove('textScale')
      ..remove('iconScale')
      ..remove('tileScale'));
    expect(cu, const Appearance());
    final sai = Appearance.fromMap({'textScale': 9, 'iconScale': -1, 'tileScale': 'x'});
    expect([sai.textScale, sai.iconScale, sai.tileScale], [coChuMax, coBieuTuongMin, 1]);
    expect(CoChuTheoYeuCau(const TextScaler.linear(1.2), 1.25).scale(10), closeTo(15, .001));
  });

  testWidgets('Khung và biểu tượng co dãn theo cài đặt, mặc định giữ như cũ', (t) async {
    Future<(double, double)> do_(Appearance a) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.compose(a, Brightness.light),
        home: const Scaffold(body: Center(child: ModuleGlyph(icon: Icons.map_rounded, tint: Colors.blue))),
      ));
      await t.pumpAndSettle();
      final khung = t.getSize(find.byType(ModuleGlyph)).width;
      final net = t.widget<Icon>(find.descendant(of: find.byType(ModuleGlyph), matching: find.byWidgetPredicate((w) => w is Icon))).size!;
      return (khung, net);
    }

    const goc = Appearance();
    final macDinh = await do_(goc);
    expect(macDinh.$1, kichThuocBieuTuong);
    final to = await do_(goc.copyWith(tileScale: 1.3, iconScale: 1.4));
    expect(to.$1, closeTo(kichThuocBieuTuong * 1.3, .01));
    expect(to.$2, greaterThan(macDinh.$2));
    final nho = await do_(goc.copyWith(tileScale: .85, iconScale: 1.4));
    expect(nho.$2, lessThanOrEqualTo(nho.$1)); // nét không tràn khung
  });

  for (final (ten, size) in [
    ('kich-thuoc-390', const Size(390, 844)),
    ('kich-thuoc-320', const Size(320, 640)),
  ]) {
    testWidgets('Thanh kéo cỡ: chỉnh, áp dụng, về mặc định: $ten', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      await themeController.khoiTao();
      await napPhong(t);
      final khung = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: khung,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const AppearanceScreen(),
        ),
      ));
      await t.pumpAndSettle();
      Future<void> keo(String ten, double v) async {
        final f = find.byKey(ValueKey(ten));
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        t.widget<Slider>(f).onChanged!(v);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await keo('size-text', 1.3);
      await keo('size-icon', 1.4);
      await keo('size-tile', 1.3);
      await t.ensureVisible(find.byKey(const ValueKey('size-text')));
      await t.pumpAndSettle();
      await luuAnh(t, khung, ten);
      final apply = find.byKey(const ValueKey('apply-theme'));
      await t.ensureVisible(apply);
      await t.pumpAndSettle();
      await t.tap(apply);
      await t.pumpAndSettle();
      expect(themeController.appearance.textScale, 1.3);
      expect(themeController.appearance.iconScale, 1.4);
      expect(themeController.appearance.tileScale, 1.3);

      await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: AppTheme.light, home: const AppearanceScreen()));
      await t.pumpAndSettle();
      final veMacDinh = find.byKey(const ValueKey('size-reset'));
      await t.ensureVisible(veMacDinh);
      await t.pumpAndSettle();
      await t.tap(veMacDinh);
      await t.pumpAndSettle();
      expect(t.widget<TextButton>(veMacDinh).onPressed, isNull);
      await t.ensureVisible(apply);
      await t.pumpAndSettle();
      await t.tap(apply);
      await t.pumpAndSettle();
      expect(themeController.appearance.coRieng, isFalse);
      expect(t.takeException(), isNull);
      await themeController.save(const Appearance(), ThemeMode.system, forgetMine: true);
    });
  }
}
