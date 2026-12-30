import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zxing2/qrcode.dart' as zx;

import '../../widgets/anh_dai_dien.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'tuong_tac.dart';

/// Nội dung mã QR của Chat. Chỉ chứa mã ngẫu nhiên do máy chủ cấp, không chứa
/// số điện thoại hay email.
const tienToQrBan = 'VKVBAN:';
const tienToQrNhom = 'VKVNHOM:';

/// Tách mã 32 ký tự từ nội dung quét hoặc dán; trả null nếu không đúng loại.
String? tachMa(String noiDung, String tienTo) {
  final s = noiDung.trim();
  if (!s.startsWith(tienTo)) return null;
  final ma = s.substring(tienTo.length).toLowerCase();
  return RegExp(r'^[a-f0-9]{32}$').hasMatch(ma) ? ma : null;
}

/// Hình mã QR vẽ tại máy (nền trắng, có viền trống để dễ quét).
class HinhQr extends StatelessWidget {
  final String noiDung;
  final double canh;
  const HinhQr({super.key, required this.noiDung, this.canh = 230});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Mã QR',
    child: CustomPaint(size: Size.square(canh), painter: _VeQr(noiDung)),
  );
}

class _VeQr extends CustomPainter {
  final String noiDung;
  _VeQr(this.noiDung);

  @override
  void paint(Canvas canvas, Size size) {
    final m = zx.Encoder.encode(noiDung, zx.ErrorCorrectionLevel.m).matrix!;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    const vien = 2;
    final o = size.width / (m.width + vien * 2);
    final den = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < m.height; y++) {
      for (var x = 0; x < m.width; x++) {
        if (m.get(x, y) == 1) {
          canvas.drawRect(
            Rect.fromLTWH((x + vien) * o, (y + vien) * o, o + .4, o + .4),
            den,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_VeQr cu) => cu.noiDung != noiDung;
}

/// Màn "Mã QR của tôi" hoặc "Link và QR nhóm": hiển thị, sao chép, chia sẻ ảnh.
class MaQrScreen extends StatefulWidget {
  final String tieuDe, ten, noiDung, huongDan;
  final String? anh;
  const MaQrScreen({
    super.key,
    required this.tieuDe,
    required this.ten,
    required this.noiDung,
    required this.huongDan,
    this.anh,
  });
  @override
  State<MaQrScreen> createState() => _MaQrScreenState();
}

class _MaQrScreenState extends State<MaQrScreen> {
  final _khung = GlobalKey();
  bool _dang = false;

  Future<void> _chiaSe() async {
    if (_dang) return;
    setState(() => _dang = true);
    try {
      final vung =
          _khung.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final anh = await vung.toImage(pixelRatio: 3);
      final duLieu = await anh.toByteData(format: ui.ImageByteFormat.png);
      anh.dispose();
      final thuMuc = await getTemporaryDirectory();
      final tep = File('${thuMuc.path}/ma-qr-chat.png');
      await tep.writeAsBytes(duLieu!.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([XFile(tep.path, mimeType: 'image/png')]);
    } catch (_) {
      if (mounted) {
        baoChat(context, 'Không chia sẻ được ảnh. Bạn có thể chụp màn hình.');
      }
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      flexibleSpace: const StudioBackdrop(
        compact: true,
        child: SizedBox.expand(),
      ),
      title: Text(widget.tieuDe),
    ),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  key: _khung,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnhDaiDien(
                          ten: widget.ten,
                          url: widget.anh,
                          banKinh: 30,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.ten,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        HinhQr(noiDung: widget.noiDung),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(widget.huongDan, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _dang ? null : _chiaSe,
                  icon: const StudioIcon(Icons.share_rounded),
                  label: const Text('Chia sẻ ảnh QR'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: widget.noiDung),
                    );
                    if (context.mounted) baoChat(context, 'Đã sao chép mã.');
                  },
                  icon: const StudioIcon(Icons.copy_rounded),
                  label: const Text('Sao chép mã'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
