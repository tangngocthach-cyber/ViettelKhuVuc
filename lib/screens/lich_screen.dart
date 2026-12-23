import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../appearance.dart';
import '../models/ghi_chu_tu_do.dart';
import '../services/ghi_chu_tu_do_service.dart';
import '../utils/am_lich.dart';
import '../utils/lich_viet.dart';
import '../utils/ngay_le.dart';
import '../widgets/utility_kit.dart';
import 'ghi_chu_tu_do_editor.dart';

class LichScreen extends StatefulWidget {
  const LichScreen({super.key, this.initialDay, this.loadNotes});
  final DateTime? initialDay;
  final Future<List<GhiChuTuDo>> Function()? loadNotes;

  @override
  State<LichScreen> createState() => _LichScreenState();
}

class _DateInfo {
  _DateInfo(this.date) {
    lunar = AmLich.duongSangAm(date.day, date.month, date.year);
    events = LichViet.ngayLe(date, lunar);
  }
  final DateTime date;
  late final List<int> lunar;
  late final List<NgayLe> events;
  String get key => GhiChuTuDo.ngay(date);
  String get lunarText => '${lunar[0]}/${lunar[1]}${lunar[3] == 1 ? " nhuận" : ""}';
}

class _LichScreenState extends State<LichScreen> with WidgetsBindingObserver {
  late DateTime _today, _selected;
  late List<_DateInfo> _days;
  Map<String, List<GhiChuTuDo>> _notes = {};
  bool _error = false;
  Timer? _midnight;
  final _scroll = ScrollController();
  final _detail = GlobalKey();
  static const _names = ['Chủ nhật', 'Thứ hai', 'Thứ ba', 'Thứ tư', 'Thứ năm', 'Thứ sáu', 'Thứ bảy'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _today = LichViet.homNay();
    final d = widget.initialDay ?? _today;
    _selected = DateTime.utc(d.year, d.month, d.day);
    _month();
    _rollover();
    _readNotes();
  }

