import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../appearance.dart';

/// Keep system chrome, tab contrast and margins consistent across tools.
class UtilityBar extends StatelessWidget implements PreferredSizeWidget {
  const UtilityBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.bottom,
    this.leading,
  });

  final String title;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;
  final Widget? leading;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return AppBar(
      centerTitle: false,
      toolbarHeight: kToolbarHeight,
      leading: leading,
      titleSpacing: 12,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(title, maxLines: 1, style: theme.textTheme.titleLarge),
      ),
      actions: [...actions, const SizedBox(width: 6)],
      bottom: bottom,
      backgroundColor: theme.scaffoldBackgroundColor,
      foregroundColor: c.onSurface,
      iconTheme: IconThemeData(color: c.onSurface),
      actionsIconTheme: IconThemeData(color: c.onSurface),
      systemOverlayStyle: (theme.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
    );
  }
}

class UtilityTabs extends StatelessWidget implements PreferredSizeWidget {
  const UtilityTabs({super.key, required this.controller, required this.labels});
  final TabController controller;
  final List<String> labels;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 660),
        height: 50,
        margin: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: c.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(17),
        ),
        child: TabBar(
          controller: controller,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerHeight: 0,
          indicator: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(color: Color(0x110c1832), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          labelPadding: const EdgeInsets.symmetric(horizontal: 5),
          splashBorderRadius: BorderRadius.circular(14),
          labelColor: c.primary,
          unselectedLabelColor: c.onSurfaceVariant,
          labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          tabs: [
            for (final label in labels)
              Tab(height: 44, child: FittedBox(fit: BoxFit.scaleDown, child: Text(label))),
          ],
        ),
      ),
    );
  }
}

class UtilityPanel extends StatelessWidget {
  const UtilityPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(Appearance.of(context).radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(color: Color(0x060c1832), blurRadius: 16, offset: Offset(0, 5)),
        ],
      ),
      child: Material(
        color: color ?? c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
