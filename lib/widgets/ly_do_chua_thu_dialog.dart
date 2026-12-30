import 'package:flutter/material.dart';

import '../theme.dart';
import 'studio_icon.dart';

typedef LyDoDaChon = ({int? lyDoId, String moTa});

/// Hộp "Lý do chưa thu". Chỉ thu thập lựa chọn; việc lưu do màn gọi thực hiện.
/// Trả về null khi bấm Hủy hoặc đóng hộp.
class HopLyDoChuaThu extends StatefulWidget {
  const HopLyDoChuaThu({
    super.key,
    required this.tenKhachHang,
    required this.dsLyDo,
    required this.lichSu,
    this.lyDoId,
    this.tenLyDoHienTai,
    this.moTa = '',
  });

  final String tenKhachHang;
  final List<({int id, String lyDo})> dsLyDo;
  final List<Map<String, String>> lichSu;
  final int? lyDoId;
  final String? tenLyDoHienTai;
  final String moTa;

  @override
  State<HopLyDoChuaThu> createState() => _HopLyDoChuaThuState();
}

class _HopLyDoChuaThuState extends State<HopLyDoChuaThu> {
  late final TextEditingController _moTa = TextEditingController(text: widget.moTa);
  late int? _lyDo = (widget.lyDoId ?? 0) > 0 ? widget.lyDoId : null;

  @override
  void dispose() {
    _moTa.dispose();
    super.dispose();
  }

  Widget _nhan(String chu) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      chu,
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.mauChuPhu),
    ),
  );

  InputDecoration _khung({String? goiY}) {
    final vien = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.mauVien),
    );
    return InputDecoration(
      hintText: goiY,
      hintMaxLines: 2,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: vien,
      enabledBorder: vien,
      focusedBorder: vien.copyWith(
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mau = Theme.of(context).colorScheme;
    // Lý do đang lưu có thể đã bị Admin ẩn khỏi danh sách: vẫn giữ để không xóa mất khi Lưu.
    final thieu = _lyDo != null && !widget.dsLyDo.any((e) => e.id == _lyDo);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 6, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lý do chưa thu',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: mau.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.tenKhachHang,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.mauChuChinh, height: 1.25),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const StudioIcon(Icons.close_rounded, size: 22),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: context.mauVien),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _nhan('Chọn lý do'),
                    DropdownButtonFormField<int?>(
                      key: const ValueKey('ly-do-chon'),
                      initialValue: _lyDo,
                      isExpanded: true,
                      decoration: _khung(),
                      items: [
                        const DropdownMenuItem<int?>(value: null, child: Text('Không ghi lý do')),
                        if (thieu)
                          DropdownMenuItem<int?>(
                            value: _lyDo,
                            child: Text(widget.tenLyDoHienTai ?? 'Lý do đang lưu', overflow: TextOverflow.ellipsis),
                          ),
                        for (final ld in widget.dsLyDo)
                          DropdownMenuItem<int?>(value: ld.id, child: Text(ld.lyDo, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _lyDo = v),
                    ),
                    const SizedBox(height: 14),
                    _nhan('Mô tả chi tiết'),
                    TextField(
                      key: const ValueKey('ly-do-mo-ta'),
                      controller: _moTa,
                      minLines: 3,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: _khung(goiY: 'Ví dụ: đã liên hệ 2 lần, khách hẹn thứ Sáu'),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        StudioIcon(Icons.history_rounded, size: 18, color: context.mauChuPhu),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Lịch sử cập nhật',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: context.mauChuChinh),
                          ),
                        ),
                        if (widget.lichSu.isNotEmpty)
                          Text('${widget.lichSu.length} lượt', style: TextStyle(fontSize: 12, color: context.mauChuPhu)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (widget.lichSu.isEmpty)
                      Text('Chưa có lượt cập nhật nào.', style: TextStyle(fontSize: 12.5, color: context.mauChuPhu))
                    else
                      for (final ls in widget.lichSu) _muc(ls),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: context.mauVien),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('ly-do-huy'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('ly-do-luu'),
                      onPressed: () => Navigator.of(context).pop<LyDoDaChon>((lyDoId: _lyDo, moTa: _moTa.text.trim())),
                      child: const Text('Lưu'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _muc(Map<String, String> ls) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: context.mauVien),
    ),
    child: Text.rich(
      TextSpan(
        style: TextStyle(fontSize: 12, color: context.mauChuChinh, height: 1.4),
        children: [
          TextSpan(text: ls['nguoi_cap_nhat'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: ' đã đổi ${ls['truong'] ?? ''} · ${ls['thoi_gian'] ?? ''}\n'),
          TextSpan(
            text: ls['gia_tri_cu'] ?? '',
            style: TextStyle(decoration: TextDecoration.lineThrough, color: context.mauChuPhu),
          ),
          const TextSpan(text: '  →  '),
          TextSpan(text: ls['gia_tri_moi'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );
}
