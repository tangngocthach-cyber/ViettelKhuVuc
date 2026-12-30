import 'package:flutter/material.dart';

import '../models/bill_cuoc_khach_hang.dart';

/// 1234567 -> 1.234.567
String dinhDangTienBill(int v) => v.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );

/// Thẻ khách hàng gọn trong danh sách Bill cước: chạm để chọn, giữ để xem
/// thông tin thuê bao. Số tiền, trạng thái thu và lý do chưa thu luôn nổi bật.
class BillCard extends StatelessWidget {
  const BillCard({
    super.key,
    required this.customer,
    required this.selected,
    required this.onSelected,
    required this.onDetail,
    required this.menu,
  });

  final BillCuocKhachHang customer;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final VoidCallback onDetail;

  /// Nút ba chấm của màn hình cha.
  final Widget menu;

  @override
  Widget build(BuildContext context) {
    final kh = customer;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final toi = theme.brightness == Brightness.dark;
    final xanh = toi ? Colors.green.shade300 : Colors.green.shade800;
    final cam = toi ? Colors.orange.shade300 : Colors.orange.shade900;
    final mauTrangThai = kh.daThu ? xanh : cam;
    final phu = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant, height: 1.25);
    final coLyDo = kh.tenLyDo != null && kh.tenLyDo!.isNotEmpty;

    Widget huyHieu(IconData icon, int lan, Color mau, String ten) => Semantics(
          label: '$ten $lan lần',
          excludeSemantics: true,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: mau),
            Text(' $lan', style: TextStyle(fontSize: 11, color: mau, fontWeight: FontWeight.w700)),
          ]),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
      child: Material(
        color: selected ? scheme.primary.withValues(alpha: .07) : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? scheme.primary : theme.dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelected(!selected),
          onLongPress: onDetail,
          child: Container(
            // Vạch màu bên trái: nhìn lướt biết đã thu hay chưa.
            decoration: BoxDecoration(border: Border(left: BorderSide(color: mauTrangThai, width: 4))),
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 36,
                  height: 36,
                  child: Checkbox(value: selected, onChanged: (v) => onSelected(v == true)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kh.tenKhachHang,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.2, color: scheme.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text('${kh.soTb} · ${kh.tenTvv}', maxLines: 1, overflow: TextOverflow.ellipsis, style: phu),
                      if (kh.diaChiTbc.isNotEmpty)
                        Text(kh.diaChiTbc, maxLines: 1, overflow: TextOverflow.ellipsis, style: phu),
                      if (!kh.daThu) ...[
                        const SizedBox(height: 2),
                        Builder(builder: (context) {
                          if (!coLyDo) {
                            return Text('Chưa cập nhật lý do', style: phu.copyWith(fontStyle: FontStyle.italic));
                          }
                          final rr = nhanMucDoRuiRo(kh.mucDoRuiRo);
                          final mau = toi ? Color.lerp(Color(rr.mau), Colors.white, .4)! : Color.lerp(Color(rr.mau), Colors.black, .2)!;
                          return Text(
                            '${kh.tenLyDo} · RR: ${rr.nhan}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, height: 1.25, color: mau, fontWeight: FontWeight.w700),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // Cột tiền có bề rộng tối đa để cỡ chữ lớn không đẩy vỡ thẻ.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 118),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topRight,
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${dinhDangTienBill(kh.tongCuoc)}đ',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: scheme.onSurface),
                    ),
                    if (kh.noTruoc > 0)
                      Text(
                        'Nợ trước ${dinhDangTienBill(kh.noTruoc)}đ',
                        style: TextStyle(fontSize: 11, color: scheme.error, fontWeight: FontWeight.w700),
                      ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: mauTrangThai.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        kh.daThu ? 'Đã thu' : 'Chưa thu',
                        style: TextStyle(fontSize: 11, color: mauTrangThai, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (kh.soLanDaInBill > 0 || kh.soLanDaInNhiet > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (kh.soLanDaInBill > 0) huyHieu(Icons.description_outlined, kh.soLanDaInBill, xanh, 'Đã in bill'),
                          if (kh.soLanDaInBill > 0 && kh.soLanDaInNhiet > 0) const SizedBox(width: 6),
                          if (kh.soLanDaInNhiet > 0) huyHieu(Icons.print_outlined, kh.soLanDaInNhiet, scheme.primary, 'Đã in nhiệt'),
                        ]),
                      ),
                  ],
                    ),
                  ),
                ),
                Column(
                  children: [
                    SizedBox(width: 36, height: 36, child: menu),
                    SizedBox(
                      width: 36,
                      height: 32,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        tooltip: 'Thông tin thuê bao',
                        onPressed: onDetail,
                        icon: const Icon(Icons.badge_outlined),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
