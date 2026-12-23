import 'dart:math' as math;

/// Milliseconds on the session timeline. A refresh only reads this value;
/// it never advances the clock, even if frames were skipped while asleep.
class ClockRun {
  int _banked = 0;
  int? _started;
  bool get running => _started != null;
  bool get active => running || _banked > 0;

  int elapsed(int now) => _banked +
      (_started == null ? 0 : math.max(0, now - _started!));

  void start(int now) => _started ??= now;

  void pause(int now) {
    _banked = elapsed(now);
    _started = null;
  }

  void reset([int elapsed = 0]) {
    _banked = math.max(0, elapsed);
    _started = null;
  }

  // Save a wall-clock anchor so elapsed time survives route and process loss.
  List<int> snapshot(int now, int wall) => [elapsed(now), running ? wall : 0];

  void restore(Object? saved, int now, int wall) {
    reset();
    if (saved is! List || saved.length != 2) return;
    final elapsedMs = saved[0], anchor = saved[1];
    if (elapsedMs is! int || elapsedMs < 0 || elapsedMs > 8640000000000 ||
        anchor is! int || anchor < 0 || anchor > 8640000000000000) return;
    _banked = elapsedMs;
    if (anchor > 0) {
      _banked += math.max(0, wall - anchor);
      start(now);
    }
  }
}

String formatClock(int ms, {bool fractions = false}) {
  String two(int i) => i.toString().padLeft(2, '0');
  ms = math.max(0, ms);
  // Countdowns show 00:01 until the deadline actually arrives.
  final seconds = fractions ? ms ~/ 1000 : (ms + 999) ~/ 1000;
  final hours = seconds ~/ 3600;
  final prefix = hours > 0 ? '${two(hours)}:' : '';
  final suffix = fractions ? '.${two(ms ~/ 10 % 100)}' : '';
  return '$prefix${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}$suffix';
}

class IntervalPlan {
  final int rounds;
  final int work;
  final int rest;

  const IntervalPlan({this.rounds = 5, this.work = 30, this.rest = 15})
      : assert(rounds > 0 && work > 0 && rest >= 0);

  // No rest after the last round.
  int get total => (rounds * (work + rest) - rest) * 1000;

  /// Resolve *all* missed phases in constant time after background suspension.
  ({int round, bool resting, int left, int length, bool done}) at(int ms) {
    if (ms >= total) {
      return (round: rounds, resting: false, left: 0, length: work * 1000, done: true);
    }
    final t = math.max(0, ms);
    final cycle = (work + rest) * 1000;
    final inCycle = t % cycle;
    final resting = inCycle >= work * 1000;
    return (
      round: t ~/ cycle + 1,
      resting: resting,
      left: (resting ? cycle : work * 1000) - inCycle,
      length: (resting ? rest : work) * 1000,
      done: false,
    );
  }
}

/// A lap is a split point, not a cached delta. Deleting a point merges
/// adjacent laps without changing the total or invalidating the CSV.
class ClockLaps {
  final _ends = <int>[];
  List<int> get ends => List.unmodifiable(_ends);
  int get count => _ends.length;
  int get last => _ends.isEmpty ? 0 : _ends.last;
  int totalAt(int i) => _ends[i];
  int splitAt(int i) => _ends[i] - (i == 0 ? 0 : _ends[i - 1]);

  void add(int elapsed) {
    if (elapsed > last) _ends.add(elapsed);
  }

  void remove(int index) => _ends.removeAt(index);
  void clear() => _ends.clear();

  String csv() {
    final output = StringBuffer('\uFEFFVòng,Thời gian vòng,Tổng thời gian\r\n');
    for (var i = 0; i < count; i++) {
      output.write('${i + 1},${formatClock(splitAt(i), fractions: true)},'
          '${formatClock(totalAt(i), fractions: true)}\r\n');
    }
    return output.toString();
  }
}
