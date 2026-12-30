import 'dart:convert';

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'appearance.dart';

class AppTheme {
  // Tương thích với các công cụ cũ có hằng số trong phần vẽ riêng.
  static const Color viettelRed = Color(0xFFEE0033);
  static const Color viettelRedDark = Color(0xFFA8001F);
  static const Color viettelRedLight = Color(0xFFFF4D6D);
  static const Color bgLight = Color(0xfff5f7fb);
  static const Color bgDark = Color(0xff0e1523);
  static const Color surfaceDark = Color(0xff182235);
  static const Color nenONhapSang = Color(0xffedf1f7);
  static const Color nenONhapToi = Color(0xff243149);
  static ThemeData get light =>
      compose(themeController.appearance, Brightness.light);
  static ThemeData get dark =>
      compose(themeController.appearance, Brightness.dark);

  static ThemeData compose(Appearance selected, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final a = selected.copyWith(dark: dark);
    final primary = a.primary;
    final accent = a.accent;
    final card =
        dark
            ? Color.lerp(const Color(0xff182234), primary, .075)!
            : Colors.white;
    final page =
        Color.lerp(
          dark ? bgDark : const Color(0xfff8f9fc),
          primary,
          dark ? .047 : .024,
        )!;
    final divider =
        dark
            ? Colors.white12
            : Color.lerp(const Color(0xffe6eaf2), primary, .035)!;
    final ink = dark ? const Color(0xfff5f8ff) : const Color(0xff152139);
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    ).copyWith(
      primary: accent,
      onPrimary: dark ? const Color(0xff0b1020) : Colors.white,
      surface: card,
      onSurface: ink,
      onSurfaceVariant:
          dark ? const Color(0xffc4cddd) : const Color(0xff536179),
      outlineVariant: divider,
      surfaceContainerLow: page,
      surfaceContainerHighest:
          Color.lerp(dark ? nenONhapToi : nenONhapSang, primary, .026)!,
    );
    final radius = BorderRadius.circular(a.radius * .74);
    final shape = RoundedRectangleBorder(borderRadius: radius);
    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    );
    return ThemeData(
      extensions: [a],
      // Chỉ đặt khi người dùng đổi cỡ, để mặc định giữ nguyên như trước.
      iconTheme:
          a.iconScale == 1
              ? null
              : IconThemeData(
                size: 24 * a.iconScale,
                color: brightness == Brightness.dark ? Colors.white : Colors.black87,
              ),
      colorScheme: scheme,
      brightness: brightness,
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      fontFamily: 'Roboto',
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: page,
      dividerColor: divider,
      cardColor: card,
      primaryColor: primary,
      textTheme: TextTheme(
        titleLarge: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 20,
          color: ink,
          letterSpacing: -.45,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          color: ink,
          letterSpacing: -.2,
        ),
        bodyLarge: TextStyle(fontSize: 15, color: ink, height: 1.4),
        bodyMedium: TextStyle(fontSize: 13.5, color: ink, height: 1.4),
        labelLarge: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: a.colors.first,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        titleTextStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -.35,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        indicatorColor: Colors.white,
        labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: shape,
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: shape,
          minimumSize: const Size(48, 46),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          side: BorderSide(color: accent, width: 1.2),
          shape: shape,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        shape: shape,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: card,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedItemColor: accent,
        unselectedItemColor: scheme.onSurfaceVariant,
        backgroundColor: card,
        type: BottomNavigationBarType.fixed,
        elevation: 6,
        selectedLabelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 11.5),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: card,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(a.radius),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: scheme.primaryContainer,
        labelStyle: TextStyle(fontSize: 12.5, color: ink, fontFamily: 'Roboto'),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),
      dividerTheme: DividerThemeData(color: divider, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontFamily: 'Roboto',
        ),
        actionTextColor: const Color(0xffb6e6ff),
        backgroundColor: const Color(0xff18283e),
      ),
    );
  }
}

