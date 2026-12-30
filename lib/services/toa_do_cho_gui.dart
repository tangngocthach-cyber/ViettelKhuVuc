import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Vị trí đã đo nhưng chưa gửi được vì mất mạng. Lưu trong vùng riêng của App,
/// gắn với tài khoản đã đo để tài khoản khác không gửi hộ.
class ToaDoCho {
  ToaDoCho({
    required this.soTb,
    required this.ten,
    required this.lat,
    required this.lng,
    required this.nguon,
    required this.nguoi,
  });

  final String soTb;
  final String ten;
  final double lat;
  final double lng;
  final String nguon;
  final int nguoi;

  Map<String, dynamic> toJson() =>
      {'so_tb': soTb, 'ten': ten, 'lat': lat, 'lng': lng, 'nguon': nguon, 'nguoi': nguoi};

  static ToaDoCho? fromJson(dynamic j) {
    if (j is! Map) return null;
    final lat = j['lat'], lng = j['lng'];
    if (j['so_tb'] is! String || lat is! num || lng is! num) return null;
    return ToaDoCho(
      soTb: j['so_tb'] as String,
      ten: '${j['ten'] ?? ''}',
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      nguon: '${j['nguon'] ?? 'gps_thuc_te'}',
      nguoi: j['nguoi'] is int ? j['nguoi'] as int : 0,
    );
  }
}

class ToaDoChoGui {
  static const _khoa = 'toa_do_cho_gui_v1';

  static Future<List<ToaDoCho>> doc() async {
    final raw = (await SharedPreferences.getInstance()).getString(_khoa);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map(ToaDoCho.fromJson).whereType<ToaDoCho>().toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _ghi(List<ToaDoCho> ds) async {
    final p = await SharedPreferences.getInstance();
    if (ds.isEmpty) {
      await p.remove(_khoa);
    } else {
      await p.setString(_khoa, jsonEncode([for (final m in ds) m.toJson()]));
    }
  }

  /// Một số thuê bao chỉ giữ lần đo mới nhất.
  static Future<void> them(ToaDoCho moi) async {
    final ds = await doc()
      ..removeWhere((m) => m.soTb == moi.soTb && m.nguoi == moi.nguoi)
      ..add(moi);
    await _ghi(ds);
  }

  static Future<void> bo(ToaDoCho cu) async {
    final ds = await doc()
      ..removeWhere((m) => m.soTb == cu.soTb && m.nguoi == cu.nguoi);
    await _ghi(ds);
  }

  /// Lỗi mạng hoặc máy chủ trả trang lỗi thì giữ lại để gửi sau.
  static bool nenGiuLai(String? loi) => loi != null && loi.startsWith('Lỗi kết nối');
}
