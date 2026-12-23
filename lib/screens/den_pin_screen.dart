import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:torch_light/torch_light.dart';

import '../utils/field_tools.dart';
import '../widgets/studio_icon.dart';
import '../widgets/utility_kit.dart';

final _led = TorchOutput((on) async {
  if (on) {
    await TorchLight.enableTorch();
  } else {
    await TorchLight.disableTorch();
  }
});

class DenPinScreen extends StatefulWidget {
  const DenPinScreen({super.key, this.output, this.available});

  final TorchOutput? output;
  final Future<bool> Function()? available;

  @override
  State<DenPinScreen> createState() => _DenPinScreenState();
}

class _DenPinScreenState extends State<DenPinScreen> with WidgetsBindingObserver {
  TorchOutput get _output => widget.output ?? _led;
  bool? _available;
  bool _screen = false;
  bool _active = false;
  bool _starting = false;
  bool _stopping = false;
  bool _needsStop = false;
  bool _foreground = true;
  String? _error;
  LightPattern _pattern = LightPattern.steady;

  int? _minutes;
  Timer? _cutoff, _tick;
  final _elapsed = Stopwatch();
  double _light = .95;
  int _tint = 0;
  static const _tones = [Color(0xffffffff), Color(0xffffdb9e), Color(0xffff8375)];
  static const _labels = ['Trắng', 'Ánh ấm', 'Đỏ dịu'];
  static const _presets = [1, 5, 10, 30];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  Future<void> _check() async {
    bool ok;
    try {
      ok = await (widget.available?.call() ?? TorchLight.isTorchAvailable())
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _available = ok;
      if (!ok) _screen = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && (_active || _needsStop)) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clearTimers();
    if (!_screen && (_active || _needsStop)) unawaited(_output.stop());
    super.dispose();
  }

  void _clearTimers() {
    _tick?.cancel();
    _cutoff?.cancel();
    _elapsed.stop();
  }

