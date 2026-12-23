import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../appearance.dart';

/// Một lượt ánh sáng khi mở màn hình. Không tạo bộ đếm giờ chạy nền.
class StudioBackdrop extends StatefulWidget {
  const StudioBackdrop({
    super.key,
    required this.child,
    this.compact = false,
    this.decorative = false,
  });
  final Widget child;
  final bool compact;
  final bool decorative;
  @override
  State<StudioBackdrop> createState() => _StudioBackdropState();
}

class _StudioBackdropState extends State<StudioBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(vsync: this);
  Object? _last;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Appearance.of(context);
    final animate =
        theme.motion &&
        !widget.decorative &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    final key = (theme.scene, theme.colorValue, animate);
    if (_last == key) return;
    _last = key;
    if (!animate) {
      _light.value = 1;
      return;
    }
    _light.duration = Duration(milliseconds: widget.compact ? 1000 : 1850);
    _light.forward(from: 0);
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: StudioArtwork(
                Appearance.of(context),
                compact: widget.compact,
                play: _light,
              ),
            ),
          ),
        ),
      ),
      widget.child,
    ],
  );
}

/// Vẽ trực tiếp theo kích thước màn hình. Không cần tải ảnh hoặc lưu video.
class StudioArtwork extends CustomPainter {
  StudioArtwork(this.theme, {this.compact = false, this.play})
    : super(repaint: play);
  final Appearance theme;
  final bool compact;
  final Animation<double>? play;
  @override
  bool shouldRepaint(covariant StudioArtwork old) =>
      old.theme != theme || old.compact != compact || old.play != play;
  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final b = Offset.zero & size;
    final w = size.width, h = size.height;
    final landscape = w > h;
    final colors = theme.colors;
    final glow = theme.glow;
    final t = play?.value ?? 1;
    final ease = Curves.easeOutCubic.transform(t);
    final side = math.min(w, h);
    final unit = compact
        ? math.min(w * .43, h * 1.5)
        : math.min(w * .72, h * .57);
    c.save();
    c.clipRect(b);
    c.drawRect(
      b,
      Paint()
        ..shader = LinearGradient(
          begin: compact ? Alignment.centerLeft : Alignment.topLeft,
          end: compact ? Alignment.bottomRight : Alignment.bottomRight,
          colors: [
            colors.first,
            colors[1],
            colors.last,
            Color.lerp(colors.first, colors[1], .29)!,
          ],
          stops: const [0, .41, .70, 1],
        ).createShader(b),
    );
    void halo(double x, double y, double r, Color color, double alpha) {
      final center = Offset(w * x, h * y);
      c.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }

    void star(Offset p, double d, double opacity) {
      final brush = Paint()..color = Colors.white.withValues(alpha: opacity);
      c.drawCircle(p, d, brush);
      if (d > 1.45) {
        final path = Path()
          ..moveTo(p.dx, p.dy - d * 4)
          ..quadraticBezierTo(p.dx + d * .2, p.dy, p.dx + d * 3.3, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + 4 * d)
          ..quadraticBezierTo(p.dx, p.dy, p.dx - 3.3 * d, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - 4 * d);
        c.drawPath(path, brush);
      }
    }

    halo(.86, .12, unit * 1.36, glow, compact ? .23 : .34);
    halo(.05, .84, unit * 1.5, glow, .24);
    final top = compact ? .52 : (landscape ? .33 : .19);
    final shift = (1 - ease) * unit * .18;
    void sky(int count) {
      final rng = math.Random(455);
      for (int i = 0; i < count; i++) {
        final x = rng.nextDouble(), y = rng.nextDouble();
        if (compact && x < .68) continue;
        star(
          Offset(w * x, h * y - shift * .6),
          .3 + rng.nextDouble() * (i % 7 == 0 ? 1.8 : .8),
          .26 + rng.nextDouble() * .46,
        );
      }
    }

