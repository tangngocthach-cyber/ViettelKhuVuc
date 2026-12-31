import '../../widgets/studio_backdrop.dart';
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
import 'chat_timeline.dart';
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
  int _loc = 0;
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
  bool _hienDaAn = false;
  bool _dangChon = false; // đang chọn nhiều đoạn chat để xoá
  bool _dangXoa = false;
  final Set<int> _chonXoa = {};
  int _loiMoi = 0; // lời mời kết bạn đang chờ
  DateTime _lanXemLoiMoi = DateTime(2000);

  Future<void> _taiMayNay() async {
    try {
      final m = _mayNay ??= await ChatMayNay.mo();
      if (mounted) {
        setState(() {
          _an = m.an;
          _ghim = m.ghim;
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
      // Đoạn đã xoá (kể cả xoá từ máy khác): máy này cũng không hiện tin cũ.
      final may = _mayNay;
      if (may != null) {
        for (final c in ds) {
          if ((c.xoaToi ?? 0) > may.mocXoa(c.id)) {
            await may.xoaLichSu(c.id, c.xoaToi!);
          }
        }
      }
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

  void _batDauChon([int? id]) => setState(() {
    _dangChon = true;
    _chonXoa.clear();
    if (id != null) _chonXoa.add(id);
  });

  void _thoiChon() => setState(() {
    _dangChon = false;
    _chonXoa.clear();
  });

  void _doiChon(int id) => setState(() {
    if (!_chonXoa.remove(id)) _chonXoa.add(id);
  });

  Future<void> _xoaDaChon(List<int> ids) async {
    if (ids.isEmpty || _dangXoa) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (hop) => AlertDialog(
        title: Text('Xoá ${ids.length} đoạn chat?'),
        content: const Text(
          'Đoạn chat và tin cũ chỉ bị xoá ở phía bạn, người khác vẫn giữ. '
          'Có tin mới thì đoạn chat hiện lại.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(hop, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(hop, true),
            child: const Text('Xoá', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _dangXoa = true);
    try {
      final daXoa = await ChatService.xoaCuoc(ids);
      if (!mounted) return;
      setState(() {
        _dsHoiThoai = _dsHoiThoai
            .where((c) => !daXoa.contains(c.id))
            .toList();
        _dangChon = false;
        _chonXoa.clear();
      });
      baoChat(context, 'Đã xoá ${daXoa.length} đoạn chat.');
      await _taiDuLieu(im: true);
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    } finally {
      if (mounted) setState(() => _dangXoa = false);
    }
  }

  /// Nhấn giữ một hội thoại: ghim, ẩn, tắt thông báo (chỉ ảnh hưởng mình).
  Future<void> _menuCuoc(ChatConversation c) async {
    final daGhim = _ghim.contains(c.id);
    final daAn = _an.contains(c.id);
    final viec = await showModalBottomSheet<String>(
      context: context,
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
              DongChucNang(
                icon: Icons.checklist_rtl_rounded,
                nhan: 'Chọn nhiều đoạn chat',
                cuoi: const SizedBox.shrink(),
                onTap: () => Navigator.pop(sheet, 'chon'),
              ),
              DongChucNang(
                icon: Icons.delete_outline_rounded,
                nhan: 'Xoá đoạn chat',
                nguyHiem: true,
                cuoi: const SizedBox.shrink(),
                onTap: () => Navigator.pop(sheet, 'xoa'),
              ),
            ],
          ),
        ),
      ),
    );
    if (viec == null || !mounted) return;
    if (viec == 'chon') return _batDauChon(c.id);
    if (viec == 'xoa') return _xoaDaChon([c.id]);
    try {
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
    final key = chatSearchKey(_tim.text);
    // Cuộc đã ẩn vẫn hiện khi có tin mới hoặc khi đang tìm đúng tên.
    bool dangAn(ChatConversation c) =>
        _an.contains(c.id) && c.soTinChuaDoc == 0 && key.isEmpty;
    final conLai = _dsHoiThoai.where((c) => !c.daXoa).toList();
    final soDaAn = conLai.where(dangAn).length;
    final loc0 =
        conLai.where((c) {
          if (_dangChon && (c.laOa || c.laTroLy)) return false;
          if (dangAn(c) != _hienDaAn) return false;
          if (_loc == 1 && c.soTinChuaDoc + c.soTinChuaDocHotro == 0)
            return false;
          if (_loc == 2 && c.loai != 'nhom') return false;
          return key.isEmpty ||
              chatSearchKey(
                "${c.ten} ${c.lastMessagePreview ?? ''}",
              ).contains(key);
        }).toList();
    // OA/Trợ lý giữ nguyên chỗ; cuộc đã ghim đứng trước các cuộc còn lại.
    final ds = [
      ...loc0.where((c) => c.laOa || c.laTroLy),
      ...loc0.where((c) => !c.laOa && !c.laTroLy && _ghim.contains(c.id)),
      ...loc0.where((c) => !c.laOa && !c.laTroLy && !_ghim.contains(c.id)),
    ];
    const loc = ['Tất cả', 'Chưa đọc', 'Nhóm'];
    final soChuaDoc =
        conLai
            .where((c) => c.soTinChuaDoc + c.soTinChuaDocHotro > 0)
            .length;
    // Chỉ xoá những đoạn đang nhìn thấy, không xoá ngầm đoạn đã bị lọc đi.
    final daChon = [
      for (final c in ds)
        if (_chonXoa.contains(c.id)) c.id,
    ];
    final thanhChon = AppBar(
      backgroundColor: Appearance.of(context).primary,
      foregroundColor: Colors.white,
      centerTitle: false,
      leading: IconButton(
        tooltip: 'Thôi chọn',
        onPressed: _thoiChon,
        icon: const Icon(Icons.close_rounded),
      ),
      title: Text('Đã chọn ${daChon.length}'),
      actions: [
        IconButton(
          tooltip: 'Chọn tất cả',
          icon: const Icon(Icons.select_all_rounded),
          onPressed: () => setState(() {
            if (daChon.length == ds.length) {
              _chonXoa.clear();
            } else {
              _chonXoa.addAll(ds.map((c) => c.id));
            }
          }),
        ),
        IconButton(
          tooltip: 'Xoá đoạn chat đã chọn',
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: daChon.isEmpty || _dangXoa
              ? null
              : () => _xoaDaChon(daChon),
        ),
      ],
    );
    final man = Scaffold(
      appBar: _dangChon ? thanhChon : AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        centerTitle: false,
        backgroundColor: Appearance.of(context).primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Trò chuyện',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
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
            icon: const Icon(Icons.add_rounded, size: 28),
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: RefreshIndicator(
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
                  if (soDaAn > 0 || _hienDaAn)
                    SliverToBoxAdapter(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed:
                              () => setState(() => _hienDaAn = !_hienDaAn),
                          icon: StudioIcon(
                            _hienDaAn
                                ? Icons.arrow_back_rounded
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _hienDaAn
                                ? 'Về danh sách trò chuyện'
                                : 'Hội thoại đã ẩn ($soDaAn)',
                          ),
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
                      padding: const EdgeInsets.only(bottom: 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, i) {
                          final c = ds[i];
                          if (c.laOa || c.laTroLy) return _oDacBiet(c);
                          final coTinChuaDoc = c.soTinChuaDoc > 0;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            selected: _dangChon && _chonXoa.contains(c.id),
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_dangChon)
                                  Checkbox(
                                    value: _chonXoa.contains(c.id),
                                    onChanged: (_) => _doiChon(c.id),
                                  ),
                                AnhDaiDien(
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
                              ],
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
                              if (_dangChon) return _doiChon(c.id);
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ChatDetailScreen(conversation: c),
                                ),
                              );
                              _taiDuLieu(); // Cập nhật lại số tin chưa đọc sau khi quay lại
                            },
                            onLongPress: () =>
                                _dangChon ? _doiChon(c.id) : _menuCuoc(c),
                          );
                        }, childCount: ds.length),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // Đang chọn thì nút Quay lại chỉ thoát chế độ chọn.
    return PopScope(
      canPop: !(_dangChon && _tab),
      onPopInvokedWithResult: (daThoat, _) {
        if (!daThoat) _thoiChon();
      },
      child: man,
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
