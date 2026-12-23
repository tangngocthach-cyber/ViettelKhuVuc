import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../appearance.dart';
import '../utils/bieu_thuc_toan.dart';
import '../utils/chuyen_doi.dart';
import '../widgets/utility_kit.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _calculatorFocus = FocusNode(debugLabel: 'Calculator keypad');

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(_onTab);
  }

  void _onTab() {
    if (_tabs.index == 0) {
      _calculatorFocus.requestFocus();
    } else if (_calculatorFocus.hasFocus) {
      _calculatorFocus.unfocus();
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _calculatorFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: UtilityBar(
        title: 'Máy tính',
        bottom: UtilityTabs(
          controller: _tabs,
          labels: const ['Máy tính', 'Chuyển đổi'],
        ),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
          controller: _tabs,
          children: [_Calculator(_calculatorFocus), const _Converter()],
        ),
      ),
    );
  }
}

Future<void> _copy(BuildContext context, String value) async {
  var message = 'Đã sao chép kết quả';
  try {
    await Clipboard.setData(ClipboardData(text: value));
  } catch (_) {
    message = 'Không thể sao chép trên thiết bị này.';
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 2),
    ));
}

/// A shared display surface keeps the result and copy action easy to locate.
class _Display extends StatelessWidget {
  const _Display({required this.child, this.minHeight = 0});
  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    const base = Color(0xff111b32);
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.fromLTRB(15, 7, 15, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [base, Color.lerp(base, a.primary, .39)!],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: IconTheme(
        data: const IconThemeData(color: Colors.white, size: 21),
        child: child,
      ),
    );
  }
}

class _Calculator extends StatefulWidget {
  const _Calculator(this.focus);
  final FocusNode focus;

