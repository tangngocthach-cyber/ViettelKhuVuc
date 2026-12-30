import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../appearance.dart';
import '../models/khach_hang_toa_do.dart';
import '../models/bill_cuoc_khach_hang.dart';
import '../services/toa_do_service.dart';
import '../services/bill_cuoc_service.dart';
import '../services/auth_service.dart';
import '../services/toa_do_cho_gui.dart';
import '../widgets/toa_do_card.dart';
import '../config.dart';
import 'webview_screen.dart';

/// Màn hình NATIVE thu thập tọa độ khách hàng bằng GPS thật của máy - nhanh
/// hơn thao tác trên bản đồ web (chỉ cần đứng tại nhà khách, bấm 1 nút).
/// Toàn bộ tọa độ thu thập ở đây SẼ HIỆN NGAY trên "Bản đồ số khách hàng"
/// (dùng chung 1 nguồn dữ liệu, khớp theo Số TB).
class ToaDoKhachHangScreen extends StatefulWidget {
  const ToaDoKhachHangScreen({super.key});

  @override
  State<ToaDoKhachHangScreen> createState() => _ToaDoKhachHangScreenState();
}

class _ToaDoKhachHangScreenState extends State<ToaDoKhachHangScreen> {
  List<BillCuocKy> _dsKy = [];
  List<BillCuocTvv> _dsTvv = [];
  int? _kyIdDangChon;
  String? _tvvDangChon;
  /// 'chua' (mặc định, ưu tiên đi thu thập), 'tat_ca' hoặc 'da'.
  String _loc = 'chua';
  List<KhachHangToaDo> _dsTatCa = [];
  List<KhachHangToaDo> _dsChua = [];
  Position? _viTriToi; // khác null khi đang sắp theo khoảng cách
  bool _dangDinhVi = false;
  List<ToaDoCho> _choGui = [];
  bool _dangGuiBu = false;
  int _luot = 0;
  Timer? _hen;

  /// [NGƯỠNG ĐỀ XUẤT NỘI BỘ] Sai số GPS lớn hơn mức này thì hỏi lại trước khi lưu.
  static const double _saiSoToiDa = 30;
  bool _dangTai = false;
  final _oTimKiem = TextEditingController();
  final Set<String> _dangLuu =
      {}; // so_tb đang trong lúc lấy GPS/lưu - tránh bấm trùng

  // CHỌN NHIỀU - gán CHUNG 1 tọa độ cho nhiều tài khoản cùng lúc (VD 1 khách
  // hàng có nhiều dịch vụ/số TB khác nhau nhưng cùng 1 địa chỉ nhà thật -
  // KHÔNG cần lấy GPS lại từng cái, chỉ cần lấy 1 lần rồi áp dụng cho cả
  // nhóm). Hệ thống KHÔNG hề chặn nhiều Số TB trùng tọa độ ở tầng dữ liệu -
  // đây chỉ là thao tác NHANH để làm việc đó hàng loạt thay vì làm tay từng
  // khách một.
  bool _cheDoChonNhieu = false;
  final Set<String> _soTbDaChon = {};
  bool _dangGanChung = false;
  int _idNguoiDungHienTai =
      0; // để biết tọa độ nào do CHÍNH MÌNH tạo - chỉ những cái đó mới được xóa

  @override
  void initState() {
    super.initState();
    _taiKy();
    _taiIdNguoiDung();
  }

  Future<void> _taiIdNguoiDung() async {
    final u = await AuthService.getCurrentUser();
    if (!mounted) return;
    setState(() => _idNguoiDungHienTai = int.tryParse(u['id'] ?? '0') ?? 0);
    await _guiBu();
  }

