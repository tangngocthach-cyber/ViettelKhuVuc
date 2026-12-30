import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config.dart';
import '../services/auth_service.dart';
import '../services/toa_do_cho_gui.dart';
import 'toa_do_khach_hang_screen.dart';

enum MucDo { tot, luuY, loi }

/// Kết quả một mục kiểm tra. [sua] chỉ làm việc an toàn: xin quyền, mở Cài đặt,
/// dọn tệp tạm cũ hoặc mở màn hình liên quan. Không đụng dữ liệu nghiệp vụ.
class KetQua {
  const KetQua(this.ten, this.muc, this.chiTiet, {this.nut, this.sua});

  final String ten;
  final MucDo muc;
  final String chiTiet;
  final String? nut;
  final Future<void> Function()? sua;
}

typedef MucKiemTra = ({String ten, Future<KetQua> Function(BuildContext) chay});

/// Xóa tệp trong thư mục tạm đã cũ hơn [cu]. Trả về (số tệp, số byte).
Future<(int, int)> donTepTam(
  Directory thuMuc, {
  Duration cu = const Duration(hours: 24),
  DateTime? luc,
  bool chiDem = false,
}) async {
  if (!await thuMuc.exists()) return (0, 0);
  final moc = (luc ?? DateTime.now()).subtract(cu);
  var soTep = 0, soByte = 0;
  await for (final e in thuMuc.list(recursive: true, followLinks: false)) {
    if (e is! File) continue;
    try {
      final s = await e.stat();
      if (s.modified.isAfter(moc)) continue;
      if (!chiDem) await e.delete();
      soTep++;
      soByte += s.size;
    } on FileSystemException {
      // Tệp đang được dùng hoặc đã bị xóa: bỏ qua.
    }
  }
  return (soTep, soByte);
}

String _dungLuong(int b) =>
    b < 1024 * 1024 ? '${(b / 1024).ceil()} KB' : '${(b / 1048576).toStringAsFixed(1)} MB';

Future<KetQua> _phienBan(BuildContext _) async {
  final p = await PackageInfo.fromPlatform();
  return KetQua('Phiên bản ứng dụng', MucDo.tot, '${p.version} (mã ${p.buildNumber})');
}

Future<KetQua> _mang(BuildContext _) async {
  final r = await Connectivity().checkConnectivity();
  if (r.every((x) => x == ConnectivityResult.none)) {
    return const KetQua('Kết nối mạng', MucDo.loi, 'Máy chưa có Wi-Fi hoặc dữ liệu di động.');
  }
  final kieu = r.contains(ConnectivityResult.wifi)
      ? 'Wi-Fi'
      : r.contains(ConnectivityResult.mobile)
          ? 'Dữ liệu di động'
          : 'Đã kết nối';
  return KetQua('Kết nối mạng', MucDo.tot, kieu);
}

Future<KetQua> _mayChu(BuildContext _) async {
  const ten = 'Máy chủ viettelkhuvuc.com';
  final dongHo = Stopwatch()..start();
  try {
    final r = await http.head(Uri.parse(AppConfig.baseUrl)).timeout(const Duration(seconds: 8));
    final ms = dongHo.elapsedMilliseconds;
    if (r.statusCode >= 500) {
      return KetQua(ten, MucDo.loi, 'Máy chủ đang báo lỗi ${r.statusCode}.');
    }
    return KetQua(ten, ms > 3000 ? MucDo.luuY : MucDo.tot, 'Phản hồi sau $ms ms');
  } catch (_) {
    return const KetQua(ten, MucDo.loi, 'Không kết nối được. Thử đổi giữa Wi-Fi và dữ liệu di động.');
  }
}

MucKiemTra _quyen(String ten, Permission quyen, String dungCho) => (
      ten: ten,
      chay: (_) async {
        final s = await quyen.status;
        if (s.isGranted || s.isLimited) return KetQua(ten, MucDo.tot, 'Đã cấp');
        return KetQua(ten, MucDo.luuY, 'Chưa cấp. Cần để $dungCho.',
            nut: s.isPermanentlyDenied ? 'Mở Cài đặt' : 'Cấp quyền', sua: () async {
          if (s.isPermanentlyDenied) {
            await openAppSettings();
          } else {
            await quyen.request();
          }
        });
      },
    );

Future<KetQua> _gps(BuildContext _) async {
  const ten = 'Định vị GPS';
  if (await Geolocator.isLocationServiceEnabled()) return const KetQua(ten, MucDo.tot, 'Đang bật');
  return KetQua(ten, MucDo.loi, 'Đang tắt, không đo được tọa độ.', nut: 'Bật định vị', sua: () async {
    await Geolocator.openLocationSettings();
  });
}

Future<KetQua> _toaDoCho(BuildContext context) async {
  const ten = 'Tọa độ chờ gửi';
  final nguoi = int.tryParse((await AuthService.getCurrentUser())['id'] ?? '0') ?? 0;
  final so = (await ToaDoChoGui.doc()).where((m) => m.nguoi == nguoi).length;
  if (so == 0) return const KetQua(ten, MucDo.tot, 'Không còn vị trí nào chờ gửi.');
  return KetQua(ten, MucDo.luuY, '$so vị trí đã đo nhưng chưa gửi lên máy chủ.', nut: 'Mở để gửi', sua: () async {
    if (!context.mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ToaDoKhachHangScreen()));
  });
}