  void _rollover() {
    _midnight?.cancel();
    final now = DateTime.now().toUtc();
    final today = LichViet.homNay(now);
    if (today != _today) {
      final follow = _selected == _today;
      _today = today;
      if (follow) _select(today); else setState(() {});
    }
    _midnight = Timer(today.add(const Duration(hours: 17)).difference(now), _rollover);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _rollover();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _readNotes() async {
    try {
      final notes = await (widget.loadNotes ?? GhiChuTuDoService.layDanhSach)();
      if (!mounted) return;
      final indexed = <String, List<GhiChuTuDo>>{};
      for (final n in notes) {
        if (!n.daXoa && n.ngayLich != null) (indexed[n.ngayLich!] ??= []).add(n);
      }
      setState(() { _notes = indexed; _error = false; });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _write([GhiChuTuDo? note]) async {
    await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => GhiChuTuDoChiTietScreen(ghiChu: note, day: _selected),
    ));
    if (mounted) await _readNotes();
  }

  void _month() {
    final y = _selected.year, m = _selected.month;
    _days = List.generate(DateTime.utc(y, m + 1, 0).day,
        (i) => _DateInfo(DateTime.utc(y, m, i + 1)));
  }

  void _select(DateTime d) {
    if (d.year < 1900 || d.year > 2100) return;
    setState(() {
      final refresh = d.year != _selected.year || d.month != _selected.month;
      _selected = d;
      if (refresh) _month();
    });
  }

  void _showDay(DateTime date, {bool details = false}) {
    _select(date);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final anchor = _detail.currentContext;
      final duration = MediaQuery.disableAnimationsOf(context)
          ? Duration.zero : const Duration(milliseconds: 230);
      if (details && anchor != null) {
        Scrollable.ensureVisible(anchor, alignment: .65, duration: duration, curve: Curves.easeOut);
      } else if (duration == Duration.zero) {
        _scroll.jumpTo(0);
      } else {
        _scroll.animateTo(0, duration: duration, curve: Curves.easeOut);
      }
    });
  }

  void _move(int count) {
    final y = _selected.year, m = _selected.month + count;
    _select(DateTime.utc(y, m, math.min(_selected.day, DateTime.utc(y, m + 1, 0).day)));
  }

  Future<void> _jump() async {
    final day = await showDialog<DateTime>(
      context: context, builder: (_) => _DateSearch(day: _days[_selected.day - 1]),
    );
    if (mounted && day != null) _showDay(day);
  }

  @override
  Widget build(BuildContext context) {
    final info = _days[_selected.day - 1];
    final notes = _notes[info.key] ?? [];
    final events = _days.where((d) => d.events.isNotEmpty || _notes.containsKey(d.key));
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: UtilityBar(title: 'Lịch Âm – Dương', actions: [
        IconButton(tooltip: 'Đổi ngày âm và dương', onPressed: _jump, icon: const Icon(Icons.find_replace_rounded)),
        IconButton(tooltip: 'Hôm nay', onPressed: () => _showDay(_today), icon: const Icon(Icons.today_rounded)),
      ]),
      body: SafeArea(top: false, child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          controller: _scroll, padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _banner(info),
          const SizedBox(height: 12),
          GestureDetector(
            onHorizontalDragEnd: (d) {
              final speed = d.primaryVelocity ?? 0;
              if (speed.abs() > 90) _move(speed < 0 ? 1 : -1);
            },
            child: _grid(),
          ),
          const SizedBox(height: 12),
          UtilityPanel(key: _detail, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Ngày ${_selected.day}/${_selected.month}',
                  style: Theme.of(context).textTheme.titleMedium)),
              if (!_error) IconButton.filled(onPressed: _write,
                  tooltip: 'Thêm ghi chú cho ngày này', icon: const Icon(Icons.note_add_outlined)),
            ]),
            for (final e in info.events)
              _line(Icons.celebration_outlined, e.ten, c.tertiary),
            if (_error) TextButton(onPressed: _readNotes, child: const Text('Không đọc được ghi chú. Thử lại')),
            if (notes.isEmpty && info.events.isEmpty && !_error)
              Text('Chưa có ghi chú cho ngày này.', style: TextStyle(color: c.onSurfaceVariant)),
            for (final n in notes)
              InkWell(onTap: () => _write(n), child: _line(
                n.ghim ? Icons.push_pin_outlined : Icons.notes_rounded, n.tieuDeHienThi, c.primary)),
          ])),
          if (events.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text('Trong tháng ${_selected.month}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            UtilityPanel(padding: EdgeInsets.zero, child: Column(children: [
              for (final d in events) ListTile(
                onTap: () => _showDay(d.date, details: true),
                leading: Text('${d.date.day}/${d.date.month}', style: TextStyle(
                    color: c.primary, fontSize: 16, fontWeight: FontWeight.w800)),
                title: Text([
                  ...d.events.map((e) => e.ten),
                  if (_notes.containsKey(d.key)) '${_notes[d.key]!.length} ghi chú',
                ].join(' · ')),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ])),
          ],
        ])),
      ))),
    );
  }

  Widget _line(IconData icon, String title, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(children: [
      Icon(icon, color: color, size: 21), const SizedBox(width: 10),
      Expanded(child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis)),
    ]),
  );

  Widget _banner(_DateInfo info) {
    final a = Appearance.of(context);
    final diff = _selected.difference(_today).inDays;
    final when = diff == 0 ? 'Hôm nay' : diff < 0 ? '${-diff} ngày trước' : 'Còn $diff ngày';
    return ClipRRect(
      borderRadius: BorderRadius.circular(a.radius + 4),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.bottomLeft, end: Alignment.topRight,
          colors: [const Color(0xff101a34), a.colors.first, a.colors[1]],
        )),
        child: CustomPaint(
          painter: _MoonHills(a.glow),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: FractionallySizedBox(
              widthFactor: .79, alignment: Alignment.centerLeft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_names[_selected.weekday % 7]}  ·  $when',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white)),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, child: Text(
                  '${_selected.day.toString().padLeft(2, '0')}/${_selected.month.toString().padLeft(2, '0')}/${_selected.year}',
                  style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800,
                      letterSpacing: -1, fontFeatures: [FontFeature.tabularFigures()]),
                )),
                const SizedBox(height: 6),
                Text('Âm lịch ${info.lunarText}  ·  ${AmLich.namCanChi(info.lunar[2])}',
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _grid() {
    final c = Theme.of(context).colorScheme;
    final offset = _days.first.date.weekday % 7;
    final count = ((_days.length + offset) / 7).ceil();
    return UtilityPanel(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
      child: Column(children: [
        Row(children: [
          IconButton(tooltip: 'Tháng trước',
            onPressed: _selected.year == 1900 && _selected.month == 1 ? null : () => _move(-1),
            icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: TextButton(
            onPressed: _jump, child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Tháng ${_selected.month} · ${_selected.year}',
                  style: TextStyle(color: c.onSurface, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(width: 3), const Icon(Icons.expand_more_rounded, size: 18),
            ])),
          )),
          IconButton(tooltip: 'Tháng sau',
            onPressed: _selected.year == 2100 && _selected.month == 12 ? null : () => _move(1),
            icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        const Divider(),
        Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(children: [
          for (final label in ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'])
            Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label,
                style: TextStyle(color: label == 'CN' ? c.primary : c.onSurfaceVariant, fontWeight: FontWeight.w700))))),
        ])),
        for (var row = 0; row < count; row++) Row(children: [
          for (var col = 0; col < 7; col++) Expanded(child: _cell(row * 7 + col - offset)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 4, children: [
          for (final (color, name) in [(c.tertiary, 'Ngày lễ'), (c.primary, 'Ghi chú')])
            Row(mainAxisSize: MainAxisSize.min, children: [
              _dot(color), const SizedBox(width: 5),
              Text(name, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            ]),
        ]),
      ]),
    );
  }

  Widget _dot(Color color) => Container(width: 5, height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(shape: BoxShape.circle, color: color));

  Widget _cell(int index) {
    if (index < 0 || index >= _days.length) return const SizedBox.shrink();
    final info = _days[index];
    final c = Theme.of(context).colorScheme;
    final chosen = info.date == _selected, today = info.date == _today;
    final solar = info.date.day;
    final lunar = info.lunar[0];
    final holiday = info.events.isNotEmpty;
    final attached = _notes.containsKey(info.key);
    final label = '${today ? "Hôm nay, " : ""}$solar/${info.date.month}, âm lịch ${info.lunarText}'
        '${holiday ? ", ${info.events.map((e) => e.ten).join(", ")}" : ""}${attached ? ", có ghi chú" : ""}';
    return Semantics(
      selected: chosen, button: true, label: label,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Material(
          color: chosen ? c.primary : holiday ? c.tertiary.withValues(alpha: .07) : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13),
              side: today && !chosen ? BorderSide(color: c.primary, width: 1.5) : BorderSide.none),
          child: InkWell(
            key: ValueKey('day-${info.key}'), onTap: () => _showDay(info.date, details: true),
            borderRadius: BorderRadius.circular(13),
            child: ExcludeSemantics(child: Padding(
              padding: const EdgeInsets.fromLTRB(1, 5, 1, 4),
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text('$solar', style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, height: 1.25,
                  color: chosen ? c.onPrimary : info.date.weekday == 7 ? c.primary : c.onSurface,
                ))),
                FittedBox(fit: BoxFit.scaleDown, child: Text(lunar == 1 ? '1/${info.lunar[1]}' : '$lunar',
                    style: TextStyle(fontSize: 11.5, height: 1.35, fontWeight: FontWeight.w500,
                      color: chosen ? c.onPrimary : lunar == 1 ? c.primary : c.onSurfaceVariant))),
                const SizedBox(height: 2),
                SizedBox(height: 5, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (holiday) _dot(chosen ? c.onPrimary : c.tertiary),
                  if (attached) _dot(chosen ? c.onPrimary : c.primary),
                ])),
              ]),
            )),
          ),
        ),
      ),
    );
  }
}

