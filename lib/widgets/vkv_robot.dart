import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Mascot for the Hỏi đáp control. Supply a label on the parent button.
class VkvRobot extends StatefulWidget {
  const VkvRobot({super.key, this.size = 48, this.animate = true});

  final double size;
  final bool animate;

  @override
  State<VkvRobot> createState() => _VkvRobotState();
}

class _VkvRobotState extends State<VkvRobot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3800),
  );

  void _configure() {
    if (!widget.animate ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      _motion.reset();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configure();
  }

  @override
  void didUpdateWidget(VkvRobot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) _configure();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(painter: _VkvRobotPainter(_motion)),
      ),
    ),
  );
}

typedef _RobotLayer = void Function(Canvas canvas, double time);

class _VkvRobotPainter extends CustomPainter {
  _VkvRobotPainter(this.timeline) : super(repaint: timeline);
  final Animation<double> timeline;

  // The geometry and shaders are shared. Only the local transforms change.
  static final _layers = _compose();
  static List<_RobotLayer> _compose() {
    final layers = <_RobotLayer>[];
    void path(
      ui.Path p, {
      List<ui.Color>? stops,
      ui.Color? fill,
      ui.Color? stroke,
      double weight = 0,
    }) {
      if (stops != null || fill != null) {
        final paint = ui.Paint();
        if (stops != null) {
          final r = p.getBounds();
          paint.shader = ui.Gradient.radial(
            r.topLeft + Offset(r.width * .37, r.height * .25),
            r.longestSide * .8,
            stops,
            const [0, .38, .78, 1],
          );
        } else {
          paint.color = fill!;
        }
        layers.add((c, _) => c.drawPath(p, paint));
      }
      if (stroke != null) {
        final outline = ui.Paint()
          ..color = stroke
          ..strokeWidth = weight
          ..style = ui.PaintingStyle.stroke
          ..strokeCap = ui.StrokeCap.round
          ..strokeJoin = ui.StrokeJoin.round;
        layers.add((c, _) => c.drawPath(p, outline));
      }
    }

    void group(double x, double y, _RobotLayer transform, VoidCallback draw) {
      final start = layers.length;
      draw();
      final children = layers.sublist(start);
      layers.removeRange(start, layers.length);
      layers.add((c, t) {
        c.save();
        c.translate(x, y);
        transform(c, t);
        c.translate(-x, -y);
        for (final child in children) {
          child(c, t);
        }
        c.restore();
      });
    }

    const tau = 2 * math.pi;
    void head(VoidCallback draw) => group(62, 65, (c, t) {
      final swing = math.sin(t * tau);
      c.translate(0, -1.5 * swing);
      c.rotate(.035 * swing);
    }, draw);
    void eyes(VoidCallback draw) => group(62, 59, (c, t) {
      final blink = math.max(0.0, 1 - (t - .60).abs() / .026);
      c.scale(1, 1 - blink * .93);
    }, draw);
    void hand(VoidCallback draw) => group(103, 98, (c, t) {
      if (t < .4) c.rotate(math.sin(t * tau * 5) * .245);
    }, draw);
    void shine(VoidCallback draw) => group(
      16,
      28,
      (c, t) => c.scale(.8 + .28 * math.cos(t * tau * 2)),
      draw,
    );
    void shine2(VoidCallback draw) => group(
      107,
      25,
      (c, t) => c.scale(.8 - .28 * math.cos(t * tau * 2)),
      draw,
    );
    const pearl = [
      ui.Color(0xffffffff),
      ui.Color(0xfff8fbff),
      ui.Color(0xffbbd8ef),
      ui.Color(0xff7596ba),
    ];
    const scarlet = [
      ui.Color(0xffff97a5),
      ui.Color(0xffff3355),
      ui.Color(0xffe00031),
      ui.Color(0xff980028),
    ];
    const dark = [
      ui.Color(0xff43527f),
      ui.Color(0xff23305b),
      ui.Color(0xff131c45),
      ui.Color(0xff0a0b29),
    ];
    const blue = [
      ui.Color(0xffebfeff),
      ui.Color(0xff80f7ff),
      ui.Color(0xff11d8ff),
      ui.Color(0xff1388e4),
    ];
    const coral = [
      ui.Color(0xffffa89d),
      ui.Color(0xffff5673),
      ui.Color(0xffe30742),
      ui.Color(0xffb4063c),
    ];
    path(
      ui.Path()..addOval(
        Rect.fromCenter(center: const Offset(62, 118), width: 56, height: 8),
      ),
      fill: const ui.Color(0x55840026),
    );
    path(
      ui.Path()
        ..moveTo(78, 93)
        ..cubicTo(104, 104, 92, 75, 106, 73)
        ..quadraticBezierTo(112, 102, 88, 111)
        ..lineTo(75, 109)
        ..close(),
      stops: pearl,
      stroke: const ui.Color(0xff5f2445),
      weight: 2.6,
    );
    path(
      ui.Path()
        ..moveTo(49, 84)
        ..quadraticBezierTo(36, 82, 28, 97)
        ..cubicTo(19, 117, 37, 119, 44, 105)
        ..close(),
      stops: pearl,
      stroke: const ui.Color(0xff5f2445),
      weight: 2.6,
    );
    path(
      ui.Path()
        ..moveTo(37, 103)
        ..cubicTo(39, 77, 83, 75, 87, 103)
        ..quadraticBezierTo(87, 121, 62, 121)
        ..quadraticBezierTo(37, 120, 37, 103)
        ..close(),
      stops: pearl,
      stroke: const ui.Color(0xff5f2445),
      weight: 2.6,
    );
    path(
      ui.Path()
        ..moveTo(42, 104)
        ..cubicTo(42, 92, 80, 92, 81, 105)
        ..quadraticBezierTo(82, 117, 62, 118)
        ..quadraticBezierTo(41, 117, 42, 104)
        ..close(),
      stops: scarlet,
    );
    path(
      ui.Path()
        ..moveTo(62, 113)
        ..cubicTo(50, 106, 55, 98, 62, 103)
        ..cubicTo(69, 98, 74, 106, 62, 113)
        ..close(),
      fill: const ui.Color(0xffffffff),
    );
    head(() {
      path(
        ui.Path()
          ..moveTo(62, 28)
          ..quadraticBezierTo(62, 12, 78, 11),
        stroke: const ui.Color(0xff5f2445),
        weight: 6,
      );
      path(
        ui.Path()
          ..moveTo(62, 28)
          ..quadraticBezierTo(62, 12, 78, 11),
        stroke: const ui.Color(0xffffffff),
        weight: 3,
      );
      path(
        ui.Path()..addOval(
          Rect.fromCenter(
            center: const Offset(78, 11),
            width: 15.2,
            height: 15.2,
          ),
        ),
        stops: coral,
        stroke: const ui.Color(0xffffffff),
        weight: 2.2,
      );
      path(
        ui.Path()..addOval(
          Rect.fromCenter(center: const Offset(76, 9), width: 4, height: 4),
        ),
        fill: const ui.Color(0xffffffff),
      );
      path(
        ui.Path()
          ..moveTo(20, 49)
          ..cubicTo(21, 5, 96, 2, 103, 49)
          ..close(),
        stops: scarlet,
        stroke: const ui.Color(0xff5f2445),
        weight: 2.5,
      );
      path(
        ui.Path()..addOval(
          Rect.fromCenter(
            center: const Offset(20, 61),
            width: 25.2,
            height: 37,
          ),
        ),
        stops: scarlet,
        stroke: const ui.Color(0xffffffff),
        weight: 2.4,
      );
      path(
        ui.Path()..addOval(
          Rect.fromCenter(
            center: const Offset(104, 61),
            width: 25.2,
            height: 37,
          ),
        ),
        stops: scarlet,
        stroke: const ui.Color(0xffffffff),
        weight: 2.4,
      );
      path(
        ui.Path()
          ..moveTo(13, 54)
          ..quadraticBezierTo(10, 62, 14, 66),
        stroke: const ui.Color(0xffffffff),
        weight: 2.8,
      );
      path(
        ui.Path()
          ..moveTo(110, 51)
          ..lineTo(113, 60),
        stroke: const ui.Color(0xffffffff),
        weight: 2.8,
      );
      path(
        ui.Path()
          ..moveTo(17, 59)
          ..cubicTo(17, 32, 34, 22, 62, 22)
          ..cubicTo(91, 22, 107, 33, 107, 59)
          ..cubicTo(107, 82, 94, 95, 62, 95)
          ..cubicTo(30, 95, 17, 82, 17, 59)
          ..close(),
        stops: pearl,
        stroke: const ui.Color(0xff5f2445),
        weight: 2.4,
      );
      path(
        ui.Path()
          ..moveTo(27, 42)
          ..quadraticBezierTo(34, 30, 49, 29),
        stroke: const ui.Color(0xffffffff),
        weight: 4.5,
      );
      path(
        ui.Path()
          ..moveTo(26, 61)
          ..cubicTo(26, 45, 36, 40, 62, 40)
          ..cubicTo(88, 40, 98, 45, 98, 61)
          ..cubicTo(98, 79, 84, 85, 62, 85)
          ..cubicTo(40, 85, 26, 79, 26, 61)
          ..close(),
        stops: dark,
        stroke: const ui.Color(0xffc5d9ed),
        weight: 1.8,
      );
      path(
        ui.Path()
          ..moveTo(34, 52)
          ..quadraticBezierTo(39, 45, 55, 45),
        stroke: const ui.Color(0xff8293b5),
        weight: 2.5,
      );
      eyes(() {
        path(
          ui.Path()..addOval(
            Rect.fromCenter(
              center: const Offset(46, 59),
              width: 10.8,
              height: 16.4,
            ),
          ),
          stops: blue,
        );
        path(
          ui.Path()..addOval(
            Rect.fromCenter(
              center: const Offset(78, 59),
              width: 10.8,
              height: 16.4,
            ),
          ),
          stops: blue,
        );
        path(
          ui.Path()..addOval(
            Rect.fromCenter(
              center: const Offset(45, 56),
              width: 3.6,
              height: 4.6,
            ),
          ),
          fill: const ui.Color(0xffffffff),
        );
        path(
          ui.Path()..addOval(
            Rect.fromCenter(
              center: const Offset(77, 56),
              width: 3.6,
              height: 4.6,
            ),
          ),
          fill: const ui.Color(0xffffffff),
        );
      });
      path(
        ui.Path()
          ..moveTo(54, 70)
          ..quadraticBezierTo(62, 79, 70, 70),
        stroke: const ui.Color(0xff7dfaea),
        weight: 3.6,
      );
      path(
        ui.Path()
          ..moveTo(37, 70)
          ..lineTo(42, 71),
        stroke: const ui.Color(0xffff6e90),
        weight: 3.5,
      );
      path(
        ui.Path()
          ..moveTo(82, 71)
          ..lineTo(87, 70),
        stroke: const ui.Color(0xffff6e90),
        weight: 3.5,
      );
      path(
        ui.Path()
          ..moveTo(16, 73)
          ..quadraticBezierTo(17, 93, 45, 90),
        stroke: const ui.Color(0xff5f2445),
        weight: 5,
      );
      path(
        ui.Path()
          ..moveTo(16, 73)
          ..quadraticBezierTo(17, 93, 45, 90),
        stroke: const ui.Color(0xffffffff),
        weight: 2.4,
      );
      path(
        ui.Path()..addOval(
          Rect.fromCenter(center: const Offset(45, 90), width: 14, height: 8),
        ),
        stops: dark,
        stroke: const ui.Color(0xffffffff),
        weight: 1.8,
      );
    });
    hand(() {
      path(
        ui.Path()
          ..moveTo(94, 94)
          ..quadraticBezierTo(84, 82, 91, 81)
          ..quadraticBezierTo(94, 80, 98, 84)
          ..quadraticBezierTo(94, 72, 99, 72)
          ..quadraticBezierTo(103, 71, 105, 82)
          ..quadraticBezierTo(107, 71, 111, 73)
          ..quadraticBezierTo(115, 74, 112, 85)
          ..quadraticBezierTo(118, 78, 120, 83)
          ..quadraticBezierTo(121, 88, 114, 97)
          ..quadraticBezierTo(105, 107, 94, 94)
          ..close(),
        stops: pearl,
        stroke: const ui.Color(0xff5f2445),
        weight: 2.35,
      );
      path(
        ui.Path()
          ..moveTo(98, 84)
          ..quadraticBezierTo(103, 85, 104, 90),
        stroke: const ui.Color(0xff8cb2d2),
        weight: 2,
      );
    });
    shine(() {
      path(
        ui.Path()
          ..moveTo(16, 18)
          ..quadraticBezierTo(17, 27, 25, 28)
          ..quadraticBezierTo(17, 30, 16, 38)
          ..quadraticBezierTo(14, 30, 6, 28)
          ..quadraticBezierTo(14, 26, 16, 18)
          ..close(),
        fill: const ui.Color(0xffffffff),
      );
    });
    shine2(() {
      path(
        ui.Path()
          ..moveTo(107, 18)
          ..quadraticBezierTo(108, 24, 114, 25)
          ..quadraticBezierTo(108, 26, 107, 33)
          ..quadraticBezierTo(106, 26, 100, 25)
          ..quadraticBezierTo(106, 24, 107, 18)
          ..close(),
        fill: const ui.Color(0xffffef88),
      );
    });
    return layers;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 128);
    final t = timeline.value;
    for (final layer in _layers) {
      layer(canvas, t);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VkvRobotPainter oldDelegate) =>
      timeline != oldDelegate.timeline;
}
