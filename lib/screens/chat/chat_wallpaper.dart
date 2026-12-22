import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/chat_background.dart';

/// Cùng một bộ vẽ cho bản xem trước và phòng chat. Không cần tải ảnh.
class ChatWallpaper extends StatelessWidget {
  final ChatBackground background;
  const ChatWallpaper({super.key, required this.background});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: CustomPaint(painter: _Landscape(background, dark), child: const SizedBox.expand()),
    );
  }
}

class _Landscape extends CustomPainter {
  final ChatBackground bg;
  final bool dark;
  _Landscape(this.bg, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final colors = bg.mauSac
        .map((c) => dark ? Color.lerp(const Color(0xff071123), c, .095)! : Color.lerp(c, Colors.white, .30)!)
        .toList();
    canvas.drawRect(
      rect,
      Paint()..shader = LinearGradient(colors: colors, begin: bg.batDau, end: bg.ketThuc).createShader(rect),
    );
    if (bg.id == 'phang') return;
    final pattern = ChatBackground.tatCa.indexOf(bg) % 4;
    final tint = HSLColor.fromColor(
      bg.mauSac.last,
    ).withSaturation(.52).withLightness(dark ? .73 : .40).toColor();
    final fill = Paint()..color = tint.withValues(alpha: dark ? .095 : .08);
    final ink = Paint()
      ..color = tint.withValues(alpha: .12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(rect);
    final w = size.width;
    final h = size.height;
    final step = math.min(w, h).clamp(60.0, 370.0).toDouble() / 4;
    if (pattern == 0 || pattern == 2) {
      final sun = Offset(w * .77, h * .22);
      canvas.drawCircle(sun, step * .57, Paint()..color = const Color(0xffffb16e).withValues(alpha: .25));
      canvas.drawCircle(sun, step * .82, ink);
      canvas.drawCircle(sun, step, ink);
      for (int i = 0; i < 5; i++) {
        final y = h * (.52 + i * .105);
        final dy = (i.isEven ? 1 : -1) * h * .24;
        final path = Path()
          ..moveTo(0, y)
          ..cubicTo(.38 * w, y + dy, .58 * w, y - dy * 1.45, w, y - h * .06);
        canvas.drawPath(path, ink);
        canvas.drawPath(
          path
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close(),
          fill,
        );
      }
      if (pattern == 2) {
        for (int i = 0; i < 6; i++) {
          final x = .1 * w + i * step * .37;
          final y = h * .29 + step * math.sin(i.toDouble()) * .27;
          canvas.drawPath(
            Path()
              ..moveTo(x, y)
              ..relativeQuadraticBezierTo(step * .07, 0, step * .10, step * .07)
              ..relativeQuadraticBezierTo(step * .04, -step * .07, step * .10, -step * .07),
            ink,
          );
        }
      }
    } else {
      for (int row = 0; row * step < h + step; row++) {
        for (int col = 0; col * step < w + step; col++) {
          final center = Offset((col + (row.isEven ? .24 : .74)) * step, (row + .32) * step);
          canvas.drawCircle(center + Offset(.37 * step, .25 * step), 1.8, fill);
          if (pattern == 1) {
            for (int petal = 0; petal < 5; petal++) {
              final offset = Offset.fromDirection(petal * math.pi * .4, step * .092);
              canvas.drawCircle(center + offset, .061 * step, ink);
            }
          } else {
            final a = step * .13;
            canvas.drawPath(
              Path()
                ..moveTo(center.dx, center.dy - a)
                ..relativeQuadraticBezierTo(0, a, a, a)
                ..relativeQuadraticBezierTo(-a, 0, -a, a)
                ..relativeQuadraticBezierTo(0, -a, -a, -a)
                ..relativeQuadraticBezierTo(a, 0, a, -a)
                ..close(),
              ink,
            );
            canvas.drawCircle(center + Offset(step * .35, step * .51), .089 * step, ink);
          }
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.bg != bg || oldDelegate.dark != dark;
}
