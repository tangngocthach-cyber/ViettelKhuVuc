import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../appearance.dart';
import '../../config.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/studio_icon.dart';

typedef _Json = Map<String, dynamic>;
int _int(dynamic value) => int.tryParse('$value') ?? 0;

class OaCounts {
  final int likes, hearts, comments;
  final String mine;

  const OaCounts(this.likes, this.hearts, this.comments, this.mine);

  OaCounts.fromJson(_Json j)
    : this(
        _int(j['likes']),
        _int(j['hearts']),
        _int(j['comment_count']),
        '${j['mine'] ?? ''}',
      );

  OaCounts withReaction(String next) {
    int shifted(String kind, int total) =>
        max(0, total + (next == kind ? 1 : 0) - (mine == kind ? 1 : 0));
    return OaCounts(
      shifted('like', likes),
      shifted('heart', hearts),
      comments,
      next,
    );
  }
}

class OaComment {
  final int id;
  final String author, body;
  final DateTime? createdAt;
  final bool canDelete;

  OaComment.fromJson(_Json j)
    : id = _int(j['id']),
      author = '${j['author'] ?? 'Thành viên'}',
      body = '${j['body'] ?? ''}',
      createdAt = DateTime.tryParse('${j['created_at']}'),
      canDelete = j['can_delete'] == true;
}

String _notice(Object error) {
  if (error is _OaError) return error.message;
  if (error is TimeoutException)
    return 'Máy chủ phản hồi chậm. Vui lòng thử lại.';
  if (error is FormatException)
    return 'Không đọc được phản hồi từ OA. Hãy thử lại.';
  return 'Không thể kết nối với OA. Hãy kiểm tra mạng rồi thử lại.';
}

class _OaError implements Exception {
  final String message;
  const _OaError(this.message);
}

/// One session shared by the feed and its article pages. No persisted user data.
class OaInteractions extends ChangeNotifier {
  OaInteractions({http.Client? client, Future<String?> Function()? getToken})
    : _http = client ?? http.Client(),
      _getToken = getToken ?? AuthService.getToken;

  static final _uri = Uri.parse(
    '${AppConfig.baseUrl}/api/chat/oa_tuong_tac.php',
  );
  static const _signIn = _OaError(
    'Vui lòng đăng nhập lại để tương tác với OA.',
  );
  final http.Client _http;
  final Future<String?> Function() _getToken;
  String? _session;
  bool _closed = false;
  final _counts = <int, OaCounts>{};
  final _errors = <int, String>{};
  final _versions = <int, int>{};
  final _writing = <int>{};
  final _drafts = <int, String>{};
  final _attempts = <int, ({String text, String key})>{};

  OaCounts? counts(int id) => _counts[id];
  bool busy(int id) => _writing.contains(id);
  String? problem(int id) => _errors[id];

  void _notify() {
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _http.close();
    _session = null;
    _drafts.clear();
    _attempts.clear();
    super.dispose();
  }

  Future<_Json> _request({Map<String, String>? query, _Json? body}) async {
    final token = await _getToken();
    if (_closed ||
        token == null ||
        token.isEmpty ||
        (_session ?? token) != token) {
      throw _signIn;
    }
    _session = token;
    final headers = {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    };
    final reply =
        await (body == null
                ? _http.get(
                    _uri.replace(queryParameters: query),
                    headers: headers,
                  )
                : _http.post(
                    _uri,
                    headers: {
                      ...headers,
                      'Content-Type': 'application/json; charset=utf-8',
                    },
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 15));
    if (_closed || await _getToken() != token || reply.statusCode == 401) {
      throw _signIn;
    }
    final data = jsonDecode(utf8.decode(reply.bodyBytes));
    if (data is! _Json) throw const FormatException();
    if (reply.statusCode < 200 ||
        reply.statusCode >= 300 ||
        data['success'] != true) {
      final message = data['message'];
      throw _OaError(
        message is String && message.isNotEmpty
            ? message
            : 'Chưa thể cập nhật tương tác. Hãy thử lại.',
      );
    }
    return data;
  }

