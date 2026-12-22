import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../services/chat_service.dart';
import '../../theme.dart';

class ChatSearchScreen extends StatefulWidget {
  final int conversationId;
  const ChatSearchScreen({super.key, required this.conversationId});

  @override
  State<ChatSearchScreen> createState() => _ChatSearchScreenState();
}

class _ChatSearchScreenState extends State<ChatSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _ketQua = [];
  bool _dangTim = false;
  bool _loi = false;
  int _phien = 0;

  void _timKiem(String text, {bool ngay = false}) {
    _debounce?.cancel();
    final phien = ++_phien;
    final key = text.trim();
    setState(() {
      _loi = false;
      _ketQua = [];
      _dangTim = key.length >= 2;
    });
    if (!_dangTim) return;
    _debounce = Timer(
      ngay ? Duration.zero : const Duration(milliseconds: 300),
      () async {
        try {
          final ds = await ChatService.searchMessages(
            widget.conversationId,
            key,
          );
          if (mounted && _phien == phien) _ketQua = ds;
        } catch (_) {
          if (mounted && _phien == phien) _loi = true;
        } finally {
          // Không cho một câu tìm cũ ghi đè câu mới hoặc khôi phục kết quả sau khi xóa.
          if (mounted && _phien == phien) setState(() => _dangTim = false);
        }
      },
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: const Text('Tìm tin nhắn'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: context.mauNenO,
                      hintText: 'Tìm trong hội thoại',
                      hintMaxLines: 1,
                      prefixIcon: const StudioIcon(Icons.search_rounded),
                      suffixIcon:
                          _controller.text.isEmpty
                              ? null
                              : IconButton(
                                tooltip: 'Xóa tìm kiếm',
                                icon: const StudioIcon(Icons.clear_rounded),
                                onPressed: () {
                                  _controller.clear();
                                  _timKiem('');
                                },
                              ),
                    ),
                    onChanged: _timKiem,
                    onSubmitted: (s) => _timKiem(s, ngay: true),
                  ),
                ),
                if (_dangTim)
                  const LinearProgressIndicator()
                else if (_loi)
                  TextButton.icon(
                    icon: const StudioIcon(Icons.refresh_rounded),
                    label: const Text('Chưa tải được · Thử lại'),
                    onPressed: () => _timKiem(_controller.text, ngay: true),
                  )
                else if (_ketQua.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        _controller.text.trim().length < 2
                            ? 'Nhập ít nhất 2 ký tự'
                            : 'Không tìm thấy tin nhắn phù hợp',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.mauChuPhu),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: _ketQua.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final tin = _ketQua[i];
                        final thoiGian = DateTime.tryParse(
                          '${tin['created_at'] ?? ''}',
                        );
                        final text = '${tin['noi_dung'] ?? ''}';
                        return ListTile(
                          title: Text(
                            '${tin['sender_name'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (thoiGian != null)
                                Text(
                                  DateFormat(
                                    'dd/MM/yyyy · HH:mm',
                                  ).format(thoiGian),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.mauChuPhu,
                                  ),
                                ),
                            ],
                          ),
                          trailing:
                              text.isEmpty
                                  ? null
                                  : IconButton(
                                    tooltip: 'Sao chép',
                                    icon: const StudioIcon(
                                      Icons.copy_rounded,
                                      size: 20,
                                    ),
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: text),
                                      );
                                      if (context.mounted)
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Đã sao chép tin nhắn.',
                                            ),
                                          ),
                                        );
                                    },
                                  ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
