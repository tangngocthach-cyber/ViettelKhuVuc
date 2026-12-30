import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/auth_service.dart';
import '../../services/chat_may_nay.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/anh_dai_dien.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'chat_calls.dart';
import 'chat_media_screen.dart';
import 'chat_search_screen.dart';
import 'chon_nen_chat_screen.dart';
import 'chon_thanh_vien_screen.dart';
import 'ma_qr_screen.dart';
import 'thanh_vien_screen.dart';
import 'tuong_tac.dart';

/// Thông tin cuộc trò chuyện (nhóm hoặc riêng), bố cục theo Tammi: nút gọi
/// nhanh, công cụ tin nhắn, thành viên, thao tác hội thoại. Trả `true` nếu có
/// thay đổi để màn Chat làm mới, `'roi'` nếu cuộc trò chuyện cần đóng lại.
class NhomChatScreen extends StatefulWidget {
  final ChatConversation conversation;
  const NhomChatScreen({super.key, required this.conversation});

  @override
  State<NhomChatScreen> createState() => _NhomChatScreenState();
}

class _NhomChatScreenState extends State<NhomChatScreen> {
  List<ChatGroupMember> _thanhVien = [];
  bool _dangTai = true;
  bool _adding = false;
  int _idCuaToi = 0;
  bool _quanTriChat = false;
  bool _coThayDoi = false;
  late String _ten = widget.conversation.ten;
  late String? _anh = widget.conversation.anhDaiDien;
  TuyChonCuoc? _tuyChon; // null: máy chủ chưa hỗ trợ
  ChatMayNay? _mayNay;

  ChatConversation get _c => widget.conversation;
  bool get _laNhom => _c.loai == 'nhom';

  ChatGroupMember? get _toi {
    for (final m in _thanhVien) {
      if (m.customerId == _idCuaToi) return m;
    }
    return null;
  }

  ChatGroupMember? get _nguoiKia {
    if (_laNhom) return null;
    for (final m in _thanhVien) {
      if (m.customerId != _idCuaToi) return m;
    }
    return null;
  }

  bool get _truongNhom => _toi?.laTruongNhom ?? false;
  bool get _quanLy =>
      _laNhom &&
      _toi != null && (_quanTriChat || _truongNhom || (_toi?.laPhoNhom ?? false));

  @override
  void initState() {
    super.initState();
    _khoiTao();
  }

  Future<void> _khoiTao() async {
    try {
    final nguoi = await AuthService.getCurrentUser();
    _idCuaToi = int.tryParse(nguoi['id'] ?? '0') ?? 0;
    _quanTriChat = await AuthService.isChatAdmin();
    _mayNay = await ChatMayNay.mo();
    if (mounted) await Future.wait([_taiThanhVien(), _taiTuyChon()]);
    } catch (_) {
      if (mounted) setState(() => _dangTai = false);
    }
  }

  Future<void> _taiThanhVien() async {
    try {
      final ds = await ChatService.layThanhVienNhom(_c.id);
      if (mounted) setState(() => _thanhVien = ds);
    } catch (_) {
      // Mất mạng: vẫn dùng được các công cụ còn lại.
    } finally {
      if (mounted) setState(() => _dangTai = false);
    }
  }

  Future<void> _taiTuyChon() async {
    try {
      final t = await ChatService.layTuyChon(_c.id);
      if (mounted) setState(() => _tuyChon = t);
    } catch (_) {}
  }

