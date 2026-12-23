import '../../models/chat_models.dart';

/// Chỉ tin nhận từ GET mới tăng con trỏ. POST có thể trả về ID 42
/// trong lúc một tin đến có ID 41 vẫn đang trên đường truyền.
class ChatTimeline {
  final List<ChatMessage> messages = [];
  final Set<int> _ids = {};
  int cursor = 0;
  bool pollUpdated = false;

  List<ChatMessage> merge(Iterable<ChatMessage> batch, {bool polled = false}) {
    pollUpdated = false;
    final added = <ChatMessage>[];
    for (final message in batch) {
      if (message.id <= 0) continue;
      if (polled && message.id > cursor) cursor = message.id;
      if (_ids.add(message.id)) {
        added.add(message);
      } else if (message.loai == 'poll' && message.poll?.ready == true) {
        // GET có thể bổ sung lựa chọn cho POST cũ. Không ghi đè
        // phiếu người dùng vừa cập nhật bằng kết quả GET đến muộn.
        for (final existing in messages.followedBy(added)) {
          if (existing.id == message.id &&
              existing.conversationId == message.conversationId &&
              existing.loai == 'poll' &&
              existing.poll?.ready != true &&
              !existing.daThuHoi) {
            existing.poll = message.poll;
            pollUpdated = true;
            break;
          }
        }
      }
    }
    if (added.isNotEmpty) {
      messages.addAll(added);
      messages.sort((a, b) => a.id.compareTo(b.id));
    }
    return added;
  }
}

String chatSearchKey(String text) {
  var s = text.toLowerCase().trim();
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  for (final group in groups.entries) {
    s = s.replaceAll(RegExp('[${group.value}]'), group.key);
  }
  return s.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
}
