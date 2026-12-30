
import '../../widgets/studio_icon.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_may_nay.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/anh_dai_dien.dart';
import '../../widgets/chat_ai_ui.dart';
import '../../widgets/vkv_stickers.dart';
import 'ban_be_screen.dart';
import 'chat_detail_screen.dart';
import 'chat_workspace.dart';
import 'tao_nhom_chat_screen.dart';
import 'oa_screen.dart';
import 'viec_screen.dart';
import 'hop_thu_oa_screen.dart';
import 'tuong_tac.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen>
    with WidgetsBindingObserver {
  final _tim = TextEditingController();
  InboxTab _loc = InboxTab.all;
  bool _hienThi = true;
  bool _tab = false;
  bool _dangLamMoi = false;
  StreamSubscription<int>? _updates;
  Timer? _refresh;
  bool _refreshAgain = false;

  String? _preview(ChatConversation c) {
    // Tin cuộc gọi: bỏ đường link, chỉ giữ câu mô tả.
    final text = c.lastMessagePreview
        ?.replaceAll(RegExp(r'https?://\S*goi-nhom\.php\S*'), '')
        .trim();
    final sticker = VkvStickers.parse(text ?? '');
    return sticker == null ? text : 'Nhãn dán · ${sticker.label}';
  }

  void _queueRefresh() {
    if (!_dangXem || _refresh?.isActive == true) return;
    _refresh = Timer(const Duration(milliseconds: 160), () {
      if (!_dangXem) return;
      if (_dangLamMoi) {
        _refreshAgain = true;
      } else {
        _taiDuLieu(im: true);
      }
    });
  }

  bool get _dangXem =>
      mounted &&
      _hienThi &&
      _tab &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.of(context);
    if (_tab == active) return;
    _tab = active;
    if (active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_dangXem) {
          _taiDuLieu(im: true);
          ChatService.ping();
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _hienThi = state == AppLifecycleState.resumed;
    if (_dangXem) _taiDuLieu(im: true);
  }

  List<ChatConversation> _dsHoiThoai = [];
  bool _dangTai = true;
  Timer? _timerPing;
  Timer? _timerDs;
  ChatMayNay? _mayNay;
  Set<int> _an = {}, _ghim = {};
  Set<int> _stars = {};
  bool _loadError = false;
  int _loiMoi = 0; // lời mời kết bạn đang chờ
  DateTime _lanXemLoiMoi = DateTime(2000);

  Future<void> _taiMayNay() async {
    try {
      final m = _mayNay ??= await ChatMayNay.mo();
      if (mounted) {
        setState(() {
          _an = m.an;
          _ghim = m.ghim;
          _stars = m.yeuThich;
        });
      }
    } catch (_) {}
  }

  Future<void> _taiLoiMoi() async {
    // Tối đa mỗi phút một lần; máy chủ cũ chưa có thì bỏ qua.
    if (DateTime.now().difference(_lanXemLoiMoi).inSeconds < 60) return;
    _lanXemLoiMoi = DateTime.now();
    try {
      final db = await ChatService.layDanhBa();
      if (mounted) setState(() => _loiMoi = db.den.length);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updates = ChatService.updates.listen((_) => _queueRefresh());
    _timerDs = Timer.periodic(const Duration(seconds: 8), (_) {
      if (_dangXem) _taiDuLieu(im: true);
    });
    _timerPing = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_hienThi && _tab) ChatService.ping();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tim.dispose();
    _timerPing?.cancel();
    _timerDs?.cancel();
    _updates?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _taiDuLieu({bool im = false}) async {
    if (!mounted || _dangLamMoi) return;
    _dangLamMoi = true;
    if (!im) setState(() => _dangTai = _dsHoiThoai.isEmpty);
    try {
      await _taiMayNay();
      _taiLoiMoi();
      final ds = await ChatService.getConversations();
      if (mounted) setState(() {
        _loadError = false;
        _dsHoiThoai = ds;
        _dangTai = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
      if (mounted && !im)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không cập nhật được danh sách trò chuyện.'),
          ),
        );
    } finally {
      _dangLamMoi = false;
      if (mounted && _dangTai) setState(() => _dangTai = false);
      if (_refreshAgain) {
        _refreshAgain = false;
        _queueRefresh();
      }
    }
  }

  Future<void> _moTaoNhom() async {
    final convId = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const TaoNhomChatScreen()),
    );
    if (convId == null || !mounted) return;
    await _taiDuLieu();
    if (!mounted) return;
    // Tạo xong -> mở thẳng vào nhóm mới luôn, đỡ phải tự tìm trong danh sách
    final nhomMoiTao = _dsHoiThoai.where((c) => c.id == convId);
    if (nhomMoiTao.isNotEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatDetailScreen(conversation: nhomMoiTao.first),
        ),
      );
      _taiDuLieu();
    }
  }

  Future<void> _moCloud() async {
    try {
      final id = await ChatService.cloudCuaToi();
      final c = await layCuoc(id, ten: 'Cloud của tôi');
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatDetailScreen(conversation: c)),
      );
      _taiDuLieu(im: true);
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
  }

  Future<void> _moDanhBa() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BanBeScreen()),
    );
    _lanXemLoiMoi = DateTime(2000);
    _taiDuLieu(im: true);
  }

  Future<void> _chonThem(String viec) async {
    switch (viec) {
      case 'ban':
        await moThemBan(context);
      case 'nhom':
        await _moTaoNhom();
      case 'quet':
        await quetMaChat(context);
      case 'qr':
        await moMaCuaToi(context);
      case 'cloud':
        await _moCloud();
    }
    if (mounted) _taiDuLieu(im: true);
  }

  PopupMenuItem<String> _muc(String viec, IconData icon, String chu) =>
      PopupMenuItem(
        value: viec,
        child: Row(
          children: [
            StudioIcon(icon, size: 22, color: context.mauChuChinh),
            const SizedBox(width: 12),
            Text(chu),
          ],
        ),
      );

  /// Nhấn giữ một hội thoại: ghim, ẩn, tắt thông báo (chỉ ảnh hưởng mình).
  Future<void> _menuCuoc(ChatConversation c) async {
    final star = _stars.contains(c.id);
    final daGhim = _ghim.contains(c.id);
    final daAn = _an.contains(c.id);
    final viec = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  c.ten,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              DongChucNang(
                icon: star ? Icons.star_rounded : Icons.star_border_rounded,
                nhan: star ? 'Bỏ yêu thích' : 'Thêm vào yêu thích',
                phu: 'Lưu riêng trên thiết bị này',
                cuoi: const SizedBox.shrink(),
                onTap: () => Navigator.pop(sheet, 'star'),
              ),
              DongChucNang(
                icon: daGhim ? Icons.push_pin : Icons.push_pin_outlined,
                nhan: daGhim ? 'Bỏ ghim hội thoại' : 'Ghim lên đầu',
                cuoi: const SizedBox.shrink(),
                onTap: () => Navigator.pop(sheet, 'ghim'),
              ),
              DongChucNang(
                icon: c.tatBao
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                nhan: c.tatBao ? 'Bật thông báo' : 'Tắt thông báo',
                cuoi: const SizedBox.shrink(),
                onTap: () => Navigator.pop(sheet, 'bao'),
              ),
              DongChucNang(
                icon: daAn
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                nhan: daAn ? 'Bỏ ẩn hội thoại' : 'Ẩn hội thoại',
                cuoi: const SizedBox.shrink(),
                onTap: () => Navigator.pop(sheet, 'an'),
              ),
            ],
          ),
        ),
      ),
    );
    if (viec == null || !mounted) return;
    try {
      _mayNay ??= await ChatMayNay.mo();
      if (viec == 'star') await _mayNay!.datYeuThich(c.id, !star);
      if (viec == 'ghim') await _mayNay?.datGhim(c.id, !daGhim);
      if (viec == 'an') await _mayNay?.datAn(c.id, !daAn);
      if (viec == 'bao') {
        await ChatService.datTatBao(c.id, !c.tatBao);
        await _taiDuLieu(im: true);
      }
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
    await _taiMayNay();
  }

  @override
  Widget build(BuildContext context) {
    final unread = _dsHoiThoai.where((c) => unreadOf(c) > 0).length;
    final ds = inboxRows(_dsHoiThoai, tab: _loc, query: _tim.text,
      hidden: _an, pins: _ghim, stars: _stars);
    final folders = InboxTab.values.where((v) => v != InboxTab.hidden || _an.isNotEmpty || v == _loc).toList();
    final wide = MediaQuery.sizeOf(context).width >= 940;
    final accent = Theme.of(context).colorScheme.primary;
    final surface = context.mauNenThe;
    return Scaffold(
      backgroundColor: surface,
      appBar: AppBar(
        toolbarHeight: 64, backgroundColor: surface, foregroundColor: context.mauChuChinh,
        iconTheme: IconThemeData(color: context.mauChuChinh),
        actionsIconTheme: IconThemeData(color: context.mauChuChinh),
        centerTitle: false, titleSpacing: 16, scrolledUnderElevation: 0,
        title: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
          child: Text('Trò chuyện', style: TextStyle(color: context.mauChuChinh, fontSize: 23, letterSpacing: -.7, fontWeight: FontWeight.w800))),
        actions: [
          IconButton(
            tooltip: 'Danh bạ và lời mời kết bạn',
            onPressed: _moDanhBa,
            icon: Badge(
              isLabelVisible: _loiMoi > 0,
              label: Text('$_loiMoi'),
              child: const StudioIcon(Icons.contacts_rounded),
            ),
          ),
          IconButton(
            icon: const StudioIcon(Icons.checklist_rounded),
            tooltip: 'Việc được giao qua @Chat',
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ViecScreen()),
                ),
          ),
          if (ChatService.thongTinDs['la_nv_oa'] == true)
            IconButton(
              tooltip: 'Hộp thư OA – khách nhắn',
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HopThuOaScreen()),
                );
                _taiDuLieu(im: true);
              },
              icon: Badge(
                isLabelVisible: _soHopThuCho > 0,
                label: Text('$_soHopThuCho'),
                child: const StudioIcon(Icons.inbox_rounded),
              ),
            ),
          PopupMenuButton<String>(
            key: const ValueKey('chat-them'),
            tooltip: 'Thêm bạn, tạo nhóm, quét mã',
            icon: CircleAvatar(backgroundColor: accent, radius: 17,
              child: Icon(Icons.add_rounded, size: 22, color: Theme.of(context).colorScheme.onPrimary)),
            onSelected: _chonThem,
            itemBuilder: (_) => [
              _muc('ban', Icons.person_add_alt_1_rounded, 'Thêm bạn'),
              _muc('nhom', Icons.group_add_rounded, 'Tạo nhóm'),
              _muc('quet', Icons.qr_code_scanner_rounded, 'Quét mã QR'),
              _muc('qr', Icons.qr_code_rounded, 'Mã QR của tôi'),
              _muc('cloud', Icons.cloud_outlined, 'Cloud của tôi'),
            ],
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1190),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (wide) ...[
              SizedBox(width: 248, child: ListView(padding: const EdgeInsets.all(12), children: [
                Padding(padding: const EdgeInsets.fromLTRB(14, 8, 0, 12),
                  child: Text('HỘP THƯ', style: TextStyle(color: context.mauChuPhu, fontWeight: FontWeight.w800, letterSpacing: 1.1, fontSize: 11))),
                for (final tab in folders)
                  ListTile(selected: _loc == tab, selectedTileColor: accent.withValues(alpha: .09),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: Icon(const [Icons.inbox_outlined, Icons.mark_chat_unread_outlined, Icons.star_outline_rounded,
                      Icons.people_outline_rounded, Icons.person_outline_rounded, Icons.verified_outlined, Icons.push_pin_outlined,
                      Icons.visibility_off_outlined][tab.index]),
                    title: Text(tab.label), onTap: () => setState(() => _loc = tab)),
                const Divider(height: 30),
                ListTile(leading: const Icon(Icons.group_add_outlined), title: const Text('Nhóm mới'), onTap: _moTaoNhom),
                ListTile(leading: const Icon(Icons.cloud_outlined), title: const Text('Mở Cloud'), onTap: _moCloud),
                ListTile(leading: const Icon(Icons.qr_code_rounded), title: const Text('QR cá nhân'), onTap: () => _chonThem('qr')),
              ])),
              const VerticalDivider(width: 1),
            ],
            Expanded(
            child: RefreshIndicator(
              onRefresh: () => _taiDuLieu(im: true),
              color: Appearance.of(context).accent,
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                    child: ChatSearchBox(controller: _tim, hint: 'Tìm tên, người gửi, tin gần nhất',
                      onChanged: (_) => setState(() {})))),
                  if (!wide) SliverToBoxAdapter(child: ChatFilters(
                    labels: [for (final v in folders) v == InboxTab.unread && unread > 0 ? 'Chưa đọc · $unread' : v.label],
                    selected: folders.indexOf(_loc), onSelect: (i) => setState(() => _loc = folders[i]))),
                  if (ChatService.danhSachOffline || _loadError)
                    SliverToBoxAdapter(child: TextButton.icon(
                      icon: const Icon(Icons.cloud_off_rounded), onPressed: _taiDuLieu,
                      label: const Text('Đang ngoại tuyến · Thử lại'))),
                  SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(17, 8, 16, 8),
                    child: Row(children: [
                      Expanded(child: Text('${_loc.label}  ·  ${ds.length}', style: TextStyle(
                        fontWeight: FontWeight.w700, color: context.mauChuPhu, fontSize: 12))),
                      if (_loc != InboxTab.all || _tim.text.isNotEmpty)
                        TextButton(onPressed: () => setState(() { _loc = InboxTab.all; _tim.clear(); }),
                          child: const Text('Bỏ lọc')),
                    ]))),
                  if (_dangTai)
                    const SliverToBoxAdapter(child: LinearProgressIndicator())
                  else if (ds.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(30),
                        child: Column(
                          children: [
                            StudioIcon(
                              Icons.forum_outlined,
                              size: 44,
                              color: context.mauChuPhu,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _tim.text.isNotEmpty || _loc != InboxTab.all
                                  ? (_loc == InboxTab.favorite && _tim.text.isEmpty ? 'Nhấn giữ hội thoại để thêm vào yêu thích.' : 'Không có hội thoại phù hợp.')
                                  : 'Chưa có cuộc trò chuyện nào.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.mauChuPhu),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, i) {
                          final c = ds[i];
                          if (c.laOa || c.laTroLy) return _oDacBiet(c);
                          final coTinChuaDoc = unreadOf(c) > 0;
                          return GestureDetector(key: ValueKey('inbox-${c.id}'), onSecondaryTap: () => _menuCuoc(c), child: ListTile(
                            tileColor: coTinChuaDoc ? accent.withValues(alpha: .045) : null,
                            shape: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .09))),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            leading: AnhDaiDien(
                              ten: c.ten,
                              url: c.anhDaiDien,
                              banKinh: 26,
                              bieuTuong:
                                  c.laCloud
                                      ? Icons.cloud_rounded
                                      : c.loai == 'nhom' &&
                                          (c.anhDaiDien ?? '').isEmpty
                                      ? Icons.groups_rounded
                                      : null,
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    c.ten,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight:
                                          coTinChuaDoc
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (_stars.contains(c.id)) const Icon(Icons.star_rounded, color: Color(0xffda9200), size: 17),
                                if (_ghim.contains(c.id))
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Icon(
                                      Icons.push_pin,
                                      size: 14,
                                      color: context.mauChuPhu,
                                    ),
                                  ),
                                if (c.tatBao)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Icon(
                                      Icons.notifications_off_rounded,
                                      size: 14,
                                      color: context.mauChuPhu,
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              c.lastMessagePreview != null
                                  ? '${c.lastMessageSender != null ? "${c.lastMessageSender}: " : ""}${_preview(c)}'
                                  : 'Chưa có tin nhắn',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color:
                                    coTinChuaDoc
                                        ? context.mauChuChinh
                                        : context.mauChuPhu,
                                fontWeight:
                                    coTinChuaDoc
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                              ),
                            ),
                            trailing: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (c.lastMessageTime != null)
                                  Text(
                                    _dinhDangGio(c.lastMessageTime!),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: context.mauChuPhu,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                if (coTinChuaDoc)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Appearance.of(context).primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      unreadOf(c) > 99 ? '99+' : '${unreadOf(c)}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ChatDetailScreen(conversation: c),
                                ),
                              );
                              _taiDuLieu(); // Cập nhật lại số tin chưa đọc sau khi quay lại
                            },
                            onLongPress: () => _menuCuoc(c),
                          ));
                        }, childCount: ds.length),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ]),
        )),
      ),
    );
  }

  int get _soHopThuCho {
    final v = ChatService.thongTinDs['hop_thu_oa_cho'];
    return v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
  }

  /// Ô ghim đầu danh sách: OA Viettel Vĩnh Hưng (mở trang OA) và Trợ lý @Chat
  Widget _oDacBiet(ChatConversation c) {
    final oa = c.laOa;
    final chuaDoc = oa ? c.soTinChuaDoc + c.soTinChuaDocHotro : c.soTinChuaDoc;
    final mauNen =
        oa
            ? Appearance.of(context).accent.withValues(alpha: .06)
            : mauAiTim.withValues(alpha: .06);
    return Material(
      color: mauNen,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading:
            oa
                ? const OaAvatarChu(kichThuoc: 52)
                : const AiAvatar(kichThuoc: 52),
        title: Row(
          children: [
            Flexible(
              child: Text(
                c.ten,
                style: const TextStyle(fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            if (oa)
              const StudioIcon(Icons.verified, size: 16, color: mauTichXanh),
            const SizedBox(width: 4),
            oa
                ? const NhanNho(chu: 'OA')
                : const NhanNho(chu: 'AI', laAi: true),
          ],
        ),
        subtitle: Text(
          oa
              ? (_preview(c) ?? 'Tin tức Viettel Khu vực Vĩnh Hưng')
              : (_preview(c) ??
                  'Hỏi đáp, tóm tắt, soạn tin, nhắc việc, giao việc…'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: chuaDoc > 0 ? context.mauChuChinh : context.mauChuPhu,
            fontWeight: chuaDoc > 0 ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (c.lastMessageTime != null)
              Text(
                _dinhDangGio(c.lastMessageTime!),
                style: TextStyle(fontSize: 11.5, color: context.mauChuPhu),
              ),
            const SizedBox(height: 6),
            if (chuaDoc > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Appearance.of(context).primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$chuaDoc',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
          ],
        ),
        onTap: () async {
          if (oa) {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const OaScreen()),
            );
          } else {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatDetailScreen(conversation: c),
              ),
            );
          }
          _taiDuLieu(im: true);
        },
      ),
    );
  }

  String _dinhDangGio(DateTime t) {
    final now = DateTime.now();
    if (t.year == now.year && t.month == now.month && t.day == now.day)
      return DateFormat('HH:mm').format(t);
    final days = DateTime.utc(now.year,now.month,now.day).difference(DateTime.utc(t.year,t.month,t.day)).inDays;
    if (days == 1) return 'Hôm qua';
    return DateFormat(t.year == now.year ? 'dd/MM' : 'dd/MM/yy').format(t);
  }
}
