import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/icon_grid_view.dart';
import 'package:vinhhung_app/widgets/windows_workspace.dart';

void main() {
  for (final size in const [Size(520, 460), Size(1024, 640), Size(1366, 768)]) {
    for (final dark in [false, true]) {
      testWidgets('Windows toolbar and command cards at ${size.width}, dark=$dark',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final theme = (dark ? AppTheme.dark : AppTheme.light)
              .copyWith(platform: TargetPlatform.windows);
          int selected = 0;
          int opens = 0;
          int pins = 0;
          await tester.pumpWidget(MaterialApp(
            theme: theme,
            home: Scaffold(body: Row(children: [
              WindowsSidebar(
                selected: selected, expanded: size.width >= 850, unread: 3,
                onSelect: (value) => selected = value, onToggle: () {},
              ),
              Expanded(child: ListView(children: [
                const WindowsHeading('Thư viện công cụ'),
                IconGridView(cuonRieng: false, items: [
                  GridModuleItem(icon: Icons.wifi, label: 'Internet Cáp Quang',
                    onTap: () => opens++),
                  GridModuleItem(icon: Icons.qr_code_rounded, label: 'Quét mã QR',
                    onTap: () => opens++),
                ], onPin: (_) => pins++),
              ])),
            ])),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Internet Cáp Quang'));
          await tester.pump();
          expect(opens, 1);
          await tester.tap(find.byTooltip('Ghim hoặc bỏ ghim').first);
          expect(pins, 1);
          await tester.tap(find.byTooltip('Chat · Ctrl+3'));
          expect(selected, 2);
          expect(tester.takeException(), isNull);
        });
    }
  }
  testWidgets('Android keeps mobile grid and does not add Windows pin control', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light.copyWith(platform: TargetPlatform.android),
      home: Scaffold(body: IconGridView(cuonRieng: true,
        items: [GridModuleItem(icon: Icons.wifi, label: 'Internet', onTap: () {})],
        onPin: (_) {},
      )),
    ));
    expect(find.text('Internet'), findsOneWidget);
    expect(find.byTooltip('Ghim hoặc bỏ ghim'), findsNothing);
  });
}
