import 'dart:convert';

/// Đọc số nguyên AN TOÀN từ JSON - PHP đôi khi trả id dạng chuỗi số (VD "5")
/// thay vì số nguyên thật (5) tùy cấu hình DB/driver, ép kiểu thẳng `j['id']`
/// sẽ CRASH ngay khi gặp trường hợp đó - hàm này chấp nhận cả 2 dạng.
int _docInt(dynamic giaTri, {int macDinh = 0}) {
  if (giaTri is int) return giaTri;
  if (giaTri is num && giaTri.isFinite) return giaTri.toInt();
  return int.tryParse('$giaTri') ?? macDinh;
}

class ChatConversation {
  final int id;
  final String ten;
  final String loai;
  final String? anhDaiDien;
  final String? lastMessagePreview;
  final String? lastMessageSender;
  final DateTime? lastMessageTime;
  final int soTinChuaDoc;
  final int soThanhVien;
  // v3: OA Vĩnh Hưng / Trợ lý @Chat / Hộp thư OA
  final String? dacBiet; // 'oa' | 'tro_ly' | null
  final bool ghim; // ghim đầu danh sách (OA, Trợ lý)
  final int? khachId; // hộp thư OA: id khách hàng
  final String? trangThai; // hộp thư OA: mo | cho_nv | da_tra_loi | xong
  final int? oaHotroId; // dòng OA: id hộp thư "Nhắn tin" của chính mình
  final int soTinChuaDocHotro;
  final bool tatBao; // tôi đã tắt thông báo cuộc này
  final int? lastMessageId;
  final int? xoaToi; // tôi đã xoá đoạn chat tới tin này (null: chưa xoá)

  ChatConversation({
    required this.id,
    required this.ten,
    required this.loai,
    this.anhDaiDien,
    this.lastMessagePreview,
    this.lastMessageSender,
    this.lastMessageTime,
    required this.soTinChuaDoc,
    required this.soThanhVien,
    this.dacBiet,
    this.ghim = false,
    this.khachId,
    this.trangThai,
    this.oaHotroId,
    this.soTinChuaDocHotro = 0,
    this.tatBao = false,
    this.lastMessageId,
    this.xoaToi,
  });

  /// Đã xoá ở phía mình và chưa có tin nào mới hơn: không hiện trong danh sách.
  bool get daXoa => xoaToi != null && (lastMessageId ?? 0) <= xoaToi!;

  bool get laCloud => dacBiet == 'cloud';
  bool get laOa => loai == 'oa' || dacBiet == 'oa';
  bool get laTroLy => loai == 'tro_ly' || dacBiet == 'tro_ly';
  bool get laHopThuOa => loai == 'oa_hotro';

  factory ChatConversation.fromJson(Map<String, dynamic> j) => ChatConversation(
    id: _docInt(j['id']),
    ten: j['ten'] ?? '',
    loai: j['loai'] ?? 'nhom',
    anhDaiDien: j['anh_dai_dien'],
    lastMessagePreview: j['last_message_preview'],
    lastMessageSender: j['last_message_sender'],
    lastMessageTime: j['last_message_time'] != null
        ? DateTime.tryParse(j['last_message_time'])
        : null,
    soTinChuaDoc: _docInt(j['so_tin_chua_doc']),
    soThanhVien: _docInt(j['so_thanh_vien']),
    dacBiet: j['dac_biet']?.toString(),
    ghim: j['ghim'] == true,
    khachId: j['khach_id'] == null ? null : _docInt(j['khach_id']),
    trangThai: j['trang_thai']?.toString(),
    oaHotroId: j['oa_hotro_id'] == null ? null : _docInt(j['oa_hotro_id']),
    soTinChuaDocHotro: _docInt(j['so_tin_chua_doc_hotro']),
    tatBao: j['tat_bao'] == true,
    lastMessageId: j['last_message_id'] == null
        ? null
        : _docInt(j['last_message_id']),
    xoaToi: j['xoa_toi'] == null ? null : _docInt(j['xoa_toi']),
  );
}

/// Tóm tắt tin nhắn được trích dẫn (hiển thị khung nhỏ phía trên bong bóng)
class ReplyPreview {
  final int id;
  final String senderName;
  final String noiDung;
  ReplyPreview({
    required this.id,
    required this.senderName,
    required this.noiDung,
  });