    void ribbon(int count, bool ocean) {
      final amp = compact ? h * .85 : unit * (ocean ? .60 : 1);
      for (int i = 0; i < count; i++) {
        final a = i / (count - 1);
        final y = top * h + shift;
        final path = Path()
          ..moveTo(-.15 * w, y + amp * (ocean ? .22 : -.94) + a * amp * .98)
          ..cubicTo(
            .20 * w,
            y + amp * (ocean ? -.5 : 1.1) - a * amp * .67,
            .60 * w,
            y + amp * (ocean ? 1.18 : -.86) + a * amp * .18,
            1.16 * w,
            y + amp * (ocean ? -.34 : .63) - a * amp * .88,
          );
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = i % 7 == 0 ? 1.1 : .6
          ..shader = LinearGradient(
            colors: [
              glow.withValues(alpha: .33),
              glow.withValues(alpha: .03),
              Colors.white.withValues(alpha: .11),
              glow.withValues(alpha: .47),
            ],
            stops: const [0, .36, .63, 1],
          ).createShader(b);
        c.drawPath(path, p);
        if (i % 9 == 0) {
          final tail = Path.from(path)
            ..lineTo(w * 1.2, h * 1.2)
            ..lineTo(-.2 * w, 1.2 * h)
            ..close();
          c.drawPath(
            tail,
            Paint()
              ..shader = LinearGradient(
                colors: [
                  glow.withValues(alpha: .16),
                  colors.first.withValues(alpha: .05),
                  glow.withValues(alpha: .058),
                ],
              ).createShader(b),
          );
        }
      }
    }

