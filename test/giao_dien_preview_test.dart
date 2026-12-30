import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/bill_cuoc_khach_hang.dart';
import 'package:vinhhung_app/models/cham_tu.dart';
import 'package:vinhhung_app/models/khach_hang_toa_do.dart';
import 'package:vinhhung_app/services/toa_do_cho_gui.dart';
import 'package:vinhhung_app/widgets/cham_tu_card.dart';
import 'package:vinhhung_app/widgets/toa_do_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/bill_card.dart';

import 'xem_truoc.dart';

BillCuocKhachHang khach(
  int id,
  String ten, {
  int tien = 275000,
  int no = 0,
  bool daThu = false,
  String? lyDo,
  String? rr,
  int bill = 0,
  int nhiet = 0,
}) =>
    BillCuocKhachHang.fromJson({
      'id': id,
      'ten_khach_hang': ten,
      'so_tb': 't008_gftth_mau$id',
      'dia_chi_tbc': 'Ấp Bến Phố, xã Vĩnh Hưng, tỉnh Tây Ninh',
      'ten_tvv': 'CNKD Mẫu Số $id',
      'tong_cuoc': tien,
      'no_truoc': no,
      'da_thu': daThu ? 1 : 0,
      'ten_ly_do': lyDo,
      'muc_do_rui_ro': rr,
      'so_lan_da_in_bill': bill,
      'so_lan_da_in_nhiet': nhiet,
    });

