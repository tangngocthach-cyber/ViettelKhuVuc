import 'package:flutter/material.dart';

import 'appearance.dart' show IconPack, IconTile;
import 'widgets/studio_icon.dart' show studioGlyph;

/// Cùng một chức năng giữ nguyên sắc độ khi đổi giữa nét viền và nét đặc.
enum IconCollection {
  classic('Theo giao diện', IconPack.round, IconTile.gradient, 24, [
    0xc90039,
    0xe90036,
    0xc10030,
    0xad153d,
    0xe40038,
    0xdf1633,
  ]),
  ruby('Đỏ Viettel', IconPack.round, IconTile.gradient, 26, [
    0xee0033,
    0xf33519,
    0xe00054,
    0xd70f28,
    0xe62348,
    0xc50a35,
  ]),
  silk('Gấm son', IconPack.line, IconTile.glass, 19, [
    0xb41132,
    0xc94014,
    0x921544,
    0x950d1c,
    0x9e314a,
    0xd72326,
  ]),
  race('Đường đua', IconPack.sharp, IconTile.gradient, 14, [
    0xea0030,
    0xfc4800,
    0xed184e,
    0xcb1243,
    0xcc1c10,
    0xcc0a24,
  ]),
  honey('Mật ong', IconPack.solid, IconTile.soft, 28, [
    0xfea300,
    0xff7618,
    0xfba41a,
    0xfe693d,
    0xeac007,
    0xff8c09,
  ]),
  prism('Pha lê', IconPack.sharp, IconTile.gradient, 23, [
    0x3042d9,
    0x6928dd,
    0x007fa8,
    0x3840c4,
    0x952dc7,
    0x0267d7,
  ]),
  aurora('Cực quang', IconPack.round, IconTile.glass, 29, [
    0x009fa0,
    0x7535e0,
    0x0085ee,
    0xcc28a7,
    0x16b279,
    0x6430e5,
  ]),
  orbit('Quỹ đạo', IconPack.line, IconTile.bare, 50, [
    0x00adf8,
    0x9567ff,
    0x14c9a9,
    0xf843aa,
    0xf79022,
    0x527fff,
  ]),
  mint('Bạc hà', IconPack.line, IconTile.soft, 30, [
    0x00ad88,
    0x00a0c6,
    0x58a334,
    0x158eb4,
    0x05a295,
    0x429c65,
  ]),
  candy('Kẹo ngọt', IconPack.round, IconTile.soft, 39, [
    0xfb4686,
    0x984be8,
    0x079bd0,
    0xfa6734,
    0xe836bc,
    0x4d69f8,
  ]),
  vinyl('Đĩa nhạc', IconPack.solid, IconTile.bare, 50, [
    0xf44341,
    0xf89306,
    0x4098e5,
    0xf23d92,
    0x0fb599,
    0x9068f8,
  ]);

  const IconCollection(
    this.label,
    this.pack,
    this.tile,
    this._corner,
    this._colors,
  );
  final String label;
  final IconPack pack;
  final IconTile tile;
  final double _corner;
  final List<int> _colors;

  static final _slots = <IconData, int>{
    Icons.home: 0,
    Icons.article: 0,
    Icons.cell_tower: 0,
    Icons.call: 0,
    Icons.calendar_month: 0,
    Icons.notifications: 0,
    Icons.picture_as_pdf: 0,
    Icons.grid_view: 1,
    Icons.apps: 1,
    Icons.school: 1,
    Icons.sim_card: 1,
    Icons.phone: 1,
    Icons.dashboard: 1,
    Icons.card_giftcard: 1,
    Icons.forum: 2,
    Icons.chat_bubble: 2,
    Icons.wifi: 2,
    Icons.email: 2,
    Icons.groups: 2,
    Icons.policy: 2,
    Icons.sports_esports: 2,
    Icons.person: 3,
    Icons.settings: 3,
    Icons.devices: 3,
    Icons.casino: 3,
    Icons.smartphone: 3,
    Icons.manage_accounts: 3,
    Icons.camera_alt: 3,
    Icons.map: 4,
    Icons.location_on: 4,
    Icons.router: 4,
    Icons.smart_toy: 4,
    Icons.confirmation_number: 4,
    Icons.business_center: 4,
    Icons.receipt_long: 4,
    Icons.videocam: 5,
    Icons.network_cell: 5,
    Icons.qr_code_scanner: 5,
    Icons.shopping_bag: 5,
    Icons.shopping_bag_outlined: 5,
    Icons.payment: 5,
    Icons.payment_outlined: 5,
  };

  Color _base(IconData icon) {
    final key = studioGlyph(icon, IconPack.solid);
    return Color(
      0xff000000 | _colors[_slots[key] ?? (key.codePoint % _colors.length)],
    );
  }

