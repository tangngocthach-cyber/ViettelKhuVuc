import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import '../widgets/album_tu.dart';
import 'package:flutter/material.dart';
import '../config.dart';
import '../models/cham_tu.dart';
import '../services/cham_tu_service.dart';
import '../appearance.dart';
import '../theme.dart';
import 'webview_screen.dart';

/// Màn Sửa đề xuất Chấm tủ - chọn loại tủ, chấm lại vị trí trên bản đồ (nếu
/// cần), ghi chú và ảnh hiện trường (nhiều ảnh, không bắt buộc).
class ChamTuScreen extends StatefulWidget {
  final ChamTu? chamTuSua;
  const ChamTuScreen({super.key, this.chamTuSua});

  @override
  State<ChamTuScreen> createState() => _ChamTuScreenState();
}

class _ChamTuScreenState extends State<ChamTuScreen> {
  String? _loaiTuChon;
  double? _lat;
  double? _lng;
  final _ghiChuCtrl = TextEditingController();
  final _maTuGocCtrl = TextEditingController();
  bool _dangLuu = false;

  bool get _dangSua => widget.chamTuSua != null;
  bool get _laTu8 => _loaiTuChon == LoaiTu.tu8;

  @override
  void initState() {
    super.initState();
    if (_dangSua) {
      final g = widget.chamTuSua!;
      _loaiTuChon = g.loaiTu;
      _ghiChuCtrl.text = g.ghiChu;
      _maTuGocCtrl.text = g.maTuGoc ?? '';
      _lat = g.latitude;
      _lng = g.longitude;
    }
  }

  @override
  void dispose() {
    _ghiChuCtrl.dispose();
    _maTuGocCtrl.dispose();
    super.dispose();
  }

  /// Mở bản đồ cho người dùng CHẠM CHỌN vị trí trực tiếp - không cần đúng vị
  /// trí khảo sát thực tế ngoài hiện trường.
  Future<void> _moBanDoChonViTri() async {
    final ketQua = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder:
            (_) => const WebViewScreen(
              url: AppConfig.urlChonViTriDonGian,
              title: 'Chọn vị trí trên bản đồ',
            ),
      ),
    );
    if (ketQua != null && mounted) {
      setState(() {
        _lat = ketQua['lat'] as double;
        _lng = ketQua['lng'] as double;
      });
    }
  }

  Future<void> _luu() async {
    if (_dangLuu) return;
    if (_loaiTuChon == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Vui lòng chọn loại tủ.')));
      return;
    }
    if (_lat == null || _lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chấm vị trí trên bản đồ.')),
      );
      return;
    }

    setState(() => _dangLuu = true);
    // Mã tủ gốc CHỈ có ý nghĩa với Tủ 8 - chọn Tủ cứng thì luôn gửi rỗng dù
    // trước đó lỡ có gõ gì vào ô đó (tránh dữ liệu rác không đúng ngữ cảnh).
    final maTuGoc = _laTu8 ? _maTuGocCtrl.text.trim() : null;

    final loi = await ChamTuService.suaDeXuat(
      id: widget.chamTuSua!.id,
      loaiTu: _loaiTuChon!,
      latitude: _lat!,
      longitude: _lng!,
      ghiChu: _ghiChuCtrl.text.trim(),
      maTuGoc: maTuGoc,
    );

    if (!mounted) return;
    if (loi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Đã cập nhật đề xuất.'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } else {
      setState(() => _dangLuu = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(loi)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: const Text('Sửa đề xuất'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '1. Chọn loại tủ',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: context.mauChuPhu,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _theLoaiTu(LoaiTu.tuCung, Icons.electrical_services),
                ),
                const SizedBox(width: 12),
                Expanded(child: _theLoaiTu(LoaiTu.tu8, Icons.dns)),
              ],
            ),
            if (_laTu8) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _maTuGocCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mã tủ gốc (tủ cứng đấu nối tới)',
                  hintText: 'VD: TC-VH-015',
                  prefixIcon: StudioIcon(Icons.link, size: 20),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Text(
              '2. Vị trí trên bản đồ',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: context.mauChuPhu,
              ),
            ),
            const SizedBox(height: 10),
            _theViTri(),
            const SizedBox(height: 22),
            Text(
              '3. Ghi chú (không bắt buộc)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: context.mauChuPhu,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _ghiChuCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'VD: Tủ cần nâng cấp thêm khay...',
                border: OutlineInputBorder(),
              ),
            ),
            if (_dangSua) ...[
              const SizedBox(height: 22),
              Text(
                '4. Ảnh hiện trường',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: context.mauChuPhu,
                ),
              ),
              const SizedBox(height: 10),
              // Ảnh lưu ngay khi thêm/xoá, không cần bấm Lưu thay đổi.
              AlbumTu(
                deXuatId: widget.chamTuSua!.id,
                ds: widget.chamTuSua!.dsAnh,
                duocSua: true,
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _dangLuu ? null : _luu,
                style: ElevatedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Appearance.of(context).primary,
                ),
                child:
                    _dangLuu
                        ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.4,
                          ),
                        )
                        : const Text(
                          'Lưu thay đổi',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _theLoaiTu(String ma, IconData icon) {
    final dangChon = _loaiTuChon == ma;
    return InkWell(
      onTap: () => setState(() => _loaiTuChon = ma),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: dangChon ? Appearance.of(context).primary : context.mauNenO,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dangChon ? Appearance.of(context).primary : context.mauVien,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            StudioIcon(
              icon,
              size: 30,
              color: dangChon ? Colors.white : context.mauChuPhu,
            ),
            const SizedBox(height: 6),
            Text(
              LoaiTu.ten(ma),
              style: TextStyle(
                color: dangChon ? Colors.white : context.mauChuChinh,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _theViTri() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.mauNenO,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_lat != null && _lng != null)
            Row(
              children: [
                const StudioIcon(
                  Icons.location_on,
                  color: Colors.green,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${_lat!.toStringAsFixed(6)}, ${_lng!.toStringAsFixed(6)}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                StudioIcon(
                  Icons.location_off_outlined,
                  color: Colors.grey.shade500,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  'Chưa chấm vị trí nào',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onPressed: _moBanDoChonViTri,
            icon: const StudioIcon(Icons.map, size: 18),
            label: Text(
              _lat != null ? 'Chọn lại vị trí' : 'Mở bản đồ chấm vị trí',
            ),
          ),
        ],
      ),
    );
  }
}
