import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A single calibrated scale for elapsed minutes, deadlines and exercise sets.
class ClockFace extends StatelessWidget {
  final double progress;
  final String label, value, detail;
  final IconData icon;
  final bool success;

  const ClockFace({
    super.key,
    required this.progress,
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    this.success = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = success
        ? (colors.brightness == Brightness.dark
            ? const Color(0xff65e7c6)
            : const Color(0xff007664))
        : colors.primary;
    final height = MediaQuery.sizeOf(context).height;
    return LayoutBuilder(builder: (context, box) {
      final side = math.min(box.maxWidth, (height * .38).clamp(208.0, 332.0).toDouble());
      return Center(
        child: Semantics(
          label: '$label, $value, $detail',
          excludeSemantics: true,
          child: RepaintBoundary(
            child: SizedBox.square(
              dimension: side,
              child: CustomPaint(
                painter: _Scale(progress.clamp(0.0, 1.0).toDouble(), accent, colors),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: side * .145,
                    vertical: side * .185,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 248,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, color: accent, size: 25),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label.toUpperCase(),
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                letterSpacing: 1.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              value,
                              style: TextStyle(
                                color: colors.onSurface,
                                fontSize: 65,
                                height: 1.13,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                                letterSpacing: -2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              detail,
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontFeatures: const [FontFeature.tabularFigures()],
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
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
      );
    });
  }
}

class _Scale extends CustomPainter {
  final double progress;
  final Color accent;
  final ColorScheme colors;
  const _Scale(this.progress, this.accent, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    const start = -math.pi / 2;
    const circle = math.pi * 2;
    final face = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [colors.surface, Color.lerp(colors.surface, accent, .048)!],
        stops: const [.57, 1],
      ).createShader(face);
    canvas.drawCircle(center, radius * .96, paint);
    paint
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .036
      ..strokeCap = StrokeCap.round
      ..color = colors.outlineVariant;
    final track = Rect.fromCircle(center: center, radius: radius * .93);
    canvas.drawCircle(center, track.width / 2, paint);
    if (progress > 0) {
      paint.shader = SweepGradient(
        colors: [accent.withValues(alpha: .42), accent, accent],
        stops: const [0, .57, 1],
        transform: const GradientRotation(start),
      ).createShader(face);
      canvas.drawArc(track, start, progress * circle, false, paint);
    }
    paint.shader = null;
    for (var i = 0; i < 60; i++) {
      final major = i % 5 == 0;
      final delta = Offset.fromDirection(start + i * circle / 60, radius);
      paint
        ..strokeWidth = major ? 2.3 : 1.1
        ..color = i < progress * 60
            ? accent
            : colors.onSurfaceVariant.withValues(alpha: major ? .62 : .28);
      canvas.drawLine(
        center + delta * (major ? .765 : .815),
        center + delta * .86,
        paint,
      );
    }
    final head = center + Offset.fromDirection(start + progress * circle, radius * .93);
    paint
      ..style = PaintingStyle.fill
      ..color = accent.withValues(alpha: .15);
    canvas.drawCircle(head, radius * .067, paint);
    paint.color = accent;
    canvas.drawCircle(head, radius * .047, paint);
    paint.color = colors.surface;
    canvas.drawCircle(head, radius * .019, paint);
  }

  @override
  bool shouldRepaint(_Scale oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accent != accent ||
      oldDelegate.colors != colors;
}