    switch (theme.scene) {
      case Scene.pulse:
      case Scene.ember:
      case Scene.sunrise:
      case Scene.sunflower:
      case Scene.apricot:
      case Scene.lotus:
      case Scene.orchid:
      case Scene.speed:
      case Scene.coral:
      case Scene.citrus:
        final kind = theme.scene;
        final focus = Offset(
          w * (compact ? 0.89 : .78),
          h * (compact ? 0.53 : .23) + shift,
        );
        final radius = unit * (compact ? 0.49 : .35);
        c.save();
        c.translate(focus.dx, focus.dy);
        final pen = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        void ring(double r, double opacity, {double line = 1}) {
          pen
            ..strokeWidth = line
            ..color = glow.withValues(alpha: opacity);
          c.drawCircle(Offset.zero, r * radius, pen);
        }
        void petals(
          int count,
          double width,
          double reach,
          double turn,
          double opacity,
        ) {
          final leaf = Path()
            ..moveTo(0, 0)
            ..cubicTo(-width, -reach * .6, -width, -reach, 0, -reach)
            ..cubicTo(width, -reach, width, -reach * .6, 0, 0)
            ..close();
          final petalPaint = Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                glow.withValues(alpha: opacity),
                glow.withValues(alpha: .03),
              ],
            ).createShader(leaf.getBounds());
          c.save();
          c.rotate(turn);
          for (var j = 0; j < count; j++) {
            c.drawPath(leaf, petalPaint);
            c.drawPath(
              leaf,
              pen
                ..color = glow.withValues(alpha: .38)
                ..strokeWidth = .65,
            );
            c.rotate(math.pi * 2 / count);
          }
          c.restore();
        }
        if (kind == Scene.pulse) {
          for (int i = 0; i < 9; i++) {
            ring(.24 + i * .29, .47 - i * .045, line: i == 3 ? 2.5 : .88);
          }
          c.drawCircle(Offset.zero, .1 * radius, Paint()..color = glow);
          star(Offset(-radius * .8, radius * .8), 1.65, .8);
        } else if (kind == Scene.apricot ||
            kind == Scene.lotus ||
            kind == Scene.orchid ||
            kind == Scene.sunflower) {
          final n = kind == Scene.apricot
              ? 5
              : kind == Scene.lotus
              ? 8
              : kind == Scene.orchid
              ? 6
              : 18;
          final width = kind == Scene.apricot
              ? 0.63
              : kind == Scene.sunflower
              ? 0.14
              : .32;
          petals(n, width * radius, radius * 1.18, -.3, .64);
          petals(n, width * radius * .8, radius * .82, -.3 + math.pi / n, .57);
          ring(.16, .8, line: 2);
          if (kind == Scene.orchid || kind == Scene.apricot) {
            c.translate(-1.3 * radius, .98 * radius);
            petals(n, width * radius * .43, radius * .52, .42, .47);
          } else {
            ring(1.43, .17);
            ring(1.55, .22);
          }
        } else if (kind == Scene.ember || kind == Scene.sunrise) {
          final rays = kind == Scene.ember ? 28 : 21;
          final burst = kind == Scene.ember;
          for (int j = 0; j < rays; j++) {
            final edge = burst ? (j.isEven ? 1.4 : 1.08) : 2.4;
            c.drawLine(
              Offset(0, -radius * (burst ? 0.25 : .71)),
              Offset(0, -radius * edge),
              pen
                ..strokeWidth = (burst ? 1.0 : radius * .11)
                ..color = glow.withValues(alpha: burst ? 0.38 : .16),
            );
            if (burst && j.isEven) star(Offset(0, -1.47 * radius), 1.35, .8);
            c.rotate(math.pi * 2 / rays);
          }
          if (!burst)
            c.drawCircle(
              Offset.zero,
              radius * .52,
              Paint()..color = glow.withValues(alpha: .56),
            );
        } else if (kind == Scene.citrus) {
          ring(1.05, .75, line: 2);
          ring(.9, .43);
          for (int j = 0; j < 9; j++) {
            c.drawArc(
              Rect.fromCircle(
                center: Offset(0, -radius * .03),
                radius: radius * .82,
              ),
              -1.88,
              .62,
              true,
              Paint()..color = glow.withValues(alpha: j.isEven ? 0.36 : .22),
            );
            c.rotate(2 * math.pi / 9);
          }
        } else if (kind == Scene.speed) {
          c.rotate(-.53);
          for (int j = -5; j <= 5; j++) {
            c.drawLine(
              Offset((-1.8 + j * .28) * radius, j * radius * .25),
              Offset(radius * 2.5, j * radius * .25),
              pen
                ..strokeWidth = (j == 0 ? 3 : 1.1)
                ..color = glow.withValues(alpha: .64 - j.abs() * .095),
            );
          }
          star(Offset(-radius * .94, 0), 2.5, .96);
        } else {
          for (int j = 0; j < 5; j++) {
            ring(.36 + j * .11, .38);
            c.translate(-radius * .42, radius * .57);
          }
        }
        c.restore();
        if (kind == Scene.coral ||
            kind == Scene.sunrise ||
            kind == Scene.speed) {
          ribbon(compact ? 6 : 17, kind != Scene.speed);
        }
        sky(compact ? 12 : 32);

      case Scene.silk:
        ribbon(compact ? 13 : 38, false);
        final sweep = Path()
          ..moveTo(-.1 * w, h * .98)
          ..cubicTo(w * .20, h * .60, w * .68, h * 1.15, w * 1.12, h * .68);
        if (!compact) {
          for (int i = 0; i < 9; i++) {
            c.drawPath(
              sweep.shift(Offset(0, unit * .012 * i)),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = .8
                ..color = glow.withValues(alpha: .3 - i * .027),
            );
          }
        }
        sky(compact ? 12 : 45);
      case Scene.tide:
        ribbon(compact ? 17 : 42, true);
        for (int i = 0; i < 5; i++) {
          final offset = Offset(w * .95 + shift, compact ? h * .32 : h * .06);
          c.drawCircle(
            offset,
            unit * (.12 + .115 * i),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = i == 1 ? 1.5 : .65
              ..color = glow.withValues(alpha: .26),
          );
        }
        sky(33);
      case Scene.grove:
      case Scene.amber:
        final amber = theme.scene == Scene.amber;
        final x = compact ? .84 : (landscape ? .39 : .82);
        final sun = Offset(
          x * w,
          top * h + (compact ? 0 : unit * .016) + shift,
        );
        final rad =
            unit *
            (compact
                ? .32
                : amber
                ? .196
                : .136);
        sky(24);
        halo(x, top, rad * 2.9, glow, .27);
        c.drawCircle(
          sun,
          rad,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                glow.withValues(alpha: compact ? .48 : .89),
                glow.withValues(alpha: .09),
              ],
            ).createShader(Rect.fromCircle(center: sun, radius: rad)),
        );
        for (int j = 0; j < 3; j++) {
          c.drawCircle(
            sun,
            rad * (1.3 + j * .43),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .8
              ..color = glow.withValues(alpha: .23),
          );
        }
        final depth = compact ? h * .47 : unit * .38;
        for (int j = 0; j < 5; j++) {
          final y = top * h + depth * (.16 * j + .19) + shift;
          final path = Path()..moveTo(-1, y);
          for (int k = 0; k <= 90; k++) {
            final p = k / 90;
            final z = amber
                ? .18 * math.sin(9 * p + j) - .28 * p
                : .26 * math.sin(8 * p + j) +
                      .12 * math.cos(17 * p - j) +
                      .037 * math.cos(62 * p + j * 2);
            path.lineTo(p * w, y + depth * z);
          }
          path.lineTo(w, h);
          path.lineTo(0, h);
          path.close();
          c.drawPath(
            path,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.first.withValues(alpha: .12 + j * .065),
                  colors.first.withValues(alpha: .03),
                ],
              ).createShader(Rect.fromLTWH(0, y - depth * .4, w, h * .44)),
          );
          c.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = glow.withValues(alpha: .21)
              ..strokeWidth = .7,
          );
        }
        if (amber && !compact) {
          for (int k = 0; k < 6; k++) {
            final px = w * (.09 + .04 * k),
                py = h * (top - .04) + math.sin(k * 4) * side * .036;
            c.drawPath(
              Path()
                ..moveTo(px, py)
                ..relativeQuadraticBezierTo(4, -1, 7, 3)
                ..relativeQuadraticBezierTo(2, -4, 7, -4),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.3
                ..color = glow.withValues(alpha: .7),
            );
          }
        }
      case Scene.cosmos:
        sky(compact ? 52 : 150);
        final center = Offset(w * (compact ? .88 : .92), top * h + shift);
        halo(.86, top, unit * .8, glow, .27);
        c.save();
        c.translate(center.dx, center.dy);
        c.rotate(-.46);
        final sphere = unit * (compact ? .33 : .25);
        for (int i = 0; i < 5; i++) {
          c.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: sphere * (3.5 + i * .8),
              height: sphere * (.65 + i * .45),
            ),
            Paint()
              ..style = PaintingStyle.stroke
              ..color = glow.withValues(alpha: .42 - i * .058)
              ..strokeWidth = i == 1 ? 1.45 : .72,
          );
        }
        c.drawCircle(
          Offset.zero,
          sphere,
          Paint()
            ..shader =
                RadialGradient(
                  center: const Alignment(-.66, -.8),
                  radius: .92,
                  colors: [glow, colors.last, colors.first],
                  stops: const [0, .47, 1],
                ).createShader(
                  Rect.fromCircle(center: Offset.zero, radius: sphere),
                ),
        );
        c.drawArc(
          Rect.fromCenter(
            center: Offset.zero,
            width: sphere * 4.3,
            height: sphere * 1.1,
          ),
          0,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = glow.withValues(alpha: .85)
            ..strokeWidth = 1.7,
        );
        star(Offset(-2.1 * sphere, 0), 2, .98);
        c.restore();
    }
    // Vùng chữ luôn có lớp tối ổn định khi người dùng chọn màu nhạt.
    c.drawRect(
      b,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xff070a21).withValues(alpha: compact ? .24 : .07),
            Color(0xff070a21).withValues(alpha: compact ? .31 : .18),
            Color(0xff070a21).withValues(alpha: compact ? .2 : .045),
          ],
          stops: const [0, .51, 1],
        ).createShader(b),
    );
    if (t < 1 && t > 0) {
      final x = -.5 + 2 * Curves.easeInOutCubic.transform(t);
      final v = math.sin(t * math.pi);
      c.drawRect(
        b,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment(2 * x - 1 - .42, -.15),
            end: Alignment(2 * x - 1 + .42, .12),
            colors: [
              glow.withValues(alpha: 0),
              glow.withValues(alpha: v * .16),
              Colors.white.withValues(alpha: v * .11),
              glow.withValues(alpha: 0),
            ],
            stops: const [0, .44, .5, 1],
          ).createShader(b),
      );
    }
    c.restore();
  }
}
