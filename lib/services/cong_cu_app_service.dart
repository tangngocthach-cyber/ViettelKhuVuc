import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

/// v3.1 – Các công cụ xử lý File thành APP ĐỘC LẬP trong mục Tiện ích.
///
/// Nguồn danh sách DUY NHẤT nằm trên website (api/cong-cu/ds-app.php, đọc từ vh_app_ds()):
/// website thêm/sửa/bỏ công cụ thì app tự cập nhật theo – nâng cấp 1 lần, Web và App cùng lên.
/// App luôn có sẵn danh sách mặc định (dùng được khi chưa có mạng lần đầu) và lưu bản mới nhất vào máy.
class CongCuApp {
  final String ma;
  final String ten;
  final String moTa;
  final String url;
  const CongCuApp({required this.ma, required this.ten, required this.moTa, required this.url});

  IconData get icon => _icon[ma] ?? Icons.apps_rounded;
  List<Color> get mau => _mau[ma] ?? const [Color(0xFF94A3B8), Color(0xFF475569)];
  String? get nhan => const {'slide': 'AI', 'pdf': 'AI', 'scan': 'AI', 'xoa-logo': 'AI'}[ma];

  static const Map<String, IconData> _icon = {
    'slide': Icons.slideshow_rounded,
    'pdf': Icons.picture_as_pdf_rounded,
    'scan': Icons.document_scanner_rounded,
    'xoa-logo': Icons.auto_fix_high_rounded,
    'chinh-anh': Icons.photo_filter_rounded,
    'chuyen-doi': Icons.swap_horiz_rounded,
    'nen-pdf': Icons.compress_rounded,
    'phong': Icons.font_download_rounded,
    'so-chu': Icons.spellcheck_rounded,
  };
  static const Map<String, List<Color>> _mau = {
    'slide': [Color(0xFFFFCB45), Color(0xFFF7B52C)],
    'pdf': [Color(0xFFF2545B), Color(0xFFDC3540)],
    'scan': [Color(0xFF3FD1B8), Color(0xFF22B8A0)],
    'xoa-logo': [Color(0xFFA48BF5), Color(0xFF8569E8)],
    'chinh-anh': [Color(0xFFFF7A66), Color(0xFFF2584A)],
    'chuyen-doi': [Color(0xFF5CC8F2), Color(0xFF3AB0E6)],
    'nen-pdf': [Color(0xFF7FD9A2), Color(0xFF5CC688)],
    'phong': [Color(0xFF3B4E63), Color(0xFF2D3E50)],
    'so-chu': [Color(0xFFFF7A66), Color(0xFFF2584A)],
  };

  factory CongCuApp.fromJson(Map<String, dynamic> j) => CongCuApp(
        ma: '${j['ma']}',
        ten: '${j['ten']}',
        moTa: '${j['mo_ta'] ?? ''}',
        url: '${j['url']}',
      );
  Map<String, dynamic> toJson() => {'ma': ma, 'ten': ten, 'mo_ta': moTa, 'url': url};

  /// URL mở trong app: chế độ nhúng (ẩn thanh web) + theo giao diện sáng/tối đang dùng
  String urlMo(bool toi) => '$url${url.contains('?') ? '&' : '?'}giao_dien=${toi ? 'toi' : 'sang'}';
}

class CongCuAppService {
  static const _khoa = 'cong_cu_app_ds_v1';
  static const _khoaDaThay = 'cong_cu_app_da_thay_v1'; // v1.3.3: mã công cụ website đã từng gửi về

