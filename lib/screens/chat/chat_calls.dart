import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/chat_models.dart';

typedef CallRequest = Future<Map<String, dynamic>> Function(int, String);

bool canCall(ChatConversation c) =>
    c.id > 0 &&
    (c.loai == 'ca_nhan' || c.loai == 'nhom') &&
    !c.laTroLy &&
    !c.laOa &&
    !c.laHopThuOa &&
    (c.dacBiet ?? '').isEmpty;

/// Chỉ truyền vé một lần qua fragment. Không dùng URL trả về từ API.
Uri callLink(int id, String mode, String ticket) {
  const modes = {'audio', 'video', 'join', 'schedule', 'lobby'};
  if (id <= 0 ||
      !modes.contains(mode) ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(ticket)) {
    throw const FormatException('Vé cuộc gọi không hợp lệ.');
  }
  return Uri.https('viettelkhuvuc.com', '/goi-nhom.php', {
    'cid': '$id',
    'mode': mode,
  }).replace(fragment: 'ticket=$ticket');
}

int _num(dynamic v) => int.tryParse('$v') ?? 0;

class CallRoom {
  final String title;
  final String subtitle;
  final bool video;
  final bool scheduled;
  final bool ready;
  const CallRoom(
    this.title,
    this.subtitle,
    this.video,
    this.scheduled,
    this.ready,
  );
  static CallRoom? read(Map<String, dynamic> data, int id) {
    final conversation = data['conversation'];
    if (data['success'] != true ||
        conversation is! Map ||
        _num(conversation['id']) != id) {
      throw const FormatException('Không khớp cuộc trò chuyện.');
    }
    final room = data['room'];
    if (room == null) return null;
    if (room is! Map ||
        !const {'active', 'scheduled'}.contains(room['state']) ||
        !const {'audio', 'video'}.contains(room['mode'])) {
      throw const FormatException('Trạng thái phòng không hợp lệ.');
    }
    final scheduled = room['state'] == 'scheduled';
    final video = room['mode'] == 'video';
    final time = _num(room['scheduled_at']);
    final now = _num(data['now']);
    if (scheduled && (time <= 0 || time > 253402271999)) throw const FormatException('Giờ họp không hợp lệ.');
    final ready = !scheduled || (time > 0 && now >= time);
    final host = (room['host_name'] ?? '').toString().trim();
    final topic = (room['title'] ?? '').toString().trim();
    final current = data['me'];
    final mine =
        current is Map &&
        _num(current['id']) > 0 &&
        _num(current['id']) == _num(room['host_id']);
    final peers = room['peers'];
    final joined = peers is List ? peers.length : 0;
    final kind = video ? 'video' : 'thoại';
    final label = scheduled
        ? (topic.isEmpty ? 'Hẹn họp $kind' : topic)
        : (!mine && host.isNotEmpty
              ? '$host đang gọi $kind'
              : 'Cuộc gọi $kind đang diễn ra');
    final when = scheduled && time > 0
        ? DateFormat('HH:mm · dd/MM/yyyy').format(
            DateTime.fromMillisecondsSinceEpoch(
              time * 1000,
              isUtc: true,
            ).add(const Duration(hours: 7)),
          )
        : '';
    final desc = scheduled
        ? (ready ? 'Đã đến giờ họp' : '$when · Giờ Việt Nam')
        : [
            if (topic.isNotEmpty) topic,
            if (joined > 0) '$joined người tham gia' else 'Đang chờ tham gia',
          ].join(' · ');
    return CallRoom(label, desc, video, scheduled, ready);
  }
}

Future<bool> _openExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

// One handoff at a time for the same conversation, even if two buttons
// (room banner, toolbar, member card) are tapped in rapid succession.
final Set<int> _handoffs = {};

/// Mở cuộc gọi từ nơi khác ngoài màn chat (thông tin nhóm, thẻ thành viên).
/// Vẫn xin vé một lần từ máy chủ như thanh gọi. Trả về false nếu không mở được.
Future<bool> moCuocGoi(
  int id,
  String mode,
  CallRequest request, {
  Future<bool> Function(Uri) open = _openExternal,
}) async {
  if (id <= 0 || !const {'audio','video','join','schedule','lobby'}.contains(mode) || !_handoffs.add(id)) return false;
  try {
    final data = await request(id, 'ticket');
    final ticket = data['ticket'];
    if (data['success'] != true || ticket is! String) return false;
    return await open(callLink(id, mode, ticket));
  } catch (_) {
    return false;
  } finally {
    _handoffs.remove(id);
  }
}

