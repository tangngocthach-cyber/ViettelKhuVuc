import 'package:flutter/material.dart';
import '../appearance.dart';
import '../theme.dart';

/// Desktop UI is platform-specific, not a wider version of the mobile shell.
bool isWindowsWorkspace(BuildContext context) =>
    Theme.of(context).platform == TargetPlatform.windows;

class WindowsHeading extends StatelessWidget {
  const WindowsHeading(this.title, {super.key, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800, color: context.mauChuChinh,
                  letterSpacing: -.5,
                )),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: TextStyle(color: context.mauChuPhu)),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class WindowsPanel extends StatelessWidget {
  const WindowsPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.mauNenThe,
        border: Border.all(color: context.mauVien),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class WindowsSidebar extends StatelessWidget {
  const WindowsSidebar({
    super.key, required this.selected, required this.onSelect,
    required this.unread, required this.expanded, required this.onToggle,
  });
  final int selected;
  final int unread;
  final bool expanded;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggle;
  static const labels = ['Trang chủ', 'Cộng đồng', 'Chat', 'Tài khoản'];
  static const icons = [Icons.dashboard_outlined, Icons.grid_view_rounded,
    Icons.forum_outlined, Icons.manage_accounts_outlined];

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = scheme.onSurface;
    final iconColor = scheme.onSurfaceVariant;
    final muted = a.accent.withValues(alpha: a.dark ? .19 : .09);
    Widget destination(int i) {
      final active = selected == i;
      final glyph = Icon(icons[i], color: active ? a.accent : iconColor, size: 23);
      final badge = i == 2 && unread > 0
          ? Badge(label: Text(unread > 99 ? '99+' : '$unread'), child: glyph)
          : glyph;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Tooltip(
          message: '${labels[i]} · Ctrl+${i + 1}',
          child: Material(
            color: active ? muted : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => onSelect(i),
              child: Semantics(
                selected: active,
                child: SizedBox(
                  height: 47,
                  child: Row(
                    children: [
                      Container(width: 3, height: 28, decoration: BoxDecoration(
                        color: active ? a.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                      )),
                      if (expanded) const SizedBox(width: 11),
                      if (expanded) badge else Expanded(child: Center(child: badge)),
                      if (expanded) ...[
                        const SizedBox(width: 12),
                        Expanded(child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 14, color: active ? a.accent : text))),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      width: expanded ? 222 : 68,
      decoration: BoxDecoration(color: context.mauNenThe,
        border: Border(right: BorderSide(color: context.mauVien))),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(expanded ? 15 : 10, 19, expanded ? 12 : 10, 17),
            child: Row(
              mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image.asset('assets/images/logo-vinhhung.png', width: 42, height: 42),
                ),
                if (expanded) ...[
                  const SizedBox(width: 10),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Viettel Khu Vực', maxLines: 1,
                        style: TextStyle(color: text, fontWeight: FontWeight.w800, fontSize: 14)),
                      Text('Windows', style: TextStyle(color: iconColor, fontSize: 11)),
                    ],
                  )),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 10),
          for (final i in [0, 1, 2, 3]) destination(i),
          const Spacer(),
          if (MediaQuery.sizeOf(context).width >= 850) const Divider(height: 1),
          if (MediaQuery.sizeOf(context).width >= 850) Padding(
            padding: const EdgeInsets.all(9),
            child: Tooltip(
              message: expanded ? 'Thu gọn thanh điều hướng' : 'Mở rộng thanh điều hướng',
              child: IconButton(
                onPressed: onToggle,
                icon: Icon(expanded ? Icons.menu_open_rounded : Icons.menu_rounded),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
