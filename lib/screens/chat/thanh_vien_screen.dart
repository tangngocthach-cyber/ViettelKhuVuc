import 'package:flutter/material.dart';

import '../../models/chat_models.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/anh_dai_dien.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'chat_timeline.dart';
import 'chon_thanh_vien_screen.dart';
import 'tuong_tac.dart';

/// Danh sách thành viên nhóm: tìm, nhắn tin, gọi và quản trị từng người.
class ThanhVienScreen extends StatefulWidget {
  final ChatConversation conversation;
  const ThanhVienScreen({super.key, required this.conversation});
  @override
  State<ThanhVienScreen> createState() => _ThanhVienScreenState();
}

class _ThanhVienScreenState extends State<ThanhVienScreen> {
  final _tim = TextEditingController();
  List<ChatGroupMember> _ds = [];
  bool _dangTai = true;
  int _toi = 0;
  bool _quanTriChat = false;

  String get _vaiTroToi {
    for (final m in _ds) {
      if (m.customerId == _toi) return m.vaiTro;
    }
    return 'thanh_vien';
  }

  bool get _truong => _vaiTroToi == 'truong_nhom';
  bool get _quanLy => _quanTriChat || _truong || _vaiTroToi == 'pho_nhom';

  @override
  void initState() {
    super.initState();
    _khoiTao();
  }

  @override
  void dispose() {
    _tim.dispose();
    super.dispose();
  }

  Future<void> _khoiTao() async {
    final nguoi = await AuthService.getCurrentUser();
    _toi = int.tryParse(nguoi['id'] ?? '0') ?? 0;
    _quanTriChat = await AuthService.isChatAdmin();
    await _tai();
  }

  Future<void> _tai() async {
    try {
      final ds = await ChatService.layThanhVienNhom(widget.conversation.id);
      if (mounted) setState(() => _ds = ds);
    } catch (_) {
      if (mounted) baoChat(context, 'Không tải được danh sách thành viên.');
    } finally {
      if (mounted) setState(() => _dangTai = false);
    }
  }

  Future<void> _them() async {
    final chon = await Navigator.push<List<ChatLienHe>>(
      context,
      MaterialPageRoute(
        builder: (_) => ChonThanhVienScreen(
          idDaCo: _ds.map((m) => m.customerId).toSet(),
          tieuDe: 'Thêm thành viên',
        ),
      ),
    );
    if (chon == null || chon.isEmpty) return;
    final loi = await ChatService.themThanhVien(
      conversationId: widget.conversation.id,
      thanhVien: chon.map((e) => e.id).toList(),
    );
    if (!mounted) return;
    baoChat(context, loi ?? 'Đã thêm ${chon.length} thành viên.');
    if (loi == null) await _tai();
  }

  Future<void> _xoa(ChatGroupMember tv) async {
    if (!await hoiLai(
      context,
      tieuDe: 'Xóa thành viên',
      noiDung: 'Xóa "${tv.name}" khỏi nhóm?',
      dongY: 'Xóa',
    )) {
      return;
    }
    final loi = await ChatService.xoaThanhVien(
      conversationId: widget.conversation.id,
      customerId: tv.customerId,
    );
    if (!mounted) return;
    if (loi != null) return baoChat(context, loi);
    await _tai();
  }

  Future<void> _doiVaiTro(ChatGroupMember tv, String moi, String cau) async {
    if (!await hoiLai(context, tieuDe: 'Xác nhận', noiDung: cau)) return;
    final loi = await ChatService.doiVaiTro(
      conversationId: widget.conversation.id,
      customerId: tv.customerId,
      vaiTroMoi: moi,
    );
    if (!mounted) return;
    if (loi != null) return baoChat(context, loi);
    await _tai();
  }

  List<ViecQuanTri> _quanTri(ChatGroupMember tv) => [
    if ((_truong || _quanTriChat) && !tv.laPhoNhom && !tv.laTruongNhom)
      ViecQuanTri(
        Icons.shield_outlined,
        'Đặt làm Phó nhóm',
        () => _doiVaiTro(tv, 'pho_nhom', 'Đặt "${tv.name}" làm Phó nhóm?'),
      ),
    if ((_truong || _quanTriChat) && tv.laPhoNhom)
      ViecQuanTri(
        Icons.remove_moderator_outlined,
        'Gỡ chức Phó nhóm',
        () => _doiVaiTro(
          tv,
          'thanh_vien',
          'Gỡ chức Phó nhóm của "${tv.name}"?',
        ),
      ),
    if (_truong && !tv.laTruongNhom)
      ViecQuanTri(
        Icons.workspace_premium_outlined,
        'Chuyển ngôi Trưởng nhóm',
        () => _doiVaiTro(
          tv,
          'truong_nhom',
          'Chuyển ngôi Trưởng nhóm cho "${tv.name}"? Bạn sẽ trở thành Phó nhóm.',
        ),
      ),
    if (_quanLy && !tv.laTruongNhom)
      ViecQuanTri(
        Icons.person_remove_outlined,
        'Xóa khỏi nhóm',
        () => _xoa(tv),
        nguyHiem: true,
      ),
  ];

  void _moThe(ChatGroupMember tv) => moTheNguoi(
    context,
    id: tv.customerId,
    ten: tv.name,
    anh: tv.avatarUrl,
    phuDe: tv.dangOnline ? '${tv.tenVaiTro} · Đang hoạt động' : tv.tenVaiTro,
    quanTri: _quanTri(tv),
  );

  @override
  Widget build(BuildContext context) {
    final khoa = chatSearchKey(_tim.text);
    final ds = _ds
        .where((m) => khoa.isEmpty || chatSearchKey(m.name).contains(khoa))
        .toList();
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: Text(_dangTai ? 'Thành viên' : 'Thành viên (${_ds.length})'),
        actions: [
          if (_quanLy)
            IconButton(
              tooltip: 'Thêm thành viên',
              onPressed: _them,
              icon: const StudioIcon(Icons.person_add),
            ),
        ],
      ),
      body: SafeArea(
        child: _dangTai
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: TextField(
                      controller: _tim,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Tìm thành viên',
                        prefixIcon: const StudioIcon(Icons.search_rounded),
                        isDense: true,
                        filled: true,
                        fillColor: context.mauNenO,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: ds.length,
                      itemBuilder: (context, i) {
                        final tv = ds[i];
                        final laToi = tv.customerId == _toi;
                        return ListTile(
                          contentPadding: const EdgeInsets.only(
                            left: 14,
                            right: 4,
                          ),
                          leading: AnhDaiDien(
                            ten: tv.name,
                            url: tv.avatarUrl,
                            online: tv.dangOnline,
                          ),
                          title: Text(
                            laToi ? '${tv.name} (Bạn)' : tv.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            tv.dangOnline
                                ? '${tv.tenVaiTro} · Đang hoạt động'
                                : tv.tenVaiTro,
                          ),
                          trailing: laToi
                              ? null
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Nhắn tin cho ${tv.name}',
                                      onPressed: () => nhanTin(
                                        context,
                                        tv.customerId,
                                        tv.name,
                                      ),
                                      icon: const StudioIcon(
                                        Icons.chat_bubble_outline_rounded,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Gọi cho ${tv.name}',
                                      onPressed: () => goiNguoi(
                                        context,
                                        tv.customerId,
                                        tv.name,
                                        'audio',
                                      ),
                                      icon: const StudioIcon(
                                        Icons.call_rounded,
                                      ),
                                    ),
                                  ],
                                ),
                          onTap: laToi ? null : () => _moThe(tv),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