  factory ReplyPreview.fromJson(Map<String, dynamic> j) => ReplyPreview(
    id: _docInt(j['id']),
    senderName: j['sender_name'] ?? '',
    noiDung: j['noi_dung'] ?? '',
  );
}

/// 5 loại reaction hỗ trợ - đồng bộ ĐÚNG với danh sách phía backend (like.php)
class ChatReactions {
  static const Map<String, String> emojiTheoLoai = {
    'thich': '👍',
    'yeu': '❤️',
    'haha': '😆',
    'wow': '😮',
    'buon': '😢',
  };
}

/// Đọc "reactions" AN TOÀN từ JSON - server có thể trả về {} (object, có
/// reaction) HOẶC [] (mảng rỗng, do PHP json_encode mảng rỗng luôn ra dạng
/// mảng) - hàm này chấp nhận cả 2 trường hợp, KHÔNG BAO GIỜ crash app dù
/// server có lỡ trả sai định dạng.
Map<String, int> _docReactions(dynamic giaTri) {
  if (giaTri is Map)
    return {for (final e in giaTri.entries) e.key.toString(): _docInt(e.value)};
  return {};
}

bool _flag(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';

dynamic _unpackPoll(dynamic raw) {
  if (raw is! String) return raw;
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

class PollOption {
  final int id;
  final String noiDung;
  int soPhieu;
  bool toiDaChon;
  PollOption({
    required this.id,
    required this.noiDung,
    required this.soPhieu,
    required this.toiDaChon,
  });

  factory PollOption.fromJson(Map<String, dynamic> j) => PollOption(
    id: _docInt(j['id'] ?? j['option_id']),
    noiDung: j['noi_dung'] is String ? (j['noi_dung'] as String).trim() : '',
    soPhieu: _docInt(j['so_phieu']) < 0 ? 0 : _docInt(j['so_phieu']),
    toiDaChon: _flag(j['toi_da_chon']),
  );

  static List<PollOption> readList(dynamic raw) {
    final value = _unpackPoll(raw);
    final items = value is Map ? value.values : value;
    if (items is! Iterable) return [];
    final ids = <int>{};
    final result = <PollOption>[];
    for (final e in items) {
      if (e is! Map) continue;
      final item = PollOption.fromJson({
        for (final key in e.keys)
          if (key is String) key: e[key],
      });
      if (item.id > 0 && item.noiDung.isNotEmpty && ids.add(item.id))
        result.add(item);
    }
    return result;
  }
}

class PollData {
  final int pollId;
  final String cauHoi;
  final bool choPhepChonNhieu;
  final bool daKetThuc;
  List<PollOption> options;
  PollData({
    required this.pollId,
    required this.cauHoi,
    required this.choPhepChonNhieu,
    required this.daKetThuc,
    required this.options,
  });

  int get tongLuotBinhChon => options.fold(0, (a, o) => a + o.soPhieu);

  factory PollData.fromJson(Map<String, dynamic> j) => PollData(
    pollId: _docInt(j['poll_id']),
    cauHoi: j['cau_hoi']?.toString().trim() ?? '',
    choPhepChonNhieu: _flag(j['cho_phep_chon_nhieu']),
    daKetThuc: _flag(j['da_ket_thuc']),
    options: PollOption.readList(j['options']),
  );

  bool get ready => options.length >= 2;
  static PollData? fromMessage(Map<String, dynamic> j) {
    final raw = _unpackPoll(j['poll']);
    if (raw is! Map) return null;
    return PollData.fromJson({
      for (final key in raw.keys)
        if (key is String) key: raw[key],
    });
  }
}

class ReminderData {
  final String tieuDe;
  final String? moTa;
  final DateTime thoiGianNhac;
  ReminderData({required this.tieuDe, this.moTa, required this.thoiGianNhac});

  factory ReminderData.fromJson(Map<String, dynamic> j) => ReminderData(
    tieuDe: j['tieu_de'] ?? '',
    moTa: j['mo_ta'],
    thoiGianNhac:
        DateTime.tryParse(j['thoi_gian_nhac'] ?? '') ?? DateTime.now(),
  );
}

class ChatMessage {
  final int id;
  final int conversationId;
  final int senderId;
  final String? clientMessageId;
  final String senderName;
  final String loai; // text | image | file | voice
  final String? noiDung;
  final String? fileUrl;
  final String? fileTenGoc;
  final int? fileSize;
  final DateTime createdAt;
  final bool daThuHoi;
  final ReplyPreview? replyTo;
  final int?
  coChu; // cỡ chữ tùy chỉnh (tính năng giữ nút Gửi để phóng to/thu nhỏ)
  final double? lat;
  final double? lng;
  final int? durationGiay; // thời lượng (giây) cho tin nhắn thoại
  final ReminderData? reminder;
  PollData? poll;
  bool isPinned;
  Map<String, int> reactions; // {'thich': 2, 'yeu': 1}
  String? reactionCuaToi; // loại reaction của CHÍNH MÌNH, null nếu chưa bấm
  // v3: tin của Trợ lý @Chat / OA và thẻ dữ liệu kèm theo (tin tức, việc, nhắc hẹn…)
  final bool laAi;
  final Map<String, dynamic>? meta;
  final String? senderHeThong; // 'ai' | 'oa' | null
  final String? senderAvatar; // v3.1: URL ảnh đại diện người gửi (đồng bộ Web)

  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.clientMessageId,
    required this.senderName,
    required this.loai,
    this.noiDung,
    this.fileUrl,
    this.fileTenGoc,
    this.fileSize,
    required this.createdAt,
    this.daThuHoi = false,
    this.replyTo,
    this.coChu,
    this.lat,
    this.lng,
    this.durationGiay,
    this.reminder,
    this.poll,
    this.isPinned = false,
    Map<String, int>? reactions,
    this.reactionCuaToi,
    this.laAi = false,
    this.meta,
    this.senderHeThong,
    this.senderAvatar,
  }) : reactions = reactions ?? {};

  /// Loại thẻ: 'tin' (bài OA), 'viec', 'viec_cap_nhat', 'nhac', 'tu_choi', 'nv_oa', 'ai_oa', 'chao_oa', 'ai'…
  String? get theMeta => meta?['the']?.toString();
  bool get laTuOa => senderHeThong == 'oa';
  bool get laTuTroLy =>
      (laAi || senderHeThong == 'ai') && senderHeThong != 'oa';

  /// Tin của CHÍNH MÌNH? Nhân viên trả lời khách dưới tên OA vẫn tính là của mình.
  bool laCuaNguoi(String? userId) {
    if (userId == null) return false;
    if (theMeta == 'nv_oa') return '${meta?['nv_id']}' == userId;
    return '$senderId' == userId && !laAi;
  }

  /// Danh sách nguồn trợ lý đã dùng (dạng "Tiêu đề – url")
  List<String> get nguonAi => (meta?['nguon'] is List)
      ? List<String>.from((meta!['nguon'] as List).map((e) => '$e'))
      : const <String>[];

  /// Tổng số reaction (mọi loại cộng lại) - dùng để hiện số bên bong bóng
  int get tongSoReaction => reactions.values.fold(0, (a, b) => a + b);

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: _docInt(j['id']),
    conversationId: _docInt(j['conversation_id']),
    senderId: _docInt(j['sender_id']),
    clientMessageId: j['client_message_id']?.toString(),
    senderName: j['sender_name'] ?? '',
    senderAvatar:
        (j['sender_avatar'] is String &&
            (j['sender_avatar'] as String).startsWith('http'))
        ? j['sender_avatar']
        : null,
    loai: j['loai'] ?? 'text',
    noiDung: j['noi_dung'],
    fileUrl: j['file_url'],
    fileTenGoc: j['file_ten_goc'],
    fileSize: j['file_size'] == null ? null : _docInt(j['file_size']),
    createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
    daThuHoi: j['deleted_at'] != null,
    replyTo: j['reply_to'] != null
        ? ReplyPreview.fromJson(j['reply_to'])
        : null,
    coChu: j['co_chu'] == null ? null : _docInt(j['co_chu']),
    lat: j['lat'] != null ? double.tryParse('${j['lat']}') : null,
    lng: j['lng'] != null ? double.tryParse('${j['lng']}') : null,
    durationGiay: j['duration_giay'] == null
        ? null
        : _docInt(j['duration_giay']),
    reminder: j['reminder'] != null
        ? ReminderData.fromJson(j['reminder'])
        : null,
    poll: PollData.fromMessage(j),
    isPinned: _flag(j['is_pinned']),
    reactions: _docReactions(j['reactions']),
    reactionCuaToi: j['reaction_cua_toi'],
    laAi: j['la_ai'] == true || j['la_ai'] == 1 || j['la_ai'] == '1',
    meta: j['meta'] is Map ? Map<String, dynamic>.from(j['meta'] as Map) : null,
    senderHeThong: j['sender_he_thong']?.toString(),
  );
}