void main() {
  final ds = [
    khach(1, 'Nguyễn Văn Mẫu', bill: 2, nhiet: 1),
    khach(2, 'Bộ Chỉ Huy Quân Sự Xã Mẫu - Ban Chỉ Huy Phòng Thủ Khu Vực', tien: 12345678, no: 1234567, lyDo: 'Khách đi làm xa, hẹn thu sau', rr: 'cao'),
    khach(3, 'Trần Thị Thử Nghiệm', daThu: true, bill: 1),
    khach(4, 'Lê Hoàng Dữ Liệu Giả', tien: 198000, lyDo: 'Hẹn cuối tuần', rr: 'thap'),
    khach(5, 'Phạm Minh Kiểm Thử', tien: 330000),
    khach(6, 'Võ Thị Xem Trước', tien: 165000, daThu: true),
    khach(7, 'Huỳnh Văn Ví Dụ', tien: 440000, no: 220000),
    khach(8, 'Đặng Thị Minh Họa', tien: 210000),
  ];

  for (final (ten, size, scale, toi) in [
    ('bill-the-390', const Size(390, 844), 1.0, false),
    ('bill-the-320', const Size(320, 640), 1.0, false),
    ('bill-the-chu-lon', const Size(360, 800), 1.6, false),
    ('bill-the-toi', const Size(390, 844), 1.0, true),
    ('bill-the-may-tinh-bang', const Size(800, 900), 1.0, false),
  ]) {
    testWidgets('Thẻ Bill cước không vỡ: $ten', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await napPhong(t);
      final khung = GlobalKey();
      final chon = <int>{2};
      await t.pumpWidget(RepaintBoundary(
        key: khung,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: toi ? AppTheme.dark : AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              appBar: AppBar(title: const Text('Bill cước & Thông báo nợ')),
              body: StatefulBuilder(
                builder: (context, setState) => ListView(
                  children: [
                    for (final kh in ds)
                      BillCard(
                        customer: kh,
                        selected: chon.contains(kh.id),
                        onSelected: (v) => setState(() => v ? chon.add(kh.id) : chon.remove(kh.id)),
                        onDetail: () {},
                        menu: const Icon(Icons.more_vert, size: 20),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      // Màn 390x844 phải thấy tối thiểu 6 khách (bản cũ chỉ thấy 2).
      if (ten == 'bill-the-390') {
        expect(find.text('Võ Thị Xem Trước').hitTestable(), findsOneWidget);
      }
      await luuAnh(t, khung, ten);
      await t.tap(find.text('Nguyễn Văn Mẫu'));
      await t.pump();
      expect(chon.contains(1), isTrue);
    });
  }

  test('Vị trí chờ gửi: giữ bản mới nhất, tách theo tài khoản', () async {
    SharedPreferences.setMockInitialValues({});
    ToaDoCho m(String tb, double lat, int nguoi) =>
        ToaDoCho(soTb: tb, ten: 'Mẫu', lat: lat, lng: 105.7, nguon: 'gps_thuc_te', nguoi: nguoi);
    await ToaDoChoGui.them(m('tb1', 10.1, 1));
    await ToaDoChoGui.them(m('tb1', 10.2, 1));
    await ToaDoChoGui.them(m('tb1', 10.3, 2));
    var ds = await ToaDoChoGui.doc();
    expect(ds.length, 2);
    expect(ds.firstWhere((e) => e.nguoi == 1).lat, 10.2);
    await ToaDoChoGui.bo(ds.firstWhere((e) => e.nguoi == 1));
    ds = await ToaDoChoGui.doc();
    expect(ds.single.nguoi, 2);
    expect(ToaDoChoGui.nenGiuLai('Lỗi kết nối: x'), isTrue);
    expect(ToaDoChoGui.nenGiuLai('Bạn không có quyền.'), isFalse);
  });

  for (final (ten, size, scale) in [
    ('toa-do-390', const Size(390, 844), 1.0),
    ('toa-do-320-chu-lon', const Size(320, 700), 1.5),
    ('cham-tu-390', const Size(390, 844), 1.0),
    ('cham-tu-320-chu-lon', const Size(320, 700), 1.5),
  ]) {
    testWidgets('Thẻ hiện trường không vỡ: $ten', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await napPhong(t);
      final khung = GlobalKey();
      final the = ten.startsWith('toa-do')
          ? [
              for (var i = 1; i <= 8; i++)
                ToaDoCard(
                  customer: KhachHangToaDo.fromJson({
                    'id': i,
                    'ten_khach_hang': i == 2 ? 'Trường Tiểu Học và Trung Học Cơ Sở Mẫu Số Hai' : 'Khách Hàng Mẫu $i',
                    'so_tb': 't008_gftth_mau$i',
                    'ten_tvv': 'CNKD Mẫu',
                    'dia_chi_tbc': 'Ấp Bến Phố, xã Vĩnh Hưng, tỉnh Tây Ninh',
                    'ma_hop_cap': 'HC-MAU-0$i',
                    if (i.isOdd) 'lat': 10.88,
                    if (i.isOdd) 'lng': 105.78,
                  }),
                  busy: i == 3,
                  waiting: i == 4,
                  distance: 85.0 * i * i,
                  approximate: i.isEven,
                  onCapture: () {},
                  onPick: () {},
                  onDirections: () {},
                  onDelete: i == 1 ? () {} : null,
                ),
            ]
          : [
              for (var i = 1; i <= 8; i++)
                ChamTuCard(
                  record: ChamTu.fromJson({
                    'id': i,
                    'loai_tu': i.isOdd ? 'tu_cung' : 'tu_8',
                    'latitude': 10.88,
                    'longitude': 105.78,
                    'dia_chi': 'Đường mẫu số $i, ấp Bến Phố, xã Vĩnh Hưng, tỉnh Tây Ninh',
                    'ma_tu_goc': i.isEven ? 'TC-MAU-015' : null,
                    'trang_thai': i < 3 ? 'cho_duyet' : 'da_duyet',
                    'customer_id': 1,
                    'ten_nguoi_tao': 'Người Tạo Mẫu',
                    'ngay_tao': '2026-12-30 09:15:00',
                  }),
                  uploading: i == 2,
                  onTap: () {},
                  onMap: () {},
                  onAddPhoto: () {},
                  onEdit: () {},
                  onDelete: () {},
                  onApprove: i < 3 ? () {} : null,
                  onReject: i < 3 ? () {} : null,
                ),
            ];
      await t.pumpWidget(RepaintBoundary(
        key: khung,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              appBar: AppBar(title: Text(ten.startsWith('toa-do') ? 'Thu thập tọa độ' : 'Danh sách Chấm tủ')),
              body: ListView(padding: const EdgeInsets.all(8), children: the),
            ),
          ),
        ),
      ));
      // Có vòng quay tiến trình nên không dùng pumpAndSettle.
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      await luuAnh(t, khung, ten);
    });
  }
}
