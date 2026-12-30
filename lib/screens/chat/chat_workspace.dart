import 'package:flutter/material.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../theme.dart';
import 'chat_timeline.dart';

enum InboxTab {
  all('Tất cả'), unread('Chưa đọc'), favorite('Yêu thích'), group('Nhóm'),
  direct('Cá nhân'), official('OA'), pins('Đã ghim'), hidden('Đã ẩn');
  final String label;
  const InboxTab(this.label);
}

int unreadOf(ChatConversation c) => c.soTinChuaDoc + c.soTinChuaDocHotro;

List<ChatConversation> inboxRows(Iterable<ChatConversation> source, {
  required InboxTab tab, required String query,
  Set<int> hidden = const {}, Set<int> pins = const {}, Set<int> stars = const {},
}) {
  final term = chatSearchKey(query);
  final top = <ChatConversation>[], pinned = <ChatConversation>[], rest = <ChatConversation>[];
  for (final c in source) {
    final isHidden = hidden.contains(c.id);
    final unread = unreadOf(c) > 0;
    if (tab == InboxTab.hidden) {
      if (!isHidden) continue;
    } else if (isHidden && !unread) {
      // Only an exact name search can reveal a hidden conversation outside its folder.
      if (term.isEmpty || term != chatSearchKey(c.ten)) continue;
    }
    final match = switch (tab) {
      InboxTab.unread => unread,
      InboxTab.favorite => stars.contains(c.id),
      InboxTab.pins => pins.contains(c.id),
      InboxTab.group => c.loai == 'nhom',
      InboxTab.direct => c.loai == 'ca_nhan' && !c.laCloud && !c.laTroLy && !c.laOa,
      InboxTab.official => c.laOa || c.laHopThuOa,
      _ => true,
    };
    if (!match) continue;
    if (term.isNotEmpty && !chatSearchKey("${c.ten} ${c.lastMessageSender ?? ''} ${c.lastMessagePreview ?? ''}").contains(term)) continue;
    (c.laOa || c.laTroLy ? top : pins.contains(c.id) ? pinned : rest).add(c);
  }
  return [...top, ...pinned, ...rest];
}

/// The same control is used for inbox folders and member roles.
class ChatFilters extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  const ChatFilters({super.key, required this.labels, required this.selected, required this.onSelect});
  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Padding(padding: const EdgeInsets.only(right: 6),
            child: Semantics(selected: selected == i, child: TextButton(
              key: ValueKey('filter-$i'),
              onPressed: () => onSelect(i),
              style: TextButton.styleFrom(
                foregroundColor: selected == i ? accent : context.mauChuPhu,
                backgroundColor: selected == i ? accent.withValues(alpha: .11) : Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                minimumSize: const Size(40, 36),
                shape: const StadiumBorder(),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: selected == i ? FontWeight.w800 : FontWeight.w600, fontSize: 13),
              ), child: Text(labels[i]),
            ))),
      ]),
    );
  }
}

class ChatSearchBox extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  const ChatSearchBox({super.key, required this.controller, required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller, onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint, hintMaxLines: 1, isDense: true,
      hintStyle: TextStyle(fontSize: 14, color: context.mauChuPhu),
      prefixIcon: const Icon(Icons.search_rounded, size: 22),
      suffixIcon: controller.text.isEmpty ? null : IconButton(
        tooltip: 'Xóa tìm kiếm', icon: const Icon(Icons.close_rounded, size: 20),
        onPressed: () {controller.clear(); onChanged('');}),
      filled: true, fillColor: context.mauNenO,
      border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.circular(16)),
      focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Appearance.of(context).accent), borderRadius: BorderRadius.circular(16)),
    ),
  );
}

bool canRemoveMember({required int actor, required String role, required bool admin,
    required ChatGroupMember target}) {
  if (actor <= 0 || target.customerId <= 0 || actor == target.customerId || target.laTruongNhom) return false;
  return admin || role == 'truong_nhom' || (role == 'pho_nhom' && target.vaiTro == 'thanh_vien');
}

List<ChatGroupMember> filterMembers(List<ChatGroupMember> all, int filter, String query) {
  final key = chatSearchKey(query);
  return all.where((m) {
    if (filter == 1 && !m.dangOnline) return false;
    if (filter == 2 && !m.laTruongNhom && !m.laPhoNhom) return false;
    return key.isEmpty || chatSearchKey('${m.name} ${m.email} ${m.tenVaiTro}').contains(key);
  }).toList();
}
