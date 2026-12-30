import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/bill_cuoc_khach_hang.dart';

Future<void> showBillSubscriberDetail(BuildContext context, BillCuocKhachHang customer) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .88,
        child: BillSubscriberDetail(customer: customer),
      ),
    );

class BillSubscriberDetail extends StatelessWidget {
  const BillSubscriberDetail({super.key, required this.customer});
  final BillCuocKhachHang customer;

  @override
  Widget build(BuildContext context) {
    final kh = customer;
    final money = NumberFormat.decimalPattern('vi');
    String vnd(int value) => '${money.format(value)} đ';
    Widget field(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 3),
          SelectableText(value.trim().isEmpty ? 'Chưa có trong dữ liệu' : value),
        ],
      ),
    );
    Widget section(String title, List<Widget> fields) => Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            ...fields,
          ],
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(children: [
          Expanded(child: Text('Thông tin thuê bao', style: Theme.of(context).textTheme.titleLarge)),
          IconButton(tooltip: 'Đóng', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
        Text(kh.tenKhachHang, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        section('Thông tin hợp đồng', [
          field('Số thuê bao', kh.soTb),
          field('Số HĐ', kh.soHopDong),
          field('Mã HĐ', kh.maHopDong),
          field('Dịch vụ', kh.dichVu),
          field('Loại thuê bao', kh.loaiThueBao),
          field('Mã hộp cáp', kh.maHopCap),
        ]),
        section('Thông tin liên hệ', [
          field('Số điện thoại', kh.soDtLienHe),
          field('Địa chỉ', kh.diaChiTbc),
          field('CNKD', kh.tenTvv),
          field('Mã CNKD', kh.maTvv),
          field('Nhóm quản lý', kh.hinhThucQuanLy),
        ]),
        section('Thông tin kỳ cước', [
          field('Trạng thái', kh.daThu ? 'Đã thu' : 'Chưa thu'),
          field('Cước kỳ này', vnd(kh.tongCuoc)),
          field('Nợ trước', vnd(kh.noTruoc)),
          field('Thuế', vnd(kh.thue)),
          if (!kh.daThu) field('Lý do chưa thu', kh.tenLyDo ?? ''),
        ]),
      ],
    );
  }
}