  // A slow page fetch must not replace a newer confirmed action.
  int _next(int id) => _versions[id] = (_versions[id] ?? 0) + 1;

  Future<void> load(Iterable<int> newsIds) async {
    final ids = newsIds.where((id) => id > 0).toSet().toList();
    for (var i = 0; i < ids.length && !_closed; i += 50) {
      final pending = {
        for (final id in ids.skip(i).take(50))
          if (!busy(id)) id: _next(id),
      };
      if (pending.isEmpty) continue;
      for (final id in pending.keys) {
        _errors.remove(id);
      }
      _notify();
      try {
        final data = await _request(query: {'ids': pending.keys.join(',')});
        final rows = <int, OaCounts>{
          for (final row in (data['items'] as List).whereType<_Json>())
            _int(row['news_id']): OaCounts.fromJson(row),
        };
        for (final id in pending.keys) {
          if (_versions[id] != pending[id]) continue;
          if (rows[id] == null) {
            _errors[id] = 'Bài viết chưa có dữ liệu tương tác.';
          } else {
            _counts[id] = rows[id]!;
          }
        }
      } catch (error) {
        for (final id in pending.keys) {
          if (_versions[id] == pending[id]) _errors[id] = _notice(error);
        }
      }
      _notify();
    }
  }

  void _saveCounts(int id, _Json data) {
    final row = data['item'];
    if (row is! _Json || _int(row['news_id']) != id)
      throw const FormatException();
    _next(id);
    _counts[id] = OaCounts.fromJson(row);
    _errors.remove(id);
    _notify();
  }

  Future<void> react(int id, String kind) async {
    final old = counts(id);
    if (old == null || busy(id) || !{'like', 'heart'}.contains(kind)) return;
    final next = old.mine == kind ? '' : kind;
    _writing.add(id);
    _next(id);
    _counts[id] = old.withReaction(next);
    _notify();
    try {
      final data = await _request(
        body: {'action': 'react', 'news_id': id, 'reaction': next},
      );
      _saveCounts(id, data);
    } catch (_) {
      _counts[id] = old;
      rethrow;
    } finally {
      _writing.remove(id);
      _notify();
    }
  }

  Future<({List<OaComment> rows, bool more})> comments(
    int id, {
    int before = 0,
  }) async {
    final version = _versions[id];
    final data = await _request(
      query: {'news_id': '$id', if (before > 0) 'before_id': '$before'},
    );
    if (!busy(id) && version == _versions[id]) _saveCounts(id, data);
    final rows = (data['comments'] as List)
        .whereType<_Json>()
        .map(OaComment.fromJson)
        .where((c) => c.id > 0)
        .toList();
    return (rows: rows, more: rows.isNotEmpty && data['has_more'] == true);
  }

  Future<OaComment> send(int id, String text) async {
    final body = text.trim();
    if (body.isEmpty || body.runes.length > 1500) {
      throw const _OaError('Nhập bình luận từ 1 đến 1.500 ký tự.');
    }
    if (busy(id)) throw const _OaError('Đang lưu thay đổi trước đó.');
    // Reusing the same key on retry covers a timeout after the server committed.
    if (_attempts[id]?.text != body) {
      final rng = Random.secure();
      final key = base64Url.encode(List.generate(18, (_) => rng.nextInt(256)));
      _attempts[id] = (text: body, key: key);
    }
    _writing.add(id);
    _next(id);
    _notify();
    try {
      final data = await _request(
        body: {
          'action': 'comment',
          'news_id': id,
          'body': body,
          'client_id': _attempts[id]!.key,
        },
      );
      final comment = OaComment.fromJson(data['comment'] as _Json);
      if (comment.id <= 0) throw const FormatException();
      _saveCounts(id, data);
      _attempts.remove(id);
      _drafts.remove(id);
      return comment;
    } finally {
      _writing.remove(id);
      _notify();
    }
  }