Future<KetQua> _tepTam(BuildContext _) async {
  const ten = 'Tệp tạm';
  final thuMuc = await getTemporaryDirectory();
  final (so, byte) = await donTepTam(thuMuc, chiDem: true);
  if (byte < 50 * 1048576) {
    return KetQua(ten, MucDo.tot, so == 0 ? 'Gọn' : 'Tệp cũ chiếm ${_dungLuong(byte)}');
  }
  return KetQua(ten, MucDo.luuY, '$so tệp cũ hơn 1 ngày, chiếm ${_dungLuong(byte)}.', nut: 'Dọn', sua: () async {
    await donTepTam(thuMuc);
  });
}

List<MucKiemTra> cacMucMacDinh() => [
      (ten: 'Phiên bản ứng dụng', chay: _phienBan),
      (ten: 'Kết nối mạng', chay: _mang),
      (ten: 'Máy chủ viettelkhuvuc.com', chay: _mayChu),
      if (Platform.isAndroid) ...[
        _quyen('Quyền vị trí', Permission.location, 'đo tọa độ, chấm tủ'),
        _quyen('Quyền máy ảnh', Permission.camera, 'chụp ảnh tủ, quét QR'),
        _quyen('Quyền thông báo', Permission.notification, 'nhận tin nhắn, nhắc việc'),
        _quyen('Quyền Bluetooth', Permission.bluetoothConnect, 'in hóa đơn'),
        (ten: 'Định vị GPS', chay: _gps),
      ],
      (ten: 'Tọa độ chờ gửi', chay: _toaDoCho),
      // Chỉ Android: thư mục tạm là của riêng ứng dụng. Trên Windows đó là %TEMP% dùng chung,
      // dọn ở đấy sẽ xóa nhầm tệp của phần mềm khác.
      if (Platform.isAndroid) (ten: 'Tệp tạm', chay: _tepTam),
    ];

class ChanDoanScreen extends StatefulWidget {
  const ChanDoanScreen({super.key, this.cacMuc});

  final List<MucKiemTra>? cacMuc;

  @override
  State<ChanDoanScreen> createState() => _ChanDoanScreenState();
}

class _ChanDoanScreenState extends State<ChanDoanScreen> with WidgetsBindingObserver {
  late final List<MucKiemTra> _muc = widget.cacMuc ?? cacMucMacDinh();
  List<KetQua> _ketQua = const [];
  bool _dangChay = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Quay lại từ Cài đặt của máy thì kiểm tra lại.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _chay();
  }

  Future<void> _chay() async {
    if (_dangChay || !mounted) return;
    setState(() => _dangChay = true);
    final moi = <KetQua>[];
    for (final m in _muc) {
      if (!mounted) return;
      try {
        moi.add(await m.chay(context).timeout(const Duration(seconds: 12)));
      } catch (_) {
        moi.add(KetQua(m.ten, MucDo.luuY, 'Không kiểm tra được trên máy này.'));
      }
    }
    if (!mounted) return;
    setState(() {
      _ketQua = moi;
      _dangChay = false;
    });
  }

  Future<void> _sua(KetQua k) async {
    try {
      await k.sua!();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Chưa sửa được. Hãy thử lại.')));
      }
    }
    await _chay();
  }

  // Chỉ gồm tình trạng máy và ứng dụng, không có tên hay dữ liệu khách hàng.
  Future<void> _saoChep() async {
    const nhan = {MucDo.tot: 'Tốt', MucDo.luuY: 'Lưu ý', MucDo.loi: 'Lỗi'};
    await Clipboard.setData(ClipboardData(
        text: ['Chẩn đoán Viettel Khu Vực', for (final k in _ketQua) '${k.ten}: ${nhan[k.muc]}. ${k.chiTiet}']
            .join('\n')));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã sao chép. Dán vào Zalo để gửi hỗ trợ.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canXem = _ketQua.where((k) => k.muc != MucDo.tot).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chẩn đoán và sửa lỗi'),
        actions: [
          IconButton(
            tooltip: 'Sao chép kết quả',
            onPressed: _ketQua.isEmpty ? null : _saoChep,
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            tooltip: 'Kiểm tra lại',
            onPressed: _dangChay ? null : _chay,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          if (_dangChay) const LinearProgressIndicator(),
          if (_ketQua.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Text(
                canXem == 0 ? 'Mọi mục đều ổn.' : '$canXem mục cần xem.',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
          for (final k in _ketQua)
            Card(
              child: ListTile(
                leading: Icon(
                  switch (k.muc) {
                    MucDo.tot => Icons.check_circle_rounded,
                    MucDo.luuY => Icons.error_outline_rounded,
                    MucDo.loi => Icons.cancel_rounded,
                  },
                  color: switch (k.muc) {
                    MucDo.tot => const Color(0xFF16A34A),
                    MucDo.luuY => const Color(0xFFD97706),
                    MucDo.loi => const Color(0xFFDC2626),
                  },
                ),
                title: Text(k.ten, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(k.chiTiet),
                trailing: k.sua == null
                    ? null
                    : TextButton(onPressed: _dangChay ? null : () => _sua(k), child: Text(k.nut ?? 'Sửa')),
              ),
            ),
        ],
      ),
    );
  }
}
