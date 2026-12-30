import '../../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../appearance.dart';
import '../../theme.dart';

/// Phần gõ độc lập với danh sách tin. Gõ tiếng Việt không dựng lại lịch sử.
class ChatComposer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final bool busy, emoji, compact;
  final String hint;
  final VoidCallback? onDictate;
  final VoidCallback onAdd, onEmoji, onSend, onMic, onTap, onCancel;
  final ValueChanged<String> onChanged;
  final GestureLongPressStartCallback onHold;
  final GestureLongPressMoveUpdateCallback onDrag;
  final GestureLongPressEndCallback onRelease;

  const ChatComposer({
    super.key,
    required this.controller,
    required this.focus,
    required this.busy,
    required this.emoji,
    required this.compact,
    required this.hint,
    required this.onAdd,
    required this.onEmoji,
    required this.onSend,
    required this.onMic,
    this.onDictate,
    required this.onTap,
    required this.onChanged,
    required this.onHold,
    required this.onDrag,
    required this.onRelease,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(23),
      borderSide: BorderSide.none,
    );
    void submit() {
      if (!busy &&
          controller.text.trim().isNotEmpty &&
          controller.value.composing.isCollapsed)
        onSend();
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): submit,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): submit,
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: 'Đính kèm và nhãn dán',
              onPressed: busy ? null : onAdd,
              icon: const StudioIcon(
                Icons.add_circle_rounded,
                size: 27,
              ),
              color: Appearance.of(context).accent,
            ),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focus,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: compact ? 2 : 5,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.32,
                  color: context.mauChuChinh,
                ),
                onChanged: onChanged,
                scrollPadding: const EdgeInsets.only(bottom: 12),
                cursorColor: Appearance.of(context).accent,
                onTap: onTap,
                decoration: InputDecoration(
                  hintText: hint,
                  hintMaxLines: 1,
                  filled: true,
                  fillColor: context.mauNenO,
                  contentPadding: const EdgeInsets.fromLTRB(15, 12, 0, 12),
                  border: border,
                  enabledBorder: border,
                  focusedBorder: border.copyWith(
                    borderSide: BorderSide(
                      color: Appearance.of(
                        context,
                      ).accent.withValues(alpha: .45),
                    ),
                  ),
                  suffixIcon: IconButton(
                    tooltip: emoji ? 'Bàn phím' : 'Biểu cảm',
                    icon: StudioIcon(
                      emoji
                          ? Icons.keyboard_rounded
                          : Icons.sentiment_satisfied_alt_rounded,
                    ),
                    onPressed: onEmoji,
                    color: context.mauChuPhu,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                if (busy) {
                  return const SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  );
                }
                if (value.text.trim().isEmpty && onDictate != null) {
                  return IconButton.filled(
                    tooltip: 'Đọc câu hỏi bằng tiếng Việt',
                    onPressed: onDictate,
                    style: IconButton.styleFrom(
                      backgroundColor: Appearance.of(context).primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.mic_rounded, size: 25),
                  );
                }
                if (value.text.trim().isEmpty) {
                  return IconButton(
                    tooltip: 'Ghi âm',
                    onPressed: onMic,
                    color: Appearance.of(context).accent,
                    icon: const StudioIcon(Icons.mic_none_rounded, size: 26),
                  );
                }
                return GestureDetector(
                  onLongPressStart: onHold,
                  onLongPressMoveUpdate: onDrag,
                  onLongPressEnd: onRelease,
                  onLongPressCancel: onCancel,
                  child: IconButton.filled(
                    tooltip: 'Gửi · Ctrl + Enter',
                    style: IconButton.styleFrom(
                      backgroundColor: Appearance.of(context).primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: submit,
                    icon: const StudioIcon(Icons.arrow_upward_rounded),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