  Future<void> remove(int id, OaComment comment) async {
    if (!comment.canDelete || busy(id)) {
      throw const _OaError('Không thể xóa bình luận này.');
    }
    _writing.add(id);
    _next(id);
    _notify();
    try {
      final data = await _request(
        body: {'action': 'delete', 'news_id': id, 'comment_id': comment.id},
      );
      _saveCounts(id, data);
    } finally {
      _writing.remove(id);
      _notify();
    }
  }
}

class OaActions extends StatelessWidget {
  const OaActions({super.key, required this.store, required this.id});
  final OaInteractions store;
  final int id;

  Future<void> _react(BuildContext context, String kind) async {
    try {
      await store.react(id, kind);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_notice(error))));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final counts = store.counts(id);
      final error = store.problem(id);
      final active = !store.busy(id) && counts != null;
      if (error != null && counts == null) {
        return SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: () => store.load([id]),
            icon: const StudioIcon(Icons.refresh, size: 18),
            label: Text(
              error.contains('đăng nhập') ? error : 'Tải lại tương tác',
            ),
          ),
        );
      }
      return LayoutBuilder(
        builder: (context, limits) {
          final compact =
              limits.maxWidth < 322 ||
              MediaQuery.textScalerOf(context).scale(13) > 15;
          Widget action(
            IconData icon,
            String name,
            int? count,
            Color color,
            VoidCallback tap, {
            bool picked = false,
            bool comment = false,
          }) {
            final label = count == null
                ? '…'
                : (count < 1000
                      ? '$count'
                      : NumberFormat.compact(locale: 'vi').format(count));
            final title = '${picked ? "Bỏ " : ""}$name ${count ?? ""}'.trim();
            return Expanded(
              flex: compact ? 1 : (comment ? 4 : 3),
              child: Tooltip(
                message: title,
                excludeFromSemantics: true,
                child: Semantics(
                  button: true,
                  selected: picked,
                  enabled: active,
                  label: title,
                  onTap: active ? tap : null,
                  child: InkWell(
                    excludeFromSemantics: true,
                    onTap: active ? tap : null,
                    borderRadius: BorderRadius.circular(12),
                    child: ExcludeSemantics(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 155),
                        constraints: const BoxConstraints(minHeight: 46),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: picked
                              ? color.withValues(alpha: .10)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            StudioIcon(
                              icon,
                              size: 18,
                              color: picked ? color : context.mauChuPhu,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  compact ? label : '$name $label',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: picked ? color : context.mauChuPhu,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          final liked = counts?.mine == 'like', loved = counts?.mine == 'heart';
          return Row(
            children: [
              action(
                liked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                'Thích',
                counts?.likes,
                context.laCheDoToi
                    ? const Color(0xFF89BFFF)
                    : const Color(0xFF145FBD),
                () => _react(context, 'like'),
                picked: liked,
              ),
              action(
                loved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                'Tim',
                counts?.hearts,
                context.laCheDoToi
                    ? const Color(0xFFFF99B2)
                    : const Color(0xFFCE124A),
                () => _react(context, 'heart'),
                picked: loved,
              ),
              action(
                Icons.mode_comment_outlined,
                'Bình luận',
                counts?.comments,
                context.mauChuPhu,
                () => showModalBottomSheet<void>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  backgroundColor: context.mauNenThe,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                  ),
                  builder: (_) => _CommentsSheet(id: id, store: store),
                ),
                comment: true,
              ),
            ],
          );
        },
      );
    },
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.id, required this.store});
  final int id;
  final OaInteractions store;
  @override
  State<_CommentsSheet> createState() => _CommentsState();
}

