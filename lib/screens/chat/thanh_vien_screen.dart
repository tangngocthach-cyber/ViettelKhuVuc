import 'package:flutter/material.dart';

import '../../models/chat_models.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/anh_dai_dien.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'chat_workspace.dart';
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
  bool _failed = false, _writing = false, _loading = false;
  int _filter = 0;
  int _toi = 0;
  bool _quanTriChat = false;

  String get _vaiTroToi {
    for (final m in _ds) {
      if (m.customerId == _toi) return m.vaiTro;
    }
    return 'thanh_vien';
  }

  bool get _truong => _vaiTroToi == 'truong_nhom';
  bool get _quanLy => !_failed && _toi > 0 && _ds.any((m) => m.customerId == _toi) &&
    (_quanTriChat || _truong || _vaiTroToi == 'pho_nhom');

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
    try {
      final nguoi = await AuthService.getCurrentUser();
      _toi = int.tryParse(nguoi['id'] ?? '0') ?? 0;
      _quanTriChat = await AuthService.isChatAdmin();
      if (mounted) await _tai();
    } catch (_) {
      if (mounted) setState(() { _failed = true; _dangTai = false; });
    }
  }

  Future<void> _tai() async {
    if (_loading || !mounted) return;
    setState(() => _loading = true);
    try {
      final ds = await ChatService.layThanhVienNhom(widget.conversation.id);
      if (!mounted) return;
      setState(() {
        _failed = ds.isEmpty;
        _ds = ds;
      });
    } catch (_) {
      if (mounted) setState(() { _failed = true; _ds = []; });
    } finally {
      if (mounted) setState(() { _dangTai = false; _loading = false; });
    }
  }

  Future<void> _change(Future<String?> Function() send, String success) async {
    if (!mounted || _loading || _writing || !_quanLy) return;
    setState(() => _writing = true);
    try {
      final error = await send();
      if (!mounted) return;
      baoChat(context, error ?? success);
    } catch (_) {
      if (mounted) baoChat(context, 'Chưa xác nhận được kết quả. Kiểm tra lại danh sách trước khi thử tiếp.');
    } finally {
      if (mounted) await _tai();
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _them() async {
    if (!_quanLy || _loading || _writing) return;
    final chon = await Navigator.push<List<ChatLienHe>>(
      context,
      MaterialPageRoute(
        builder: (_) => ChonThanhVienScreen(
          idDaCo: _ds.map((m) => m.customerId).toSet(),
          tieuDe: 'Thêm thành viên',
        ),
      ),
    );
    if (chon == null || chon.isEmpty || !mounted) return;
    if (!await hoiLai(context, tieuDe: 'Thêm ${chon.length} thành viên?',
      noiDung: 'Nhóm ${widget.conversation.ten} • ${chon.take(4).map((e) => e.name).join(", ")}${chon.length > 4 ? "…" : ""}', dongY: 'Thêm')) return;
    await _change(() => ChatService.themThanhVien(
      conversationId: widget.conversation.id,
      thanhVien: chon.map((e) => e.id).toList(),
    ), 'Đã cập nhật thành viên.');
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
    await _change(() => ChatService.xoaThanhVien(
      conversationId: widget.conversation.id,
      customerId: tv.customerId,
    ), 'Đã xóa ${tv.name} khỏi nhóm.');
  }

  Future<void> _doiVaiTro(ChatGroupMember tv, String moi, String cau) async {
    if (!await hoiLai(context, tieuDe: 'Xác nhận', noiDung: cau)) return;
    await _change(() => ChatService.doiVaiTro(
      conversationId: widget.conversation.id,
      customerId: tv.customerId,
      vaiTroMoi: moi,
    ), 'Đã cập nhật vai trò của ${tv.name}.');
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
    if (_quanLy && canRemoveMember(actor: _toi, role: _vaiTroToi, admin: _quanTriChat, target: tv))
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
    quanTri: _quanLy && tv.customerId != _toi ? _quanTri(tv) : const [],
  );

  @override
  Widget build(BuildContext context) {
    final ds = filterMembers(_ds, _filter, _tim.text);
    final online = _ds.where((m) => m.dangOnline).length;
    final busy = _loading || _writing;
    final wide = MediaQuery.sizeOf(context).width >= 500;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(compact: true, child: SizedBox.expand()),
        title: Text(_dangTai || _failed ? 'Thành viên' : 'Thành viên (${_ds.length})', maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_quanLy) IconButton(tooltip: 'Thêm thành viên', onPressed: busy ? null : _them,
              icon: const StudioIcon(Icons.person_add)),
          IconButton(tooltip: 'Cập nhật danh sách', onPressed: busy ? null : _khoiTao, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: _dangTai ? const Center(child: CircularProgressIndicator()) :
          _failed ? Center(child: TextButton.icon(onPressed: busy ? null : _khoiTao,
            icon: const Icon(Icons.refresh_rounded), label: const Text('Chưa tải được thành viên. Thử lại'))) :
          RefreshIndicator(onRefresh: () async {if (!busy) await _tai();}, child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (busy) const SliverToBoxAdapter(child: LinearProgressIndicator()),
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16,16,16,8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.conversation.ten, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
                  const SizedBox(height: 4),
                  Text('Chạm vào tên để xem thẻ và các thao tác', style: TextStyle(color: context.mauChuPhu,fontSize: 13)),
                  const SizedBox(height: 14),
                  ChatSearchBox(controller: _tim, hint: 'Tìm tên, email hoặc vai trò', onChanged: (_) => setState(() {})),
                ]))),
              SliverToBoxAdapter(child: ChatFilters(labels: ['Tất cả', 'Hoạt động · $online', 'Quản lý'], selected: _filter,
                onSelect: (v) => setState(() => _filter = v))),
              if (ds.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(24),
                child: Center(child: TextButton(onPressed: () => setState(() { _filter = 0; _tim.clear(); }),
                  child: const Text('Không có kết quả · Bỏ lọc'))))),
              SliverList(delegate: SliverChildBuilderDelegate((context, i) {
                final tv = ds[i];
                final self = tv.customerId == _toi;
                final manager = tv.laTruongNhom || tv.laPhoNhom;
                return Material(color: manager ? colors.primary.withValues(alpha: .055) : colors.surface,
                  child: ListTile(
                    key: ValueKey('member-${tv.customerId}'),
                    enabled: !busy,
                    contentPadding: const EdgeInsets.only(left: 14,right: 4),
                    horizontalTitleGap: 10,
                    leading: AnhDaiDien(ten: tv.name,url: tv.avatarUrl,online: tv.dangOnline,banKinh: 20),
                    title: Text(self ? '${tv.name} (Bạn)' : tv.name, maxLines: 1,overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700,fontSize: 15)),
                    subtitle: Text(tv.dangOnline && wide ? '${tv.tenVaiTro} · Đang hoạt động' : tv.tenVaiTro,
                      semanticsLabel: tv.dangOnline ? '${tv.tenVaiTro}, đang hoạt động' : tv.tenVaiTro,
                      maxLines: 2,overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: manager ? colors.primary : context.mauChuPhu, fontSize: 12)),
                    trailing: self ? null : Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: 'Nhắn tin cho ${tv.name}', onPressed: busy ? null :
                        () => nhanTin(context,tv.customerId,tv.name), icon: const Icon(Icons.chat_bubble_outline_rounded,size: 20)),
                      IconButton(tooltip: 'Gọi cho ${tv.name}', onPressed: busy ? null :
                        () => goiNguoi(context,tv.customerId,tv.name,'audio'), icon: const Icon(Icons.call_outlined, size: 21)),
                      if (wide) IconButton(tooltip: 'Gọi video cho ${tv.name}', onPressed: busy ? null :
                        () => goiNguoi(context,tv.customerId,tv.name,'video'),icon: const Icon(Icons.videocam_outlined)),
                      if (wide || MediaQuery.sizeOf(context).width >= 370)
                        IconButton(tooltip: 'Thao tác với ${tv.name}',onPressed: busy ? null : () => _moThe(tv),
                          icon: const Icon(Icons.more_horiz_rounded)),
                    ]),
                    onTap: self || busy ? null : () => _moThe(tv),
                  ));
              },childCount: ds.length)),
            ],
          )),
      ))),
    );
  }
}
