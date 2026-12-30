import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';

/// Tuỳ chọn chỉ lưu trên máy này, riêng cho từng tài khoản: ẩn hội thoại,
/// ghim lên đầu danh sách, xoá lịch sử đã xem. Không thay đổi dữ liệu máy chủ.
class ChatMayNay {
  final String _uid;
  final SharedPreferences _p;
  ChatMayNay._(this._p, this._uid);

  static Future<ChatMayNay> mo() async {
    final nguoi = await AuthService.getCurrentUser();
    return ChatMayNay._(
      await SharedPreferences.getInstance(),
      nguoi['id'] ?? '0',
    );
  }

  Set<int> _ds(String khoa) => (_p.getStringList('${khoa}_$_uid') ?? const [])
      .map(int.tryParse)
      .whereType<int>()
      .toSet();

  Future<void> _bat(String khoa, int id, bool bat) {
    final ds = _ds(khoa);
    bat ? ds.add(id) : ds.remove(id);
    return _p.setStringList('${khoa}_$_uid', ds.map((e) => '$e').toList());
  }

  Set<int> get an => _ds('chat_an');
  Set<int> get yeuThich => _ds('chat_yeu_thich');
  Future<void> datYeuThich(int id, bool bat) => _bat('chat_yeu_thich', id, bat);
  Set<int> get ghim => _ds('chat_ghim');
  Future<void> datAn(int id, bool bat) => _bat('chat_an', id, bat);
  Future<void> datGhim(int id, bool bat) => _bat('chat_ghim', id, bat);

  /// Mốc xoá lịch sử: các tin có mã tới mốc này không hiện trên máy nữa
  /// (dùng mã tin thay cho giờ để không phụ thuộc đồng hồ điện thoại).
  int mocXoa(int conversationId) =>
      _p.getInt('chat_xoa_${_uid}_$conversationId') ?? 0;

  Future<void> xoaLichSu(int conversationId, int toiTin) =>
      _p.setInt('chat_xoa_${_uid}_$conversationId', toiTin);
}
