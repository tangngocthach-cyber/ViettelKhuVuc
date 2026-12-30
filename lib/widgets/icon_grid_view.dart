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
  final String? iconAsset;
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
    this.iconAsset,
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

/// Cạnh của biểu tượng trong lưới. Thu từ 42 xuống 36 để mỗi màn hình thấy nhiều chức năng hơn.
const double kichThuocBieuTuong = 36;
const double _coChu = 11.5;

/// Chung cho lưới tiện ích và danh sách tài khoản. Màu riêng của từng
/// chức năng được phối với màu chủ đề để vẫn nhận ra khi đổi giao diện.
class ModuleGlyph extends StatelessWidget {
  const ModuleGlyph({super.key, required this.icon, required this.tint});

  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final canh = kichThuocBieuTuong * a.tileScale;
    if (a.collection != IconCollection.classic) {
      return a.collection.badge(icon, size: canh, dark: a.dark, glyphScale: a.iconScale);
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
    // Nét vẽ không tràn khỏi khung.
    final net =
        a.tile == IconTile.bare
            ? (27 * a.iconScale).clamp(0, canh).toDouble()
            : (21 * a.iconScale).clamp(0, canh * .82).toDouble();
    return SizedBox.square(
      dimension: canh,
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
                child: SizedBox.square(dimension: 16 * a.tileScale),
              ),
            ),
          Container(
            alignment: Alignment.center,
            decoration: decoration,
            child: StudioIcon(
              icon,
              size: net,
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
    final size = MediaQuery.textScalerOf(context).scale(_coChu);
    final khung = Appearance.of(context).tileScale;
    final canh = kichThuocBieuTuong * khung;
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxWidth - 32;
        final cols = (available / (size * 7.1 * khung)).floor().clamp(2, 8);
        final count = available > 600
            ? (available / (148 * khung)).floor().clamp(3, 8)
            : cols.clamp(2, 5);
        return GridView.builder(
          primary: false,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shrinkWrap: !cuonRieng,
          physics: cuonRieng ? null : const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: count,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            // lề trên 8 + biểu tượng + cách 4 + ba dòng chữ + lề dưới 4
            mainAxisExtent: 16 + canh + size * 3.6,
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
  bool _an = false; // đang được nhấn: ô thu nhẹ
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
    final canh = kichThuocBieuTuong * a.tileScale;
    final base = a.collection == IconCollection.classic
        ? (item.mau ?? BangMauIcon.theoTen(item.label)).last
        : a.collection.ink(item.icon, a.dark);
    final tinh = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedScale(
      scale: _an && !tinh ? .94 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Tooltip(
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
          onHighlightChanged: (v) => setState(() => _an = v),
          onLongPress: widget.onPin == null ? null : () => widget.onPin!(item),
          hoverColor: base.withValues(alpha: .09),
          splashColor: base.withValues(alpha: .2),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(3, 8, 3, 4),
                child: Column(
                  children: [
                    if (item.iconAsset == null)
                      ModuleGlyph(icon: item.icon, tint: base)
                    else
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          item.iconAsset!, width: canh, height: canh,
                          errorBuilder: (_, __, ___) => ModuleGlyph(icon: item.icon, tint: base),
                        ),
                      ),
                    const SizedBox(height: 4),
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
                            fontSize: _coChu,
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
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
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
                fontSize: 15.5,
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
