import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../appearance.dart';
import '../theme.dart';
import '../utils/field_tools.dart';
import '../widgets/studio_icon.dart';
import '../widgets/utility_kit.dart';

typedef HeadingSample = ({double? heading, double? accuracy});
typedef GravitySample = ({double x, double y, double z});

class LaBanScreen extends StatefulWidget {
  const LaBanScreen({super.key, this.compass, this.gravity});

  final Stream<HeadingSample>? Function()? compass;
  final Stream<GravitySample>? Function()? gravity;

  @override
  State<LaBanScreen> createState() => _LaBanScreenState();
}

class _LaBanScreenState extends State<LaBanScreen> with WidgetsBindingObserver {
  Stream<HeadingSample?>? _headings;
  Stream<Tilt?>? _levels;
  bool? _dark;
  double? _target;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connect();
  }

  // StreamBuilder owns the subscriptions. Unsupported sensors never block
  // the rest of the screen, including an independent, on-demand GPS fix.
  void _connect() {
    final mobile = !kIsWeb && (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);
    try {
      final raw = widget.compass != null
          ? widget.compass!()
          : mobile ? FlutterCompass.events?.map<HeadingSample>(
              (e) => (heading: e.heading, accuracy: e.accuracy),
            ) : null;
      double? last;
      _headings = raw?.map<HeadingSample?>((sample) {
        final value = sample.heading;
        if (value == null || !value.isFinite) {
          last = null;
          return null;
        }
        last = Bearing.smooth(last, value);
        return (heading: last, accuracy: Bearing.error(sample.accuracy));
      }).timeout(const Duration(seconds: 8), onTimeout: (sink) {
        last = null;
        sink.add(null);
      });
    } catch (_) {
      _headings = null;
    }

    try {
      final raw = widget.gravity != null
          ? widget.gravity!()
          : mobile ? accelerometerEventStream(
              samplingPeriod: const Duration(milliseconds: 80),
            ).map<GravitySample>((e) => (x: e.x, y: e.y, z: e.z)) : null;
      Tilt? last;
      _levels = raw?.map<Tilt?>((e) {
        last = Tilt.read(e.x, e.y, e.z, last);
        return last;
      }).timeout(const Duration(seconds: 8), onTimeout: (sink) {
        last = null;
        sink.add(null);
      });
    } catch (_) {
      _levels = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (!mounted || resumed == _foreground) return;
    setState(() {
      _foreground = resumed;
      if (resumed) {
        _connect();
      } else {
        _headings = null;
        _levels = null;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _chooseBearing() async {
    int? degrees = _target == null ? null : Bearing.display(_target!);
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: const Text('Đặt hướng mục tiêu'),
          content: TextFormField(
            initialValue: degrees?.toString(),
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: InputDecoration(
              labelText: 'Góc từ 0 đến 359°',
              helperText: degrees == null ? '0° là hướng Bắc' : Bearing.name(degrees!.toDouble()),
            ),
            onChanged: (s) => update(() {
              final n = int.tryParse(s);
              degrees = n != null && n < 360 ? n : null;
            }),
            onFieldSubmitted: (_) {
              if (degrees != null) Navigator.pop(ctx, degrees);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: degrees == null ? null : () => Navigator.pop(ctx, degrees),
              child: const Text('Đặt hướng'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) setState(() => _target = result.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final dark = _dark ?? Theme.of(context).brightness == Brightness.dark;
    return Theme(
      data: AppTheme.compose(Appearance.of(context), dark ? Brightness.dark : Brightness.light),
      child: Scaffold(
        appBar: UtilityBar(
          title: 'La bàn',
          actions: [
            IconButton(
              tooltip: dark ? 'Chuyển giao diện sáng' : 'Chuyển giao diện tối',
              onPressed: () => setState(() => _dark = !dark),
              icon: StudioIcon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    UtilityPanel(
                      child: StreamBuilder<HeadingSample?>(
                        key: ObjectKey(_headings),
                        stream: _headings,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const _Waiting('Đang đọc hướng…');
                          }
                          final heading = snapshot.data?.heading;
                          if (heading == null || snapshot.connectionState != ConnectionState.active) {
                            return _missing('Chưa nhận được tín hiệu la bàn.');
                          }
                          return _compass(context, heading, snapshot.data?.accuracy);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    UtilityPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionTitle(Icons.straighten_rounded, 'Thước thủy cân bằng'),
                          const SizedBox(height: 14),
                          StreamBuilder<Tilt?>(
                            key: ObjectKey(_levels),
                            stream: _levels,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState == ConnectionState.waiting) {
                                return const _Waiting('Đang đo độ nghiêng…');
                              }
                              final tilt = snapshot.data;
                              if (tilt == null || snapshot.connectionState != ConnectionState.active) {
                                return _missing('Chưa có dữ liệu gia tốc kế.');
                              }
                              return _level(context, tilt);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const _GpsPanel(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _missing(String message) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(message),
      TextButton.icon(
        onPressed: _foreground ? () => setState(_connect) : null,
        icon: const StudioIcon(Icons.refresh_rounded, size: 18),
        label: const Text('Thử lại'),
      ),
    ],
  );

  Widget _compass(BuildContext context, double heading, double? error) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final weak = Bearing.weak(error);
    final accent = dark ? const Color(0xff77e3d3) : const Color(0xff007165);
    final delta = _target == null ? null : Bearing.turn(heading, _target!);
    final title = '${Bearing.display(heading)}°';
    final direction = Bearing.name(heading);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4,
          children: [
            const _SectionTitle(Icons.explore_outlined, 'Hướng máy'),
            Text(
              error == null ? 'Chưa rõ sai số' : 'Sai số ước tính ±${error.round()}°',
              style: TextStyle(
                fontSize: 12,
                color: weak ? colors.error : colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 310),
            child: AspectRatio(
              aspectRatio: 1,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CompassDial(heading, delta, colors, accent),
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: .43,
                      heightFactor: .35,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(title, style: TextStyle(
                              fontSize: 44, fontWeight: FontWeight.w800, height: 1.14,
                              letterSpacing: -1.2, color: colors.onSurface,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            )),
                            Text(direction, style: TextStyle(
                              color: colors.onSurfaceVariant, fontSize: 16, fontWeight: FontWeight.w600,
                            )),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (delta != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Mục tiêu ${Bearing.display(_target!)}°  ·  '
              '${delta.abs() < 3 ? "Đã thẳng hướng" : "Xoay ${delta > 0 ? "phải" : "trái"} ${delta.abs().round()}°"}',
              textAlign: TextAlign.center,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => setState(() => _target = _target == null ? heading : null),
                child: Text(_target == null ? 'Khóa hướng' : 'Mở khóa', textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filledTonal(
              onPressed: _chooseBearing,
              tooltip: 'Đặt hướng mục tiêu',
              icon: const StudioIcon(Icons.gps_fixed_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          weak
              ? 'Sai số lớn. Tránh vật kim loại và xoay máy theo hình số 8 để hiệu chuẩn.'
              : 'Đặt máy nằm ngang. Mũi tam giác chỉ hướng máy, vạch đỏ chỉ Bắc.',
          textAlign: TextAlign.center,
          style: TextStyle(color: weak ? colors.error : colors.onSurfaceVariant, fontSize: 12.5),
        ),
      ],
    );
  }

  Widget _level(BuildContext context, Tilt tilt) {
    final c = Theme.of(context).colorScheme;
    final level = c.brightness == Brightness.dark ? const Color(0xff76e7c8) : const Color(0xff007261);
    final color = tilt.flat ? level : c.primary;
    String value(double v) => (v.abs() < .05 ? 0.0 : v).toStringAsFixed(1);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceEvenly,
      runSpacing: 12, spacing: 12,
      children: [
        SizedBox.square(
          dimension: 122,
          child: CustomPaint(painter: _Bubble(tilt, color, c.onSurface)),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tilt.flat ? 'Cân bằng' : 'Độ nghiêng', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            Text('Trục X   ${value(tilt.x)}°'),
            Text('Trục Y   ${value(tilt.y)}°'),
          ],
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.icon, this.title);
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      StudioIcon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Flexible(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
    ],
  );
}

class _Waiting extends StatelessWidget {
  const _Waiting(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [
        const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        Text(label),
      ],
    ),
  );
}

class _GpsPanel extends StatefulWidget {
  const _GpsPanel();

  @override
  State<_GpsPanel> createState() => _GpsPanelState();
}

class _GpsPanelState extends State<_GpsPanel> {
  bool _busy = false;
  String? _error, _address;
  Position? _position;

  Future<void> _locate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _position = null;
      _address = null;
    });
    try {
      final enabled = await Geolocator.isLocationServiceEnabled().timeout(const Duration(seconds: 5));
      if (!mounted) return;
      if (!enabled) {
        setState(() => _error = 'Hãy bật định vị trên thiết bị rồi thử lại.');
        return;
      }
      var permission = await Geolocator.checkPermission().timeout(const Duration(seconds: 5));
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) {
        setState(() => _error = 'Cần quyền vị trí khi dùng ứng dụng. Bạn có thể cấp quyền trong Cài đặt.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      ).timeout(const Duration(seconds: 22));
      if (!mounted) return;
      if (!position.latitude.isFinite || !position.longitude.isFinite ||
          position.latitude.abs() > 90 || position.longitude.abs() > 180) {
        setState(() => _error = 'Tọa độ không hợp lệ. Hãy thử lại.');
        return;
      }
      setState(() => _position = position);
      try {
        final addresses = await placemarkFromCoordinates(position.latitude, position.longitude)
            .timeout(const Duration(seconds: 5));
        if (!mounted || addresses.isEmpty) return;
        final first = addresses.first;
        final address = [first.street, first.subLocality, first.locality, first.administrativeArea]
            .whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().join(', ');
        setState(() => _address = address);
      } catch (_) {
        // Coordinates remain usable offline or when there is no geocoder.
      }
    } on TimeoutException {
      if (mounted) setState(() => _error = 'Chưa lấy được tín hiệu GPS. Hãy thử lại ở nơi thoáng.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Định vị chưa khả dụng. Kiểm tra GPS và quyền truy cập.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String coordinates) async {
    var message = 'Đã sao chép tọa độ';
    try {
      await Clipboard.setData(ClipboardData(text: coordinates));
    } catch (_) {
      message = 'Chưa thể sao chép. Hãy nhấn giữ tọa độ.';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    final coordinates = p == null ? '' : '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return UtilityPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const _SectionTitle(Icons.my_location, 'Vị trí GPS'),
              TextButton.icon(
                onPressed: _busy ? null : _locate,
                icon: const StudioIcon(Icons.refresh_rounded, size: 18),
                label: Text(_busy ? 'Đang tìm…' : p == null ? 'Lấy vị trí' : 'Làm mới'),
              ),
            ],
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))
          else if (p != null) ...[
            SelectableText(coordinates, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            if (_address?.isNotEmpty == true) Text(_address!),
            Text([
              if (p.accuracy.isFinite && p.accuracy > 0) 'Sai số ±${p.accuracy.round()} m',
              if (p.altitude.isFinite && p.altitudeAccuracy > 0) 'Cao độ ${p.altitude.round()} m',
              TimeOfDay.fromDateTime(p.timestamp.toLocal()).format(context),
            ].join('  ·  '), style: TextStyle(color: muted)),
            const SizedBox(height: 8),
            TextButton(onPressed: () => _copy(coordinates), child: const Text('Sao chép tọa độ')),
          ] else
            Text('Chỉ lấy tọa độ khi bạn yêu cầu.', style: TextStyle(color: muted)),
        ],
      ),
    );
  }
}

class _CompassDial extends CustomPainter {
  const _CompassDial(this.heading, this.delta, this.colors, this.accent);
  final double heading;
  final double? delta;
  final ColorScheme colors;
  final Color accent;

  static const _points = ['B', 'ĐB', 'Đ', 'ĐN', 'N', 'TN', 'T', 'TB'];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ink = colors.onSurface;
    final north = colors.brightness == Brightness.dark
        ? const Color(0xffff7986) : const Color(0xffcf133a);
    final face = Color.lerp(colors.surface, colors.surfaceContainerHighest, .64)!;
    canvas.drawCircle(center, r * .94, Paint()..color = face);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .018
      ..color = ink.withValues(alpha: .12);
    final bounds = Rect.fromCircle(center: center, radius: r * .96);
    canvas.drawOval(bounds, track);
    final target = delta;
    if (target != null) {
      final sweep = target * math.pi / 180;
      track.color = accent;
      track.strokeWidth = r * .028;
      track.strokeCap = StrokeCap.round;
      canvas.drawArc(bounds, -math.pi / 2, sweep, false, track);
      canvas.drawCircle(center + Offset.fromDirection(sweep - math.pi / 2, r * .96),
          r * .036, Paint()..color = accent);
    }

    Offset ray(double angle) => Offset.fromDirection((angle - heading - 90) * math.pi / 180);
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var deg = 0; deg < 360; deg += 3) {
      final radial = ray(deg.toDouble());
      final major = deg % 45 == 0;
      final middle = deg % 15 == 0;
      tick.color = deg == 0 ? north : ink.withValues(alpha: major ? .85 : middle ? .5 : .25);
      tick.strokeWidth = deg == 0 ? 4 : major ? 2.5 : middle ? 1.8 : 1;
      canvas.drawLine(
        center + radial * (r * (major ? .784 : middle ? .82 : .855)),
        center + radial * (r * .89),
        tick,
      );
    }

    // Rotate the scale, keeping all Vietnamese cardinal labels upright.
    for (var i = 0; i < _points.length; i++) {
      final pos = center + ray(i * 45.0) * (r * .682);
      final major = i.isEven;
      final tp = TextPainter(
        text: TextSpan(
          text: _points[i],
          style: TextStyle(
            fontFamily: 'Roboto',
            color: i == 0 ? north : major ? ink : colors.onSurfaceVariant,
            fontSize: r * (major ? .134 : .083),
            fontWeight: major ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - tp.size.center(Offset.zero));
      tp.dispose();
    }
    final shadow = Paint()..color = Colors.black.withValues(alpha: .06);
    canvas.drawCircle(center + const Offset(0, 2), r * .532, shadow);
    canvas.drawCircle(center, r * .53, Paint()..color = colors.surface);
    final pointer = Path()
      ..moveTo(center.dx, center.dy - r * .57)
      ..relativeLineTo(-r * .065, r * .136)
      ..relativeLineTo(r * .065, -r * .026)
      ..relativeLineTo(r * .065, r * .026)
      ..close();
    canvas.drawPath(pointer, Paint()..color = ink);
    canvas.drawCircle(center + Offset(0, r * .406), r * .022, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_CompassDial old) => old.heading != heading ||
      old.delta != delta || old.colors != colors || old.accent != accent;
}

class _Bubble extends CustomPainter {
  const _Bubble(this.tilt, this.color, this.ink);
  final Tilt tilt;
  final Color color, ink;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    canvas.drawCircle(center, radius, Paint()..color = color.withValues(alpha: .05));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = ink.withValues(alpha: .26)
      ..strokeWidth = 1;
    for (final fraction in [1.0, .6, .24]) {
      canvas.drawCircle(center, radius * fraction, line);
    }
    for (final axis in [Offset(radius, 0), Offset(0, radius)]) {
      canvas.drawLine(center - axis, center + axis, line);
    }
    final direction = Offset(tilt.x, -tilt.y);
    final point = center + direction * ((radius - 12) / math.max(10.0, direction.distance));
    canvas.drawCircle(point, 12, Paint()..color = color.withValues(alpha: .22));
    canvas.drawCircle(point, 8, Paint()..color = color);
    canvas.drawCircle(point - const Offset(2, 2), 2.5, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(_Bubble old) => old.tilt != tilt || old.color != color || old.ink != ink;
}