  /// Gửi các vị trí đã đo khi mất mạng, chỉ của tài khoản đang đăng nhập.
  Future<void> _guiBu() async {
    if (_dangGuiBu || _idNguoiDungHienTai <= 0) return;
    _dangGuiBu = true;
    var daGui = 0;
    String? loiMayChu;
    for (final m in await ToaDoChoGui.doc()) {
      if (m.nguoi != _idNguoiDungHienTai) continue;
      final loi = await ToaDoService.luuToaDo(soTb: m.soTb, lat: m.lat, lng: m.lng, nguon: m.nguon);
      if (loi == null) {
        await ToaDoChoGui.bo(m);
        daGui++;
      } else if (ToaDoChoGui.nenGiuLai(loi)) {
        break; // vẫn chưa có mạng
      } else {
        loiMayChu = '${m.soTb}: $loi';
      }
    }
    final con = (await ToaDoChoGui.doc()).where((m) => m.nguoi == _idNguoiDungHienTai).toList();
    _dangGuiBu = false;
    if (!mounted) return;
    setState(() => _choGui = con);
    if (daGui > 0) {
      _bao('✅ Đã gửi bù $daGui vị trí.');
      _taiDanhSach();
    }
    if (loiMayChu != null) _bao('⚠️ $loiMayChu');
  }

