import 'windows_workspace.dart';
import '../icon_collection.dart';
import 'studio_icon.dart';
import 'package:flutter/material.dart';

import '../screens/webview_screen.dart';
import '../appearance.dart';
import '../theme.dart';

class GridModuleItem {
  final IconData icon;
  final String label;
  final String? moduleId;
  String get shortcutKey => moduleId ?? url ?? 'local:$label';
  final String? url;
  final VoidCallback?
  onTap; // Nếu có, dùng hành động này THAY VÌ mở URL qua WebView (VD: mở camera quét QR)
  final List<Color>?
  mau; // v3.1: màu gradient riêng của ô (không truyền thì tự chọn theo tên, ổn định giữa các lần mở)
  final String? nhan; // v3.1: nhãn nhỏ góc ô (VD "AI", "Mới")
  const GridModuleItem({
    required this.icon,
    required this.label,
    this.moduleId,
    this.url,
    this.onTap,
    this.mau,
    this.nhan,
  }) : assert(url != null || onTap != null, 'Phải có url hoặc onTap');
}

/// v3.1: bảng màu gradient hiện đại cho ô icon – mỗi mục 1 màu cố định theo tên (không đổi giữa các lần mở app)
class BangMauIcon {
  // v1.3.1: bảng màu PHẲNG (flat) kiểu bộ icon tròn tham khảo – san hô, vàng nắng, xanh trời, bạc hà, xanh than, ngọc, cà chua, tím
  static const List<List<Color>> ds = [
    [Color(0xFFFF7A66), Color(0xFFF2584A)], // san hô
    [Color(0xFFFFCB45), Color(0xFFF7B52C)], // vàng nắng
    [Color(0xFF5CC8F2), Color(0xFF3AB0E6)], // xanh trời
    [Color(0xFF7FD9A2), Color(0xFF5CC688)], // bạc hà
    [Color(0xFF3B4E63), Color(0xFF2D3E50)], // xanh than
    [Color(0xFF3FD1B8), Color(0xFF22B8A0)], // ngọc
    [Color(0xFFF2545B), Color(0xFFDC3540)], // đỏ cà chua
    [Color(0xFFA48BF5), Color(0xFF8569E8)], // tím
  ];
  static List<Color> theoTen(String ten) {
    var h = 0;
    for (final c in ten.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return ds[h % ds.length];
  }
}

/// Chung cho lưới tiện ích và danh sách tài khoản. Màu riêng của từng
/// chức năng được phối với màu chủ đề để vẫn nhận ra khi đổi giao diện.
class ModuleGlyph extends StatelessWidget {
  const ModuleGlyph({super.key, required this.icon, required this.tint});

  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    if (a.collection != IconCollection.classic) {
      return a.collection.badge(icon, size: 42, dark: a.dark);
    }
    final hue = Color.lerp(tint, a.primary, .3)!;
    final hsl = HSLColor.fromColor(hue);
    final ink = hsl.withLightness(a.dark ? .78 : .30).toColor();
    // Bảo đảm nét biểu tượng trắng vẫn rõ trên màu vàng và lục sáng.
    final top = hsl.withLightness(.42).toColor();
    final start = top.computeLuminance() > .29
        ? Color.lerp(top, Colors.black, .32)!
        : top;
    final radius = BorderRadius.circular(a.radius * .68);
    // Tạo viền phản sáng ngay trong ô. Không cần blur toàn bộ lưới.
    final decoration = switch (a.tile) {
      IconTile.bare => null,
      IconTile.soft => BoxDecoration(
        borderRadius: radius,
        color: hue.withValues(alpha: a.dark ? .29 : .14),
      ),
      IconTile.gradient => BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            start,
            Color.lerp(hsl.withLightness(.30).toColor(), a.colors[1], .48)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: hue.withValues(alpha: .22),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      IconTile.glass => BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: a.dark ? .20 : .85),
            hue.withValues(alpha: .15),
            hue.withValues(alpha: .26),
          ],
        ),
        border: Border.all(color: ink.withValues(alpha: .21)),
      ),
    };
    return SizedBox.square(
      dimension: 42,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (a.tile == IconTile.glass)
            Positioned(
              right: 0,
              top: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hue.withValues(alpha: .30),
                ),
                child: const SizedBox.square(dimension: 19),
              ),
            ),
          Container(
            alignment: Alignment.center,
            decoration: decoration,
            child: StudioIcon(
              icon,
              size: a.tile == IconTile.bare ? 31 : 25,
              color: a.tile == IconTile.gradient ? Colors.white : ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lưới icon dùng CHUNG cho tab Trang chủ và tab Cộng đồng - bấm vào icon nào
/// sẽ mở đúng trang thật tương ứng trên website qua WebView.
class IconGridView extends StatelessWidget {
  final List<GridModuleItem> items;
  final bool
  cuonRieng; // true = tự cuộn độc lập (dùng khi là body duy nhất của trang);
  // false = KHÔNG tự cuộn, để trang cha (ListView/SingleChildScrollView) cuộn thay -
  // BẮT BUỘC dùng false khi đặt nhiều IconGridView trong 1 trang cuộn, nếu không sẽ
  // bị lỗi "Vertical viewport was given unbounded height" khiến màn hình trắng trơn
  // (lỗi thật đã gặp trước đây ở tab Trang chủ).
  final ValueChanged<GridModuleItem>? onOpen;
  final ValueChanged<GridModuleItem>? onPin;
  const IconGridView({super.key, required this.items, this.cuonRieng = true,
    this.onOpen, this.onPin});

  @override
  Widget build(BuildContext context) {
    final desktop = isWindowsWorkspace(context);
    final size = MediaQuery.textScalerOf(context).scale(12.5);
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxWidth - 32;
        final cols = (available / (size * 6.65)).floor().clamp(2, 8);
        final count = desktop ? (available / 250).floor().clamp(1, 5) : available > 600
            ? (available / 148).floor().clamp(4, 8)
            : cols.clamp(2, 5);
        return GridView.builder(
          primary: false,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shrinkWrap: !cuonRieng,
          physics: cuonRieng ? null : const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: count,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            mainAxisExtent: desktop ? 38 + size * 3.4 : 66 + size * 3.7,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) =>
              _TheModule(key: ValueKey(items[i].shortcutKey), item: items[i],
                onOpen: onOpen, onPin: onPin),
        );
      },
    );
  }
}