/// Không khởi động micro hoặc camera trong ứng dụng. Trình duyệt riêng
/// tiếp tục hỏi người dùng trước khi tạo hoặc tham gia một cuộc gọi.
class ChatCalls extends StatefulWidget {
  final ChatConversation conversation;
  final bool compact, recording;
  final CallRequest request;
  final Future<bool> Function(Uri) open;
  const ChatCalls({
    super.key,
    required this.conversation,
    required this.request,
    this.compact = false,
    this.recording = false,
    this.open = _openExternal,
  });
  @override
  State<ChatCalls> createState() => _ChatCallsState();
}

class _ChatCallsState extends State<ChatCalls> with WidgetsBindingObserver {
  Timer? _refresh;
  bool _visible = true, _reading = false;
  int _errors = 0;
  String? _opening;
  CallRoom? _room;
  int get _id => widget.conversation.id;
  bool get _current =>
      mounted &&
      _visible &&
      canCall(widget.conversation) &&
      (ModalRoute.of(context)?.isCurrent ?? true);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _visible =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _refresh?.cancel();
    _visible = state == AppLifecycleState.resumed;
    if (_visible) _check();
  }

  int _generation = 0;
  @override
  void didUpdateWidget(covariant ChatCalls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversation.id == _id &&
        canCall(oldWidget.conversation) == canCall(widget.conversation)) return;
    _generation++;
    _refresh?.cancel();
    _errors = 0;
    _room = null;
    _reading = false;
    _opening = null;
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _check(); });
  }

  Future<void> _check() async {
    if (_reading || !mounted || !_visible || !canCall(widget.conversation))
      return;
    _refresh?.cancel();
    _reading = true;
    final gen = _generation;
    final id = _id;
    try {
      if (!_current) return;
      final room = CallRoom.read(await widget.request(id, 'status'), id);
      if (!_current || gen != _generation) return;
      _errors = 0;
      if (_room != null || room != null) setState(() => _room = room);
    } catch (_) {
      if (gen != _generation) return;
      _errors++;
      if (_errors >= 2 && mounted && _room != null)
        setState(() => _room = null);
    } finally {
      if (gen == _generation) _reading = false;
      if (gen == _generation && mounted && _visible) {
        _refresh = Timer(
          Duration(
            seconds: _errors > 2
                ? 45
                : _errors > 0
                ? 18
                : 10,
          ),
          _check,
        );
      }
    }
  }

  Future<void> _open(String mode) async {
    if (_opening != null || !_current) return;
    if (widget.recording) {
      _notice('Hãy dừng ghi âm trước khi gọi.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _opening = mode);
    final gen = _generation;
    final ok = await moCuocGoi(_id, mode, widget.request, open: (target) async {
      if (!_current || gen != _generation || widget.recording) return false;
      return widget.open(target);
    });
    if (!mounted || gen != _generation) return;
    setState(() => _opening = null);
    if (!ok) _notice('Chưa mở được cuộc gọi. Kiểm tra kết nối rồi thử lại.');
  }

  void _notice(String message) {
    if (_current)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _nutPhong(
    String mode,
    IconData icon,
    String label,
    Color color,
  ) {
    return TextButton.icon(
      key: ValueKey('call-$mode'),
      style: TextButton.styleFrom(
        foregroundColor: color,
        backgroundColor: color.withValues(alpha: .09),
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      onPressed: _opening == null ? () => _open(mode) : null,
      icon: _opening == mode
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon, size: 18),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    );
  }

  /// Chỉ hiện khi phòng đang diễn ra hoặc đã hẹn; nút gọi nằm trên đầu khung.
  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room == null || !canCall(widget.conversation) || widget.compact)
      return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final green = dark ? const Color(0xff83e8c1) : const Color(0xff006c4f);
    final rose = dark ? const Color(0xffffa4bc) : const Color(0xffbd1241);
    return Material(
      color: Color.alphaBlend((room.scheduled ? rose : green).withValues(alpha: .08), colors.surface),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                Icon(
                  room.scheduled
                      ? Icons.calendar_month_rounded
                      : room.video
                      ? Icons.videocam_rounded
                      : Icons.ring_volume_rounded,
                  color: room.scheduled ? rose : green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            height: 1.22,
                            color: colors.onSurface,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          room.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            height: 1.22,
                            color: colors.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (room.ready)
                  _nutPhong('join', Icons.login_rounded, 'Tham gia', green)
                else
                  _nutPhong(
                    'lobby',
                    Icons.event_note_rounded,
                    'Xem lịch',
                    rose,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nút gọi trên đầu khung chat: chat riêng có Gọi thoại và Gọi video; nhóm có
/// một nút video mở danh sách Gọi thoại / Gọi video / Hẹn họp.
class NutGoiTieuDe extends StatefulWidget {
  final ChatConversation conversation;
  final CallRequest request;
  final Future<bool> Function(Uri) open;
  final bool Function()? dangGhiAm;
  final int? memberCount;
  const NutGoiTieuDe({
    super.key,
    required this.conversation,
    required this.request,
    this.open = _openExternal,
    this.dangGhiAm,
    this.memberCount,
  });
  @override
  State<NutGoiTieuDe> createState() => _NutGoiTieuDeState();
}

class _NutGoiTieuDeState extends State<NutGoiTieuDe> {
  bool _dangMo = false;

  void _bao(String chu) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(chu)));
    }
  }

  Future<void> _goi(String mode) async {
    if (_dangMo) return;
    if (widget.dangGhiAm?.call() ?? false) {
      _bao('Hãy dừng ghi âm trước khi gọi.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _dangMo = true);
    final id = widget.conversation.id;
    final ok = await moCuocGoi(
      id,
      mode,
      widget.request,
      open: (uri) async {
        if (!mounted || id != widget.conversation.id || !canCall(widget.conversation) ||
            !(ModalRoute.of(context)?.isCurrent ?? true) || (widget.dangGhiAm?.call() ?? false)) return false;
        return widget.open(uri);
      },
    );
    if (mounted && id == widget.conversation.id && !ok) _bao('Không mở được cuộc gọi. Kiểm tra kết nối rồi thử lại.');
    if (mounted) setState(() => _dangMo = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!canCall(widget.conversation)) return const SizedBox.shrink();
    if (widget.conversation.loai != 'nhom') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('call-audio'),
            tooltip: 'Gọi thoại',
            onPressed: _dangMo ? null : () => _goi('audio'),
            icon: const Icon(Icons.call_rounded),
          ),
          IconButton(
            key: const ValueKey('call-video'),
            tooltip: 'Gọi video',
            onPressed: _dangMo ? null : () => _goi('video'),
            icon: const Icon(Icons.videocam_rounded),
          ),
        ],
      );
    }
    return IconButton(
      key: const ValueKey('goi-nhom'),
      tooltip: 'Gọi và họp nhóm',
      onPressed: _dangMo ? null : _choose,
      icon: _dangMo
        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Icon(Icons.video_call_rounded, color: Colors.white, size: 27),
    );
  }

  Future<void> _choose() async {
    final c = widget.conversation;
    final action = await showModalBottomSheet<String>(
      context: context, useSafeArea: true, isScrollControlled: true, showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (sheet) {
        final colors = Theme.of(sheet).colorScheme;
        Widget option(String mode, String label, String hint, IconData icon, Color tint) =>
          ListTile(
            key: ValueKey('call-$mode'), contentPadding: const EdgeInsets.symmetric(horizontal: 18,vertical: 3),
            leading: CircleAvatar(radius: 22, backgroundColor: tint.withValues(alpha: .13), child: Icon(icon,color: tint)),
            title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(hint, style: const TextStyle(fontSize: 12)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.pop(sheet, mode),
          );
        return SafeArea(top: false,child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(20,0,20,10),child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.ten,maxLines: 2,overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 20,fontWeight: FontWeight.w800)),
                Text('${widget.memberCount ?? c.soThanhVien} thành viên', style: TextStyle(color: colors.onSurfaceVariant)),
              ])),
            option('audio','Gọi thoại','Chỉ dùng âm thanh',Icons.call_rounded, colors.brightness == Brightness.dark ? const Color(0xff5bd6c3) : const Color(0xff00796b)),
            option('video','Gọi video','Kiểm tra mic và camera trước khi vào',Icons.videocam_rounded, colors.primary),
            option('schedule','Hẹn họp','Đặt tên và giờ họp theo giờ Việt Nam',Icons.event_available_rounded,colors.secondary),
            const Divider(),
            Padding(padding: const EdgeInsets.fromLTRB(20,10,20,22),child: Text(
              'Phòng gọi mở trong trình duyệt. Bạn chọn thiết bị và xác nhận tại phòng chờ.',
              style: TextStyle(color: colors.onSurfaceVariant,fontSize: 12))),
          ])));
      },
    );
    if (mounted && action != null && c.id == widget.conversation.id && canCall(widget.conversation)) await _goi(action);
  }
}