extension MauTheoCheDo on BuildContext {
  bool get laCheDoToi => Theme.of(this).brightness == Brightness.dark;
  Color get mauChuChinh => Theme.of(this).colorScheme.onSurface;
  Color get mauChuPhu => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get mauNenO => Theme.of(this).colorScheme.surfaceContainerHighest;
  Color get mauNenThe => Theme.of(this).colorScheme.surface;
  Color get mauVien => Theme.of(this).dividerColor;
}

final themeController = ThemeController();

/// Một bản ghi cho cả bảng màu, kiểu biểu tượng, hiệu ứng và chế độ sáng tối.
/// Đọc khóa cũ để giữ lựa chọn trên phiên bản 1.3.5 và 1.4.0.
class ThemeController extends ChangeNotifier {
  static const storageKey = 'vkv.appearance.v1';
  static const legacyKey = 'che_do_giao_dien';
  ThemeMode _mode = ThemeMode.system;
  ThemeMode get themeMode => _mode;
  Appearance _appearance = const Appearance();
  Appearance get appearance => _appearance;
  Appearance? _mine;
  Appearance? get mine => _mine;
  bool _writing = false;
  int _revision = 0;

  Future<void> khoiTao() async {
    final revision = _revision;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (revision != _revision) return;
      var mode = prefs.get(legacyKey);
      Appearance style = const Appearance();
      Appearance? mine;
      final raw = prefs.get(storageKey);
      if (raw is String) {
        try {
          final map = jsonDecode(raw);
          if (map is Map<String, dynamic> &&
              map['active'] is Map<String, dynamic>) {
            style = Appearance.fromMap(map['active'] as Map<String, dynamic>);
            if (map['mine'] is Map<String, dynamic>) {
              mine = Appearance.fromMap(map['mine'] as Map<String, dynamic>);
              if (!mine.custom) mine = null;
            }
            mode = map['mode'] ?? mode;
          }
        } on FormatException {
          // Nếu dữ liệu hỏng, vẫn dùng được chế độ sáng/tối đã chọn trước đây.
        }
      }
      _mode = ThemeMode.values.firstWhere(
        (e) => e.name == mode,
        orElse: () => ThemeMode.system,
      );
      _appearance = style;
      _mine = mine ?? (style.custom ? style : null);
      notifyListeners();
    } catch (_) {
      // Dùng giao diện mặc định khi thiết bị không cho đọc cấu hình.
    }
  }

  Future<bool> save(
    Appearance value,
    ThemeMode mode, {
    bool forgetMine = false,
  }) async {
    if (_writing) return false;
    _writing = true;
    _revision++;
    final active = value.copyWith(dark: false);
    final personal = forgetMine ? null : (active.custom ? active : _mine);
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'active': active.toMap(),
        'mode': mode.name,
        'mine': personal?.toMap(),
      });
      if (!await prefs.setString(storageKey, payload)) return false;
      _mode = mode;
      _mine = personal;
      _appearance = active;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    } finally {
      _writing = false;
    }
  }

  Future<void> doiCheDo(ThemeMode mode) async {
    await save(_appearance, mode);
  }
}

final hoiDapBubbleController = HoiDapBubbleController();

class HoiDapBubbleController extends ChangeNotifier {
  static const _khoaLuu = 'hien_nut_hoi_dap';
  bool _hienThi = true;
  bool get hienThi => _hienThi;

  Future<void> khoiTao() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _hienThi = prefs.getBool(_khoaLuu) ?? true;
      notifyListeners();
    } catch (e) {
      // Đọc lỗi thì giữ mặc định BẬT, không sao cả
    }
  }

  Future<void> doiTrangThai(bool moi) async {
    _hienThi = moi;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_khoaLuu, moi);
    } catch (e) {
      // Lưu lỗi thì thôi, lần sau mở lại app vẫn dùng được nhờ notifyListeners() ở trên
    }
  }
}