class _TheModule extends StatefulWidget {
  const _TheModule({super.key, required this.item, this.onOpen, this.onPin});
  final ValueChanged<GridModuleItem>? onOpen;
  final ValueChanged<GridModuleItem>? onPin;
  final GridModuleItem item;
  @override
  State<_TheModule> createState() => _TheModuleState();
}

class _TheModuleState extends State<_TheModule> {
  DateTime? _last;
  void _open() {
    final now = DateTime.now();
    if (_last != null &&
        now.difference(_last!) < const Duration(milliseconds: 550))
      return;
    _last = now;
    final item = widget.item;
    widget.onOpen?.call(item);
    if (item.onTap != null) {
      item.onTap!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WebViewScreen(url: item.url!, title: item.label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final a = Appearance.of(context);
    final desktop = isWindowsWorkspace(context);
    final base = a.collection == IconCollection.classic
        ? (item.mau ?? BangMauIcon.theoTen(item.label)).last
        : a.collection.ink(item.icon, a.dark);
    if (desktop) {
      return Tooltip(
        message: item.label,
        child: Material(
          color: context.mauNenThe,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: context.mauVien)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _open,
            onSecondaryTap: widget.onPin == null ? null : () => widget.onPin!(item),
            hoverColor: base.withValues(alpha: .10),
            focusColor: base.withValues(alpha: .12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  ModuleGlyph(icon: item.icon, tint: base),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.label, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.mauChuChinh,
                            fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w700)),
                        if (item.nhan != null)
                          Text(item.nhan!, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: a.accent, fontSize: 10.5)),
                      ],
                    ),
                  ),
                  if (widget.onPin != null)
                    IconButton(
                      tooltip: 'Ghim hoặc bỏ ghim',
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 32),
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      padding: EdgeInsets.zero,
                      onPressed: () => widget.onPin!(item),
                      icon: Icon(Icons.push_pin_outlined, color: context.mauChuPhu),
                    )
                  else
                    Icon(Icons.chevron_right_rounded, color: context.mauChuPhu, size: 19),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Tooltip(
      message: item.label,
      triggerMode: widget.onPin == null ? null : TooltipTriggerMode.manual,
      excludeFromSemantics: true,
      child: Material(
        color: context.mauNenThe,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(a.radius),
          side: BorderSide(color: context.mauVien),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _open,
          onLongPress: widget.onPin == null ? null : () => widget.onPin!(item),
          hoverColor: base.withValues(alpha: .09),
          splashColor: base.withValues(alpha: .2),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                child: Column(
                  children: [
                    ModuleGlyph(icon: item.icon, tint: base),
                    const SizedBox(height: 5),
                    Expanded(
                      child: Center(
                        child: Text(
                          item.label,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.mauChuChinh,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (item.nhan != null)
                Positioned(
                  top: 3,
                  right: 4,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: a.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.nhan!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tiêu đề nhóm trên Trang chủ và Cộng đồng.
class TieuDeNhom extends StatelessWidget {
  final String ten;
  final String? moTa;
  const TieuDeNhom(this.ten, {super.key, this.moTa});

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 4),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [a.accent, Color.lerp(a.accent, a.glow, .60)!],
              ),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              ten,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: context.mauChuChinh,
                letterSpacing: -.2,
              ),
            ),
          ),
          if (moTa != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(a.radius),
                color: a.accent.withValues(alpha: .08),
              ),
              child: Text(
                moTa!,
                style: TextStyle(
                  fontSize: 12,
                  color: a.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