/// 1 thành viên trong nhóm chat, kèm vai trò (Trưởng nhóm/Phó nhóm/Thành viên).
class ChatGroupMember {
  final int customerId;
  final String name;
  final String email;
  final String vaiTro; // 'truong_nhom' | 'pho_nhom' | 'thanh_vien'
  final DateTime joinedAt;
  final bool dangOnline;
  final String? avatarUrl;

  ChatGroupMember({
    required this.customerId,
    required this.name,
    required this.email,
    required this.vaiTro,
    required this.joinedAt,
    this.dangOnline = false,
    this.avatarUrl,
  });

  bool get laTruongNhom => vaiTro == 'truong_nhom';
  bool get laPhoNhom => vaiTro == 'pho_nhom';

  String get tenVaiTro {
    switch (vaiTro) {
      case 'truong_nhom':
        return 'Trưởng nhóm';
      case 'pho_nhom':
        return 'Phó nhóm';
      default:
        return 'Thành viên';
    }
  }

  factory ChatGroupMember.fromJson(Map<String, dynamic> j) => ChatGroupMember(
    customerId: _docInt(j['customer_id']),
    name: j['name'] ?? '',
    email: j['email'] ?? '',
    vaiTro: j['vai_tro'] ?? 'thanh_vien',
    joinedAt: DateTime.tryParse(j['joined_at'] ?? '') ?? DateTime.now(),
    dangOnline:
        j['dang_online'] == true ||
        j['dang_online'] == 1 ||
        j['dang_online'] == '1',
    avatarUrl: _docChuoiNull(j['avatar_url']),
  );
}

