import 'package:flutter/material.dart';
import '../../models/chat_models.dart';

typedef CreatePoll =
    Future<ChatMessage?> Function(String, List<String>, bool, bool);

class ChatPollForm extends StatefulWidget {
  final CreatePoll submit;
  const ChatPollForm({super.key, required this.submit});
  @override
  State<ChatPollForm> createState() => _ChatPollFormState();
}

class _ChatPollFormState extends State<ChatPollForm> {
  final question = TextEditingController();
  final options = [TextEditingController(), TextEditingController()];
  bool multiple = false, busy = false, checkOnly = false;
  String? error;
  @override
  void dispose() {
    question.dispose();
    for (final c in options) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (busy) return;
    final q = question.text.trim();
    final choices = options
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    FocusScope.of(context).unfocus();
    if (q.isEmpty || choices.length < 2) {
      setState(() => error = 'Nhập câu hỏi và ít nhất hai lựa chọn.');
      return;
    }
    if (choices.map((v) => v.toLowerCase()).toSet().length != choices.length) {
      setState(() => error = 'Các lựa chọn phải khác nhau.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final message = await widget.submit(q, choices, multiple, checkOnly);
      if (!mounted) return;
      if (message != null) {
        Navigator.pop(context, message);
        return;
      }
      setState(() {
        busy = false;
        error = 'Không tạo được bình chọn. Kiểm tra nội dung rồi thử lại.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        checkOnly = true;
        error = 'Chưa nhận được xác nhận. Kiểm tra lại để tránh tạo trùng.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = busy || checkOnly;
    final color = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !busy,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.poll_rounded, color: color.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tạo bình chọn',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: question,
                  enabled: !locked,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Câu hỏi',
                    border: OutlineInputBorder(),
                  ),
                ),
                for (final (i, ctrl) in options.indexed) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: ObjectKey(ctrl),
                    enabled: !locked,
                    controller: ctrl,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: i == options.length - 1
                        ? TextInputAction.done
                        : TextInputAction.next,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      labelText: 'Lựa chọn ${i + 1}',
                      suffixIcon: options.length == 2 || locked
                          ? null
                          : IconButton(
                              tooltip: 'Bỏ lựa chọn ${i + 1}',
                              icon: const Icon(
                                Icons.remove_circle_outline_rounded,
                              ),
                              onPressed: () {
                                setState(() => options.remove(ctrl));
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  ctrl.dispose();
                                });
                              },
                            ),
                    ),
                  ),
                ],
                if (options.length < 10 && !locked)
                  TextButton.icon(
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Thêm lựa chọn'),
                    onPressed: () =>
                        setState(() => options.add(TextEditingController())),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: multiple,
                  onChanged: locked
                      ? null
                      : (v) => setState(() => multiple = v ?? false),
                  title: const Text('Cho phép chọn nhiều phương án'),
                ),
                if (error != null)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(error!, style: TextStyle(color: color.error)),
                    ),
                  ),
                FilledButton(
                  onPressed: busy ? null : _save,
                  child: busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(checkOnly ? 'Kiểm tra lại' : 'Tạo bình chọn'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
