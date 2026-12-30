import 'package:flutter/material.dart';
import 'icon_grid_view.dart';

/// Receives the same already-authorized list as the current navigation surface.
/// This widget does not fetch or store permissions, URLs or tool catalogs.
class SiteMapList extends StatelessWidget {
  const SiteMapList({super.key, required this.items, this.onOpen, this.onPin});
  final List<GridModuleItem> items;
  final ValueChanged<GridModuleItem>? onOpen;
  final ValueChanged<GridModuleItem>? onPin;
  @override
  Widget build(BuildContext context) => IconGridView(
    items: items,
    cuonRieng: false,
    onOpen: onOpen,
    onPin: onPin,
  );
}

/// A tree section reuses the existing grid and its exact navigation actions.
class SiteMapSection extends StatelessWidget {
  const SiteMapSection({super.key, required this.title, required this.items,
    this.onOpen, this.onPin, this.open = true});
  final String title;
  final List<GridModuleItem> items;
  final ValueChanged<GridModuleItem>? onOpen;
  final ValueChanged<GridModuleItem>? onPin;
  final bool open;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ExpansionTile(
        key: ValueKey('$title:$open'),
        initiallyExpanded: open,
        leading: const Icon(Icons.account_tree_outlined),
        title: Text(title),
        trailing: Text('${items.length}'),
        children: [
          SiteMapList(items: items, onOpen: onOpen, onPin: onPin),
        ],
      ),
    );
  }
}
