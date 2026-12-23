import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/reminder_notification_service.dart';
import '../utils/clock_session.dart';
import '../widgets/clock_face.dart';
import '../widgets/utility_kit.dart';

const _alarmId = 987654321;
const _sessionKey = 'vkv.clock.v1';
const _day = 86400000;

class DongHoBamGioScreen extends StatefulWidget {
  const DongHoBamGioScreen({super.key});

  @override
  State<DongHoBamGioScreen> createState() => _DongHoBamGioScreenState();
}

class _DongHoBamGioScreenState extends State<DongHoBamGioScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs;
  final _watch = ClockRun();
  final _timer = ClockRun();
  final _sets = ClockRun();
  final _laps = ClockLaps();
  final _monotonic = Stopwatch()..start();
  final _time = ValueNotifier<int>(0);
  SharedPreferences? _prefs;
  Timer? _pulse;
  int _offset = 0;
  int? _backgroundAt;
  int _limit = 300000;
  int _extra = 0;
  int _alertRevision = 0;
  bool _ready = false;
  bool _canSave = true;
  bool _alertFailed = false;
  bool _sharing = false;
  IntervalPlan _plan = const IntervalPlan();

  int get _now => _offset + _monotonic.elapsedMilliseconds;
  int get _duration => _limit + _extra;
  int get _wall => DateTime.now().millisecondsSinceEpoch;
  bool get _running => _watch.running || _timer.running || _sets.running;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this)..addListener(_refreshRate);
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.removeListener(_refreshRate);
    _tabs.dispose();
    _pulse?.cancel();
    _monotonic.stop();
    _time.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_backgroundAt == null) return;
      _offset += math.max(0, _wall - _backgroundAt!);
      _backgroundAt = null;
      _monotonic.start();
      if (_ready) {
        _tick();
        _refreshRate();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_backgroundAt != null) return;
      _monotonic.stop();
      _backgroundAt = _wall;
      _pulse?.cancel();
    }
  }

  Future<void> _restore() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final raw = _prefs!.getString(_sessionKey);
      final data = raw == null ? null : jsonDecode(raw);
      if (data is Map<String, dynamic>) {
        int read(String key, int min, int max, int fallback) {
          final v = data[key];
          return v is int && v >= min && v <= max ? v : fallback;
        }

        final now = _now;
        final wall = _backgroundAt ?? _wall;
        _limit = read('limit', 1000, _day - 1000, _limit);
        _extra = read('extra', 0, _day - _limit, 0);
        _plan = IntervalPlan(
          rounds: read('rounds', 1, 50, 5),
          work: read('work', 5, 3600, 30),
          rest: read('rest', 0, 1800, 15),
        );
        _watch.restore(data['watch'], now, wall);
        _timer.restore(data['timer'], now, wall);
        _sets.restore(data['sets'], now, wall);
        final laps = data['laps'];
        if (laps is List) {
          for (final end in laps) {
            if (end is int && end <= _watch.elapsed(now)) _laps.add(end);
          }
        }
        _tabs.index = read('tab', 0, 2, 0);
        if (_timer.running && _timer.elapsed(now) < _duration) _schedule();
      }
    } on FormatException {
      // Bad local data must never lock the user out of the clock.
    } catch (_) {
      _canSave = false;
    }
    if (!mounted) return;
    setState(() => _ready = true);
    _tick();
    _refreshRate();
  }

  Future<void> _persist() async {
    if (!_ready || !_canSave || _prefs == null) return;
    final now = _now;
    final wall = _backgroundAt ?? _wall;
    try {
      final ok = await _prefs!.setString(_sessionKey, jsonEncode({
        'watch': _watch.snapshot(now, wall),
        'timer': _timer.snapshot(now, wall),
        'sets': _sets.snapshot(now, wall),
        'laps': _laps.ends,
        'limit': _limit,
        'extra': _extra,
        'rounds': _plan.rounds,
        'work': _plan.work,
        'rest': _plan.rest,
        'tab': _tabs.index,
      }));
      if (!ok && mounted) setState(() => _canSave = false);
    } catch (_) {
      if (mounted) setState(() => _canSave = false);
    }
  }

  // Tần suất này chỉ điều khiển việc vẽ lại. Đổi thẻ không dừng phiên.
  void _refreshRate() {
    _pulse?.cancel();
    if (!_ready || !_running || _backgroundAt != null) return;
    final ms = _watch.running && _tabs.index == 0 ? 32 : 125;
    _pulse = Timer.periodic(Duration(milliseconds: ms), (_) => _tick());
  }

  void _tick() {
    final now = _now;
    var completed = false;
    var vibrate = false;
    if (_timer.running && _timer.elapsed(now) >= _duration) {
      _timer.reset(_duration);
      completed = true;
      _alertFailed = false;
    }
    if (_sets.running) {
      final last = _plan.at(_sets.elapsed(_time.value));
      final phase = _plan.at(_sets.elapsed(now));
      if (phase.done) {
        _sets.reset(_plan.total);
        completed = true;
      } else {
        vibrate = last.round != phase.round || last.resting != phase.resting;
      }
    }
    if (completed || vibrate) HapticFeedback.heavyImpact();
    _time.value = now;
    if (completed) {
      _refreshRate();
      _persist();
      setState(() {});
    }
  }

  Future<void> _schedule() async {
    final revision = ++_alertRevision;
    final deadline = _timer.running
        ? DateTime.now().add(Duration(milliseconds: _duration - _timer.elapsed(_now)))
        : null;
    final ok = await ReminderNotificationService.henGio(_alarmId, deadline);
    if (mounted && revision == _alertRevision) {
      setState(() => _alertFailed = _timer.running && !ok);
    }
  }

  void _change(VoidCallback change, {bool schedule = false}) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _time.value = _now;
      if (schedule) _alertFailed = false;
    });
    _refreshRate();
    _persist();
    if (schedule) _schedule();
  }

  void _toggle(ClockRun run, {int? limit}) {
    final now = _now;
    if (run.running && limit != null && run.elapsed(now) >= limit) {
      _tick();
      return;
    }
    _change(() {
      if (run.running) {
        run.pause(now);
      } else {
        if (limit != null && run.elapsed(now) >= limit) run.reset();
        run.start(now);
      }
    }, schedule: run == _timer);
  }

  Future<void> _reset(ClockRun run) async {
    final hasLaps = run == _watch && _laps.count > 0;
    if (hasLaps || run.running) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Đặt lại đồng hồ?'),
          content: Text(hasLaps
              ? 'Thời gian và toàn bộ ${_laps.count} vòng sẽ bị xóa.'
              : 'Phiên đang chạy sẽ kết thúc.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Đặt lại')),
          ],
        ),
      );
      if (!mounted || accepted != true) return;
    }
    _change(() {
      run.reset();
      if (run == _watch) _laps.clear();
      if (run == _timer) _extra = 0;
    }, schedule: run == _timer);
  }

  Future<void> _export() async {
    final data = _laps.csv();
    final total = _laps.count;
    final render = context.findRenderObject() as RenderBox?;
    final origin = render == null ? null : render.localToGlobal(Offset.zero) & render.size;
    setState(() => _sharing = true);
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/vong_bam_gio_$_wall.csv');
      await file.writeAsString(data, flush: true);
      if (!mounted) return;
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/csv')],
        text: 'Kết quả $total vòng bấm giờ',
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể chia sẻ tệp CSV. Vui lòng thử lại.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: UtilityBar(
        title: 'Đồng hồ',
        bottom: UtilityTabs(
          controller: _tabs,
          labels: const ['Bấm giờ', 'Hẹn giờ', 'Ngắt quãng'],
        ),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: TabBarView(
                controller: _tabs,
                children: [_stopwatch(), _countdown(), _interval()],
              ),
            ),
    );
  }

  Widget _page(String id, List<Widget> children, {int count = 0, IndexedWidgetBuilder? row}) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: CustomScrollView(
          key: PageStorageKey(id),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.list(children: [
                if (!_canSave)
                  const Text('Không thể lưu phiên trên thiết bị. Hãy giữ màn hình này mở.'),
                ...children,
              ]),
            ),
            if (count > 0 && row != null)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(itemCount: count, itemBuilder: row),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _controls(ClockRun run, {int? limit, Widget? leading}) {
    final done = limit != null && run.elapsed(_now) >= limit;
    final label = run.running ? 'Tạm dừng' : done ? 'Lặp lại' : run.active ? 'Tiếp tục' : 'Bắt đầu';
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Row(
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 10)],
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                shape: const StadiumBorder(),
              ),
              onPressed: () => _toggle(run, limit: limit),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(run.running ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 26),
                    const SizedBox(width: 6),
                    Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filledTonal(
            style: _sideStyle(),
            tooltip: 'Đặt lại',
            onPressed: run.active ? () => _reset(run) : null,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
    );
  }

  ButtonStyle _sideStyle() {
    final colors = Theme.of(context).colorScheme;
    return IconButton.styleFrom(
      fixedSize: const Size.square(56),
      backgroundColor: colors.surfaceContainerHighest,
      foregroundColor: colors.onSurface,
    );
  }

  Widget _stopwatch() {
    final colors = Theme.of(context).colorScheme;
    final count = _laps.count;
    var fastest = 0, slowest = 0;
    for (var i = 1; i < count; i++) {
      if (_laps.splitAt(i) < _laps.splitAt(fastest)) fastest = i;
      if (_laps.splitAt(i) > _laps.splitAt(slowest)) slowest = i;
    }
    String clock(int ms) => formatClock(ms, fractions: true);
    return _page('watch', [
      ValueListenableBuilder<int>(
        valueListenable: _time,
        builder: (_, now, child) {
          final ms = _watch.elapsed(now);
          return ClockFace(
            progress: ms % 60000 / 60000,
            label: _watch.running ? 'Đang chạy' : _watch.active ? 'Tạm dừng' : 'Sẵn sàng',
            value: clock(ms),
            detail: 'Vòng ${count + 1}  ·  ${clock(ms - _laps.last)}',
            icon: Icons.timer_outlined,
          );
        },
      ),
      _controls(
        _watch,
        leading: IconButton.filledTonal(
          style: _sideStyle(),
          tooltip: 'Ghi vòng',
          onPressed: _watch.running ? () => _change(() => _laps.add(_watch.elapsed(_now))) : null,
          icon: const Icon(Icons.flag_outlined),
        ),
      ),
      if (count == 0)
        UtilityPanel(
          child: Row(
            children: [
              Icon(Icons.flag_outlined, color: colors.primary),
              const SizedBox(width: 14),
              const Expanded(child: Text('Nhấn biểu tượng cờ khi đang bấm giờ để lưu từng vòng.')),
            ],
          ),
        )
      else ...[
        UtilityPanel(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _stat('Nhanh nhất', clock(_laps.splitAt(fastest))),
              _stat('Trung bình', clock((_laps.last / count).round())),
              _stat('Chậm nhất', clock(_laps.splitAt(slowest))),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text('$count vòng', style: Theme.of(context).textTheme.titleMedium)),
            Flexible(
              child: TextButton(
                onPressed: _sharing ? null : _export,
                child: const Text('Xuất CSV'),
              ),
            ),
          ],
        ),
      ],
    ], count: count, row: (context, reverseIndex) {
      final i = count - reverseIndex - 1;
      final split = _laps.splitAt(i);
      final end = _laps.totalAt(i);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: UtilityPanel(
          padding: const EdgeInsets.fromLTRB(14, 8, 0, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Vòng ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        Flexible(child: FittedBox(child: Text(clock(split), style: const TextStyle(fontWeight: FontWeight.w700)))),
                      ],
                    ),
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      borderRadius: BorderRadius.circular(4),
                      value: split / _laps.splitAt(slowest),
                      color: i == fastest && slowest != fastest ? const Color(0xff0baa88) : colors.primary,
                      backgroundColor: colors.surfaceContainerHighest,
                    ),
                    const SizedBox(height: 4),
                    Text('Tổng ${clock(end)}', style: TextStyle(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Xóa vòng ${i + 1}',
                icon: const Icon(Icons.close_rounded, size: 19),
                onPressed: () {
                  if (i < _laps.count && _laps.totalAt(i) == end) {
                    _change(() => _laps.remove(i));
                  }
                },
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _stat(String title, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: Theme.of(context).textTheme.bodySmall)),
          const SizedBox(height: 5),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        ],
      ),
    ),
  );

  Widget _countdown() {
    final done = _timer.elapsed(_now) >= _duration;
    return _page('countdown', [
      ValueListenableBuilder<int>(
        valueListenable: _time,
        builder: (_, now, child) {
          final left = math.max(0, _duration - _timer.elapsed(now));
          final deadline = DateTime.now().add(Duration(milliseconds: left));
          final hour = deadline.hour.toString().padLeft(2, '0');
          final minute = deadline.minute.toString().padLeft(2, '0');
          return ClockFace(
            progress: 1 - left / _duration,
            label: done ? 'Hết giờ' : _timer.running ? 'Đang đếm' : _timer.active ? 'Tạm dừng' : 'Thời lượng',
            value: formatClock(left),
            detail: _timer.running
                ? 'Kết thúc lúc $hour:$minute'
                : _timer.active ? 'Tổng ${formatClock(_duration)}' : left >= 3600000 ? 'Giờ · Phút · Giây' : 'Phút · Giây',
            icon: done ? Icons.check_circle_outline_rounded : Icons.notifications_none_rounded,
            success: done,
          );
        },
      ),
      _controls(_timer, limit: _duration),
      if (_alertFailed)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text('Chưa đặt được thông báo nền. Hãy giữ đồng hồ mở hoặc kiểm tra quyền thông báo và báo thức.'),
        ),
      if (!_timer.active || done)
        UtilityPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Chọn nhanh', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 2,
                children: [
                  for (final minutes in [1, 3, 5, 10, 15, 30])
                    ChoiceChip(
                      label: Text('$minutes phút'),
                      selected: _duration == minutes * 60000,
                      showCheckmark: false,
                      onSelected: (_) => _chooseLimit(minutes * 60000),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _customTime,
                child: const Text('Tùy chỉnh thời gian', textAlign: TextAlign.center),
              ),
            ],
          ),
        )
      else
        Center(
          child: OutlinedButton(
            onPressed: _duration > _day - 60000 ? null : () {
              if (_timer.elapsed(_now) >= _duration) {
                _tick();
                return;
              }
              _change(() => _extra += 60000, schedule: _timer.running);
            },
            child: const Text('+ 1 phút'),
          ),
        ),
    ]);
  }

  void _chooseLimit(int duration) {
    _change(() {
      _timer.reset();
      _extra = 0;
      _limit = duration;
    });
  }

  Future<void> _customTime() async {
    final duration = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _DurationSheet(math.min(_day - 1000, _duration)),
    );
    if (duration != null && mounted) _chooseLimit(duration);
  }

  void _configure(IntervalPlan plan) {
    _change(() {
      _sets.reset();
      _plan = plan;
    });
  }

  Widget _interval() {
    final done = _sets.elapsed(_now) >= _plan.total;
    final theme = Theme.of(context);
    return _page('interval', [
      ValueListenableBuilder<int>(
        valueListenable: _time,
        builder: (_, now, child) {
          final elapsed = _sets.elapsed(now);
          final phase = _plan.at(elapsed);
          final idle = !_sets.active;
          return ClockFace(
            progress: idle ? 0 : 1 - phase.left / phase.length,
            label: done ? 'Hoàn tất' : idle ? 'Tổng thời gian'
                : phase.resting ? 'Nghỉ' : 'Làm việc',
            value: formatClock(idle ? _plan.total : phase.left),
            detail: idle || done
                ? '${_plan.rounds} hiệp  ·  ${formatClock(_plan.work * 1000)} / hiệp'
                : '${_sets.running ? "" : "Tạm dừng  ·  "}Hiệp ${phase.round} / ${_plan.rounds}',
            icon: done ? Icons.check_circle_outline_rounded
                : phase.resting ? Icons.spa_outlined : Icons.bolt_rounded,
            success: done || phase.resting,
          );
        },
      ),
      _controls(_sets, limit: _plan.total),
      if (!_sets.active || done)
        UtilityPanel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Chương trình', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final item in const [
                    ('Nhanh', IntervalPlan()),
                    ('Tabata', IntervalPlan(rounds: 8, work: 20, rest: 10)),
                    ('Tập trung', IntervalPlan(rounds: 4, work: 1500, rest: 300)),
                  ])
                    ChoiceChip(
                      label: Text(item.$1),
                      showCheckmark: false,
                      selected: _plan.rounds == item.$2.rounds &&
                          _plan.work == item.$2.work && _plan.rest == item.$2.rest,
                      onSelected: (_) => _configure(item.$2),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _stepper('Số hiệp', _plan.rounds, 1, 50, 1, (v) {
                _configure(IntervalPlan(rounds: v, work: _plan.work, rest: _plan.rest));
              }),
              const Divider(),
              _stepper('Làm việc', _plan.work, 5, 3600, 5, (v) {
                _configure(IntervalPlan(rounds: _plan.rounds, work: v, rest: _plan.rest));
              }),
              const Divider(),
              _stepper('Nghỉ', _plan.rest, 0, 1800, 5, (v) {
                _configure(IntervalPlan(rounds: _plan.rounds, work: _plan.work, rest: v));
              }),
              const SizedBox(height: 8),
              Text(
                'Không tính thời gian nghỉ sau hiệp cuối.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        )
      else
        UtilityPanel(
          child: ValueListenableBuilder<int>(
            valueListenable: _time,
            builder: (_, now, child) {
              final elapsed = _sets.elapsed(now);
              final phase = _plan.at(elapsed);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Còn lại ${formatClock(_plan.total - elapsed)}',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (elapsed / _plan.total).clamp(0.0, 1.0).toDouble(),
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 12),
                  Text(phase.round == _plan.rounds ? 'Hiệp cuối cùng'
                      : phase.resting || _plan.rest == 0
                          ? 'Tiếp theo · Làm việc ${formatClock(_plan.work * 1000)}'
                          : 'Tiếp theo · Nghỉ ${formatClock(_plan.rest * 1000)}'),
                ],
              );
            },
          ),
        ),
    ]);
  }

  Widget _stepper(String title, int value, int min, int max, int step, ValueChanged<int> set) {
    final decrement = step == 1 ? 1 : value > 600 ? 60 : 5;
    final increment = step == 1 ? 1 : value >= 600 ? 60 : 5;
    return Row(
      children: [
        Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
        IconButton(
          tooltip: 'Giảm $title',
          onPressed: value <= min ? null : () => set(math.max(min, value - decrement)),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 68,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                step == 1 ? '$value' : formatClock(value * 1000),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Tăng $title',
          onPressed: value >= max ? null : () => set(math.min(max, value + increment)),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

class _DurationSheet extends StatefulWidget {
  final int milliseconds;
  const _DurationSheet(this.milliseconds);

  @override
  State<_DurationSheet> createState() => _DurationSheetState();
}

class _DurationSheetState extends State<_DurationSheet> {
  late final List<TextEditingController> _parts;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = Duration(milliseconds: widget.milliseconds);
    _parts = [
      for (final v in [d.inHours, d.inMinutes % 60, d.inSeconds % 60])
        TextEditingController(text: v.toString().padLeft(2, '0')),
    ];
  }

  @override
  void dispose() {
    for (final c in _parts) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final parts = _parts.map((c) => int.tryParse(c.text) ?? 0).toList();
    if (parts[0] > 23 || parts[1] > 59 || parts[2] > 59) {
      setState(() => _error = 'Giờ từ 0 đến 23, phút và giây từ 0 đến 59.');
      return;
    }
    final ms = Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]).inMilliseconds;
    if (ms == 0) {
      setState(() => _error = 'Vui lòng chọn ít nhất 1 giây.');
      return;
    }
    Navigator.pop(context, ms);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Thời gian đếm ngược', style: theme.textTheme.titleLarge),
            const SizedBox(height: 20),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _parts[i],
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                      textInputAction: i == 2 ? TextInputAction.done : TextInputAction.next,
                      onSubmitted: i == 2 ? (_) => _submit() : null,
                      onTap: () {
                        _parts[i].selection = TextSelection(baseOffset: 0, extentOffset: _parts[i].text.length);
                      },
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        labelText: const ['Giờ', 'Phút', 'Giây'][i],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _submit, child: const Text('Áp dụng')),
          ],
        ),
      ),
    );
  }
}
