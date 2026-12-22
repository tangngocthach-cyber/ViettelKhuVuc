import '../../models/chat_models.dart';

/// Chỉ tin nhận từ GET mới tăng con trỏ. POST có thể trả về ID 42
/// trong lúc một tin đến có ID 41 vẫn đang trên đường truyền.
class ChatTimeline {
  final List<ChatMessage> messages = [];
  final Set<int> _ids = {};
  int cursor = 0;

  List<ChatMessage> merge(Iterable<ChatMessage> batch, {bool polled = false}) {
    final added = <ChatMessage>[];
    for (final message in batch) {
      if (message.id <= 0) continue;
      if (polled && message.id > cursor) cursor = message.id;
      if (_ids.add(message.id)) added.add(message);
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
