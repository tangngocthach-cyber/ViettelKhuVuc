import 'package:flutter/material.dart';

import '../models/khach_hang_toa_do.dart';

String dinhDangKhoangCach(double met) => met < 1000
    ? '${met.round()} m'
    : '${(met / 1000).toStringAsFixed(met < 10000 ? 1 : 0).replaceAll('.', ',')} km';

/// Thẻ gọn một khách hàng khi đi thu thập tọa độ ngoài hiện trường.
class ToaDoCard extends StatelessWidget {
  const ToaDoCard({
    super.key,
    required this.customer,
    required this.busy,
    required this.onCapture,
    this.distance,
    this.approximate = false,
    this.waiting = false,
    this.selecting = false,
    this.selected = false,
    this.onSelected,
    this.onDirections,
    this.onPick,
    this.onDelete,
  });

  final KhachHangToaDo customer;
  final bool busy;
  final VoidCallback onCapture;

  /// Mét tính từ vị trí của nhân viên, null nếu chưa sắp theo khoảng cách.
  final double? distance;

  /// Khoảng cách lấy theo hộp cáp gần nhất vì khách chưa có tọa độ.
  final bool approximate;
  final bool waiting;
  final bool selecting;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onDirections;
  final VoidCallback? onPick;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final kh = customer;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final toi = theme.brightness == Brightness.dark;
    final mau = waiting
        ? (toi ? Colors.blue.shade300 : Colors.blue.shade800)
        : kh.coToaDo
            ? (toi ? Colors.green.shade300 : Colors.green.shade800)
            : (toi ? Colors.orange.shade300 : Colors.orange.shade900);
    final phu = TextStyle(fontSize: 12, height: 1.25, color: scheme.onSurfaceVariant);
    final nhan = waiting ? 'Chờ gửi' : (kh.coToaDo ? 'Đã có tọa độ' : 'Chưa có tọa độ');

    Widget nut(String tip, IconData icon, VoidCallback? onTap, {Color? color}) => SizedBox(
          width: 40,
          height: 36,
          child: IconButton(
            padding: EdgeInsets.zero,
            iconSize: 20,
            tooltip: tip,
            color: color ?? scheme.onSurfaceVariant,
            onPressed: onTap,
            icon: Icon(icon),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
      child: Material(
        color: selected ? scheme.primary.withValues(alpha: .08) : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? scheme.primary : theme.dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: selecting ? () => onSelected?.call(!selected) : null,
          child: Container(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: mau, width: 4))),
            padding: const EdgeInsets.fromLTRB(8, 7, 4, 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selecting)
                  SizedBox(
                    width: 34,
                    height: 34,
                    child: Checkbox(value: selected, onChanged: (v) => onSelected?.call(v == true)),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kh.tenKhachHang,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w700, color: scheme.onSurface)),
                      const SizedBox(height: 2),
                      Text('${kh.soTb} · ${kh.tenTvv}', maxLines: 1, overflow: TextOverflow.ellipsis, style: phu),
                      if (kh.diaChiTbc.isNotEmpty)
                        Text(kh.diaChiTbc, maxLines: 2, overflow: TextOverflow.ellipsis, style: phu),
                      if (kh.coLyDoChuaThu)
                        Text('Chưa thu - ${kh.tenLyDoChuaThu ?? 'lý do khác'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: phu.copyWith(color: toi ? Colors.amber.shade300 : const Color(0xFF8A6500), fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(nhan, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: mau)),
                        if (distance != null)
                          Text('${approximate ? '≈ ' : ''}${dinhDangKhoangCach(distance!)}${approximate ? ' (theo hộp cáp)' : ''}',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: scheme.primary)),
                        if (kh.maHopCap.isNotEmpty)
                          Text(kh.maHopCap, style: phu.copyWith(fontSize: 11)),
                      ]),
                    ],
                  ),
                ),
                if (!selecting)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 40,
                        child: busy
                            ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                            : IconButton.filledTonal(
                                padding: EdgeInsets.zero,
                                tooltip: kh.coToaDo
                                    ? 'Cập nhật lại vị trí (đứng tại nhà khách)'
                                    : 'Lấy vị trí hiện tại (đứng tại nhà khách)',
                                onPressed: onCapture,
                                icon: const Icon(Icons.my_location, size: 20),
                              ),
                      ),
                      if (onDirections != null)
                        nut(kh.coToaDo ? 'Chỉ đường' : 'Đường tới hộp cáp', Icons.directions, onDirections),
                      if (onPick != null) nut('Chấm trên bản đồ', Icons.edit_location_alt_outlined, onPick),
                      if (onDelete != null)
                        nut('Xóa tọa độ (do bạn tạo)', Icons.delete_outline, onDelete, color: scheme.error),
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
