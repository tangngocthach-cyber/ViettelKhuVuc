import '../icon_collection.dart';
import 'package:flutter/material.dart';

import '../appearance.dart';
import '../theme.dart';
import '../widgets/icon_grid_view.dart';
import '../widgets/custom_color_dialog.dart';
import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';

/// Thử cục bộ trên trang này. Chỉ cập nhật cả ứng dụng khi lưu thành công.
class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key});
  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  Appearance draft = themeController.appearance;
  ThemeMode mode = themeController.themeMode;
  int play = 0;
  final collectionKey = GlobalKey();
  bool saving = false;

  void edit(Appearance next) => setState(() => draft = next);

  Future<void> apply() async {
    if (saving) return;
    setState(() => saving = true);
    final ok = await themeController.save(draft, mode);
    if (!mounted) return;
    setState(() => saving = false);
    final messenger = ScaffoldMessenger.of(context);
    if (ok) {
      Navigator.of(context).pop();
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Đã áp dụng ${draft.custom ? "giao diện cá nhân" : draft.name}'
                : 'Chưa lưu được giao diện. Vui lòng thử lại.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = switch (mode) {
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
    };
    return Theme(
      data: AppTheme.compose(draft, brightness),
      child: Builder(builder: page),
    );
  }

  Widget page(BuildContext context) {
    final a = Appearance.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 870;
    final reduce =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final sceneBox = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Preview(
          wide: wide,
          replay: a.motion && !reduce ? () => setState(() => play++) : null,
          play: play,
        ),
        title(
          context,
          'Chủ đề',
          end: themeController.mine == null
              ? null
              : TextButton.icon(
                  key: const ValueKey('restore-mine'),
                  onPressed: () => edit(
                    themeController.mine!.copyWith(motion: draft.motion),
                  ),
                  icon: const StudioIcon(Icons.bookmark_rounded, size: 16),
                  label: const Text('Của tôi'),
                ),
        ),
        LayoutBuilder(
          builder: (ctx, box) {
            final columns =
                box.maxWidth < 320 ||
                    MediaQuery.textScalerOf(ctx).scale(12) > 13.5
                ? 3
                : 5;
            const labels = ['Bộ gốc', 'Đỏ tươi Viettel', 'Sắc nắng'];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var group = 0; group < labels.length; group++) ...[
                  Padding(
                    padding: EdgeInsets.only(
                      top: group == 0 ? 4 : 14,
                      bottom: 6,
                    ),
                    child: Text(
                      labels[group],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.mauChuChinh,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 8,
                    children: [
                      for (final scene in Scene.values.skip(group * 5).take(5))
                        SizedBox(
                          width: ((box.maxWidth - (columns - 1) * 6) / columns)
                              .floorToDouble(),
                          child: _SceneButton(
                            scene,
                            selected: a.scene == scene,
                            onPick: () => edit(
                              Appearance.preset(
                                scene,
                                motion: a.motion,
                              ).copyWith(
                                collection: a.collection,
                                textScale: a.textScale,
                                iconScale: a.iconScale,
                                tileScale: a.tileScale,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _Options<ThemeMode>(
          id: 'mode',
          values: ThemeMode.values,
          selected: mode,
          labels: const ['Hệ thống', 'Sáng', 'Tối'],
          content: (v) => StudioIcon(
            [
              Icons.brightness_auto_rounded,
              Icons.light_mode_outlined,
              Icons.dark_mode_outlined,
            ][v.index],
            size: 19,
          ),
          horizontal: true,
          onChanged: (next) => setState(() => mode = next),
        ),
      ],
    );
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(
          context,
          'Kích thước hiển thị',
          first: wide,
          end: TextButton(
            key: const ValueKey('size-reset'),
            onPressed: a.coRieng
                ? () => edit(draft.copyWith(textScale: 1, iconScale: 1, tileScale: 1))
                : null,
            child: const Text('Về mặc định'),
          ),
        ),
        _KeoCo(
          id: 'size-text',
          ten: 'Chữ',
          value: a.textScale,
          min: coChuMin,
          max: coChuMax,
          onChanged: (v) => edit(draft.copyWith(textScale: v)),
        ),
        _KeoCo(
          id: 'size-icon',
          ten: 'Biểu tượng',
          value: a.iconScale,
          min: coBieuTuongMin,
          max: coBieuTuongMax,
          onChanged: (v) => edit(draft.copyWith(iconScale: v)),
        ),
        _KeoCo(
          id: 'size-tile',
          ten: 'Khung biểu tượng',
          value: a.tileScale,
          min: coKhungMin,
          max: coKhungMax,
          onChanged: (v) => edit(draft.copyWith(tileScale: v)),
        ),
        // Xem thử đúng ô biểu tượng ngoài Trang chủ. Cỡ chữ tính theo bản nháp.
        Builder(
          builder: (context) {
            final mq = MediaQuery.of(context);
            final heSo = a.textScale / themeController.appearance.textScale;
            return MediaQuery(
              data: mq.copyWith(
                textScaler: heSo == 1 ? mq.textScaler : CoChuTheoYeuCau(mq.textScaler, heSo),
              ),
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: IconGridView(
                    cuonRieng: false,
                    items: [
                      for (final (icon, ten) in const [
                        (Icons.receipt_long_rounded, 'Bill cước'),
                        (Icons.map_rounded, 'Bản đồ'),
                        (Icons.forum_rounded, 'Cộng đồng'),
                        (Icons.person_rounded, 'Tài khoản'),
                      ])
                        GridModuleItem(icon: icon, label: ten, onTap: () {}),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        title(context, 'Bộ biểu tượng'),
        _CollectionPicker(
          key: collectionKey,
          onPick: (v) => edit(draft.copyWith(collection: v)),
        ),
        if (a.collection == IconCollection.classic) ...[
          title(context, 'Nét biểu tượng'),
          _Options<IconPack>(
            id: 'pack',
            values: IconPack.values,
            selected: a.icons,
            labels: IconPack.values.map((e) => e.label).toList(),
            content: (pack) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final icon in [Icons.home_rounded, Icons.forum_rounded])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: StudioIcon(icon, pack: pack, size: 22),
                  ),
              ],
            ),
            onChanged: (v) => edit(draft.copyWith(icons: v)),
          ),
          title(context, 'Nền biểu tượng'),
          _Options<IconTile>(
            id: 'tile',
            values: IconTile.values,
            selected: a.tile,
            labels: IconTile.values.map((e) => e.label).toList(),
            content: (tile) => _SampleIcon(Icons.grid_view_rounded, tile: tile),
            onChanged: (v) => edit(draft.copyWith(tile: v)),
          ),
        ],
        title(
          context,
          'Màu chủ đạo',
          end: TextButton(
            onPressed: draft.colorValue == null
                ? null
                : () => edit(draft.copyWith(clearColor: true)),
            child: const Text('Theo chủ đề'),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 2,
          runSpacing: 5,
          children: [
            for (final color in [
              for (final scene in Scene.values) scene.seed,
              0xff263653,
            ])
              IconButton(
                key: ValueKey('accent-$color'),
                tooltip: '#${hex(Color(color))}',
                constraints: const BoxConstraints(minHeight: 40, minWidth: 38),
                padding: const EdgeInsets.all(3),
                onPressed: () => edit(
                  draft.copyWith(
                    colorValue: color,
                    clearColor: color == draft.scene.seed,
                  ),
                ),
                icon: CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(color),
                  child: a.seed.toARGB32() == color
                      ? const StudioIcon(
                          Icons.check_rounded,
                          size: 21,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
            IconButton.filledTonal(
              key: const ValueKey('custom-color'),
              tooltip: 'Pha màu theo ý bạn',
              onPressed: () async {
                final picked = await pickStudioColor(context, draft.seed);
                if (mounted && picked != null)
                  edit(
                    draft.copyWith(
                      colorValue: picked.toARGB32(),
                      clearColor: picked.toARGB32() == draft.scene.seed,
                    ),
                  );
              },
              icon: const StudioIcon(Icons.colorize_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '#${hex(draft.seed)}  ·  Sắc độ tự điều chỉnh để dễ đọc.',
          style: TextStyle(fontSize: 12, color: context.mauChuPhu),
        ),
        title(
          context,
          'Độ bo góc',
          end: Text(
            '${a.radius.round()} px',
            style: TextStyle(color: a.accent, fontWeight: FontWeight.w700),
          ),
        ),
        Slider(
          key: const ValueKey('theme-radius'),
          value: a.radius,
          min: 8,
          max: 28,
          divisions: 20,
          onChanged: (v) => edit(draft.copyWith(radius: v)),
          semanticFormatterCallback: (v) => '${v.round()} điểm',
        ),
        Card(
          child: SwitchListTile.adaptive(
            key: const ValueKey('theme-motion'),
            value: a.motion,
            title: const Text(
              'Hiệu ứng ánh sáng',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: Text(
              reduce
                  ? 'Thiết bị đang giới hạn chuyển động.'
                  : 'Ánh sáng lướt một lần khi mở màn hình.',
              style: const TextStyle(fontSize: 12),
            ),
            onChanged: (value) => edit(draft.copyWith(motion: value)),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Khi áp dụng, bộ tùy chỉnh gần nhất được lưu trong “Của tôi” trên thiết bị này.',
          style: TextStyle(color: context.mauChuPhu, fontSize: 12.5),
        ),
      ],
    );
    Widget scroll(Widget child, String id) => SingleChildScrollView(
      key: PageStorageKey('theme-scroll-$id'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: child,
    );
    return PopScope(
      canPop: !saving,
      child: AbsorbPointer(
        absorbing: saving,
        child: Scaffold(
          appBar: AppBar(
            flexibleSpace: const StudioBackdrop(
              compact: true,
              child: SizedBox.expand(),
            ),
            title: const Text('Giao diện'),
            actions: [
              IconButton(
                tooltip: 'Chọn bộ biểu tượng',
                key: const ValueKey('jump-icons'),
                icon: const Icon(Icons.apps_rounded),
                onPressed: () {
                  final target = collectionKey.currentContext;
                  if (target != null)
                    Scrollable.ensureVisible(
                      target,
                      alignment: 0,
                      duration: a.motion && !reduce
                          ? const Duration(milliseconds: 260)
                          : Duration.zero,
                    );
                },
              ),
              IconButton(
                tooltip: 'Khôi phục mặc định',
                key: const ValueKey('theme-reset'),
                onPressed: () => setState(() {
                  draft = const Appearance();
                  mode = ThemeMode.system;
                }),
                icon: const StudioIcon(Icons.restore_rounded),
              ),
            ],
          ),
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1100 : 580),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: scroll(sceneBox, 'preview')),
                          Expanded(child: scroll(controls, 'controls')),
                        ],
                      )
                    : scroll(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [sceneBox, controls],
                        ),
                        'page',
                      ),
              ),
            ),
          ),
          bottomNavigationBar: Material(
            color: context.mauNenThe,
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Hủy'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          key: const ValueKey('apply-theme'),
                          onPressed: apply,
                          icon: saving
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const StudioIcon(Icons.check_rounded, size: 20),
                          label: Text(saving ? 'Đang lưu…' : 'Áp dụng'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String hex(Color color) =>
      color.toARGB32().toRadixString(16).substring(2).toUpperCase();
  Widget title(
    BuildContext context,
    String text, {
    Widget? end,
    bool first = false,
  }) => Padding(
    padding: EdgeInsets.only(
      top: first
          ? 0
          : end == null
          ? 20
          : 9,
      bottom: end == null ? 10 : 1,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (end != null) end,
      ],
    ),
  );
}

class _KeoCo extends StatelessWidget {
  const _KeoCo({
    required this.id,
    required this.ten,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final String id, ten;
  final double value, min, max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final phanTram = '${(value * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(ten, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
            Text(
              phanTram,
              style: TextStyle(color: Appearance.of(context).accent, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        Slider(
          key: ValueKey(id),
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: ((max - min) * 20).round(),
          label: phanTram,
          // Làm tròn để nấc 100% đúng bằng 1.0 (mặc định).
          onChanged: (v) => onChanged((v * 20).round() / 20),
          semanticFormatterCallback: (v) => '$ten ${(v * 100).round()} phần trăm',
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.wide,
    required this.play,
    required this.replay,
  });
  final bool wide;
  final int play;
  final VoidCallback? replay;
  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          StudioBackdrop(
            key: ValueKey(play),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              constraints: BoxConstraints(minHeight: wide ? 205 : 105),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.custom ? 'CỦA TÔI   /   XEM TRƯỚC' : 'XEM TRƯỚC',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            letterSpacing: 1.7,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          a.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 27,
                            letterSpacing: -.7,
                            shadows: [
                              Shadow(color: Colors.black26, blurRadius: 5),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (replay != null)
                    IconButton(
                      onPressed: replay,
                      tooltip: 'Xem lại hiệu ứng',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black26,
                        foregroundColor: Colors.white,
                      ),
                      icon: const StudioIcon(Icons.replay_rounded, size: 22),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final icon in [
                  Icons.home_rounded,
                  Icons.grid_view_rounded,
                  Icons.forum_rounded,
                  Icons.person_rounded,
                ])
                  a.collection == IconCollection.classic
                      ? _SampleIcon(icon, tile: a.tile, size: 40)
                      : a.collection.badge(icon, size: 40, dark: a.dark),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SampleIcon extends StatelessWidget {
  const _SampleIcon(this.icon, {required this.tile, this.size = 34});
  final IconData icon;
  final IconTile tile;
  final double size;
  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final glass = tile == IconTile.glass;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(a.radius * .53),
        color: tile == IconTile.soft ? a.accent.withValues(alpha: .14) : null,
        gradient: tile == IconTile.gradient
            ? LinearGradient(
                colors: [a.primary, a.colors[1]],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : glass
            ? LinearGradient(
                colors: [
                  a.accent.withValues(alpha: .19),
                  a.accent.withValues(alpha: .02),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        border: glass
            ? Border.all(color: a.accent.withValues(alpha: .32))
            : null,
      ),
      child: StudioIcon(
        icon,
        size: size * .62,
        color: tile == IconTile.gradient ? Colors.white : a.accent,
      ),
    );
  }
}

class _SceneButton extends StatelessWidget {
  const _SceneButton(
    this.scene, {
    required this.selected,
    required this.onPick,
  });
  final Scene scene;
  final bool selected;
  final VoidCallback onPick;
  @override
  Widget build(BuildContext context) {
    final color = Appearance.of(context).accent;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: ValueKey('scene-${scene.name}'),
        onTap: onPick,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  width: 2,
                  color: selected ? color : Colors.transparent,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CustomPaint(
                  painter: StudioArtwork(Appearance.preset(scene)),
                  child: SizedBox(
                    width: double.infinity,
                    height: 64,
                    child: selected
                        ? const Center(
                            child: CircleAvatar(
                              radius: 10,
                              backgroundColor: Colors.white,
                              child: StudioIcon(
                                Icons.check_rounded,
                                color: Colors.black87,
                                size: 16,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                scene.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected ? color : context.mauChuChinh,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Options<T extends Enum> extends StatelessWidget {
  const _Options({
    required this.id,
    required this.values,
    required this.selected,
    required this.labels,
    required this.onChanged,
    required this.content,
    this.horizontal = false,
  });
  final String id;
  final List<T> values;
  final T selected;
  final List<String> labels;
  final ValueChanged<T> onChanged;
  final Widget Function(T) content;
  final bool horizontal;
  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return Row(
      children: [
        for (final v in values) ...[
          if (v != values.first) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              button: true,
              selected: selected == v,
              child: Material(
                color: selected == v
                    ? a.accent.withValues(alpha: .095)
                    : context.mauNenThe,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(a.radius * .66),
                  side: BorderSide(
                    color: selected == v ? a.accent : context.mauVien,
                    width: selected == v ? 1.5 : 1,
                  ),
                ),
                child: InkWell(
                  key: ValueKey('$id-${v.name}'),
                  borderRadius: BorderRadius.circular(a.radius * .66),
                  onTap: () => onChanged(v),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 4,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: IconTheme.merge(
                        data: IconThemeData(
                          color: selected == v ? a.accent : context.mauChuPhu,
                        ),
                        child: Flex(
                          direction: horizontal
                              ? Axis.horizontal
                              : Axis.vertical,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            content(v),
                            const SizedBox(height: 7, width: 5),
                            Text(
                              labels[v.index],
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: horizontal ? 13 : 12,
                                color: selected == v
                                    ? a.accent
                                    : context.mauChuChinh,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CollectionPicker extends StatelessWidget {
  const _CollectionPicker({super.key, required this.onPick});
  final ValueChanged<IconCollection> onPick;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final theme = Theme.of(context);
    const examples = [
      Icons.wifi_outlined,
      Icons.grid_view_rounded,
      Icons.person_rounded,
      Icons.map_rounded,
    ];
    Widget choose(IconCollection c, double width) {
      final active = a.collection == c;
      final original = c == IconCollection.classic;
      final ink = original ? a.accent : c.ink(examples[0], a.dark);
      final outline = active ? ink : theme.colorScheme.outlineVariant;
      Widget tag() => Row(
        children: [
          Expanded(
            child: Text(
              c.label,
              style: TextStyle(
                color: active ? ink : context.mauChuChinh,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(width: 3),
          Icon(
            active
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: active ? ink : context.mauChuPhu,
            size: 18,
          ),
        ],
      );
      return SizedBox(
        width: width,
        child: Semantics(
          button: true,
          selected: active,
          label: c.label,
          child: Material(
            color: active
                ? Color.alphaBlend(
                    ink.withValues(alpha: .085),
                    theme.colorScheme.surface,
                  )
                : theme.colorScheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: outline, width: active ? 1.8 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('collection-${c.name}'),
              onTap: () => onPick(c),
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!original) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final icon in examples.take(
                              width < 165 ? 3 : 4,
                            ))
                              c.badge(
                                icon,
                                size: ((width - 36) / (width < 165 ? 3 : 4))
                                    .clamp(22, 38)
                                    .toDouble(),
                                dark: a.dark,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      tag(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth < 260
            ? 1
            : box.maxWidth >= 492
            ? 3
            : 2;
        final w = ((box.maxWidth - 10 * (cols - 1)) / cols).floorToDouble();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Thử 10 bộ màu trên các ô chức năng. Chọn Theo giao diện để dùng lại nét vẽ và nền đã chỉnh.',
              style: TextStyle(
                color: context.mauChuPhu,
                height: 1.45,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 12),
            choose(IconCollection.classic, box.maxWidth),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in IconCollection.values.skip(1)) choose(c, w),
              ],
            ),
          ],
        );
      },
    );
  }
}
