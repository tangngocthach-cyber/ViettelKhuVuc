/// Ghi chú cá nhân lưu trên thiết bị. Các trường mới đều có giá trị mặc định
/// để đọc được sổ và các bản sao lưu từ 1.4.1.
class GhiChuTuDo {
  final int id;
  final String tieuDe, noiDung;
  final String? duongDanVeTay, duongDanGhiAm;
  final int? giayGhiAm;
  final DateTime ngayTao, ngayCapNhat;
  final bool ghim, daXoa;
  final String? ngayLich;

  const GhiChuTuDo({
    required this.id,
    this.tieuDe = '',
    this.noiDung = '',
    this.duongDanVeTay,
    this.duongDanGhiAm,
    this.giayGhiAm,
    required this.ngayTao,
    required this.ngayCapNhat,
    this.ghim = false,
    this.daXoa = false,
    this.ngayLich,
  });

  bool get coVeTay => duongDanVeTay != null;
  bool get coGhiAm => duongDanGhiAm != null;
  bool get rong => tieuDe.trim().isEmpty && noiDung.trim().isEmpty && !coVeTay && !coGhiAm;

  String get tieuDeHienThi {
    if (tieuDe.trim().isNotEmpty) return tieuDe.trim();
    if (noiDung.trim().isNotEmpty) return noiDung.trim().split('\n').first.trim();
    return coGhiAm ? 'Bản ghi âm' : coVeTay ? 'Bản vẽ tay' : 'Chưa đặt tên';
  }

  static String ngay(DateTime d) => d.toIso8601String().split('T').first;
  static String boDau(String s) {
    const groups = {
      'a': 'áàảãạăắằẳẵặâấầẩẫậ',
      'e': 'éèẻẽẹêếềểễệ',
      'i': 'íìỉĩị',
      'o': 'óòỏõọôốồổỗộơớờởỡợ',
      'u': 'úùủũụưứừửữự',
      'y': 'ýỳỷỹỵ',
      'd': 'đ',
    };
    var value = s.trim().toLowerCase().replaceAll(RegExp(r'[\u0300-\u036f]'), '');
    groups.forEach((key, chars) {
      value = value.replaceAll(RegExp('[$chars]'), key);
    });
    return value;
  }

  factory GhiChuTuDo.fromJson(Map<String, dynamic> j) {
    final day = j['ngay_lich'] as String?;
    if (day != null && (DateTime.tryParse(day) == null || DateTime.parse(day).year < 1900 || DateTime.parse(day).year > 2100 || ngay(DateTime.parse(day)) != day)) {
      throw const FormatException('Ngày gắn ghi chú không hợp lệ');
    }
    return GhiChuTuDo(
      id: j['id'] as int,
      tieuDe: j['tieu_de'] ?? '',
      noiDung: j['noi_dung'] ?? '',
      duongDanVeTay: j['duong_dan_ve_tay'],
      duongDanGhiAm: j['duong_dan_ghi_am'],
      giayGhiAm: j['giay_ghi_am'],
      ngayTao: DateTime.parse(j['ngay_tao']),
      ngayCapNhat: DateTime.parse(j['ngay_cap_nhat']),
      ghim: j['ghim'] ?? false,
      daXoa: j['da_xoa'] ?? false,
      ngayLich: day,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'tieu_de': tieuDe,
    'noi_dung': noiDung,
    'duong_dan_ve_tay': duongDanVeTay,
    'duong_dan_ghi_am': duongDanGhiAm,
    'giay_ghi_am': giayGhiAm,
    'ngay_tao': ngayTao.toIso8601String(),
    'ngay_cap_nhat': ngayCapNhat.toIso8601String(),
    'ghim': ghim,
    'da_xoa': daXoa,
    'ngay_lich': ngayLich,
  };

  GhiChuTuDo trangThai({bool? ghim, bool? daXoa}) => GhiChuTuDo.fromJson({
    ...toJson(),
    if (ghim != null) 'ghim': ghim,
    if (daXoa != null) 'da_xoa': daXoa,
    'ngay_cap_nhat': DateTime.now().toIso8601String(),
  });
}
