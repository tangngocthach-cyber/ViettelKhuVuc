import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/bill_cuoc_khach_hang.dart';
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
}