  @override
  State<_Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends State<_Calculator>
    with AutomaticKeepAliveClientMixin {
  final _pad = CalculatorPad();
  bool _scientific = false;

  @override
  bool get wantKeepAlive => true;

  void _press(String key) {
    setState(() => _pad.press(key));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final symbol = event.character;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      _press('=');
    } else if (key == LogicalKeyboardKey.backspace) {
      _press('⌫');
    } else if (key == LogicalKeyboardKey.delete || key == LogicalKeyboardKey.escape) {
      _press('AC');
    } else if (symbol != null && RegExp(r'^[0-9+*/^%().,=\-]$').hasMatch(symbol)) {
      _press(const {'*': '×', '/': '÷', ',': '.'}[symbol] ?? symbol);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Future<void> _openHistory() async {
    final item = await showModalBottomSheet<Calculation>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .68),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            children: [
              Row(children: [
                Expanded(child: Text(
                  'Lịch sử tính toán',
                  style: Theme.of(sheet).textTheme.titleLarge,
                )),
                if (_pad.history.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      _pad.history.clear();
                      Navigator.pop(sheet);
                    },
                    child: const Text('Xóa hết'),
                  ),
              ]),
              if (_pad.history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('Bấm dấu bằng để lưu phép tính trong phiên này.'),
                ),
              for (final row in _pad.history)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(row.formula, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text('= ${row.value}', style: Theme.of(sheet).textTheme.titleMedium),
                  trailing: const Icon(Icons.north_west_rounded),
                  onTap: () => Navigator.pop(sheet, row),
                ),
            ],
          ),
        ),
      ),
    );
    if (item != null && mounted) setState(() => _pad.recall(item));
  }

  Widget _screen(double minHeight) {
    final compact = minHeight < 152;
    final glow = Appearance.of(context).glow;
    final expression = _pad.expression;
    final preview = _pad.result;
    final main = preview ?? (expression.isEmpty ? '0' : expression);
    final formula = _pad.lastFormula ?? (main != expression ? expression : '');
    return _Display(
      minHeight: minHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            IconButton(
              tooltip: 'Lịch sử',
              color: Colors.white,
              icon: const Icon(Icons.history_rounded),
              onPressed: _openHistory,
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('calc-science'),
                  style: TextButton.styleFrom(
                    backgroundColor: _scientific ? glow : Colors.white12,
                    foregroundColor: _scientific ? const Color(0xff141b2a) : Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => setState(() => _scientific = !_scientific),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_scientific ? 'Khoa học  •  Độ' : 'Khoa học'),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Sao chép kết quả',
              color: Colors.white,
              disabledColor: Colors.white38,
              icon: const Icon(Icons.copy_rounded),
              onPressed: preview == null ? null : () => _copy(context, preview),
            ),
          ]),
          if (_pad.error != null)
            Semantics(
              liveRegion: true,
              child: Text(_pad.error!, style: const TextStyle(color: Color(0xffffc7cf))),
            )
          else
            _numberLine(formula, compact ? 15 : 18, glow),
          _numberLine(main, main.length > 11 ? 32 : compact ? 36 : 46, Colors.white, result: true),
        ],
      ),
    );
  }

  Widget _numberLine(String text, double size, Color color, {bool result = false}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Text(
        text,
        key: result ? const Key('calc-result') : null,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
          height: 1.15,
          fontSize: size,
          fontWeight: result ? FontWeight.w600 : FontWeight.w400,
          letterSpacing: result ? -1 : 0,
        ),
      ),
    );
  }

  Widget _key(String key, {required bool science, required bool utility, required bool compact}) {
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.primary;
    final op = const ['÷', '×', '-', '+'].contains(key);
    final equals = key == '=';
    final fill = equals
        ? accent
        : op
            ? Color.alphaBlend(accent.withValues(alpha: .12), scheme.surface)
            : utility || science ? scheme.surfaceContainerHighest : scheme.surface;
    final ink = equals ? scheme.onPrimary : op || key == 'AC' ? accent : scheme.onSurface;
    const labels = {
      '⌫': 'Xóa một ký tự', 'AC': 'Xóa tất cả', '÷': 'Chia', '×': 'Nhân',
      '-': 'Trừ', '+': 'Cộng', '=': 'Bằng', '.': 'Dấu thập phân',
      '^': 'Lũy thừa', '√': 'Căn bậc hai', '%': 'Phần trăm',
    };
    return Expanded(
      flex: key == '0' ? 2 : 1,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 4, vertical: compact ? 2 : 4),
        child: Material(
          color: fill,
          elevation: equals ? 3 : 0,
          shadowColor: accent.withValues(alpha: .32),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(science ? 14 : 19),
            side: BorderSide(color: equals || op ? Colors.transparent : scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Semantics(
            button: true,
            label: labels[key] ?? key,
            child: InkWell(
              key: ValueKey('calc-key-$key'),
              onTap: () => _press(key),
              onLongPress: key == '⌫' ? () => _press('AC') : null,
              child: ExcludeSemantics(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: key == '⌫'
                          ? Icon(Icons.backspace_outlined, color: ink, size: 22)
                          : Text(
                              key == '-' ? '−' : key,
                              style: TextStyle(
                                color: ink,
                                fontSize: science ? 17 : key == 'AC' ? 20 : 27,
                                fontWeight: op || equals ? FontWeight.w700 : FontWeight.w500,
                                height: 1.12,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keyboard(double height) {
    const standard = [
      ['AC', '⌫', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
      ['0', '.', '='],
    ];
    const science = [
      ['sin', 'cos', 'tan', '(', ')'],
      ['log', 'ln', '√', '^', 'π'],
    ];
    return Column(children: [
      for (final row in [if (_scientific) ...science, ...standard])
        SizedBox(
          height: science.contains(row) ? 56 : height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final key in row)
              _key(
                key,
                science: science.contains(row),
                utility: row == standard.first,
                compact: height < 56,
              ),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Focus(
      autofocus: true,
      focusNode: widget.focus,
      onKeyEvent: _onKey,
      child: LayoutBuilder(builder: (context, bounds) {
        final wide = bounds.maxWidth >= 670 && bounds.maxHeight < 520;
        final available = bounds.maxHeight - 24;
        final keypadRoom = available - (_scientific ? 112 : 0);
        final screenHeight = wide ? available.clamp(152, 340).toDouble()
            : (keypadRoom * .29).clamp(130, 216).toDouble();
        final rowHeight = ((keypadRoom - (wide ? 0 : screenHeight + 12)) / 5)
            .clamp(52, 94).toDouble();
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 940 : 530),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        flex: 4,
                        child: SingleChildScrollView(child: _screen(screenHeight)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 5,
                        child: SingleChildScrollView(child: _keyboard(rowHeight)),
                      ),
                    ])
                  : SingleChildScrollView(
                      child: Column(children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                          child: _screen(screenHeight),
                        ),
                        _keyboard(rowHeight),
                      ]),
                    ),
            ),
          ),
        );
      }),
    );
  }
}

class _Converter extends StatefulWidget {
  const _Converter();

  @override
  State<_Converter> createState() => _ConverterState();
}

class _ConverterState extends State<_Converter>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int _mode = 0;
  UnitGroup _group = unitGroups.first;
  String _fromUnit = unitGroups.first.factors.keys.first;
  String _toUnit = unitGroups.first.factors.keys.elementAt(1);
  String _fromMoney = 'USD', _toMoney = 'VND';
  bool _inclusive = false;
  final _units = TextEditingController(text: '1');
  final _amount = TextEditingController(text: '1');
  final _rates = {
    for (final entry in sampleRates.entries)
      entry.key: TextEditingController(text: entry.value),
  };
  final _price = TextEditingController();
  final _rebate = TextEditingController(text: '0');
  final _tax = TextEditingController(text: '10');
  final _dong = NumberFormat.decimalPattern('vi_VN');

  @override
  void dispose() {
    for (final controller in [_units, _amount, ..._rates.values, _price, _rebate, _tax]) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _modes() {
    final scheme = Theme.of(context).colorScheme;
    const labels = ['Đơn vị', 'Tiền tệ', 'VAT'];
    return Row(children: [
      for (var i = 0; i < labels.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Semantics(
              selected: i == _mode,
              child: TextButton(
                key: ValueKey('conversion-$i'),
                style: TextButton.styleFrom(
                  foregroundColor: i == _mode ? scheme.onPrimary : scheme.onSurfaceVariant,
                  backgroundColor: i == _mode ? scheme.primary : scheme.surfaceContainerHighest,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  setState(() => _mode = i);
                },
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(labels[i])),
              ),
            ),
          ),
        ),
    ]);
  }

  InputDecoration _decoration(String label, {String? error, String? hint}) {
    return InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
      helperText: hint,
      helperMaxLines: 3,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(15),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? error,
    String? hint,
    bool signed = false,
  }) {
    return TextField(
      key: ObjectKey(controller),
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: true, signed: signed),
      inputFormatters: [LengthLimitingTextInputFormatter(28)],
      style: Theme.of(context).textTheme.titleMedium,
      decoration: _decoration(label, error: error, hint: hint),
      onChanged: (_) => setState(() {}),
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
    );
  }

  Widget _pick(
    String label,
    Iterable<String> options,
    String selected,
    ValueChanged<String> changed,
  ) {
    return InputDecorator(
      decoration: _decoration(label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected,
          isExpanded: true,
          isDense: true,
          itemHeight: null,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          style: Theme.of(context).textTheme.titleMedium,
          onChanged: (value) {
            if (value != null) setState(() => changed(value));
          },
          items: [
            for (final item in options)
              DropdownMenuItem(
                value: item,
                child: Text(item, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
          ],
          selectedItemBuilder: (_) => [
            for (final item in options)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pair({
    required Iterable<String> options,
    required String from,
    required String to,
    required void Function(String, String) onChanged,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final left = _pick('Từ', options, from, (value) => onChanged(value, to));
    final right = _pick('Đến', options, to, (value) => onChanged(from, value));
    return LayoutBuilder(builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 17;
      final vertical = largeText || constraints.maxWidth < (_mode == 0 ? 440 : 284);
      final swap = IconButton(
        tooltip: 'Đảo chiều',
        color: scheme.primary,
        icon: Icon(vertical ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded),
        onPressed: () {
          FocusScope.of(context).unfocus();
          setState(() => onChanged(to, from));
        },
      );
      if (vertical) {
        return Column(children: [left, swap, right]);
      }
      return Row(children: [Expanded(child: left), swap, Expanded(child: right)]);
    });
  }

  Widget _answer(
    String label,
    String? value, {
    String? detail,
    String? copyText,
  }) {
    return _Display(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: Appearance.of(context).glow,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Sao chép kết quả',
              icon: const Icon(Icons.copy_rounded),
              color: Colors.white,
              disabledColor: Colors.white38,
              onPressed: value == null ? null : () => _copy(context, copyText ?? value),
            ),
          ]),
          Text(
            value ?? '—',
            key: const Key('converted-result'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 30,
              height: 1.17,
              letterSpacing: -.5,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Text(detail, style: const TextStyle(color: Colors.white70)),
          ],
        ],
      ),
    );
  }

  Widget _convert() {
    final money = _mode == 1;
    final controller = money ? _amount : _units;
    final from = money ? _fromMoney : _fromUnit;
    final inDong = money && from == 'VND';
    final value = inDong ? parseDong(controller.text)?.toDouble() : parseMeasure(controller.text);
    final to = money ? _toMoney : _toUnit;
    final a = money ? parseMeasure(_rates[from]!.text) : _group.factors[from];
    final b = money ? parseMeasure(_rates[to]!.text) : _group.factors[to];
    final validRates = a != null && b != null && a > 0 && b > 0;
    final invalidValue = value == null || (money && value < 0);
    final number = value == null || (money && value < 0) || a == null || b == null
        ? null
        : exchange(value, a, b);
    final result = number == null ? null : formatCalculation(number);
    final codes = {from, to}..remove('VND');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _answer(
        money ? 'Quy đổi tham khảo' : 'Kết quả',
        result,
        detail: result != null
            ? '$to  •  Từ ${controller.text} $from'
            : invalidValue
                ? 'Nhập giá trị hợp lệ để quy đổi.'
                : !validRates ? 'Kiểm tra tỷ giá.' : 'Giá trị vượt giới hạn.',
      ),
      const SizedBox(height: 14),
      UtilityPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!money) ...[
            _pick('Loại đơn vị', unitGroups.map((g) => g.name), _group.name, (name) {
              _group = unitGroups.firstWhere((g) => g.name == name);
              _fromUnit = _group.factors.keys.first;
              _toUnit = _group.factors.keys.elementAt(1);
            }),
            const SizedBox(height: 14),
          ],
          _field(
            controller,
            money ? 'Số tiền' : 'Giá trị cần đổi',
            signed: !money,
            error: invalidValue && controller.text.isNotEmpty
                ? inDong ? 'Nhập số đồng nguyên, tối đa 14 chữ số.' : money ? 'Nhập số tiền không âm.' : 'Kiểm tra số vừa nhập.'
                : null,
            hint: inDong
                ? 'Nhập số đồng nguyên. Ví dụ 150000 hoặc 150.000'
                : 'Dùng dấu phẩy hoặc chấm cho phần thập phân. Không tách hàng nghìn.',
          ),
          const SizedBox(height: 14),
          _pair(
            options: money ? sampleRates.keys : _group.factors.keys,
            from: from,
            to: to,
            onChanged: (x, y) {
              if (money) {
                _fromMoney = x;
                _toMoney = y;
              } else {
                _fromUnit = x;
                _toUnit = y;
              }
            },
          ),
          if (money && codes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Tỷ giá ngoại tuyến', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('Số mẫu có thể đã cũ. Hãy nhập tỷ giá bạn muốn dùng cho phiên này.'),
            for (final code in codes) ...[
              const SizedBox(height: 14),
              _field(
                _rates[code]!,
                '1 $code bằng bao nhiêu VND?',
                hint: 'Viết liền hàng nghìn. Ví dụ 26200 hoặc 18,5',
                error: (parseMeasure(_rates[code]!.text) ?? 0) <= 0
                    ? 'Tỷ giá phải lớn hơn 0.'
                    : null,
              ),
            ],
          ],
        ]),
      ),
      if (!money && value != null) ...[
        const SizedBox(height: 14),
        UtilityPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Đơn vị khác', style: Theme.of(context).textTheme.titleMedium),
            for (final unit in _group.factors.keys)
              if (unit != from && unit != to)
                InkWell(
                  onTap: () => setState(() => _toUnit = unit),
                  child: _line(unit, _equivalent(value, from, unit)),
                ),
          ]),
        ),
      ],
    ]);
  }

  String _equivalent(double value, String from, String to) {
    final number = _group.convert(value, from, to);
    return number == null ? '—' : formatCalculation(number);
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ))),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ]),
    );
  }

  Widget _vat() {
    final price = parseDong(_price.text);
    final discount = parsePercent(_rebate.text);
    final tax = parsePercent(_tax.text);
    final quote = VatBreakdown.calculate(
      price: price,
      discountBps: discount,
      vatBps: tax,
      inclusive: _inclusive,
    );
    String dong(int value) => '${_dong.format(value)} đ';
    const invalid = 'Nhập từ 0 đến 100, tối đa 2 chữ số thập phân.';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _answer(
        'Tổng thanh toán',
        quote == null ? null : dong(quote.total),
        copyText: quote?.total.toString(),
        detail: quote == null
            ? 'Nhập giá và tỷ lệ hợp lệ để xem chi tiết.'
            : 'Đã trừ chiết khấu và tính VAT. Làm tròn đến đồng.',
      ),
      const SizedBox(height: 14),
      UtilityPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _field(
            _price,
            'Giá gốc (đ)',
            error: price == null && _price.text.isNotEmpty
                ? 'Nhập số đồng nguyên dương hoặc 0, tối đa 14 chữ số.'
                : null,
            hint: 'Ví dụ 150000 hoặc 150.000',
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Giá gốc đã gồm VAT'),
            value: _inclusive,
            onChanged: (value) => setState(() => _inclusive = value),
          ),
          const SizedBox(height: 8),
          _field(_rebate, 'Chiết khấu (%)', error: discount == null ? invalid : null),
          const SizedBox(height: 14),
          _field(_tax, 'VAT (%)', error: tax == null ? invalid : null),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final rate in const ['0', '5', '8', '10'])
              ChoiceChip(
                label: Text('$rate%'),
                showCheckmark: false,
                selected: tax == int.parse(rate) * 100,
                onSelected: (_) => setState(() => _tax.text = rate),
              ),
          ]),
          if (quote != null && price != null) ...[
            const SizedBox(height: 10),
            const Divider(),
            _line('Giá gốc', dong(price)),
            _line('Chiết khấu', dong(quote.discount)),
            _line('Sau chiết khấu', dong(price - quote.discount)),
            _line('Giá chưa thuế', dong(quote.net)),
            _line('Thuế VAT', dong(quote.vat)),
          ],
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 610),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 30),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(children: [
            _modes(),
            const SizedBox(height: 14),
            if (_mode == 2) _vat() else _convert(),
          ]),
        ),
      ),
    );
  }
}