/// 1 liên hệ (nhân viên) - dùng cho màn chọn thành viên khi tạo/thêm vào nhóm.
class ChatLienHe {
  final int id;
  final String name;
  final String email;
  final String? avatarUrl;
  ChatLienHe({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
  });

  factory ChatLienHe.fromJson(Map<String, dynamic> j) => ChatLienHe(
    id: _docInt(j['id']),
    name: j['name'] ?? '',
    email: j['email'] ?? '',
    avatarUrl: _docChuoiNull(j['avatar_url']),
  );
}

/// Một người trong danh sách bạn bè / lời mời / kết quả tìm. Máy chủ không trả
/// email hay số điện thoại của người khác.
class NguoiBan {
  final int id;
  final String name;
  final String? avatarUrl;
  /// 'ban' | 'da_gui' | 'cho_toi_duyet' | 'la'
  String quanHe;
  NguoiBan({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.quanHe = 'la',
  });
  factory NguoiBan.fromJson(Map<String, dynamic> j, [String macDinh = 'la']) =>
      NguoiBan(
        id: _docInt(j['id']),
        name: _docChuoi(j['name']),
        avatarUrl: _docChuoiNull(j['avatar_url']),
        quanHe: _docChuoiNull(j['quan_he']) ?? macDinh,
      );
}

class DanhBa {
  final List<NguoiBan> ban, den, di;
  const DanhBa({this.ban = const [], this.den = const [], this.di = const []});
  String quanHeVoi(int id) => ban.any((n) => n.id == id)
      ? 'ban'
      : den.any((n) => n.id == id)
      ? 'cho_toi_duyet'
      : di.any((n) => n.id == id)
      ? 'da_gui'
      : 'la';
}

/// Tuỳ chọn của một cuộc trò chuyện: tắt thông báo, mô tả và mã mời nhóm.
class TuyChonCuoc {
  final bool tatBao, quanLy, choThamGia;
  final String moTa;
  final String? ma;
  const TuyChonCuoc({
    this.tatBao = false,
    this.quanLy = false,
    this.choThamGia = false,
    this.moTa = '',
    this.ma,
  });
  factory TuyChonCuoc.fromJson(Map<String, dynamic> j) => TuyChonCuoc(
    tatBao: j['tat_bao'] == true,
    quanLy: j['quan_ly'] == true,
    choThamGia: j['cho_tham_gia'] == true,
    moTa: _docChuoi(j['mo_ta']),
    ma: _docChuoiNull(j['ma']),
  );
}

