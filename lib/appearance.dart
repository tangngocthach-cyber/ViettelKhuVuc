import 'icon_collection.dart';
import 'package:flutter/material.dart';

enum IconPack {
  line('Nét mảnh'),
  solid('Đậm'),
  round('Bo tròn'),
  sharp('Góc cạnh');

  const IconPack(this.label);
  final String label;
}

enum IconTile {
  soft('Màu nhạt'),
  gradient('Chuyển màu'),
  glass('Trong suốt'),
  bare('Không nền');

  const IconTile(this.label);
  final String label;
}

/// Giới hạn ba thanh kéo cỡ chữ, biểu tượng, khung. 1.0 là mặc định.
const coChuMin = .85, coChuMax = 1.30;
const coBieuTuongMin = .80, coBieuTuongMax = 1.40;
const coKhungMin = .85, coKhungMax = 1.30;

double _co(dynamic v, double min, double max) =>
    v is num && v.isFinite ? v.clamp(min, max).toDouble() : 1;

/// Nhân thêm hệ số của người dùng lên cỡ chữ của thiết bị.
class CoChuTheoYeuCau extends TextScaler {
  const CoChuTheoYeuCau(this.goc, this.heSo);
  final TextScaler goc;
  final double heSo;
  @override
  double scale(double fontSize) => goc.scale(fontSize) * heSo;
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => goc.textScaleFactor * heSo;
  @override
  bool operator ==(Object other) =>
      other is CoChuTheoYeuCau && other.goc == goc && other.heSo == heSo;
  @override
  int get hashCode => Object.hash(goc, heSo);
}

enum Scene {
  silk(
    'Lụa đỏ',
    'mac_dinh',
    IconPack.round,
    IconTile.gradient,
    20,
    0xffc90839,
    [Color(0xff490629), Color(0xffa60b38), Color(0xffe41041)],
    0xffffbd87,
  ),
  tide('Đại dương', 'ngan_ha', IconPack.line, IconTile.glass, 18, 0xff105cc2, [
    Color(0xff051b4d),
    Color(0xff0a3e9e),
    Color(0xff076aac),
  ], 0xff50edff),
  grove(
    'Ngọc bích',
    'song_nui',
    IconPack.solid,
    IconTile.soft,
    23,
    0xff00755d,
    [Color(0xff002b35), Color(0xff045249), Color(0xff08795f)],
    0xffa0ffd1,
  ),
  cosmos(
    'Tinh vân',
    'hoa_dang',
    IconPack.round,
    IconTile.glass,
    24,
    0xff7034be,
    [Color(0xff200f4e), Color(0xff4b2397), Color(0xff8637b1)],
    0xfffeaaff,
  ),
  amber('Hoàng hôn', 'cam_dao', IconPack.sharp, IconTile.bare, 12, 0xffaf420e, [
    Color(0xff461939),
    Color(0xff93323a),
    Color(0xffc94f12),
  ], 0xffffdb87),
  pulse('Sóng đỏ', 'phang', IconPack.round, IconTile.gradient, 20, 0xffee0033, [
    Color(0xffb20028),
    Color(0xffd80020),
    Color(0xffea0029),
  ], 0xffffe2bc),
  apricot('Mai đỏ', 'anh_dao', IconPack.line, IconTile.glass, 23, 0xffec1230, [
    Color(0xffbe0525),
    Color(0xffe00724),
    Color(0xffd72c11),
  ], 0xffffec80),
  ember(
    'Pháo hoa',
    'nang_mai',
    IconPack.sharp,
    IconTile.gradient,
    13,
    0xffe80023,
    [Color(0xffa80024), Color(0xffda052c), Color(0xffe51410)],
    0xffffca62,
  ),
  lotus(
    'Sen hồng',
    'hong_phan',
    IconPack.solid,
    IconTile.soft,
    26,
    0xfff00040,
    [Color(0xffbe003c), Color(0xffe0003c), Color(0xffe21328)],
    0xffffc7d4,
  ),
  speed('Tia chớp', 'dao_tien', IconPack.sharp, IconTile.bare, 15, 0xffef071b, [
    Color(0xffab002b),
    Color(0xffde0a0b),
    Color(0xffe0002f),
  ], 0xffffefd2),
  sunrise(
    'Bình minh',
    'vang_nang',
    IconPack.round,
    IconTile.soft,
    24,
    0xffff8b13,
    [Color(0xffbe3906), Color(0xffd14000), Color(0xffb85a00)],
    0xffffeb7c,
  ),
  coral('San hô', 'cam_dao', IconPack.line, IconTile.gradient, 20, 0xffff634c, [
    Color(0xffc12653),
    Color(0xffd43432),
    Color(0xffd23a15),
  ], 0xffffd5a5),
  orchid(
    'Hồng lan',
    'keo_bong',
    IconPack.round,
    IconTile.glass,
    24,
    0xffff368a,
    [Color(0xff982675), Color(0xffcd005d), Color(0xffe01052)],
    0xffffd1f5,
  ),
  sunflower(
    'Hướng dương',
    'nang_mai',
    IconPack.solid,
    IconTile.soft,
    18,
    0xffffb800,
    [Color(0xffab4800), Color(0xffb75900), Color(0xffb55407)],
    0xfffff26a,
  ),
  citrus(
    'Cam ngọt',
    'chanh_day',
    IconPack.line,
    IconTile.gradient,
    17,
    0xffff6800,
    [Color(0xffad3000), Color(0xffd43a05), Color(0xffc14906)],
    0xffffdf76,
  );