  /// Màu nét riêng cho biểu tượng không có nền trên giao diện sáng và tối.
  Color ink(IconData icon, bool dark) {
    final base = _base(icon);
    final hsl = HSLColor.fromColor(base);
    var l = dark ? .75 : .42;
    var sample = hsl.withLightness(l).toColor();
    for (var i = 0; i < 6; i++) {
      final lum = sample.computeLuminance();
      if (dark ? lum >= .49 : lum <= .135) break;
      l += dark ? .04 : -.045;
      sample = hsl.withLightness(l).toColor();
    }
    return sample;
  }

  Widget badge(
    IconData icon, {
    required double size,
    required bool dark,
    IconPack? glyph,
    double glyphScale = 1,
  }) {
    final base = _base(icon);
    final fg = switch (this) {
      IconCollection.honey => const Color(0xff4c2604),
      IconCollection.mint ||
      IconCollection.candy => Color.lerp(base, Colors.black, .62)!,
      IconCollection.silk => const Color(0xffffefbf),
      IconCollection.orbit => Color.lerp(base, Colors.white, .65)!,
      _ => Colors.white,
    };
    final factor = switch (this) {
      IconCollection.vinyl => .45,
      IconCollection.orbit => .51,
      IconCollection.silk => .54,
      _ => .58,
    };
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _IconArt(this, base, dark),
        child: Center(
          child: Icon(
            studioGlyph(icon, glyph ?? pack),
            color: fg,
            size: size * (factor * glyphScale).clamp(0, .82),
            applyTextScaling: false,
          ),
        ),
      ),
    );
  }
}

/// Mặt biểu tượng được vẽ bằng đường nét vector trong hệ tọa độ 100 × 100.
class _IconArt extends CustomPainter {
  const _IconArt(this.style, this.base, this.dark);
  final IconCollection style;
  final Color base;
  final bool dark;