// ============================================================ v3: OA Vĩnh Hưng, Việc, Hộp thư OA

String _docChuoi(dynamic v) => v == null ? '' : '$v';
String? _docChuoiNull(dynamic v) {
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

DateTime? _docNgay(dynamic v) =>
    v == null ? null : DateTime.tryParse('$v'.replaceFirst(' ', 'T'));

/// Hồ sơ OA (Official Account) Viettel Vĩnh Hưng
class OaThongTin {
  final int conversationId;
  final String ten;
  final String moTa;
  final String? logo;
  final String? bia;
  final String hotline;
  final String loiChao;
  final int soQuanTam;
  final int soBai;
  final List<String> chuyenMuc;
  final String website;
  final int? oaHotroId;
  final int chuaDocHotro;

  OaThongTin({
    required this.conversationId,
    required this.ten,
    required this.moTa,
    this.logo,
    this.bia,
    required this.hotline,
    required this.loiChao,
    required this.soQuanTam,
    required this.soBai,
    required this.chuyenMuc,
    required this.website,
    this.oaHotroId,
    this.chuaDocHotro = 0,
  });

  factory OaThongTin.fromJson(Map<String, dynamic> j) => OaThongTin(
    conversationId: _docInt(j['conversation_id']),
    ten: _docChuoi(j['ten']).isEmpty
        ? 'Viettel Vĩnh Hưng'
        : _docChuoi(j['ten']),
    moTa: _docChuoi(j['mo_ta']),
    logo: _docChuoiNull(j['logo']),
    bia: _docChuoiNull(j['bia']),
    hotline: _docChuoi(j['hotline']),
    loiChao: _docChuoi(j['loi_chao']),
    soQuanTam: _docInt(j['so_quan_tam']),
    soBai: _docInt(j['so_bai']),
    chuyenMuc: (j['chuyen_muc'] is List)
        ? List<String>.from((j['chuyen_muc'] as List).map((e) => '$e'))
        : <String>[],
    website: _docChuoi(j['website']),
    oaHotroId: j['oa_hotro_id'] == null ? null : _docInt(j['oa_hotro_id']),
    chuaDocHotro: _docInt(j['chua_doc_hotro']),
  );
}

/// 1 bài trên bảng tin OA
class OaBai {
  final int messageId;
  final int newsId;
  final String tieuDe;
  final String tomTat;
  final String? anh;
  final String chuyenMuc;
  final DateTime? ngay;
  final String? url;

  OaBai({
    required this.messageId,
    required this.newsId,
    required this.tieuDe,
    required this.tomTat,
    this.anh,
    required this.chuyenMuc,
    this.ngay,
    this.url,
  });

  factory OaBai.fromJson(Map<String, dynamic> j) => OaBai(
    messageId: _docInt(j['message_id']),
    newsId: _docInt(j['news_id']),
    tieuDe: _docChuoi(j['tieu_de']),
    tomTat: _docChuoi(j['tom_tat']),
    anh: _docChuoiNull(j['anh']),
    chuyenMuc: _docChuoi(j['chuyen_muc']),
    ngay: _docNgay(j['ngay']),
    url: _docChuoiNull(j['url']),
  );
}

class OaKetQua {
  final OaThongTin oa;
  final List<OaBai> bai;
  final bool conNua;
  final bool laNhanVienOa;
  OaKetQua({
    required this.oa,
    required this.bai,
    required this.conNua,
    this.laNhanVienOa = false,
  });
}

class OaBaiLienQuan {
  final int id;
  final String tieuDe;
  final String? anh;
  final DateTime? ngay;
  OaBaiLienQuan({required this.id, required this.tieuDe, this.anh, this.ngay});
  factory OaBaiLienQuan.fromJson(Map<String, dynamic> j) => OaBaiLienQuan(
    id: _docInt(j['id']),
    tieuDe: _docChuoi(j['tieu_de']),
    anh: _docChuoiNull(j['anh']),
    ngay: _docNgay(j['ngay']),
  );
}

/// Bài viết đầy đủ – nội dung là DANH SÁCH KHỐI (không có HTML) để app tự dựng giao diện gốc
class OaBaiChiTiet {
  final int id;
  final String tieuDe;
  final String tomTat;
  final String? anh;
  final String chuyenMuc;
  final int luotXem;
  final DateTime? ngay;
  final String? url;
  final int phutDoc;
  final List<Map<String, dynamic>> khoi;
  final List<OaBaiLienQuan> lienQuan;

  OaBaiChiTiet({
    required this.id,
    required this.tieuDe,
    required this.tomTat,
    this.anh,
    required this.chuyenMuc,
    required this.luotXem,
    this.ngay,
    this.url,
    required this.phutDoc,
    required this.khoi,
    required this.lienQuan,
  });

  factory OaBaiChiTiet.fromJson(Map<String, dynamic> j) => OaBaiChiTiet(
    id: _docInt(j['id']),
    tieuDe: _docChuoi(j['tieu_de']),
    tomTat: _docChuoi(j['tom_tat']),
    anh: _docChuoiNull(j['anh']),
    chuyenMuc: _docChuoi(j['chuyen_muc']),
    luotXem: _docInt(j['luot_xem']),
    ngay: _docNgay(j['ngay']),
    url: _docChuoiNull(j['url']),
    phutDoc: _docInt(j['phut_doc'], macDinh: 1),
    khoi: (j['khoi'] is List)
        ? (j['khoi'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[],
    lienQuan: (j['lien_quan'] is List)
        ? (j['lien_quan'] as List)
              .whereType<Map>()
              .map((e) => OaBaiLienQuan.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <OaBaiLienQuan>[],
  );
}

/// Việc được giao qua lệnh "@Chat giao @Tên …"
class ChatViec {
  final int id;
  final int conversationId;
  final int messageId;
  final String noiDung;
  final DateTime? han;
  final String trangThai; // moi | dang_lam | xong
  final String nguoiNhan;
  final String nguoiGiao;
  final String cuocTroChuyen;
  final bool quaHan;

  ChatViec({
    required this.id,
    required this.conversationId,
    required this.messageId,
    required this.noiDung,
    this.han,
    required this.trangThai,
    required this.nguoiNhan,
    required this.nguoiGiao,
    required this.cuocTroChuyen,
    required this.quaHan,
  });

  factory ChatViec.fromJson(Map<String, dynamic> j) => ChatViec(
    id: _docInt(j['id']),
    conversationId: _docInt(j['conversation_id']),
    messageId: _docInt(j['message_id']),
    noiDung: _docChuoi(j['noi_dung']),
    han: _docNgay(j['han']),
    trangThai: _docChuoi(j['trang_thai']).isEmpty
        ? 'moi'
        : _docChuoi(j['trang_thai']),
    nguoiNhan: _docChuoi(j['nguoi_nhan']),
    nguoiGiao: _docChuoi(j['nguoi_giao']),
    cuocTroChuyen: _docChuoi(j['cuoc_tro_chuyen']),
    quaHan: j['qua_han'] == true,
  );
}

/// 1 hội thoại khách nhắn OA (dành cho nhân viên trực Hộp thư OA)
class HopThuOa {
  final int id;
  final String trangThai;
  final int khachId;
  final String khachTen;
  final String khachSdt;
  final String tinCuoi;
  final DateTime? lucCuoi;
  final bool aiDangTamDung;
  final bool khachNhanCuoi;
  final String tenPhuTrach;

  HopThuOa({
    required this.id,
    required this.trangThai,
    required this.khachId,
    required this.khachTen,
    required this.khachSdt,
    required this.tinCuoi,
    this.lucCuoi,
    required this.aiDangTamDung,
    required this.khachNhanCuoi,
    required this.tenPhuTrach,
  });

  factory HopThuOa.fromJson(Map<String, dynamic> j) => HopThuOa(
    id: _docInt(j['id']),
    trangThai: _docChuoi(j['trang_thai']).isEmpty
        ? 'mo'
        : _docChuoi(j['trang_thai']),
    khachId: _docInt(j['khach_id']),
    khachTen: _docChuoi(j['khach_ten']),
    khachSdt: _docChuoi(j['khach_sdt']),
    tinCuoi: _docChuoi(j['tin_cuoi']),
    lucCuoi: _docNgay(j['luc_cuoi']),
    aiDangTamDung: j['ai_dang_tam_dung'] == true,
    khachNhanCuoi: j['khach_nhan_cuoi'] == true,
    tenPhuTrach: _docChuoi(j['ten_phu_trach']),
  );
}