class _CommentsState extends State<_CommentsSheet> {
  final _rows = <OaComment>[];
  final _scroll = ScrollController();
  late final TextEditingController _text;
  bool _more = false, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.store._drafts[widget.id]);
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } catch (error) {
      if (mounted) _error = _notice(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool older = false}) => _run(() async {
    final page = await widget.store.comments(
      widget.id,
      before: older && _rows.isNotEmpty ? _rows.last.id : 0,
    );
    if (!mounted) return;
    if (!older) _rows.clear();
    final known = _rows.map((c) => c.id).toSet();
    _rows.addAll(page.rows.where((c) => known.add(c.id)));
    _more = page.more;
  });

  Future<void> _send() => _run(() async {
    final comment = await widget.store.send(widget.id, _text.text);
    if (!mounted) return;
    _text.clear();
    _rows.removeWhere((c) => c.id == comment.id);
    _rows.insert(0, comment);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  });

  Future<void> _delete(OaComment comment) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa bình luận này?'),
        content: Text(
          comment.body,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _run(() async {
      await widget.store.remove(widget.id, comment);
      if (mounted) _rows.removeWhere((c) => c.id == comment.id);
    });
  }

  Widget _row(OaComment c) {
    final date = c.createdAt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.mauNenO.withValues(alpha: .65),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 5, 10, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      c.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (date != null)
                    Text(
                      DateFormat('HH:mm · dd/MM').format(date),
                      style: TextStyle(fontSize: 11, color: context.mauChuPhu),
                    ),
                  if (c.canDelete)
                    IconButton(
                      icon: const StudioIcon(
                        Icons.delete_outline_rounded,
                        size: 19,
                      ),
                      tooltip: 'Xóa bình luận',
                      onPressed: _busy ? null : () => _delete(c),
                    )
                  else
                    const SizedBox(height: 38),
                ],
              ),
              Text(
                c.body,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: context.mauChuChinh,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: .92,
        child: LayoutBuilder(
          builder: (context, size) {
            final compact = size.maxHeight < 275;
            final count = widget.store.counts(widget.id)?.comments ?? 0;
            return Column(
              children: [
                if (size.maxHeight >= 175)
                  Padding(
                    padding: const EdgeInsets.only(left: 18, right: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Bình luận ($count)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tải lại',
                          icon: const StudioIcon(Icons.refresh),
                          onPressed: _busy ? null : () => _load(),
                        ),
                        IconButton(
                          tooltip: 'Đóng',
                          icon: const StudioIcon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                if (_busy)
                  const LinearProgressIndicator(minHeight: 2)
                else
                  const Divider(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _load(),
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: _rows.length + 1,
                      itemBuilder: (context, i) {
                        if (i < _rows.length) return _row(_rows[i]);
                        if (_more) {
                          return TextButton(
                            onPressed: _busy ? null : () => _load(older: true),
                            child: const Text('Xem bình luận trước'),
                          );
                        }
                        if (_rows.isEmpty && !_busy && _error == null) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Hãy là người đầu tiên bình luận.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.mauChuPhu),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _error!,
                      maxLines: compact ? 1 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    compact ? 2 : 8,
                    8,
                    compact ? 2 : 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _text,
                          readOnly: _busy,
                          maxLines: compact ? 1 : 4,
                          minLines: 1,
                          maxLength: 1500,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.newline,
                          onChanged: (value) =>
                              widget.store._drafts[widget.id] = value,
                          decoration: InputDecoration(
                            counterText: '',
                            isDense: true,
                            hintText: 'Bình luận công khai…',
                            filled: true,
                            fillColor: context.mauNenO,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderSide: BorderSide.none,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _text,
                        builder: (_, value, child) => IconButton.filled(
                          tooltip: 'Gửi bình luận',
                          style: IconButton.styleFrom(
                            backgroundColor: Appearance.of(context).primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _busy || value.text.trim().isEmpty
                              ? null
                              : _send,
                          icon: const StudioIcon(Icons.send_rounded, size: 21),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