  @override
  bool shouldRepaint(_IconArt oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.base != base ||
      oldDelegate.dark != dark;

  @override
  void paint(Canvas canvas, Size size) {
    const box = Rect.fromLTWH(0, 0, 100, 100);
    const center = Offset(50, 50);
    const white = Colors.white;
    const midnight = Color(0xff0c1433);
    const gold = Color(0xffffcf76);
    final frame = RRect.fromRectAndRadius(box, Radius.circular(style._corner));
    Color tint(double t) => Color.lerp(base, white, t)!;
    Color shade(double t) => Color.lerp(base, midnight, t)!;
    final paint = Paint();
    void fill(Color c) {
      paint
        ..shader = null
        ..style = PaintingStyle.fill
        ..color = c;
    }

    void blend(
      List<Color> colors, {
      Alignment from = Alignment.topLeft,
      Alignment to = Alignment.bottomRight,
    }) {
      fill(white);
      paint.shader = LinearGradient(
        begin: from,
        end: to,
        colors: colors,
      ).createShader(box);
      canvas.drawRect(box, paint);
    }

    void shape(Path p, Color c) {
      fill(c);
      canvas.drawPath(p, paint);
    }

    void dot(double x, double y, double r, Color c) {
      fill(c);
      canvas.drawCircle(Offset(x, y), r, paint);
    }

    void ring(Offset origin, double r, double w, Color c) {
      fill(c);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = w;
      canvas.drawCircle(origin, r, paint);
    }

    void rim(double inset, double w, Color c) {
      fill(c);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = w;
      canvas.drawRRect(frame.deflate(inset), paint);
    }

    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    canvas.clipRRect(frame);
    switch (style) {
      case IconCollection.classic:
      case IconCollection.ruby:
        blend([tint(.04), base, shade(.34)], from: Alignment.topCenter);
        shape(
          Path()
            ..moveTo(0, 53)
            ..quadraticBezierTo(18, 9, 100, 18)
            ..lineTo(100, 0)
            ..lineTo(0, 0)
            ..close(),
          const Color(0x30ffffff),
        );
        shape(
          Path()
            ..moveTo(0, 93)
            ..cubicTo(24, 75, 67, 115, 100, 51)
            ..lineTo(100, 100)
            ..lineTo(0, 100)
            ..close(),
          const Color(0x35ff9e6f),
        );
        rim(2.3, 2.4, const Color(0x4affffff));
      case IconCollection.silk:
        blend(
          [tint(.09), shade(.14), shade(.66)],
          from: Alignment.topRight,
          to: Alignment.bottomLeft,
        );
        for (var i = 0; i < 3; i++) {
          ring(
            const Offset(96, 116),
            33.0 + i * 6,
            1.7,
            const Color(0x9cffcf76),
          );
          ring(
            const Offset(4, -16),
            33.0 + i * 6,
            1.7,
            const Color(0x9cffcf76),
          );
        }
        rim(5, 2.5, gold);
        dot(50, 6, 3.4, gold);
        dot(50, 94, 3.4, gold);
      case IconCollection.race:
        blend([base, shade(.32)]);
        for (final x in [0.0, 80.0]) {
          canvas.save();
          canvas.translate(x, 0);
          shape(
            Path()
              ..moveTo(-31, 100)
              ..lineTo(8, 0)
              ..lineTo(24, 0)
              ..lineTo(-15, 100)
              ..close(),
            const Color(0x4f0b1129),
          );
          shape(
            Path()
              ..moveTo(-9, 100)
              ..lineTo(30, 0)
              ..lineTo(34, 0)
              ..lineTo(-5, 100)
              ..close(),
            const Color(0x73ffffff),
          );
          canvas.restore();
        }
      case IconCollection.honey:
        blend(
          [const Color(0xfffff3a8), tint(.3), base],
          from: Alignment.topCenter,
          to: Alignment.bottomCenter,
        );
        dot(83, 9, 19, const Color(0x5affffff));
        dot(72, 14, 4, white);
        ring(const Offset(0, 102), 32, 7, const Color(0x6affef95));
        rim(3.2, 4, const Color(0x7affffff));
      case IconCollection.prism:
        blend([tint(.08), shade(.46)]);
        shape(
          Path()
            ..moveTo(0, 0)
            ..lineTo(74, 0)
            ..lineTo(17, 41)
            ..close(),
          const Color(0x5076ffff),
        );
        shape(
          Path()
            ..moveTo(0, 0)
            ..lineTo(17, 41)
            ..lineTo(0, 99)
            ..close(),
          const Color(0x50ffffff),
        );
        shape(
          Path()
            ..moveTo(100, 0)
            ..lineTo(82, 62)
            ..lineTo(100, 100)
            ..close(),
          const Color(0x5f051444),
        );
        shape(
          Path()
            ..moveTo(100, 100)
            ..lineTo(82, 62)
            ..lineTo(18, 100)
            ..close(),
          const Color(0x744ab9ff),
        );
        shape(
          Path()
            ..moveTo(0, 100)
            ..lineTo(34, 78)
            ..lineTo(18, 100)
            ..close(),
          const Color(0x5affffff),
        );
      case IconCollection.aurora:
        blend(
          [base, shade(.61), midnight],
          from: Alignment.bottomLeft,
          to: Alignment.topRight,
        );
        shape(
          Path()
            ..moveTo(0, 36)
            ..cubicTo(26, 4, 64, 41, 86, 0)
            ..lineTo(0, 0)
            ..close(),
          const Color(0x8b6bf5dc),
        );
        shape(
          Path()
            ..moveTo(11, 100)
            ..cubicTo(42, 67, 71, 108, 100, 38)
            ..lineTo(100, 100)
            ..close(),
          base,
        );
        shape(
          Path()
            ..moveTo(33, 100)
            ..quadraticBezierTo(76, 97, 100, 65)
            ..lineTo(100, 100)
            ..close(),
          const Color(0x7797fff5),
        );
      case IconCollection.orbit:
        blend([shade(.56), midnight, shade(.88)]);
        ring(center, 42, 2.8, tint(.38));
        ring(center, 34, 1.3, const Color(0x45ffffff));
        dot(80, 21, 6.5, tint(.38));
        dot(80, 21, 3, white);
        dot(20, 79, 4, tint(.58));
      case IconCollection.mint:
        blend(
          [tint(.91), tint(.49)],
          from: Alignment.topCenter,
          to: Alignment.bottomCenter,
        );
        dot(10, 7, 21, const Color(0x75ffffff));
        dot(94, 98, 26, const Color(0x37ffffff));
        rim(2, 3.5, tint(.22));
        rim(6, 2, const Color(0xa8ffffff));
      case IconCollection.candy:
        blend(
          [tint(.39), tint(.76), tint(.47)],
          from: Alignment.topRight,
          to: Alignment.bottomLeft,
        );
        dot(19, 20, 6, const Color(0xd0ffffff));
        dot(30, 12, 3.2, white);
        dot(83, 75, 5.6, tint(.05));
        dot(72, 86, 4, white);
        rim(3, 4.5, const Color(0x5affffff));
      case IconCollection.vinyl:
        blend([midnight, shade(.72), midnight]);
        for (var i = 0; i < 3; i++) {
          ring(center, 36.5 + i * 5, 2, const Color(0x3affffff));
        }
        shape(
          Path()
            ..moveTo(50, 50)
            ..lineTo(0, 15)
            ..lineTo(15, 0)
            ..close(),
          const Color(0x55ffffff),
        );
        shape(
          Path()
            ..moveTo(50, 50)
            ..lineTo(100, 85)
            ..lineTo(85, 100)
            ..close(),
          const Color(0x55ffffff),
        );
        dot(50, 50, 32, shade(.34));
        ring(center, 31, 2.8, tint(.54));
    }
    rim(1.4, 2.3, dark ? const Color(0x6cffffff) : const Color(0x14051633));
    canvas.restore();
  }
}