  void _mo(Widget man) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => man));

  Future<void> _themThanhVien() async {
    if (!_quanLy || _adding) return;
    setState(() => _adding = true);
    try {
    final chon = await Navigator.push<List<ChatLienHe>>(
      context,
      MaterialPageRoute(
        builder: (_) => ChonThanhVienScreen(
          idDaCo: _thanhVien.map((m) => m.customerId).toSet(),
          tieuDe: 'Thêm thành viên',
        ),
      ),
    );
    if (chon == null || chon.isEmpty || !mounted) return;
    if (!await hoiLai(context, tieuDe: 'Thêm ${chon.length} thành viên?',
        noiDung: 'Nhóm $_ten • ${chon.take(4).map((m) => m.name).join(", ")}${chon.length > 4 ? "…" : ""}', dongY: 'Thêm')) return;
    if (!mounted || !_quanLy) return;
    final loi = await ChatService.themThanhVien(
      conversationId: _c.id,
      thanhVien: chon.map((e) => e.id).toList(),
    );
    if (!mounted) return;
    baoChat(context, loi ?? 'Đã cập nhật thành viên.');
    if (loi == null) {
      _coThayDoi = true;
      await _taiThanhVien();
    }
    } catch (_) {
      if (mounted) {
        baoChat(context, 'Chưa xác nhận được kết quả thêm người.');
        await _taiThanhVien();
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _xemThanhVien() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ThanhVienScreen(conversation: _c)),
    );
    _coThayDoi = true;
    if (mounted) await _taiThanhVien();
  }

  Future<void> _doiTen() async {
    final moi = await nhapChu(
      context,
      tieuDe: 'Đổi tên nhóm',
      banDau: _ten,
    );
    if (moi == null || moi.isEmpty || moi == _ten) return;
    final loi = await ChatService.doiThongTinNhom(
      conversationId: _c.id,
      tenNhomMoi: moi,
    );
    if (!mounted) return;
    baoChat(context, loi ?? 'Đã đổi tên nhóm.');
    if (loi == null) {
      _coThayDoi = true;
      setState(() => _ten = moi);
    }
  }

  Future<void> _doiAnh() async {
    final anh = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 800,
    );
    if (anh == null) return;
    final loi = await ChatService.doiThongTinNhom(
      conversationId: _c.id,
      duongDanAnhMoi: anh.path,
    );
    if (!mounted) return;
    baoChat(context, loi ?? 'Đã đổi ảnh nhóm.');
    if (loi != null) return;
    _coThayDoi = true;
    try {
      for (final c in await ChatService.getConversations()) {
        if (c.id == _c.id && mounted) setState(() => _anh = c.anhDaiDien);
      }
    } catch (_) {}
  }

  Future<void> _doiMoTa() async {
    final moi = await nhapChu(
      context,
      tieuDe: 'Mô tả nhóm',
      banDau: _tuyChon?.moTa ?? '',
      goiY: 'Nhóm này dùng để làm gì?',
      soDong: 4,
      toiDa: 500,
    );
    if (moi == null) return;
    try {
      await ChatService.datMoTaNhom(_c.id, moi);
      await _taiTuyChon();
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
  }

  Future<void> _batTatThongBao(bool batBao) async {
    try {
      await ChatService.datTatBao(_c.id, !batBao);
      _coThayDoi = true;
      await _taiTuyChon();
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
  }

  Future<void> _linkVaQr({bool doi = false}) async {
    if (doi && !await hoiLai(context,tieuDe: 'Thay mã mời?',noiDung: 'Mã cũ sẽ ngừng hoạt động. Hãy chia sẻ mã mới cho người cần tham gia.',dongY: 'Đổi mã')) return;
    if (!mounted) return;
    try {
      var ma = _tuyChon?.ma;
      if (_quanLy && (ma == null || doi)) {
        if (ma == null &&
            !await hoiLai(
              context,
              tieuDe: 'Bật mời bằng mã QR',
              noiDung:
                  'Ai có mã (đã đăng nhập) đều vào được nhóm. Bạn tắt hoặc '
                  'đổi mã được bất cứ lúc nào.',
              dongY: 'Bật',
            )) {
          return;
        }
        ma = await ChatService.datMaNhom(_c.id, bat: true, doi: doi);
        await _taiTuyChon();
      }
      if (!mounted) return;
      if (ma == null) {
        baoChat(context, 'Trưởng hoặc Phó nhóm chưa bật mời bằng mã QR.');
        return;
      }
      _mo(
        MaQrScreen(
          tieuDe: 'Link và QR nhóm',
          ten: _ten,
          anh: _anh,
          noiDung: '$tienToQrNhom$ma',
          huongDan: 'Vào Chat → nút ＋ → Quét mã để tham gia nhóm.',
        ),
      );
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
  }

  Future<void> _tatMaNhom() async {
    if (!await hoiLai(context, tieuDe: 'Tắt mã mời?',noiDung: 'Link và mã QR hiện tại sẽ ngừng hoạt động.', dongY: 'Tắt')) return;
    try {
      await ChatService.datMaNhom(_c.id, bat: false);
      await _taiTuyChon();
      if (mounted) baoChat(context, 'Đã tắt mời bằng mã. Mã cũ hết hiệu lực.');
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
  }

  Future<void> _saoChepNhom() async {
    final ten = await nhapChu(
      context,
      tieuDe: 'Sao chép nhóm',
      banDau: '$_ten (bản sao)',
      dongY: 'Tạo nhóm',
    );
    if (ten == null || ten.isEmpty) return;
    final id = await ChatService.taoNhom(
      tenNhom: ten,
      thanhVien: _thanhVien
          .map((m) => m.customerId)
          .where((m) => m != _idCuaToi)
          .toList(),
    );
    if (!mounted) return;
    _coThayDoi = _coThayDoi || id != null;
    baoChat(
      context,
      id == null
          ? 'Không tạo được nhóm. Thử lại sau.'
          : 'Đã tạo nhóm "$ten" với cùng thành viên.',
    );
  }

  Future<void> _anHoiThoai() async {
    if (!await hoiLai(
      context,
      tieuDe: 'Ẩn hội thoại',
      noiDung:
          'Ẩn khỏi danh sách trên máy này. Khi có tin mới hoặc bấm "Hội thoại '
          'đã ẩn" bạn sẽ thấy lại.',
      dongY: 'Ẩn',
    )) {
      return;
    }
    await _mayNay?.datAn(_c.id, true);
    if (mounted) Navigator.pop(context, 'roi');
  }

  Future<void> _xoaLichSu() async {
    if (!await hoiLai(
      context,
      tieuDe: 'Xoá lịch sử trên máy này',
      noiDung:
          'Các tin đã có sẽ không hiện trên máy này nữa. Người khác vẫn thấy '
          'bình thường.',
      dongY: 'Xoá',
    )) {
      return;
    }
    try {
      final ds = await ChatService.getMessages(_c.id);
      var moiNhat = 0;
      for (final t in ds) {
        if (t.id > moiNhat) moiNhat = t.id;
      }
      await _mayNay?.xoaLichSu(_c.id, moiNhat);
      if (mounted) baoChat(context, 'Đã xoá lịch sử trên máy này.');
    } catch (_) {
      if (mounted) baoChat(context, 'Cần có mạng để xoá lịch sử.');
    }
  }

  Future<void> _roiNhom() async {
    if (!await hoiLai(
      context,
      tieuDe: 'Rời nhóm',
      noiDung: _truongNhom
          ? 'Bạn là Trưởng nhóm. Nếu rời, quyền Trưởng nhóm sẽ tự chuyển cho người khác.'
          : 'Bạn có chắc muốn rời khỏi nhóm này?',
      dongY: 'Rời nhóm',
    )) {
      return;
    }
    final loi = await ChatService.roiNhom(_c.id);
    if (!mounted) return;
    if (loi != null) return baoChat(context, loi);
    Navigator.pop(context, 'roi');
  }

  Future<void> _giaiTan() async {
    if (!await hoiLai(
      context,
      tieuDe: 'Giải tán nhóm',
      noiDung:
          'Toàn bộ tin nhắn và dữ liệu của nhóm sẽ bị XÓA VĨNH VIỄN. Bạn chắc chắn chứ?',
      dongY: 'Giải tán',
    )) {
      return;
    }
    final loi = await ChatService.giaiTanNhom(_c.id);
    if (!mounted) return;
    if (loi != null) return baoChat(context, loi);
    Navigator.pop(context, 'roi');
  }

  Widget _dauTrang() {
    final kia = _nguoiKia;
    final moTa = _tuyChon?.moTa ?? '';
    return Column(
      children: [
        Stack(
          children: [
            AnhDaiDien(
              ten: _ten,
              url: _laNhom ? _anh : (kia?.avatarUrl ?? _anh),
              banKinh: 44,
              bieuTuong: _laNhom && (_anh ?? '').isEmpty ? Icons.groups : null,
            ),
            if (_quanLy)
              Positioned(
                bottom: 0,
                right: 0,
                child: Semantics(
                  button: true,
                  label: 'Đổi ảnh nhóm',
                  child: InkWell(
                    onTap: _doiAnh,
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Appearance.of(context).primary,
                      child: const StudioIcon(
                        Icons.camera_alt,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: _quanLy ? _doiTen : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  _ten,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_quanLy) ...[
                const SizedBox(width: 6),
                StudioIcon(Icons.edit, size: 16, color: context.mauChuPhu),
              ],
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _laNhom
              ? (_thanhVien.isEmpty ? 'Chưa tải được danh sách' : '${_thanhVien.length} thành viên · ${_thanhVien.where((m) => m.dangOnline).length} đang hoạt động')
              : (kia?.dangOnline ?? false)
              ? 'Đang hoạt động'
              : 'Trò chuyện riêng',
          style: TextStyle(color: context.mauChuPhu, fontSize: 13),
        ),
        if (_laNhom && _tuyChon != null && (moTa.isNotEmpty || _quanLy))
          TextButton(
            onPressed: _quanLy ? _doiMoTa : null,
            child: Text(
              moTa.isEmpty ? 'Thêm mô tả nhóm' : moTa,
              textAlign: TextAlign.center,
              style: moTa.isEmpty
                  ? null
                  : TextStyle(color: context.mauChuChinh, fontSize: 14),
            ),
          ),
      ],
    );
  }

  Widget _nutGoi() {
    if (!canCall(_c)) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NutTron(
          icon: Icons.chat_bubble_outline_rounded,
          nhan: 'Nhắn tin',
          onTap: () => Navigator.pop(context, _coThayDoi),
        ),
        NutTron(
          icon: Icons.call_rounded,
          nhan: 'Gọi điện',
          onTap: () => goiCuoc(context, _c.id, 'audio'),
        ),
        NutTron(
          icon: Icons.videocam_rounded,
          nhan: 'Gọi video',
          onTap: () => goiCuoc(context, _c.id, 'video'),
        ),
        NutTron(
          icon: Icons.event_available_rounded,
          nhan: 'Tạo họp',
          onTap: () => goiCuoc(context, _c.id, 'schedule'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _tuyChon;
    final kia = _nguoiKia;
    final chiXem = _c.laOa || _c.laTroLy;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.pop(context, _coThayDoi);
      },
      child: Scaffold(
        appBar: AppBar(
          flexibleSpace: const StudioBackdrop(
            compact: true,
            child: SizedBox.expand(),
          ),
          title: Text(_laNhom ? 'Thông tin nhóm' : 'Thông tin trò chuyện'),
        ),
        body: SafeArea(
          child: _dangTai
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.symmetric(vertical: 14,horizontal: ((MediaQuery.sizeOf(context).width - 720)/2).clamp(14, 1000).toDouble()),
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(10,20,10,12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color.alphaBlend(Appearance.of(context).accent.withValues(alpha: .09), context.mauNenThe),context.mauNenThe]),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(children: [
                        _dauTrang(),
                        const SizedBox(height: 10),
                        _nutGoi(),
                        if (_laNhom && _thanhVien.isEmpty) TextButton.icon(onPressed: _khoiTao, icon: const Icon(Icons.refresh_rounded),label: const Text('Tải lại thành viên')),
                      ]),
                    ),
                    if (_adding) const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    TheKhoi(
                      children: [
                        DongChucNang(
                          icon: Icons.search_rounded,
                          nhan: 'Tìm tin nhắn',
                          onTap: () =>
                              _mo(ChatSearchScreen(conversationId: _c.id)),
                        ),
                        DongChucNang(
                          icon: Icons.push_pin_outlined,
                          nhan: 'Tin đã ghim',
                          onTap: () => Navigator.pop(context, 'ghim'),
                        ),
                        if (t != null)
                          SwitchListTile(
                            secondary: const StudioIcon(
                              Icons.notifications_off_outlined,
                              size: 23,
                            ),
                            title: const Text(
                              'Thông báo tin mới',
                              style: TextStyle(fontSize: 15),
                            ),
                            value: !t.tatBao,
                            onChanged: _batTatThongBao,
                          ),
                        DongChucNang(
                          icon: Icons.perm_media_outlined,
                          nhan: 'Ảnh, liên kết và tài liệu',
                          onTap: () =>
                              _mo(ChatMediaScreen(conversationId: _c.id)),
                        ),
                        DongChucNang(
                          icon: Icons.wallpaper_rounded,
                          nhan: 'Đổi hình nền',
                          onTap: () =>
                              _mo(ChonNenChatScreen(conversationId: _c.id)),
                        ),
                        if (_laNhom && t != null) ...[
                          DongChucNang(
                            icon: Icons.qr_code_rounded,
                            nhan: 'Link và QR nhóm',
                            phu: t.choThamGia ? 'Đang bật' : 'Đang tắt',
                            onTap: _linkVaQr,
                          ),
                          if (_quanLy && t.choThamGia)
                            DongChucNang(icon: Icons.autorenew_rounded, nhan: 'Đổi mã mời nhóm',
                              onTap: () => _linkVaQr(doi: true)),
                          if (_quanLy && t.choThamGia)
                            DongChucNang(
                              icon: Icons.link_off_rounded,
                              nhan: 'Tắt mời bằng mã QR',
                              cuoi: const SizedBox.shrink(),
                              onTap: _tatMaNhom,
                            ),
                        ],
                      ],
                    ),
                    if (_laNhom)
                      TheKhoi(
                        children: [
                          if (_quanLy)
                            DongChucNang(
                              icon: Icons.person_add,
                              nhan: 'Thêm thành viên mới',
                              onTap: _themThanhVien,
                            ),
                          DongChucNang(
                            icon: Icons.groups_outlined,
                            nhan: 'Xem thành viên (${_thanhVien.length})',
                            onTap: _xemThanhVien,
                          ),
                          if (_thanhVien.isNotEmpty) DongChucNang(
                            icon: Icons.copy_all_rounded,
                            nhan: 'Sao chép nhóm',
                            onTap: _saoChepNhom,
                          ),
                        ],
                      )
                    else if (kia != null && !chiXem)
                      TheKhoi(
                        children: [
                          DongChucNang(
                            icon: Icons.person_outline_rounded,
                            nhan: 'Xem thẻ thành viên, kết bạn',
                            onTap: () => moTheNguoi(
                              context,
                              id: kia.customerId,
                              ten: kia.name,
                              anh: kia.avatarUrl,
                            ),
                          ),
                        ],
                      ),
                    TheKhoi(
                      children: [
                        DongChucNang(
                          icon: Icons.visibility_off_outlined,
                          nhan: 'Ẩn hội thoại',
                          cuoi: const SizedBox.shrink(),
                          onTap: _anHoiThoai,
                        ),
                        DongChucNang(
                          icon: Icons.delete_sweep_outlined,
                          nhan: 'Xoá lịch sử trên máy này',
                          cuoi: const SizedBox.shrink(),
                          onTap: _xoaLichSu,
                        ),
                      ],
                    ),
                    if (_laNhom)
                      TheKhoi(
                        children: [
                          DongChucNang(
                            icon: Icons.exit_to_app,
                            nhan: 'Rời nhóm',
                            nguyHiem: true,
                            onTap: _roiNhom,
                          ),
                          if (_toi != null && (_truongNhom || _quanTriChat))
                            DongChucNang(
                              icon: Icons.delete_forever,
                              nhan: 'Giải tán nhóm',
                              nguyHiem: true,
                              onTap: _giaiTan,
                            ),
                        ],
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
