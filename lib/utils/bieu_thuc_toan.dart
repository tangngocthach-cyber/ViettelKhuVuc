import 'dart:math' as math;

class BieuThucToanException implements Exception {
  final String thongBao;
  BieuThucToanException(this.thongBao);
  @override
  String toString() => thongBao;
}

/// Parser for the calculator. Limiting input also bounds recursion when
/// evaluating nested parentheses, unary signs and right-associative powers.
class BieuThucToan {
  static const maxLength = 180;
  final String _text;
  int _pos = 0;
  BieuThucToan(this._text);

  static double tinh(String bieuThuc) {
    final text = bieuThuc.trim().replaceAll(',', '.').replaceAll('−', '-');
    if (text.isEmpty) return 0;
    if (text.length > maxLength) {
      throw BieuThucToanException('Biểu thức quá dài.');
    }
    final parser = BieuThucToan(text);
    final value = parser._sum();
    parser._spaces();
    if (parser._pos != text.length) {
      throw BieuThucToanException('Kiểm tra ký tự thứ ${parser._pos + 1}.');
    }
    return _finite(value);
  }

  static double _finite(double value) {
    if (!value.isFinite) {
      throw BieuThucToanException('Kết quả vượt giới hạn hoặc không xác định.');
    }
    return value;
  }

  void _spaces() {
    while (_pos < _text.length && _text[_pos] == ' ') {
      _pos++;
    }
  }

  bool _take(String token) {
    _spaces();
    if (!_text.startsWith(token, _pos)) return false;
    _pos += token.length;
    return true;
  }

  // Standard pocket calculator convention. Only a standalone percentage
  // after + or - is relative to the subtotal. 10% × 5 is a normal product.
  static final _percent = RegExp(r'^[+\-]?\s*(?:\d+(?:\.\d*)?|\.\d+)\s*%$');
  double _sum() {
    var total = _product();
    while (true) {
      final minus = _take('-');
      if (!minus && !_take('+')) return total;
      final start = _pos;
      var amount = _product();
      if (_percent.hasMatch(_text.substring(start, _pos).trim())) {
        amount *= total;
      }
      total = _finite(minus ? total - amount : total + amount);
    }
  }

  double _product() {
    var result = _signed();
    while (true) {
      if (_take('×') || _take('*')) {
        result = _finite(result * _signed());
      } else if (_take('÷') || _take('/')) {
        final divisor = _signed();
        if (divisor == 0) {
          throw BieuThucToanException('Không thể chia cho 0.');
        }
        result = _finite(result / divisor);
      } else {
        return result;
      }
    }
  }

  double _signed() {
    if (_take('-')) return -_signed();
    if (_take('+')) return _signed();
    var base = _atom();
    if (_take('%')) base /= 100;
    if (_take('^')) base = _finite(math.pow(base, _signed()).toDouble());
    return base;
  }

  double _atom() {
    if (_take('(')) return _argument();
    for (final fn in const ['sin', 'cos', 'tan', 'log', 'ln', 'sqrt', '√']) {
      if (!_take(fn)) continue;
      final x = _take('-') ? -_number() : _take('(') ? _argument() : _number();
      if (fn == 'log' || fn == 'ln') {
        if (x <= 0) throw BieuThucToanException('$fn cần số dương.');
        return math.log(x) / (fn == 'ln' ? 1 : math.ln10);
      }
      if (fn == 'sqrt' || fn == '√') {
        if (x < 0) throw BieuThucToanException('Không thể lấy căn số âm.');
        return math.sqrt(x);
      }
      // Handle cardinal angles exactly, without reducing tiny values to zero.
      final degrees = x.remainder(360.0);
      final rad = degrees * math.pi / 180;
      if (fn == 'sin') return degrees % 180 == 0 ? 0 : math.sin(rad);
      if (fn == 'cos') return degrees % 180 == 90 ? 0 : math.cos(rad);
      if (degrees % 180 == 90) {
        throw BieuThucToanException('tan không xác định ở góc này.');
      }
      return degrees % 180 == 0 ? 0 : math.tan(rad);
    }
    return _number();
  }

  double _argument() {
    final result = _sum();
    if (!_take(')')) throw BieuThucToanException('Thiếu dấu ngoặc đóng.');
    return result;
  }