  void _schedule() {
    _clearTimers();
    if (_minutes == null || !_active || _starting) return;
    _elapsed
      ..reset()
      ..start();
    // Stop independently of countdown rendering and of wall-clock changes.
    _cutoff = Timer(Duration(minutes: _minutes!), _stop);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  String get _timerText {
    final minutes = _minutes;
    if (minutes == null) return 'Không hẹn';
    if (!_active || _starting) return '$minutes phút';
    final seconds = math.max(0, minutes * 60 - math.max(_elapsed.elapsed.inSeconds, _tick?.tick ?? 0));
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  void _start() {
    if (!_foreground || _active || _stopping || _needsStop) return;
    if (!_screen && _available != true) return;
    setState(() {
      _error = null;
      _active = true;
      _starting = !_screen;
    });
    if (_screen) {
      _schedule();
      return;
    }
    unawaited(_output.play(
      _pattern,
      onStarted: () {
        if (!mounted || !_active) return;
        setState(() => _starting = false);
        _schedule();
      },
      onError: (stopped) {
        if (!mounted) return;
        _clearTimers();
        setState(() {
          _starting = _active = false;
          _needsStop = !stopped;
          _error = stopped
              ? 'Không điều khiển được đèn. Hãy đóng ứng dụng đang dùng camera rồi thử lại hoặc chọn Màn hình.'
              : 'Chưa xác nhận được đèn đã tắt. Hãy thử tắt lại hoặc dùng thanh cài đặt nhanh của máy.';
        });
      },
    ));
  }

  Future<void> _stop() async {
    if (_stopping || (!_active && !_needsStop)) return;
    _clearTimers();
    setState(() {
      _stopping = !_screen;
      _active = _starting = false;
      _error = null;
    });
    if (_screen) return;
    final stopped = await _output.stop();
    if (!mounted) return;
    setState(() {
      _stopping = false;
      _needsStop = !stopped;
      if (!stopped) {
        _error = 'Chưa tắt được đèn. Hãy thử lại hoặc dùng thanh cài đặt nhanh của máy.';
      }
    });
  }

  void _setMinutes(int? minutes) {
    setState(() => _minutes = minutes);
    _schedule();
  }

  Future<void> _customTimer() async {
    int? value;
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: const Text('Hẹn giờ tắt'),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: const InputDecoration(
              labelText: 'Số phút', helperText: 'Từ 1 đến 120 phút',
            ),
            onChanged: (s) => update(() {
              final n = int.tryParse(s) ?? 0;
              value = n > 0 && n <= 120 ? n : null;
            }),
            onSubmitted: (_) {
              if (value != null) Navigator.pop(ctx, value);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: value == null ? null : () => Navigator.pop(ctx, value),
              child: const Text('Đặt'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) _setMinutes(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final locked = _active || _stopping || _needsStop;
    final lit = _screen && _active;
    return PopScope<Object?>(
      canPop: !lit,
      onPopInvokedWithResult: (popped, _) {
        if (popped || lit) _stop();
      },
      child: lit
          ? _readingLight()
          : Scaffold(
              appBar: UtilityBar(
                title: 'Đèn pin',
                actions: [
                  if (_active || _needsStop)
                    IconButton.filledTonal(
                      tooltip: 'Tắt đèn ngay',
                      onPressed: _stop,
                      icon: const StudioIcon(Icons.stop_rounded),
                    ),
                ],
              ),
              body: SafeArea(
                top: false,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 550),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _power(locked),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(_error!, style: TextStyle(color: colors.error)),
                          ],
                          const SizedBox(height: 14),
                          UtilityPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _heading(_screen ? Icons.palette_outlined : Icons.graphic_eq,
                                    _screen ? 'Màu ánh sáng' : 'Chế độ chiếu sáng'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: _screen
                                      ? [
                                          for (int i = 0; i < _tones.length; i++)
                                            _choice(_labels[i], i == _tint,
                                                () => setState(() => _tint = i), color: _tones[i]),
                                        ]
                                      : [
                                          for (final mode in LightPattern.values)
                                            _choice(mode.label, _pattern == mode,
                                                locked ? null : () => setState(() => _pattern = mode)),
                                        ],
                                ),
                                if (!_screen && _pattern != LightPattern.steady) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _pattern == LightPattern.sos
                                        ? 'Đèn nháy mã SOS tại chỗ. Không gửi tin nhắn hay gọi cứu hộ.'
                                        : 'Đèn sẽ nhấp nháy. Tránh chiếu vào mắt người khác.',
                                    style: TextStyle(color: colors.onSurfaceVariant),
                                  ),
                                ],
                                if (locked && !_needsStop)
                                  Text('Tắt đèn trước khi đổi chế độ.', style: TextStyle(color: colors.onSurfaceVariant)),
                                if (_available == false)
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      const Text('Đèn LED chưa khả dụng.'),
                                      TextButton(
                                        onPressed: () {
                                          setState(() => _available = null);
                                          _check();
                                        },
                                        child: const Text('Thử lại'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          UtilityPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _heading(Icons.timer_outlined, 'Hẹn giờ tắt'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    for (final min in _presets)
                                      _choice('$min phút', _minutes == min,
                                          () => _setMinutes(_minutes == min ? null : min)),
                                    _choice('Tùy chỉnh', _minutes != null && !_presets.contains(_minutes), _customTimer),
                                    if (_minutes != null)
                                      TextButton(onPressed: () => _setMinutes(null), child: const Text('Hủy hẹn')),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Đèn tự tắt khi rời màn hình này hoặc chuyển ứng dụng.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _heading(IconData icon, String title) => Row(
    children: [
      StudioIcon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
    ],
  );

  Widget _choice(String label, bool selected, VoidCallback? onSelect, {Color? color}) {
    final colors = Theme.of(context).colorScheme;
    return ChoiceChip(
      avatar: color == null ? null : DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: Colors.black26)),
        child: const SizedBox.square(dimension: 16),
      ),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? colors.onPrimary : colors.onSurface,
      ),
      backgroundColor: colors.surfaceContainerHighest,
      selectedColor: colors.primary,
      disabledColor: selected ? colors.primary : colors.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      onSelected: onSelect == null ? null : (_) => onSelect(),
    );
  }

  Widget _power(bool locked) {
    final status = _stopping ? 'Đang tắt…'
        : _needsStop ? 'Thử tắt lại'
        : _starting ? 'Đang bật…'
        : _active ? (_pattern == LightPattern.steady ? 'Đang sáng' : 'Đang nháy · ${_pattern.label}')
        : _available == null && !_screen ? 'Đang kiểm tra…'
        : _screen ? 'Bật đèn màn hình' : 'Bật đèn';
    const amber = Color(0xffffce80);
    final enabled = !_stopping && (_screen || _available == true || _needsStop);
    final glow = _active && !_starting;
    Widget source(bool screen, String name, IconData icon) {
      final selected = _screen == screen;
      final available = screen || _available == true;
      return Expanded(
        child: Semantics(
          selected: selected,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              backgroundColor: selected ? const Color(0xff334258) : Colors.transparent,
              foregroundColor: selected ? Colors.white : Colors.white70,
              disabledForegroundColor: available ? Colors.white70 : Colors.white38,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: locked || !available ? null : () => setState(() {
              _screen = screen;
              _error = null;
            }),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [StudioIcon(icon, size: 18), Text(name)],
            ),
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: RadialGradient(
          radius: .85,
          colors: [glow ? const Color(0xff60442b) : const Color(0xff243752), const Color(0xff0a1221)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(17)),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Row(children: [
                  source(false, 'LED', Icons.flashlight_on_outlined),
                  source(true, 'Màn hình', Icons.phone_android_rounded),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Semantics(
              button: true,
              enabled: enabled,
              label: _needsStop ? 'Thử tắt lại' : _active ? 'Tắt đèn' : 'Bật đèn',
              child: SizedBox.square(
                dimension: 178,
                child: CustomPaint(
                  painter: _PowerDial(glow, amber),
                  child: Center(
                    child: Material(
                      color: glow ? amber : const Color(0xff27354a),
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const Key('torch.toggle'),
                        customBorder: const CircleBorder(),
                        onTap: !enabled ? null : (_active || _needsStop ? _stop : _start),
                        child: SizedBox.square(
                          dimension: 112,
                          child: StudioIcon(
                            Icons.power_settings_new_rounded,
                            size: 50, color: glow ? const Color(0xff3c2a11) : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(status, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 5),
            Text(
              _minutes == null ? _timerText : 'Tự tắt sau $_timerText',
              textAlign: TextAlign.center,
              style: const TextStyle(color: amber, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readingLight() => Scaffold(
    backgroundColor: Color.lerp(Colors.black, _tones[_tint], _light),
    body: SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              color: const Color(0xff152238),
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _minutes == null ? 'Đèn màn hình' : 'Tự tắt sau $_timerText',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    Slider(
                      value: _light,
                      min: .15,
                      activeColor: _tones[_tint],
                      inactiveColor: Colors.white24,
                      semanticFormatterCallback: (v) => 'Ánh sáng ${(v * 100).round()}%',
                      onChanged: (v) => setState(() => _light = v),
                    ),
                    FilledButton.icon(
                      onPressed: _stop,
                      label: const Text('Tắt đèn'),
                      icon: const StudioIcon(Icons.power_settings_new_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PowerDial extends CustomPainter {
  const _PowerDial(this.active, this.light);
  final bool active;
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final accent = active ? light : const Color(0xff99b4d8);
    canvas.drawCircle(center, r, Paint()..shader = RadialGradient(
      colors: [accent.withValues(alpha: .42), accent.withValues(alpha: 0)],
    ).createShader(Offset.zero & size));
    final line = Paint()..style = PaintingStyle.stroke;
    line.color = accent.withValues(alpha: .45);
    line.strokeWidth = 1;
    canvas.drawCircle(center, r * .69, line);
    line.strokeCap = StrokeCap.round;
    for (int i = 0; i < 60; i++) {
      final u = Offset.fromDirection(i * math.pi / 30);
      final major = i % 5 == 0;
      line.strokeWidth = major ? 2.5 : 1.5;
      line.color = accent.withValues(alpha: major || active ? 1 : .45);
      canvas.drawLine(center + u * (r * .79), center + u * (r * (major ? .91 : .85)), line);
    }
  }

  @override
  bool shouldRepaint(_PowerDial old) => old.active != active || old.light != light;
}