class _MoonHills extends CustomPainter {
  const _MoonHills(this.glow);
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final center = Offset(w * .84, h * .38);
    final radius = math.min(w * .074, h * .22);
    final paint = Paint()..color = glow;
    for (final scale in [1.9, 1.48, 1.22]) {
      canvas.drawCircle(center, radius * scale, Paint()..color = glow.withValues(alpha: .07));
    }
    canvas.drawCircle(center, radius, paint..color = Color.lerp(glow, Colors.white, .38)!);
    for (var i = 0; i < 3; i++) {
      final y = h * (.54 + .13 * i);
      final path = Path()..moveTo(w * .35, h)
        ..cubicTo(w * .57, y, w * .65, h, w * .75, y + 8)
        ..quadraticBezierTo(w * .81, y - 12, w * .9, y + 2)
        ..lineTo(w, y - 18 + i * 3)..lineTo(w, h)..close();
      canvas.drawPath(path, paint..color = i == 0 ? glow.withValues(alpha: .32)
          : i == 1 ? const Color(0x885d375e) : const Color(0x99121b38));
    }
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(Offset(w * (.56 + .041 * i), 9 + (i * 19 % 41).toDouble()),
          i.isOdd ? 1.2 : .7, paint..color = Colors.white54);
    }
  }

  @override
  bool shouldRepaint(_MoonHills oldDelegate) => oldDelegate.glow != glow;
}