  static final _numeric = RegExp(r'(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?');
  double _number() {
    if (_take('π')) return math.pi;
    final match = _numeric.matchAsPrefix(_text, _pos);
    if (match == null) {
      throw BieuThucToanException('Cần một số ở vị trí ${_pos + 1}.');
    }
    _pos = match.end;
    return _finite(double.parse(match[0]!));
  }
}

/// Preserve both very small and exponential values when chaining calculations.
String formatCalculation(double number) {
  if (number == 0) return '0';
  if (number.abs() < 1e16 && number == number.truncateToDouble()) {
    return number.toStringAsFixed(0);
  }
  final rounded = double.parse(number.toStringAsPrecision(15));
  final value = rounded.isFinite ? rounded : number;
  return value.toString().replaceFirst(RegExp(r'\.0$'), '');
}

typedef Calculation = ({String formula, String value});

/// One in-memory session. There is no history persisted on shared devices.
class CalculatorPad {
  final List<Calculation> history = [];
  String expression = '';
  String? result;
  String? lastFormula;
  String? error;

  int get _missing => '('.allMatches(expression).length - ')'.allMatches(expression).length;
  static final _functions = RegExp(r'(?:sin|cos|tan|log|ln|√)\($');
  static final _numericEnd = RegExp(r'[0-9.π%)]$');
  static final _operators = RegExp(r'[+×÷^\-]$');

  void recall(Calculation item) {
    error = null;
    lastFormula = item.formula;
    expression = item.value;
    result = item.value;
  }

  void clear() {
    expression = '';
    result = lastFormula = error = null;
  }

  void press(String key) {
    error = null;
    if (key == 'AC') return clear();
    if (key == '=') {
      if (expression.isEmpty || lastFormula != null) return;
      final completed = expression + ')' * _missing;
      try {
        final value = formatCalculation(BieuThucToan.tinh(completed));
        final item = (formula: completed, value: value);
        history.insert(0, item);
        if (history.length > 100) history.removeLast();
        recall(item);
      } on BieuThucToanException catch (e) {
        error = e.thongBao;
      }
      return;
    }

    final isDigit = RegExp(r'^[0-9]$').hasMatch(key);
    final isFunction = const ['sin', 'cos', 'tan', 'log', 'ln', '√'].contains(key);
    final startsValue = isDigit || key == '.' || key == '(' || key == 'π' || isFunction;
    if (lastFormula != null && startsValue) clear();
    lastFormula = null;
    final hasNumber = _numericEnd.hasMatch(expression);
    var next = expression;
    if (key == '⌫') {
      if (expression.isEmpty) return;
      // Remove the function call atomically, never leave "si" or "co".
      next = _functions.hasMatch(expression)
          ? expression.replaceFirst(_functions, '')
          : expression.substring(0, expression.length - 1);
    } else if (startsValue) {
      if (hasNumber && (isFunction || key == '(' || key == 'π' ||
          RegExp(r'[π%)]$').hasMatch(expression))) {
        next += '×';
      }
      if (key == '.') {
        if (RegExp(r'\.[0-9]*$').hasMatch(next)) return;
        if (!_numericEnd.hasMatch(next)) next += '0';
      }
      next += isFunction ? '$key(' : key;
    } else if (_operators.hasMatch(key)) {
      if (next.isEmpty || next.endsWith('(')) {
        if (key != '-') return;
      } else if (_operators.hasMatch(next)) {
        // A negative right operand is allowed after a product or power.
        final negative = key == '-' && RegExp(r'[×÷^]$').hasMatch(next);
        if (RegExp(r'(^|\(|[×÷^])-$').hasMatch(next)) return;
        if (!negative) next = next.substring(0, next.length - 1);
      }
      next += key;
    } else if (key == '%' && hasNumber && !next.endsWith('%')) {
      next += key;
    } else if (key == ')' && hasNumber && _missing > 0) {
      next += key;
    } else {
      return;
    }
    if (next.length + '('.allMatches(next).length - ')'.allMatches(next).length >
        BieuThucToan.maxLength) {
      error = 'Biểu thức quá dài.';
      return;
    }
    expression = next;
    try {
      result = next.isEmpty ? null : formatCalculation(BieuThucToan.tinh(next));
    } on BieuThucToanException {
      // An incomplete expression has no preview. '=' shows the exact error.
      result = null;
    }
  }
}
