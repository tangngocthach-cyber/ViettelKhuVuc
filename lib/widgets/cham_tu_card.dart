import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/cham_tu.dart';
import 'album_tu.dart';

/// Thẻ gọn một tủ trong danh sách: ảnh nhỏ bên trái, thông tin ở giữa,
/// thao tác trong nút ba chấm; Duyệt/Từ chối hiện thẳng cho Admin.
class ChamTuCard extends StatelessWidget {
  const ChamTuCard({
    super.key,
    required this.record,
    required this.onTap,
    this.onPhotoTap,
    this.onPhotoAt,
    this.onMap,
    this.onAddPhoto,
    this.onEdit,
    this.onDelete,
    this.onApprove,
    this.onReject,
    this.uploading = false,
  });

  final ChamTu record;
  final VoidCallback onTap;
  final VoidCallback? onPhotoTap;
  final void Function(int viTri)? onPhotoAt;
  final VoidCallback? onMap;

  /// Null khi không có quyền sửa bản ghi này.
  final VoidCallback? onAddPhoto;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final bool uploading;

  @override
  Widget build(BuildContext context) {
    final ct = record;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final phu = TextStyle(fontSize: 11.5, height: 1.25, color: scheme.onSurfaceVariant);
    final dsAnh = ct.dsAnh;
    final coAnh = dsAnh.isNotEmpty;
    Widget nhan(String chu, int hex) {
      final goc = Color(hex);
      final mau = theme.brightness == Brightness.dark
          ? Color.lerp(goc, Colors.white, .35)!
          : Color.lerp(goc, Colors.black, .25)!;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: goc.withValues(alpha: .13), borderRadius: BorderRadius.circular(20)),
        child: Text(chu, style: TextStyle(fontSize: 11, color: mau, fontWeight: FontWeight.w700)),
      );
    }

    final menu = <(String, IconData, String, VoidCallback)>[
      if (onAddPhoto != null)
        ('anh', Icons.add_a_photo_outlined, 'Thêm ảnh', onAddPhoto!),
      if (onMap != null) ('map', Icons.map_outlined, 'Mở trên Google Maps', onMap!),
      if (onEdit != null) ('sua', Icons.edit_outlined, 'Sửa', onEdit!),
      if (onDelete != null) ('xoa', Icons.delete_outline, 'Xóa', onDelete!),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 2, 6),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 68,
                      height: 68,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (coAnh)
                              AnhTuView(deXuatId: ct.id, anh: dsAnh.first, width: 68, height: 68)
                            else
                              ColoredBox(
                                color: scheme.surfaceContainerHighest,
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Icon(onAddPhoto != null ? Icons.add_a_photo_outlined : Icons.hide_image_outlined,
                                      size: 20, color: scheme.onSurfaceVariant),
                                  const SizedBox(height: 3),
                                  Text(onAddPhoto != null ? 'Thêm ảnh' : 'Chưa có ảnh', style: phu.copyWith(fontSize: 10)),
                                ]),
                              ),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(onTap: coAnh ? onPhotoTap : onAddPhoto ?? onTap),
                            ),
                            if (dsAnh.length > 1)
                              Positioned(
                                right: 3,
                                bottom: 3,
                                child: IgnorePointer(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                                    child: Text('${dsAnh.length} ảnh', style: const TextStyle(color: Colors.white, fontSize: 10)),
                                  ),
                                ),
                              ),
                            if (uploading)
                              const ColoredBox(
                                color: Color(0x99000000),
                                child: Center(
                                  child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(spacing: 5, runSpacing: 3, children: [
                            nhan(LoaiTu.ten(ct.loaiTu), LoaiTu.mauHex(ct.loaiTu)),
                            nhan(TrangThaiChamTu.ten(ct.trangThai), TrangThaiChamTu.mauHex(ct.trangThai)),
                          ]),
                          const SizedBox(height: 3),
                          Text(ct.diaChi.isEmpty ? '(Chưa có địa chỉ)' : ct.diaChi,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w600, color: scheme.onSurface)),
                          if ((ct.maTuGoc ?? '').isNotEmpty)
                            Text('Tủ gốc: ${ct.maTuGoc}', maxLines: 1, overflow: TextOverflow.ellipsis, style: phu.copyWith(fontWeight: FontWeight.w700)),
                          Text('${ct.tenNguoiTao} · ${DateFormat('HH:mm dd/MM/yy').format(ct.ngayTao)}',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: phu),
                        ],
                      ),
                    ),
                    if (menu.isNotEmpty)
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        iconSize: 20,
                        tooltip: 'Thao tác',
                        onSelected: (v) => menu.firstWhere((m) => m.$1 == v).$4(),
                        itemBuilder: (_) => [
                          for (final m in menu)
                            PopupMenuItem(
                              value: m.$1,
                              child: ListTile(leading: Icon(m.$2), title: Text(m.$3), dense: true, contentPadding: EdgeInsets.zero),
                            ),
                        ],
                      ),
                  ],
                ),
                if (dsAnh.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SizedBox(
                      height: 56,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: dsAnh.length - 1,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: GestureDetector(
                            onTap: onPhotoAt == null ? onTap : () => onPhotoAt!(i + 1),
                            child: AnhTuView(deXuatId: ct.id, anh: dsAnh[i + 1], width: 56, height: 56),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (onApprove != null || onReject != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 4),
                    // Wrap: cỡ chữ lớn trên máy hẹp thì nút xuống dòng thay vì tràn.
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(alignment: WrapAlignment.end, spacing: 6, children: [
                      if (onReject != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: scheme.error, visualDensity: VisualDensity.compact),
                          onPressed: onReject,
                          icon: const Icon(Icons.close, size: 16),
                          label: const Text('Từ chối'),
                        ),
                      if (onApprove != null)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.green.shade700, foregroundColor: Colors.white, visualDensity: VisualDensity.compact),
                          onPressed: onApprove,
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Duyệt'),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
