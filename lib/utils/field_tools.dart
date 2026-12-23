import 'dart:async';
import 'dart:math' as math;

/// All angles use degrees. Absolute positions are clockwise from north.
abstract final class Bearing {
  static const names = [
    'Bắc', 'Đông Bắc', 'Đông', 'Đông Nam',
    'Nam', 'Tây Nam', 'Tây', 'Tây Bắc',
  ];

  static double turn(double from, double to) => (to - from + 180) % 360 - 180;
  static int display(double heading) => heading.round() % 360;
  static String name(double heading) => names[((heading + 22.5) % 360 / 45).floor()];

  static double smooth(double? previous, double sample) => previous == null
      ? sample % 360
      : (previous + turn(previous, sample) * .28) % 360;

  // flutter_compass reports an estimated error in degrees on Android.
  // The plugin's negative sentinel means unknown, not high accuracy.
  static double? error(double? estimate) =>
      estimate == null || !estimate.isFinite || estimate < 0 ? null : estimate;

  static bool weak(double? estimate) => (error(estimate) ?? 0) > 30;
}

class Tilt {
  final double x, y;
  const Tilt(this.x, this.y);

  bool get flat => x.abs() < 1 && y.abs() < 1;

  static Tilt? read(double x, double y, double z, [Tilt? last]) {
    final magnitude = math.sqrt(x * x + y * y + z * z);
    if (!magnitude.isFinite || magnitude < 1) return null;
    double angle(double v, double? old) {
      final value = math.asin((v / magnitude).clamp(-1.0, 1.0)) * 180 / math.pi;
      return old == null ? value : old + (value - old) * .27;
    }
    return Tilt(angle(x, last?.x), angle(y, last?.y));
  }
}

/// Alternating on/off durations. The gaps between Morse letters and
/// successive SOS groups are three and seven units respectively.
enum LightPattern {
  steady('Liên tục', []),
  slow('Chậm', [800, 800]),
  medium('Vừa', [450, 450]),
  fast('Nhanh', [250, 250]),
  sos('SOS', [
    250, 250, 250, 250, 250, 750,
    750, 250, 750, 250, 750, 750,
    250, 250, 250, 250, 250, 1750,
  ]);

  const LightPattern(this.label, this.intervals);
  final String label;
  final List<int> intervals;
}

/// Serialize native writes, even when the user leaves during enableTorch.
/// Cancel pending flashes immediately. An already submitted enable is always
/// followed by a disable before a newly opened screen can take ownership.
class TorchOutput {
  TorchOutput(this.write, {this.timeout = const Duration(seconds: 4)});
  final Duration timeout;
  final Future<void> Function(bool on) write;
  Future<void> _tail = Future<void>.value();
  Timer? _next;
  int _epoch = 0;
  bool _possiblyOn = false;
  bool _requestedOn = false;

  Future<bool> _send(int token, bool on, {bool force = false}) {
    _requestedOn = on;
    final result = _tail.then((_) async {
      if (on && token != _epoch) return false;
      if (!on && !_possiblyOn && !force) return true;
      if (on) _possiblyOn = true;
      try {
        final command = write(on);
        try {
          await command.timeout(timeout);
        } on TimeoutException {
          // The native call may settle after the user stopped or left.
          // If a late enable succeeds, reconcile it with the latest request.
          if (on) {
            unawaited(command.then<void>((_) {
              if (!_requestedOn) {
                _possiblyOn = true;
                unawaited(_send(_epoch, false, force: true));
              }
            }, onError: (Object _) {}));
          }
          return false;
        }
        _possiblyOn = on;
        return true;
      } catch (_) {
        // Never claim the light is off following an unsuccessful write.
        return false;
      }
    });
    _tail = result.then<void>((_) {});
    return result;
  }

  Future<bool> stop() async {
    final token = ++_epoch;
    _next?.cancel();
    _next = null;
    if (await _send(token, false)) return true;
    if (token != _epoch) return false;
    return _send(token, false);
  }

  Future<void> play(
    LightPattern pattern, {
    required void Function() onStarted,
    required void Function(bool stopped) onError,
  }) async {
    _next?.cancel();
    final token = ++_epoch;
    final steps = pattern.intervals;
    Future<void> pulse(int index) async {
      final ok = await _send(token, index.isEven);
      if (token != _epoch) return;
      if (!ok) {
        final stopped = await _send(token, false);
        if (token == _epoch) onError(stopped);
        return;
      }
      if (index == 0) onStarted();
      if (token != _epoch || steps.isEmpty) return;
      _next = Timer(Duration(milliseconds: steps[index % steps.length]), () {
        unawaited(pulse(index + 1));
      });
    }
    await pulse(0);
  }
}
