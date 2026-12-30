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

/// Mở cuộc gọi từ nơi khác ngoài màn chat (thông tin nhóm, thẻ thành viên).
/// Vẫn xin vé một lần từ máy chủ như thanh gọi. Trả về false nếu không mở được.
Future<bool> moCuocGoi(
  int id,
  String mode,
  CallRequest request, {
  Future<bool> Function(Uri) open = _openExternal,
}) async {
  try {
    final data = await request(id, 'ticket');
    final ticket = data['ticket'];
    if (data['success'] != true || ticket is! String) return false;
    return await open(callLink(id, mode, ticket));
  } catch (_) {
    return false;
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

  Future<void> _check() async {
    if (_reading || !mounted || !_visible || !canCall(widget.conversation))
      return;
    _refresh?.cancel();
    _reading = true;
    try {
      if (!_current) return;
      final room = CallRoom.read(await widget.request(_id, 'status'), _id);
      if (!_current) return;
      _errors = 0;
      if (_room != null || room != null) setState(() => _room = room);
    } catch (_) {
      _errors++;
      if (_errors >= 2 && mounted && _room != null)
        setState(() => _room = null);
    } finally {
      _reading = false;
      if (mounted && _visible) {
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
    try {
      final data = await widget.request(_id, 'ticket');
      if (!_current || widget.recording) return;
      final ticket = data['ticket'];
      if (data['success'] != true || ticket is! String)
        throw const FormatException();
      final target = callLink(_id, mode, ticket);
      if (!await widget.open(target))
        _notice('Chưa mở được trình duyệt. Hãy thử lại.');
    } catch (_) {
      _notice('Không mở được cuộc gọi. Kiểm tra kết nối rồi thử lại.');
    } finally {
      if (mounted) setState(() => _opening = null);
    }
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
      color: colors.surface,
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
  const NutGoiTieuDe({
    super.key,
    required this.conversation,
    required this.request,
    this.open = _openExternal,
    this.dangGhiAm,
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
    final ok = await moCuocGoi(
      widget.conversation.id,
      mode,
      widget.request,
      open: widget.open,
    );
    if (!ok) _bao('Không mở được cuộc gọi. Kiểm tra kết nối rồi thử lại.');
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
    PopupMenuItem<String> muc(String mode, IconData icon, String chu) =>
        PopupMenuItem(
          key: ValueKey('call-$mode'),
          value: mode,
          child: Row(
            children: [
              Icon(icon, size: 22),
              const SizedBox(width: 12),
              Text(chu),
            ],
          ),
        );
    return PopupMenuButton<String>(
      key: const ValueKey('goi-nhom'),
      tooltip: 'Gọi và họp nhóm',
      enabled: !_dangMo,
      icon: const Icon(Icons.video_call_rounded, color: Colors.white),
      onSelected: _goi,
      itemBuilder: (_) => [
        muc('audio', Icons.call_rounded, 'Gọi thoại'),
        muc('video', Icons.videocam_rounded, 'Gọi video'),
        muc('schedule', Icons.event_available_rounded, 'Hẹn họp'),
      ],
    );
  }
}