  /// v1.3.3: công cụ mới có sẵn trong app (vd "Số thành chữ PRO") vẫn hiện dù website chưa cập nhật danh sách.
  /// Công cụ website đã từng gửi mà nay bỏ đi (Admin tắt) thì tôn trọng, không tự thêm lại.
  static List<CongCuApp> _bu(List<CongCuApp> ds, Set<String> daThay) {
    final co = ds.map((e) => e.ma).toSet();
    return [...ds, ...macDinh.where((m) => !co.contains(m.ma) && !daThay.contains(m.ma))];
  }
  static const List<CongCuApp> macDinh = [
    CongCuApp(ma: 'slide', ten: 'AI Slide Studio', moTa: 'Bài trình chiếu, thuyết minh', url: '${AppConfig.baseUrl}/cong-cu-slide.php?app=1'),
    CongCuApp(ma: 'pdf', ten: 'AI PDF Studio', moTa: 'Sửa văn bản, ký, OCR', url: '${AppConfig.baseUrl}/cong-cu-pdf.php?app=1'),
    CongCuApp(ma: 'scan', ten: 'AI Scan Studio', moTa: 'Quét tài liệu bằng camera', url: '${AppConfig.baseUrl}/cong-cu-scan.php?app=1'),
    CongCuApp(ma: 'xoa-logo', ten: 'Xóa logo ảnh & video', moTa: 'Xóa chữ, logo, watermark', url: '${AppConfig.baseUrl}/cong-cu-xoa-logo.php?app=1'),
    CongCuApp(ma: 'chinh-anh', ten: 'Chỉnh ảnh hàng loạt', moTa: 'Cắt, đổi cỡ, nén, đóng dấu', url: '${AppConfig.baseUrl}/cong-cu-chinh-anh.php?app=1'),
    CongCuApp(ma: 'chuyen-doi', ten: 'Chuyển đổi định dạng', moTa: 'Ảnh, PDF, Word, Excel', url: '${AppConfig.baseUrl}/cong-cu-chuyen-doi.php?app=1'),
    CongCuApp(ma: 'nen-pdf', ten: 'Nén PDF', moTa: 'Giảm dung lượng PDF', url: '${AppConfig.baseUrl}/cong-cu-nen-pdf.php?app=1'),
    CongCuApp(ma: 'phong', ten: 'Kho phông chữ', moTa: 'Phông Việt, đổi mã VNI/TCVN3', url: '${AppConfig.baseUrl}/cong-cu-phong.php?app=1'),
    CongCuApp(ma: 'so-chu', ten: 'Số thành chữ PRO', moTa: 'Đọc số, tiền tệ, Excel, Word, PDF', url: '${AppConfig.baseUrl}/cong-cu-so-thanh-chu.php?app=1'),
  ];

  /// Danh sách đã lưu trên máy (hoặc mặc định) – trả ngay, không chờ mạng
  static Future<List<CongCuApp>> docDaLuu() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_khoa);
      if (s == null) return macDinh;
      final ds = (jsonDecode(s) as List).map((e) => CongCuApp.fromJson(Map<String, dynamic>.from(e))).where(_hopLe).toList();
      return ds.isEmpty ? macDinh : _bu(ds, (p.getStringList(_khoaDaThay) ?? const <String>[]).toSet());
    } catch (_) {
      return macDinh;
    }
  }

  /// Lấy danh sách mới nhất từ website; null nếu lỗi mạng (giữ danh sách cũ)
  static Future<List<CongCuApp>?> dongBo() async {
    try {
      final res = await http.get(Uri.parse('${AppConfig.baseUrl}/api/cong-cu/ds-app.php')).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data['success'] != true || data['app'] is! List) return null;
      final ds = (data['app'] as List).map((e) => CongCuApp.fromJson(Map<String, dynamic>.from(e))).where(_hopLe).toList();
      if (ds.isEmpty) return null;
      final p = await SharedPreferences.getInstance();
      await p.setString(_khoa, jsonEncode(ds.map((e) => e.toJson()).toList()));
      final daThay = {...(p.getStringList(_khoaDaThay) ?? const <String>[]), ...ds.map((e) => e.ma)};
      await p.setStringList(_khoaDaThay, daThay.toList());
      return _bu(ds, daThay);
    } catch (_) {
      return null;
    }
  }

  /// Chỉ nhận đường dẫn https thuộc đúng website hệ thống
  static bool _hopLe(CongCuApp a) {
    final u = Uri.tryParse(a.url);
    final goc = Uri.parse(AppConfig.baseUrl);
    return u != null && u.scheme == 'https' && u.host == goc.host && a.ten.isNotEmpty;
  }
}