  const Scene(
    this.label,
    this.wallpaper,
    this.iconPack,
    this.tile,
    this.radius,
    this.seed,
    this.palette,
    this.beam,
  );
  final String label, wallpaper;
  final IconPack iconPack;
  final IconTile tile;
  final double radius;
  final int seed, beam;
  final List<Color> palette;
}

T _choice<T extends Enum>(Iterable<T> values, dynamic key, T fallback) {
  for (final v in values) {
    if (v.name == key) return v;
  }
  return fallback;
}

@immutable
class Appearance extends ThemeExtension<Appearance> {
  const Appearance({
    this.scene = Scene.silk,
    this.icons = IconPack.round,
    this.collection = IconCollection.classic,
    this.tile = IconTile.gradient,
    this.radius = 20,
    this.colorValue,
    this.motion = true,
    this.dark = false,
    this.textScale = 1,
    this.iconScale = 1,
    this.tileScale = 1,
  });
  factory Appearance.preset(Scene scene, {bool motion = true}) => Appearance(
    scene: scene,
    icons: scene.iconPack,
    tile: scene.tile,
    radius: scene.radius,
    motion: motion,
  );
  final Scene scene;
  final IconPack icons;
  final IconCollection collection;
  IconPack get activeIcons =>
      collection == IconCollection.classic ? icons : collection.pack;
  String get iconLabel =>
      collection == IconCollection.classic ? icons.label : collection.label;
  final IconTile tile;
  final double radius;
  final int? colorValue;
  final bool motion, dark;
  final double textScale, iconScale, tileScale;
  bool get coRieng => textScale != 1 || iconScale != 1 || tileScale != 1;
  String get name => scene.label;
  String get wallpaperId => scene.wallpaper;
  Color get seed => Color(colorValue ?? scene.seed);
  bool get custom =>
      colorValue != null ||
      collection != IconCollection.classic ||
      icons != scene.iconPack ||
      tile != scene.tile ||
      radius != scene.radius ||
      coRieng;
  static Appearance of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<Appearance>() ??
        Appearance(dark: theme.brightness == Brightness.dark);
  }

  // Màu người dùng có thể rất sáng. Luôn giữ tương phản cho chữ trên nút.
  static Color _tone(Color color, bool onDark) {
    final lum = color.computeLuminance();
    if (onDark ? lum >= .39 : lum <= .178) return color;
    final target = onDark ? Colors.white : Colors.black;
    double lo = 0, hi = 1;
    for (var i = 0; i < 10; i++) {
      final mid = (lo + hi) / 2;
      final l = Color.lerp(color, target, mid)!.computeLuminance();
      if (onDark ? l >= .39 : l <= .178) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return Color.lerp(color, target, hi)!;
  }

  Color get primary => _tone(seed, false);
  Color get accent => dark ? _tone(seed, true) : primary;
  Color get glow => colorValue == null
      ? Color(scene.beam)
      : Color.lerp(seed, Colors.white, .56)!;
  List<Color> get colors {
    if (colorValue == null) return scene.palette;
    final hsl = HSLColor.fromColor(primary);
    final tint = hsl.withHue((hsl.hue + 335) % 360).toColor();
    return [
      Color.lerp(const Color(0xff09132a), tint, .27)!,
      Color.lerp(const Color(0xff121525), primary, .72)!,
      primary,
    ];
  }

  @override
  Appearance copyWith({
    Scene? scene,
    IconPack? icons,
    IconCollection? collection,
    IconTile? tile,
    double? radius,
    int? colorValue,
    bool clearColor = false,
    bool? motion,
    bool? dark,
    double? textScale,
    double? iconScale,
    double? tileScale,
  }) => Appearance(
    scene: scene ?? this.scene,
    icons: icons ?? this.icons,
    collection: collection ?? this.collection,
    tile: tile ?? this.tile,
    radius: radius ?? this.radius,
    colorValue: clearColor ? null : (colorValue ?? this.colorValue),
    motion: motion ?? this.motion,
    dark: dark ?? this.dark,
    textScale: textScale ?? this.textScale,
    iconScale: iconScale ?? this.iconScale,
    tileScale: tileScale ?? this.tileScale,
  );
  @override
  Appearance lerp(covariant Appearance? other, double t) =>
      other == null || t < .5 ? this : other;
  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      scene == other.scene &&
      icons == other.icons &&
      collection == other.collection &&
      tile == other.tile &&
      radius == other.radius &&
      colorValue == other.colorValue &&
      motion == other.motion &&
      dark == other.dark &&
      textScale == other.textScale &&
      iconScale == other.iconScale &&
      tileScale == other.tileScale;
  @override
  int get hashCode => Object.hash(
    scene,
    icons,
    tile,
    radius,
    colorValue,
    motion,
    dark,
    collection,
    textScale,
    iconScale,
    tileScale,
  );
  Map<String, Object?> toMap() => {
    'scene': scene.name,
    'icons': icons.name,
    'collection': collection.name,
    'tile': tile.name,
    'radius': radius,
    'color': colorValue,
    'motion': motion,
    'textScale': textScale,
    'iconScale': iconScale,
    'tileScale': tileScale,
  };
  factory Appearance.fromMap(Map<String, dynamic> data) {
    final s = _choice(Scene.values, data['scene'], Scene.silk);
    final raw = data['color'], r = data['radius'];
    return Appearance(
      scene: s,
      collection: _choice(
        IconCollection.values,
        data['collection'],
        IconCollection.classic,
      ),
      icons: _choice(IconPack.values, data['icons'], s.iconPack),
      tile: _choice(IconTile.values, data['tile'], s.tile),
      radius: r is num && r.isFinite ? r.clamp(8, 28).toDouble() : s.radius,
      colorValue: raw is int && raw >= 0 && raw <= 0xffffffff
          ? raw | 0xff000000
          : null,
      motion: data['motion'] != false,
      textScale: _co(data['textScale'], coChuMin, coChuMax),
      iconScale: _co(data['iconScale'], coBieuTuongMin, coBieuTuongMax),
      tileScale: _co(data['tileScale'], coKhungMin, coKhungMax),
    );
  }
}
