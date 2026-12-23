import 'dart:math';

import '../../models/chat_models.dart';

enum SendState { sending, uncertain, rejected }

/// Trạng thái cục bộ, không dùng ID âm chung với con trỏ đọc tin trên máy chủ.
class PendingSend {
  static final _random = Random.secure();

  final String clientId = List.generate(
    16,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  final int conversationId;
  final int afterId;
  final String? text;
  final int? replyId;
  final String? attachment;
  final DateTime started = DateTime.now();
  SendState state = SendState.sending;

  PendingSend({
    required this.conversationId,
    required this.afterId,
    required this.text,
    this.replyId,
    this.attachment,
  });

  bool _matches(ChatMessage message) {
    if (conversationId != message.conversationId) return false;
    final key = message.clientMessageId;
    if (key != null && key.isNotEmpty) return key == clientId;

    // Tương thích máy chủ cũ chỉ khi có một tin chữ KHỚP từ chính tài khoản
    // hiện tại vừa xuất hiện trong phần lịch sử mới tải, không quét tin cũ.
    if (state == SendState.rejected ||
        attachment != null ||
        message.id <= afterId ||
        message.loai != 'text' ||
        message.daThuHoi ||
        message.replyTo?.id != replyId ||
        text?.trim() != message.noiDung?.trim()) {
      return false;
    }
    return DateTime.now().difference(started) < const Duration(minutes: 2);
  }
}

class ChatOutbox {
  final List<PendingSend> pending = [];

  bool get waiting => pending.any((p) => p.state == SendState.sending);

  /// Chỉ gọi với dòng mới từ ChatTimeline.merge. Mỗi ID về đúng một lần,
  /// dù GET tới trước POST hay người dùng gõ hai câu giống hệt nhau.
  void reconcile(Iterable<ChatMessage> fresh, String? userId) {
    for (final message in fresh) {
      if (pending.isEmpty) return;
      if (message.id <= 0 || !message.laCuaNguoi(userId)) continue;
      final index = pending.indexWhere((p) => p._matches(message));
      if (index >= 0) pending.removeAt(index);
    }
  }
}
