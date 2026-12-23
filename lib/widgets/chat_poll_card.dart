import 'package:flutter/material.dart';
import '../models/chat_models.dart';

/// Nhãn và nút quyết định kích thước. Tỷ lệ chỉ tô vạch bên dưới,
/// kể cả khi toàn bộ lựa chọn đang có 0 phiếu.
class ChatPollCard extends StatefulWidget {
  final ChatMessage message;
  final Future<void> Function(ChatMessage, int)? onVote;
  final Future<void> Function(ChatMessage)? onRefresh;
  final BorderRadius radius;
  const ChatPollCard({
    super.key,
    required this.message,
    this.onVote,
    this.onRefresh,
    this.radius = const BorderRadius.all(Radius.circular(18)),
  });

  @override
  State<ChatPollCard> createState() => _ChatPollCardState();
}

class _ChatPollCardState extends State<ChatPollCard> {
  int? _busy;
  bool _error = false;
  @override
  void initState() {
    super.initState();
    if (widget.message.poll?.ready != true && widget.onRefresh != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.message.poll?.ready != true) _act(0);
      });
    }
  }

  Future<void> _act(int id) async {
    if (_busy != null) return;
    setState(() {
      _busy = id;
      _error = false;
    });
    try {
      if (id == 0) {
        await widget.onRefresh?.call(widget.message);
      } else {
        await widget.onVote?.call(widget.message, id);
      }
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final poll = widget.message.poll;
    final colors = Theme.of(context).colorScheme;
    final primary = colors.primary;
    final question = (poll?.cauHoi ?? '').isNotEmpty
        ? poll!.cauHoi
        : widget.message.noiDung ?? '';
    final total = poll?.tongLuotBinhChon ?? 0;
    final ready = poll?.ready == true;
    final closed = poll?.daKetThuc == true;
    final multiple = poll?.choPhepChonNhieu == true;
    return SizedBox(
      width: 310,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: widget.radius,
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 7, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.poll_rounded, color: primary, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      closed ? 'Đã kết thúc' : 'Bình chọn',
                      style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (widget.onRefresh != null)
                    IconButton(
                      onPressed: _busy == null ? () => _act(0) : null,
                      tooltip: 'Tải lại bình chọn',
                      icon: _busy == 0
                          ? _spinner()
                          : const Icon(Icons.refresh_rounded, size: 20),
                    ),
                ],
              ),
              Text(
                question.isEmpty ? 'Bình chọn trong cuộc trò chuyện' : question,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              if (ready) ...[
                if (!closed)
                  Text(
                    multiple
                        ? 'Có thể chọn nhiều phương án'
                        : 'Chọn một phương án',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                for (final option in poll!.options) ...[
                  const SizedBox(height: 9),
                  _option(context, option, total, multiple, closed),
                ],
                const SizedBox(height: 10),
                Text(
                  '$total lượt bình chọn',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ] else if (_busy == 0)
                const Text('Đang tải các lựa chọn…')
              else
                Text(
                  'Chưa tải được các lựa chọn.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              if (_error && ready)
                Text(
                  'Chưa xác nhận được. Hãy tải lại kết quả.',
                  style: TextStyle(color: colors.error),
                ),
              if ((!ready || _error) &&
                  widget.onRefresh != null &&
                  _busy == null)
                OutlinedButton(
                  onPressed: () => _act(0),
                  child: const Text('Tải lại kết quả'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _spinner() => const SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
  Widget _option(
    BuildContext context,
    PollOption option,
    int total,
    bool multiple,
    bool closed,
  ) {
    final c = Theme.of(context).colorScheme;
    final selected = option.toiDaChon;
    final enabled = _busy == null && !closed && widget.onVote != null;
    final icon = multiple
        ? (selected
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded)
        : (selected
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded);
    final ratio = total > 0 ? option.soPhieu / total : 0.0;
    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      child: Material(
        color: selected
            ? c.primary.withValues(alpha: .10)
            : c.onSurface.withValues(alpha: .045),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? c.primary : c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('poll-option-${option.id}'),
          onTap: enabled ? () => _act(option.id) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      if (_busy == option.id)
                        _spinner()
                      else
                        Icon(
                          icon,
                          color: selected ? c.primary : c.onSurfaceVariant,
                          size: 19,
                        ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          option.noiDung,
                          style: TextStyle(
                            color: c.onSurface,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 54),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${option.soPhieu}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.onSurface,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                LinearProgressIndicator(
                  value: ratio,
                  color: c.primary,
                  backgroundColor: c.outlineVariant.withValues(alpha: .38),
                  minHeight: 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
