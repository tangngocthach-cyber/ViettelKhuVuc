import '../../widgets/windows_workspace.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../appearance.dart';
import '../../config.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/chat_ai_ui.dart';
import '../../widgets/vkv_stickers.dart';
import 'chat_detail_screen.dart';
import 'chat_timeline.dart';
import 'tao_nhom_chat_screen.dart';
import 'oa_screen.dart';
import 'viec_screen.dart';
import 'hop_thu_oa_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen>
    with WidgetsBindingObserver {
  final _tim = TextEditingController();
  int _loc = 0;
  bool _hienThi = true;
  bool _tab = false;
  bool _dangLamMoi = false;
  StreamSubscription<int>? _updates;
  Timer? _refresh;
  bool _refreshAgain = false;

  String? _preview(ChatConversation c) {
    final text = c.lastMessagePreview;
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
      final ds = await ChatService.getConversations();
      if (mounted) setState(() {
        _dsHoiThoai = ds;
        _dangTai = false;
      });
    } catch (_) {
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

  @override
  Widget build(BuildContext context) {
    final key = chatSearchKey(_tim.text);
    final ds =
        _dsHoiThoai.where((c) {
          if (_loc == 1 && c.soTinChuaDoc + c.soTinChuaDocHotro == 0)
            return false;
          if (_loc == 2 && c.loai != 'nhom') return false;
          return key.isEmpty ||
              chatSearchKey(
                "${c.ten} ${c.lastMessagePreview ?? ''}",
              ).contains(key);
        }).toList();
    const loc = ['Tất cả', 'Chưa đọc', 'Nhóm'];
    final desktop = isWindowsWorkspace(context);
    final desktopPanel = desktop && MediaQuery.sizeOf(context).width >= 1080;
    final soChuaDoc =
        _dsHoiThoai
            .where((c) => c.soTinChuaDoc + c.soTinChuaDocHotro > 0)
            .length;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: desktop ? null : const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        centerTitle: false,
        backgroundColor: desktop ? context.mauNenThe : Appearance.of(context).primary,
        foregroundColor: desktop ? context.mauChuChinh : Colors.white,
        titleTextStyle: desktop ? Theme.of(context).textTheme.titleLarge : null,
        title: const Text(
          'Trò chuyện',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (desktop)
            IconButton(tooltip: 'Làm mới danh sách', onPressed: _taiDuLieu,
              icon: const Icon(Icons.refresh_rounded)),
          if (desktop)
            IconButton(tooltip: 'Tạo nhóm mới', onPressed: _moTaoNhom,
              icon: const Icon(Icons.group_add_rounded)),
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
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: desktop ? 1600 : 900),
            child: Row(
              children: [
                Expanded(child: RefreshIndicator(
              onRefresh: () => _taiDuLieu(im: true),
              color: Appearance.of(context).accent,
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _tim,
                            textInputAction: TextInputAction.search,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Tìm tên hoặc tin gần nhất',
                              hintMaxLines: 1,
                              prefixIcon: const StudioIcon(
                                Icons.search_rounded,
                              ),
                              suffixIcon:
                                  _tim.text.isEmpty
                                      ? null
                                      : IconButton(
                                        onPressed: () => setState(_tim.clear),
                                        tooltip: 'Xóa tìm kiếm',
                                        icon: const StudioIcon(
                                          Icons.close_rounded,
                                        ),
                                      ),
                              filled: true,
                              fillColor: context.mauNenO,
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide.none,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: Appearance.of(context).accent,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (int i = 0; i < loc.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      selected: i == _loc,
                                      showCheckmark: false,
                                      label: Text(
                                        i == 1 && soChuaDoc > 0
                                            ? 'Chưa đọc · $soChuaDoc'
                                            : loc[i],
                                      ),
                                      selectedColor:
                                          Appearance.of(context).primary,
                                      labelStyle: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color:
                                            i == _loc
                                                ? Colors.white
                                                : context.mauChuChinh,
                                      ),
                                      onSelected:
                                          (_) => setState(() => _loc = i),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (ChatService.danhSachOffline)
                            TextButton.icon(
                              icon: const StudioIcon(Icons.cloud_off_rounded),
                              onPressed: _taiDuLieu,
                              label: const Text('Đang ngoại tuyến · Thử lại'),
                            ),
                        ],
                      ),
                    ),
                  ),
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
                              key.isNotEmpty || _loc != 0
                                  ? 'Không có hội thoại phù hợp.'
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
                      padding: const EdgeInsets.only(bottom: 90),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, i) {
                          final c = ds[i];
                          if (c.laOa || c.laTroLy) return _oDacBiet(c);
                          final coTinChuaDoc = c.soTinChuaDoc > 0;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: desktop ? 3 : 6,
                            ),
                            leading: CircleAvatar(
                              radius: 26,
                              backgroundColor: Appearance.of(
                                context,
                              ).accent.withValues(alpha: .12),
                              backgroundImage:
                                  c.anhDaiDien != null &&
                                          c.anhDaiDien!.isNotEmpty
                                      ? NetworkImage(
                                        '${AppConfig.baseUrl}${c.anhDaiDien}',
                                      )
                                      : null,
                              child:
                                  (c.anhDaiDien == null ||
                                          c.anhDaiDien!.isEmpty)
                                      ? StudioIcon(
                                        c.loai == 'nhom'
                                            ? Icons.groups_rounded
                                            : Icons.person_rounded,
                                        color: Appearance.of(context).accent,
                                      )
                                      : null,
                            ),
                            title: Text(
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
                                      '${c.soTinChuaDoc}',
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
                          );
                        }, childCount: ds.length),
                      ),
                    ),
                ],
              ),
            )),
            if (desktopPanel)
              SizedBox(
                width: 286,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 16, 18, 16),
                  children: [
                    WindowsPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Hộp thư', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 14),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.forum_outlined),
                            title: const Text('Tất cả hội thoại'),
                            trailing: Text(_dangTai ? '—' : '${_dsHoiThoai.length}'),
                            selected: _loc == 0,
                            onTap: () => setState(() => _loc = 0),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.mark_chat_unread_outlined),
                            title: const Text('Chưa đọc'),
                            trailing: Text(_dangTai ? '—' : '$soChuaDoc'),
                            selected: _loc == 1,
                            onTap: () => setState(() => _loc = 1),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.groups_outlined),
                            title: const Text('Nhóm'),
                            trailing: Text(_dangTai ? '—' : '${_dsHoiThoai.where((c) => c.loai == 'nhom').length}'),
                            selected: _loc == 2,
                            onTap: () => setState(() => _loc = 2),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(onPressed: _moTaoNhom,
                            icon: const Icon(Icons.group_add_rounded), label: const Text('Tạo nhóm mới')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    WindowsPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Công việc', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => const ViecScreen())),
                            icon: const Icon(Icons.checklist_rounded),
                            label: const Text('Việc qua @Chat'),
                          ),
                          if (ChatService.thongTinDs['la_nv_oa'] == true)
                            OutlinedButton.icon(
                              onPressed: () async {
                                await Navigator.push(context,
                                  MaterialPageRoute(builder: (_) => const HopThuOaScreen()));
                                _taiDuLieu(im: true);
                              },
                              icon: const Icon(Icons.inbox_rounded),
                              label: Text('Hộp thư OA · $_soHopThuCho'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        ),
      ),
      floatingActionButton: desktop ? null : FloatingActionButton(
        backgroundColor: Appearance.of(context).primary,
        tooltip: 'Tạo nhóm mới',
        onPressed: _moTaoNhom,
        child: const StudioIcon(Icons.group_add_rounded, color: Colors.white),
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
    return DateFormat('dd/MM').format(t);
  }
}