class _DateSearch extends StatefulWidget {
  const _DateSearch({required this.day});
  final _DateInfo day;
  @override
  State<_DateSearch> createState() => _DateSearchState();
}

class _DateSearchState extends State<_DateSearch> {
  final _numbers = List.generate(3, (_) => TextEditingController());
  bool _am = false, _leap = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fill(false);
  }

  void _fill(bool am) {
    final d = widget.day.date;
    final values = am ? widget.day.lunar : [d.day, d.month, d.year];
    for (var i = 0; i < 3; i++) {
      _numbers[i].text = values[i].toString();
    }
    _am = am;
    _leap = am && values[3] == 1;
    _error = null;
  }

  @override
  void dispose() {
    for (final n in _numbers) { n.dispose(); }
    super.dispose();
  }

  void _go() {
    final parts = _numbers.map((n) => int.tryParse(n.text) ?? 0).toList();
    final result = LichViet.tim(parts[0], parts[1], parts[2], am: _am, nhuan: _leap);
    if (result == null) {
      setState(() => _error = 'Ngày không tồn tại hoặc nằm ngoài lịch dương 1900–2100.');
    } else {
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true, insetPadding: const EdgeInsets.all(12),
    title: const Text('Tra cứu ngày'),
    content: SizedBox(width: 330, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: 8, children: [
        for (final useMoon in [false, true])
          ChoiceChip(selected: _am == useMoon, label: Text(useMoon ? 'Âm lịch' : 'Dương lịch'),
              onSelected: (_) => setState(() => _fill(useMoon))),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        for (var i = 0; i < 3; i++) Expanded(
          flex: i == 2 ? 4 : 3,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: TextField(
            controller: _numbers[i],
            keyboardType: TextInputType.number,
            textInputAction: i == 2 ? TextInputAction.done : TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(i == 2 ? 4 : 2)],
            onSubmitted: i == 2 ? (_) => _go() : null,
            onTap: () => _numbers[i].selection = TextSelection(baseOffset: 0, extentOffset: _numbers[i].text.length),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              labelText: ['Ngày', 'Tháng', 'Năm'][i], border: const OutlineInputBorder(),
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
            ),
          )),
        ),
      ]),
      if (_am) CheckboxListTile(
        value: _leap, contentPadding: EdgeInsets.zero, title: const Text('Tháng nhuận'),
        onChanged: (value) => setState(() => _leap = value ?? false),
      ),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
      FilledButton(onPressed: _go, child: const Text('Xem ngày')),
    ],
  );
}
