import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/appearance.dart';
import 'package:vinhhung_app/widgets/studio_icon.dart';

void main() {
  test('Bốn bộ biểu tượng có mã riêng ở các nhóm chính', () {
    for (final base in const [
      Icons.home_rounded,
      Icons.grid_view_outlined,
      Icons.forum_rounded,
      Icons.person_outline_rounded,
      Icons.qr_code_scanner_rounded,
      Icons.arrow_back,
      Icons.school_outlined,
      Icons.calculate_outlined,
      Icons.lock_outline,
      Icons.alternate_email_rounded,
    ]) {
      final variants = {
        for (final pack in IconPack.values) studioGlyph(base, pack),
      };
      expect(variants, hasLength(4), reason: base.toString());
      for (final variant in variants) {
        expect(variant.matchTextDirection, base.matchTextDirection);
        expect(variant.fontFamily, base.fontFamily);
        for (final pack in IconPack.values) {
          expect(studioGlyph(variant, pack), studioGlyph(base, pack));
        }
      }
    }
  });

  test('Mã cũ, ký hiệu trạng thái và phông chữ riêng', () {
    expect(
      studioGlyph(Icons.person_outline, IconPack.round),
      Icons.person_rounded,
    );
    expect(
      studioGlyph(Icons.lock_outline_rounded, IconPack.line),
      Icons.lock_outlined,
    );
    expect(
      studioGlyph(Icons.add_circle_outline_rounded, IconPack.solid),
      Icons.add_circle,
    );
    expect(studioGlyph(Icons.mic_none, IconPack.sharp), Icons.mic_sharp);
    const custom = IconData(0xe318, fontFamily: 'CustomTestFont');
    for (final pack in IconPack.values) {
      expect(studioGlyph(custom, pack), same(custom));
      expect(studioGlyph(Icons.circle_outlined, pack), Icons.circle_outlined);
    }
  });

  testWidgets(
    'Biểu tượng có sẵn đổi theo giao diện, mẫu xem thử giữ bộ riêng',
    (tester) async {
      const icons = Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            StudioIcon(Icons.home),
            StudioIcon(Icons.home, pack: IconPack.sharp),
          ],
        ),
      );
      for (final pack in IconPack.values) {
        await tester.pumpWidget(
          Theme(
            data: ThemeData(extensions: [Appearance(icons: pack)]),
            child: icons,
          ),
        );
        final rendered = tester
            .widgetList<RichText>(find.byType(RichText))
            .map((text) => text.text.toPlainText().runes.single);
        expect(rendered, [
          studioGlyph(Icons.home, pack).codePoint,
          Icons.home_sharp.codePoint,
        ]);
      }
    },
  );

  testWidgets('Đổi nét không thay nhãn, màu, cỡ hay hướng chữ', (tester) async {
    for (final pack in IconPack.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: StudioIcon(
              Icons.arrow_back_rounded,
              pack: pack,
              color: const Color(0xff114b95),
              size: 26,
              semanticLabel: 'Trở lại',
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Trở lại'), findsOneWidget);
      final text = tester.widget<RichText>(find.byType(RichText));
      final expected = studioGlyph(Icons.arrow_back_rounded, pack);
      expect(text.text.toPlainText(), String.fromCharCode(expected.codePoint));
      expect(text.textDirection, TextDirection.rtl);
      expect(text.text.style?.fontSize, 26);
      expect(text.text.style?.color, const Color(0xff114b95));
    }
  });
}
