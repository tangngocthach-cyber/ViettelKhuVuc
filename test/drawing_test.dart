import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/screens/ve_tay_screen.dart';
import 'package:vinhhung_app/theme.dart';

void main() {
  testWidgets('Viết tay trên máy nhỏ, đổi chiều, hoàn tác và làm lại', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: AppTheme.dark, home: const VeTayScreen()));
    final drawing = find.byKey(const Key('drawing-pad'));
    await t.drag(drawing, const Offset(30, 40));
    await t.pumpAndSettle();
    final before = t.getSize(drawing);
    t.view.physicalSize = const Size(568, 320);
    await t.pumpAndSettle();
    expect(t.getSize(drawing), before);
    await t.tap(find.byTooltip('Hoàn tác'));
    await t.pumpAndSettle();
    expect(t.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.redo_rounded)).onPressed, isNotNull);
    await t.tap(find.byTooltip('Làm lại'));
    await t.pumpAndSettle();
    expect(t.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.undo_rounded)).onPressed, isNotNull);
    expect(t.takeException(), isNull);
  });
}
