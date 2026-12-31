/// 1 ảnh của tủ.
class AnhTu {
  const AnhTu({required this.ma, required this.rieng, required this.url});
  final String ma; // rỗng: máy chủ chưa hỗ trợ nhiều ảnh, không xoá riêng được
  final bool rieng; // ảnh riêng tư, phải xem qua máy chủ kèm đăng nhập
  final String url;

  static List<AnhTu> doc(dynamic ds) => [
        for (final a in (ds as List? ?? const []))
          if (a is Map)
            AnhTu(
              ma: '${a['ma'] ?? ''}',
              rieng: a['rieng'] == true,
              url: '${a['url'] ?? ''}',
            ),
      ];
}

/// 1 đề xuất Chấm tủ - dữ liệu đồng bộ với server (khác Sổ ghi chú lưu local).
class ChamTu {
  final int id;
  final String loaiTu; // 'tu_cung' | 'tu_8'
  final double latitude;
  final double longitude;
  final String diaChi;
  final String anhUrl;
  final String ghiChu;
  final String? maTuGoc; // Chỉ có ý nghĩa với Tủ 8 - mã tủ cứng gốc đấu nối tới
  final String trangThai; // 'cho_duyet' | 'da_duyet' | 'tu_choi'
  final String? lyDoTuChoi;
  final int customerId;
  final String tenNguoiTao;
  final String thietBi;
  final DateTime ngayTao;
  final List<AnhTu>? anhDs;

  /// Ảnh của tủ, ảnh đại diện đứng đầu.
  List<AnhTu> get dsAnh =>
      anhDs ??
      (anhUrl.trim().isEmpty
          ? const []
          : [AnhTu(ma: '', rieng: false, url: anhUrl)]);

  ChamTu({
    required this.id,
    required this.loaiTu,
    required this.latitude,
    required this.longitude,
    required this.diaChi,
    required this.anhUrl,
    required this.ghiChu,
    this.maTuGoc,
    required this.trangThai,
    this.lyDoTuChoi,
    required this.customerId,
    required this.tenNguoiTao,
    required this.thietBi,
    required this.ngayTao,
    this.anhDs,
  });

  factory ChamTu.fromJson(Map<String, dynamic> j) => ChamTu(
        id: int.parse('${j['id']}'),
        loaiTu: j['loai_tu'] ?? '',
        latitude: double.tryParse('${j['latitude']}') ?? 0,
        longitude: double.tryParse('${j['longitude']}') ?? 0,
        diaChi: j['dia_chi'] ?? '',
        anhUrl: j['anh_url'] ?? '',
        ghiChu: j['ghi_chu'] ?? '',
        maTuGoc: j['ma_tu_goc'],
        trangThai: j['trang_thai'] ?? 'cho_duyet',
        lyDoTuChoi: j['ly_do_tu_choi'],
        customerId: int.parse('${j['customer_id']}'),
        tenNguoiTao: j['ten_nguoi_tao'] ?? '',
        thietBi: j['thiet_bi'] ?? '',
        ngayTao: DateTime.tryParse(j['ngay_tao'] ?? '') ?? DateTime.now(),
        anhDs: j['anh_ds'] is List ? AnhTu.doc(j['anh_ds']) : null,
      );

  String get linkGoogleMaps => 'https://maps.google.com/?q=$latitude,$longitude';
}

class LoaiTu {
  static const tuCung = 'tu_cung';
  static const tu8 = 'tu_8';

  static String ten(String ma) => ma == tuCung ? 'Tủ cứng' : 'Tủ 8 (Tủ MR)';

  /// Màu riêng biệt cho từng loại - dùng cả trên danh sách lẫn marker bản đồ
  static int mauHex(String ma) => ma == tuCung ? 0xFF1976D2 : 0xFFEF6C00;
}

class TrangThaiChamTu {
  static const choDuyet = 'cho_duyet';
  static const daDuyet = 'da_duyet';
  static const tuChoi = 'tu_choi';

  static String ten(String ma) {
    switch (ma) {
      case daDuyet:
        return 'Đã duyệt';
      case tuChoi:
        return 'Từ chối';
      default:
        return 'Chờ duyệt';
    }
  }

  static int mauHex(String ma) {
    switch (ma) {
      case daDuyet:
        return 0xFF43A047;
      case tuChoi:
        return 0xFFE53935;
      default:
        return 0xFFFB8C00;
    }
  }
}
