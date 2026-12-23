import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/screens/calculator_screen.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/utils/bieu_thuc_toan.dart';
import 'package:vinhhung_app/utils/chuyen_doi.dart';

void main() {
  test('Thứ tự toán tử, hàm theo độ, π và phần trăm', () {
    for (final entry in <String, double>{
      '2+3×4': 14,
      '-2^2': -4,
      '(-2)^2': 4,
      '2^3^2': 512,
      '2^-2': .25,
      '1,5×4': 6,
      '1e-8×1e8': 1,
      'ln(1)+log(100)': 2,
      'π÷2': math.pi / 2,
      'sin(30)+cos(60)': 1,
      'sin-30': -.5,
      'tan(45)': 1,
      '√(3^2+4^2)': 5,
      '25%': .25,
      '200-10%': 180,
      '200+10%': 220,
      '200×10%': 20,
      '200+10%×5': 200.5,
    }.entries) {
      expect(BieuThucToan.tinh(entry.key), closeTo(entry.value, 1e-12), reason: entry.key);
    }
    expect(BieuThucToan.tinh('cos(90)'), 0);
    expect(BieuThucToan.tinh('sin(180)'), 0);
  });

  test('Từ chối số và hàm không hợp lệ, không hiện vô cực hoặc NaN', () {
    for (final bad in [
      '1÷0', '1÷cos(90)', '√(-1)', 'tan(-90)', 'ln(0)', 'log(-1)',
      '1..2', '.', '1,2,3', '7+', '((5)', '2)', '10^500',
      '1e999', '1÷(10^500)', 'NaN', '(' * 5000,
    ]) {
      expect(
        () => BieuThucToan.tinh(bad),
        throwsA(isA<BieuThucToanException>()),
        reason: bad.substring(0, math.min(bad.length, 25)),
      );
    }
    for (final x in [1e-18, 1e-12, 1e21, 1e30, -1e30, 0.0, 100.0]) {
      expect(BieuThucToan.tinh(formatCalculation(x)), x);
    }
    expect(formatCalculation(.1 + .2), '0.3');
  });

  test('Bàn phím tự đóng ngoặc, nhân ngầm, chỉnh sửa và tính nối tiếp', () {
    final pad = CalculatorPad();
    void type(List<String> keys) => keys.forEach(pad.press);
    type(['2', 'sin', '3', '0', '=']);
    expect(pad.result, '1');
    expect(pad.history.first.formula, '2×sin(30)');
    type(['×', '-', '2', '=']);
    expect(pad.result, '-2');
    type(['.', '2', '.', '5', '=']);
    expect(pad.result, '0.25');
    type(['cos', '⌫']);
    expect(pad.expression, isEmpty);
    type(['1', '÷', '0', '=']);
    expect(pad.error, contains('chia cho 0'));
    type(['⌫', '2', '=']);
    expect(pad.error, isNull);
    expect(pad.result, '0.5');
    pad.recall(pad.history.last);
    type(['+', '3', '=']);
    expect(pad.result, '4');
    for (var i = 0; i < 105; i++) {
      type(['2', '=']);
    }
    expect(pad.history.length, 100);
  });

  test('Đổi hai chiều mọi đơn vị, phân biệt bit và byte', () {
    for (final group in unitGroups) {
      for (final from in group.factors.keys) {
        for (final to in group.factors.keys) {
          final x = group.convert(123.45, from, to)!;
          expect(group.convert(x, to, from)!, closeTo(123.45, 1e-9));
        }
      }
    }
    final speed = unitGroups.firstWhere((g) => g.name == 'Tốc độ mạng');
    expect(speed.convert(100, 'Mbps', 'MB/s'), 12.5);
    expect(exchange(12.5, 26000, 1), 325000);
    expect(exchange(1, 1, 0), isNull);
    expect(exchange(double.infinity, 1, 1), isNull);
    expect(exchange(1, -3, 1), isNull);
    expect(parseMeasure('2,75'), 2.75);
    expect(parseMeasure('1.2.3'), isNull);
    expect(parseMeasure('NaN'), isNull);
  });

  test('VAT đã gồm thuế, chưa gồm thuế và làm tròn theo đồng', () {
    expect(parseDong('1.200.000'), 1200000);
    expect(parseDong('100.50'), isNull);
    expect(parseDong('-2'), isNull);
    expect(parseDong('1' * 15), isNull);
    expect(parsePercent('12,05'), 1205);
    expect(parsePercent('100.01'), isNull);
    expect(parsePercent('0.001'), isNull);
    final normal = VatBreakdown.calculate(
      price: 100000, discountBps: 1000, vatBps: 800, inclusive: false,
    )!;
    expect(normal.discount, 10000);
    expect(normal.net, 90000);
    expect(normal.vat, 7200);
    expect(normal.total, 97200);
    final inclusive = VatBreakdown.calculate(
      price: 108000, discountBps: 1000, vatBps: 800, inclusive: true,
    )!;
    expect(inclusive.net, normal.net);
    expect(inclusive.vat, normal.vat);
    expect(inclusive.total, normal.total);
    expect(VatBreakdown.calculate(
      price: 5, discountBps: 0, vatBps: 1000, inclusive: false,
    )!.total, 6);
    expect(VatBreakdown.calculate(
      price: 50, discountBps: 10001, vatBps: 1000, inclusive: false,
    ), isNull);
  });

  for (final size in [const Size(320, 568), const Size(390, 812), const Size(740, 330)]) {
    testWidgets('Máy tính, chuyển đổi và vùng an toàn ở $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      t.view.padding = const FakeViewPadding(bottom: 24);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: size.width == 320 ? AppTheme.dark : AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(size.width == 320 ? 1.25 : 1),
          ),
          child: child!,
        ),
        home: const CalculatorScreen(),
      ));
      await t.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.pumpAndSettle();
        await t.tap(finder);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      Finder byKey(String key) => find.byKey(ValueKey(key));
      String shown(String key) => t.widget<Text>(byKey(key)).data!;
      for (final key in ['7', '×', '8', '=']) {
        await tap(byKey('calc-key-$key'));
      }
      expect(shown('calc-result'), '56');
      expect(t.getRect(byKey('calc-key-=')).bottom, lessThanOrEqualTo(size.height - 24));
      await tap(byKey('calc-science'));
      expect(byKey('calc-key-√'), findsOneWidget);
      await tap(find.text('Chuyển đổi'));
      expect(shown('converted-result'), '0.001');
      await tap(byKey('conversion-1'));
      await t.enterText(find.byType(TextField).last, '25000');
      await t.pumpAndSettle();
      expect(shown('converted-result'), '25000');
      await tap(byKey('conversion-2'));
      await t.enterText(find.byType(TextField).first, '100.000');
      await t.pumpAndSettle();
      expect(shown('converted-result'), '110.000 đ');
      await tap(find.descendant(of: find.byType(TabBar), matching: find.text('Máy tính')));
      expect(shown('calc-result'), '56');
    });
  }
}