  void _bao(String chu) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(chu)));
  }

  /// Lưu; nếu mất mạng thì giữ trên máy để gửi bù.
  Future<void> _luuHoacGiu(KhachHangToaDo kh, double lat, double lng, String nguon) async {
    final loi = await ToaDoService.luuToaDo(soTb: kh.soTb, lat: lat, lng: lng, nguon: nguon);
    if (loi == null) {
      _bao('✅ Đã lưu vị trí cho ${kh.tenKhachHang}.');
      if (mounted) _taiDanhSach();
    } else if (ToaDoChoGui.nenGiuLai(loi) && _idNguoiDungHienTai > 0) {
      await ToaDoChoGui.them(ToaDoCho(
        soTb: kh.soTb, ten: kh.tenKhachHang, lat: lat, lng: lng, nguon: nguon, nguoi: _idNguoiDungHienTai,
      ));
      final ds = (await ToaDoChoGui.doc()).where((m) => m.nguoi == _idNguoiDungHienTai).toList();
      if (mounted) setState(() => _choGui = ds);
      _bao('📥 Mất mạng: đã giữ vị trí trên máy, sẽ gửi bù.');
    } else {
      _bao('❌ $loi');
    }
  }

  /// Chấm tay trên bản đồ khi không đứng tại nhà khách.
  Future<void> _chamTrenBanDo(KhachHangToaDo kh) async {
    final ketQua = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => const WebViewScreen(url: AppConfig.urlChonViTriDonGian, title: 'Chọn vị trí trên bản đồ'),
      ),
    );
    final lat = ketQua?['lat'], lng = ketQua?['lng'];
    if (lat is! double || lng is! double || !mounted) return;
    setState(() => _dangLuu.add(kh.soTb));
    await _luuHoacGiu(kh, lat, lng, 'nhap_tay');
    if (mounted) setState(() => _dangLuu.remove(kh.soTb));
  }

  Future<void> _sapTheoKhoangCach() async {
    if (_viTriToi != null) {
      setState(() => _viTriToi = null);
      return;
    }
    setState(() => _dangDinhVi = true);
    try {
      var quyen = await Geolocator.checkPermission();
      if (quyen == LocationPermission.denied) quyen = await Geolocator.requestPermission();
      if (quyen == LocationPermission.denied || quyen == LocationPermission.deniedForever) {
        _bao('Chưa cấp quyền Vị trí cho app.');
        return;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      if (mounted) setState(() => _viTriToi = p);
    } catch (e) {
      _bao('❌ Không lấy được vị trí: $e');
    } finally {
      if (mounted) setState(() => _dangDinhVi = false);
    }
  }

  /// (mét, lấy theo hộp cáp hay không), null nếu không có điểm nào để đo.
  (double, bool)? _khoangCach(KhachHangToaDo kh) {
    final toi = _viTriToi;
    if (toi == null) return null;
    final lat = kh.lat ?? kh.hopCapLat, lng = kh.lng ?? kh.hopCapLng;
    if (lat == null || lng == null) return null;
    return (Geolocator.distanceBetween(toi.latitude, toi.longitude, lat, lng), !kh.coToaDo);
  }

  List<KhachHangToaDo> get _hienThi {
    final ds = switch (_loc) {
      'chua' => List<KhachHangToaDo>.of(_dsChua),
      'da' => _dsTatCa.where((k) => k.coToaDo).toList(),
      _ => List<KhachHangToaDo>.of(_dsTatCa),
    };
    if (_viTriToi != null) {
      ds.sort((a, b) => (_khoangCach(a)?.$1 ?? double.infinity).compareTo(_khoangCach(b)?.$1 ?? double.infinity));
    }
    return ds;
  }

  @override
  void dispose() {
    _hen?.cancel();
    _oTimKiem.dispose();
    super.dispose();
  }

  Future<void> _taiKy() async {
    setState(() => _dangTai = true);
    final ky = await BillCuocService.layDanhSachKy();
    if (!mounted) return;
    setState(() {
      _dsKy = ky;
      _kyIdDangChon = ky.isNotEmpty ? ky.first.id : null;
      _dangTai = false;
    });
    if (_kyIdDangChon != null) await _taiDanhSach();
  }

  Future<void> _taiDanhSach() async {
    if (_kyIdDangChon == null) return;
    final luot = ++_luot;
    setState(() => _dangTai = true);
    final tuKhoa = _oTimKiem.text.trim();
    // Hai lượt tải để tính tiến độ: toàn bộ và riêng khách chưa có tọa độ.
    final ketQua = await Future.wait([
      ToaDoService.layDanhSach(kyId: _kyIdDangChon!, tvv: _tvvDangChon, tuKhoa: tuKhoa),
      ToaDoService.layDanhSach(kyId: _kyIdDangChon!, tvv: _tvvDangChon, tuKhoa: tuKhoa, chuaCoToaDo: true),
    ]);
    if (!mounted || luot != _luot) return;
    final tatCa = ketQua[0], chua = ketQua[1];
    final loi = tatCa.loi ?? chua.loi;
    setState(() {
      // Mất mạng thì giữ danh sách đang xem để vẫn đo và giữ vị trí được.
      if (loi == null) {
        _dsTatCa = tatCa.khachHang;
        _dsChua = chua.khachHang;
        if (tatCa.tvv.isNotEmpty) _dsTvv = tatCa.tvv;
      }
      _dangTai = false;
    });
    if (loi != null) _bao(loi);
  }

  /// Xin quyền vị trí LÚC CHẠY (giống hệt cách đã áp dụng đúng cho Bluetooth
  /// máy in) rồi lấy GPS thật, lưu ngay cho khách hàng này.
  Future<void> _layGpsVaLuu(KhachHangToaDo kh) async {
    if (_dangLuu.contains(kh.soTb)) return;
    setState(() => _dangLuu.add(kh.soTb));
    try {
      var quyen = await Geolocator.checkPermission();
      if (quyen == LocationPermission.denied) {
        quyen = await Geolocator.requestPermission();
      }
      if (quyen == LocationPermission.denied ||
          quyen == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Chưa cấp quyền Vị trí cho app.'),
              action: SnackBarAction(
                label: 'Mở Cài đặt',
                onPressed: openAppSettings,
              ),
            ),
          );
        }
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Vui lòng bật định vị (GPS) trên máy.'),
            ),
          );
        return;
      }
      final viTri = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );
      if (!mounted) return;
      if (viTri.accuracy > _saiSoToiDa) {
        final van = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('GPS chưa chính xác'),
            content: Text('Sai số hiện khoảng ±${viTri.accuracy.round()} m. Ra chỗ thoáng rồi đo lại sẽ chính xác hơn.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Đo lại sau')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Vẫn lưu')),
            ],
          ),
        );
        if (van != true || !mounted) return;
      } else {
        _bao('GPS sai số ±${viTri.accuracy.round()} m');
      }
      await _luuHoacGiu(kh, viTri.latitude, viTri.longitude, 'gps_thuc_te');
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Không lấy được vị trí: $e')));
    } finally {
      if (mounted) setState(() => _dangLuu.remove(kh.soTb));
    }
  }

  Future<void> _moChiDuong(KhachHangToaDo kh) async {
    final lat = kh.lat ?? kh.hopCapLat, lng = kh.lng ?? kh.hopCapLng;
    if (lat == null || lng == null) return;
    final uri = Uri.parse('https://www.google.com/maps?q=$lat,$lng');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Xóa tọa độ - server đã tự kiểm tra chỉ cho xóa cái CHÍNH MÌNH tạo, nút
  /// này chỉ hiện khi app cũng đoán trước là được phép (kh.nguoiCapNhatId ==
  /// _idNguoiDungHienTai), tránh hiện nút rồi bị từ chối gây khó chịu.
  Future<void> _xoaToaDo(KhachHangToaDo kh) async {
    final xacNhan = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Xóa tọa độ?'),
            content: Text(
              'Xóa tọa độ của "${kh.tenKhachHang}"? Không thể hoàn tác (vẫn xem lại được trong lịch sử nếu cần).',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Xóa', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
    );
    if (xacNhan != true) return;
    setState(() => _dangLuu.add(kh.soTb));
    final loi = await ToaDoService.xoaToaDo(kh.soTb);
    if (!mounted) return;
    setState(() => _dangLuu.remove(kh.soTb));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(loi == null ? '✅ Đã xóa tọa độ.' : '❌ $loi')),
    );
    if (loi == null) _taiDanhSach();
  }

  /// Gán CHUNG 1 tọa độ (lat, lng) cho toàn bộ Số TB đang được chọn - dùng
  /// khi 1 khách hàng có nhiều dịch vụ/tài khoản khác nhau nhưng thực tế
  /// chung 1 địa chỉ nhà - lấy GPS 1 lần rồi áp dụng hàng loạt.
  Future<void> _ganChungToaDo(double lat, double lng, String nguon) async {
    setState(() => _dangGanChung = true);
    var thanhCong = 0;
    final loi = <String>[];
    for (final soTb in _soTbDaChon) {
      final ketQua = await ToaDoService.luuToaDo(
        soTb: soTb,
        lat: lat,
        lng: lng,
        nguon: nguon,
      );
      if (ketQua == null) {
        thanhCong++;
      } else {
        loi.add(soTb);
      }
    }
    if (!mounted) return;
    setState(() {
      _dangGanChung = false;
      _cheDoChonNhieu = false;
      _soTbDaChon.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          loi.isEmpty
              ? '✅ Đã gán tọa độ cho $thanhCong tài khoản.'
              : '⚠️ Gán được $thanhCong, lỗi ${loi.length} tài khoản (${loi.join(", ")}).',
        ),
      ),
    );
    _taiDanhSach();
  }

  /// Hộp thoại chọn NGUỒN tọa độ để gán chung cho nhóm đã chọn - hoặc lấy
  /// GPS ngay lúc này (đứng tại nhà khách), hoặc sao chép lại tọa độ của 1
  /// khách KHÁC đã có sẵn tọa độ (VD 1 trong số các tài khoản của cùng hộ
  /// gia đình đã từng đo trước đó).
  Future<void> _hoiNguonToaDoChoNhom() async {
    if (_soTbDaChon.isEmpty) return;
    final chon = await showModalBottomSheet<String>(
      context: context,
      builder:
          (_) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: StudioIcon(
                    Icons.my_location,
                    color: Appearance.of(context).accent,
                  ),
                  title: const Text(
                    'Dùng vị trí hiện tại (đứng tại nhà khách)',
                  ),
                  onTap: () => Navigator.pop(context, 'gps'),
                ),
                ListTile(
                  leading: const StudioIcon(Icons.copy_all),
                  title: const Text('Sao chép từ 1 khách đã có tọa độ'),
                  onTap: () => Navigator.pop(context, 'sao_chep'),
                ),
              ],
            ),
          ),
    );
    if (chon == null || !mounted) return;

    if (chon == 'gps') {
      try {
        var quyen = await Geolocator.checkPermission();
        if (quyen == LocationPermission.denied)
          quyen = await Geolocator.requestPermission();
        if (quyen == LocationPermission.denied ||
            quyen == LocationPermission.deniedForever) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Chưa cấp quyền Vị trí cho app.')),
            );
          return;
        }
        final viTri = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        await _ganChungToaDo(viTri.latitude, viTri.longitude, 'gps_thuc_te');
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('❌ Không lấy được vị trí: $e')),
          );
      }
      return;
    }

    // sao_chep - chọn 1 khách nguồn trong số khách ĐÃ CÓ tọa độ
    final dsCoToaDo = _dsTatCa.where((k) => k.coToaDo).toList();
    if (dsCoToaDo.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa có khách nào trong danh sách có sẵn tọa độ để sao chép.',
            ),
          ),
        );
      return;
    }
    if (!mounted) return;
    final khNguon = await showDialog<KhachHangToaDo>(
      context: context,
      builder:
          (_) => SimpleDialog(
            title: const Text('Chọn khách để sao chép tọa độ'),
            children:
                dsCoToaDo
                    .map(
                      (kh) => SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, kh),
                        child: Text('${kh.tenKhachHang} (${kh.soTb})'),
                      ),
                    )
                    .toList(),
          ),
    );
    if (khNguon == null || khNguon.lat == null || khNguon.lng == null) return;
    await _ganChungToaDo(khNguon.lat!, khNguon.lng!, 'nhap_tay');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        title: Text(
          _cheDoChonNhieu
              ? 'Đã chọn ${_soTbDaChon.length} khách'
              : 'Thu thập tọa độ khách hàng',
        ),
        backgroundColor: Appearance.of(context).primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: StudioIcon(_cheDoChonNhieu ? Icons.close : Icons.checklist),
            tooltip:
                _cheDoChonNhieu
                    ? 'Thoát chế độ chọn nhiều'
                    : 'Chọn nhiều để gán chung tọa độ',
            onPressed:
                () => setState(() {
                  _cheDoChonNhieu = !_cheDoChonNhieu;
                  if (!_cheDoChonNhieu) _soTbDaChon.clear();
                }),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: _khungLoc(),
          ),
          if (_dangTai || _dangGanChung) const LinearProgressIndicator(),
          if (_choGui.isNotEmpty)
            MaterialBanner(
              content: Text('${_choGui.length} vị trí đang chờ gửi (lưu trên máy)'),
              actions: [TextButton(onPressed: _guiBu, child: const Text('Gửi ngay'))],
            ),
          Expanded(child: _danhSach()),
        ],
      ),
      floatingActionButton:
          (_cheDoChonNhieu && _soTbDaChon.isNotEmpty)
              ? FloatingActionButton.extended(
                backgroundColor: Appearance.of(context).primary,
                icon: const StudioIcon(Icons.push_pin),
                label: Text('Gán chung tọa độ cho ${_soTbDaChon.length} khách'),
                onPressed: _dangGanChung ? null : _hoiNguonToaDoChoNhom,
              )
              : null,
    );
  }

  Widget _khungLoc() {
    final scheme = Theme.of(context).colorScheme;
    final tong = _dsTatCa.length;
    final da = _dsTatCa.where((k) => k.coToaDo).length;
    InputDecoration khung(String nhan) => InputDecoration(
          labelText: nhan,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        );
    Widget chip(String ma, String ten) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Text(ten, style: const TextStyle(fontSize: 12)),
            selected: _loc == ma,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => setState(() => _loc = ma),
          ),
        );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                value: _kyIdDangChon,
                isExpanded: true,
                decoration: khung('Kỳ cước'),
                items: [for (final k in _dsKy) DropdownMenuItem(value: k.id, child: Text(k.tenKy, overflow: TextOverflow.ellipsis))],
                onChanged: (v) {
                  setState(() {
                    _kyIdDangChon = v;
                    _tvvDangChon = null;
                    _soTbDaChon.clear();
                  });
                  _taiDanhSach();
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _tvvDangChon,
                isExpanded: true,
                decoration: khung('CNKD'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('-- Tất cả --')),
                  for (final t in _dsTvv)
                    DropdownMenuItem(value: t.maTvv, child: Text(t.tenTvv.isEmpty ? t.maTvv : t.tenTvv, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) {
                  setState(() => _tvvDangChon = v);
                  _taiDanhSach();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _oTimKiem,
          decoration: InputDecoration(
            hintText: 'Tìm tên khách hàng, số thuê bao...',
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            prefixIcon: const StudioIcon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Xóa tìm kiếm',
              icon: const StudioIcon(Icons.clear),
              onPressed: () {
                _oTimKiem.clear();
                _taiDanhSach();
              },
            ),
          ),
          onChanged: (_) {
            _hen?.cancel();
            _hen = Timer(const Duration(milliseconds: 500), _taiDanhSach);
          },
          onSubmitted: (_) => _taiDanhSach(),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: tong == 0 ? 0 : da / tong,
                  minHeight: 8,
                  color: Colors.green.shade600,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              tong == 0 ? 'Chưa có dữ liệu' : 'Đã có $da/$tong (${(da * 100 / tong).floor()}%)',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              chip('chua', 'Chưa có (${_dsChua.length})'),
              chip('da', 'Đã có ($da)'),
              chip('tat_ca', 'Tất cả ($tong)'),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  avatar: _dangDinhVi
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.near_me_outlined, size: 16),
                  label: const Text('Gần tôi', style: TextStyle(fontSize: 12)),
                  selected: _viTriToi != null,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: _dangDinhVi ? null : (_) => _sapTheoKhoangCach(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _danhSach() {
    final ds = _hienThi;
    return RefreshIndicator(
      onRefresh: () async {
        await _guiBu();
        await _taiDanhSach();
      },
      child: ds.isEmpty && !_dangTai
          ? ListView(children: const [
              SizedBox(height: 80),
              Center(child: Text('Không có khách hàng nào khớp bộ lọc.')),
            ])
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 84),
              itemCount: ds.length,
              itemBuilder: (_, i) {
                final kh = ds[i];
                final kc = _khoangCach(kh);
                final cuaToi = kh.coToaDo && _idNguoiDungHienTai > 0 && kh.nguoiCapNhatId == _idNguoiDungHienTai;
                return ToaDoCard(
                  key: ValueKey(kh.soTb),
                  customer: kh,
                  busy: _dangLuu.contains(kh.soTb),
                  distance: kc?.$1,
                  approximate: kc?.$2 ?? false,
                  waiting: _choGui.any((m) => m.soTb == kh.soTb),
                  selecting: _cheDoChonNhieu,
                  selected: _soTbDaChon.contains(kh.soTb),
                  onSelected: (v) => setState(() => v ? _soTbDaChon.add(kh.soTb) : _soTbDaChon.remove(kh.soTb)),
                  onCapture: () => _layGpsVaLuu(kh),
                  onPick: () => _chamTrenBanDo(kh),
                  onDirections: kh.coToaDo || (kh.hopCapLat != null && kh.hopCapLng != null)
                      ? () => _moChiDuong(kh)
                      : null,
                  onDelete: cuaToi ? () => _xoaToaDo(kh) : null,
                );
              },
            ),
    );
  }
}
