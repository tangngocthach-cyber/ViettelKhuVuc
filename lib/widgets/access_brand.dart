import 'studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../appearance.dart';
import '../theme.dart';
import 'studio_backdrop.dart';

/// Dải nhận diện trên thẻ tài khoản dùng cùng cảnh với màn hình vào ứng dụng.
class SignalSurface extends StatelessWidget {
  const SignalSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      StudioBackdrop(compact: true, child: child);
}

class AccessMark extends StatelessWidget {
  const AccessMark({super.key, this.size = 84});
  final double size;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .075),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .32),
        border: Border.all(color: Colors.white.withValues(alpha: .48)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x72ffffff), Color(0x1dffffff), Color(0x46ffffff)],
        ),
        boxShadow: [
          BoxShadow(
            color: a.glow.withValues(alpha: .35),
            blurRadius: size * .44,
          ),
          BoxShadow(
            color: a.colors.first.withValues(alpha: .33),
            blurRadius: size * .18,
            offset: Offset(0, size * .08),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/logo-vinhhung-vien.png',
        excludeFromSemantics: true,
        fit: BoxFit.contain,
        errorBuilder:
            (_, __, ___) => StudioIcon(
              Icons.cell_tower_rounded,
              size: size * .65,
              color: Colors.white,
            ),
      ),
    );
  }
}

class AccessTitle extends StatelessWidget {
  const AccessTitle({
    super.key,
    this.size = 28,
    this.alignment = TextAlign.center,
  });
  final double size;
  final TextAlign alignment;

  @override
  Widget build(BuildContext context) => Text(
    'Viettel Khu Vực',
    textAlign: alignment,
    style: TextStyle(
      fontSize: size,
      letterSpacing: -size * .032,
      color: Colors.white,
      height: 1.2,
      fontWeight: FontWeight.w800,
      shadows: const [
        Shadow(color: Color(0x500d0c25), offset: Offset(0, 2), blurRadius: 12),
      ],
    ),
  );
}

/// Một cột trên điện thoại, tách nhận diện và biểu mẫu trên desktop.
class AccessShell extends StatelessWidget {
  const AccessShell({super.key, required this.child, this.onAppearance});
  final Widget child;
  final VoidCallback? onAppearance;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: StudioBackdrop(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final scale = MediaQuery.textScalerOf(context).scale(16);
                final wide = box.maxWidth >= 920 && scale <= 24;
                final tight = box.maxWidth < 360;
                final compact = box.maxHeight < 675 || tight || scale > 20;
                final panel = DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.mauNenThe,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: a.dark ? .15 : .86),
                    ),
                    borderRadius: BorderRadius.circular(a.radius + 10),
                    boxShadow: [
                      BoxShadow(
                        color: a.colors.first.withValues(alpha: .33),
                        offset: const Offset(0, 16),
                        blurRadius: 38,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(
                      tight
                          ? 16
                          : wide
                          ? 34
                          : 23,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: child,
                    ),
                  ),
                );
                final brand =
                    wide
                        ? const Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AccessMark(size: 114),
                            SizedBox(height: 26),
                            AccessTitle(size: 43, alignment: TextAlign.start),
                            SizedBox(height: 14),
                            Text(
                              'Trao đổi công việc, học nghiệp vụ\nvà sử dụng tiện ích nội bộ.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                height: 1.5,
                              ),
                            ),
                          ],
                        )
                        : compact
                        ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AccessMark(size: 48),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: AccessTitle(
                                size: 21,
                                alignment: TextAlign.start,
                              ),
                            ),
                            if (onAppearance != null) ...[
                              const SizedBox(width: 8),
                              _AppearanceButton(
                                onPressed: onAppearance!,
                                label: false,
                              ),
                            ],
                          ],
                        )
                        : const Column(
                          children: [
                            AccessMark(size: 88),
                            SizedBox(height: 12),
                            AccessTitle(),
                          ],
                        );
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: box.maxHeight,
                      minWidth: box.maxWidth,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal:
                                wide
                                    ? 44
                                    : tight
                                    ? 12
                                    : 18,
                            vertical:
                                wide
                                    ? 68
                                    : compact
                                    ? 12
                                    : 24,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: wide ? 1040 : 458,
                            ),
                            child:
                                wide
                                    ? Row(
                                      children: [
                                        Expanded(child: brand),
                                        const SizedBox(width: 36),
                                        SizedBox(width: 456, child: panel),
                                      ],
                                    )
                                    : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        brand,
                                        SizedBox(height: compact ? 14 : 26),
                                        panel,
                                      ],
                                    ),
                          ),
                        ),
                        if (onAppearance != null && (wide || !compact))
                          Positioned(
                            top: 12,
                            right: wide ? 26 : 16,
                            child: _AppearanceButton(
                              onPressed: onAppearance!,
                              label: wide || box.maxWidth > 460,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _AppearanceButton extends StatelessWidget {
  const _AppearanceButton({required this.onPressed, required this.label});
  final VoidCallback onPressed;
  final bool label;

  @override
  Widget build(BuildContext context) {
    const glyph = StudioIcon(Icons.palette_outlined, size: 23);
    return Material(
      color: Colors.transparent,
      child:
          label
              ? OutlinedButton.icon(
                onPressed: onPressed,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 46),
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.black12,
                  side: const BorderSide(color: Colors.white38),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                ),
                icon: glyph,
                label: const Text('Giao diện'),
              )
              : IconButton(
                onPressed: onPressed,
                tooltip: 'Giao diện',
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.black12,
                  side: const BorderSide(color: Colors.white38),
                ),
                icon: glyph,
              ),
    );
  }
}

/// Nút chính dùng màu đủ tương phản với chữ trắng ở cả hai chế độ sáng tối.
class AccessAction extends StatelessWidget {
  const AccessAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final radius = BorderRadius.circular(a.radius * .8);
    final primary = a.primary;
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          colors: [primary, Color.lerp(primary, a.colors.first, .34)!],
        ),
        boxShadow: [
          if (enabled)
            BoxShadow(
              color: primary.withValues(alpha: .23),
              offset: const Offset(0, 7),
              blurRadius: 14,
            ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white,
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (enabled) ...[
                const SizedBox(width: 10),
                const StudioIcon(Icons.arrow_forward_rounded, size: 20),
              ] else if (busy) ...[
                const SizedBox(width: 10),
                const StudioIcon(Icons.hourglass_top_rounded, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AccessNotice extends StatelessWidget {
  const AccessNotice(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioIcon(Icons.info_outline_rounded, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: color))),
          ],
        ),
      ),
    );
  }
}
