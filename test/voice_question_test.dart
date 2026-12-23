import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/screens/chat/chat_composer.dart';
import 'package:vinhhung_app/services/voice_question.dart';
import 'package:vinhhung_app/widgets/ask_mascot.dart';
import 'package:vinhhung_app/widgets/vkv_robot.dart';

void main() {
  test('Giữ bản nháp và dấu tiếng Việt khi đọc tiếp', () {
    expect(
      VoiceQuestion.append('Tư vấn', '  cước điện thoại  '),
      'Tư vấn cước điện thoại',
    );
    expect(
      VoiceQuestion.append('Tư vấn\n', 'bằng tiếng Việt'),
      'Tư vấn\nbằng tiếng Việt',
    );
    expect(VoiceQuestion.append('Nội dung cũ', '  '), 'Nội dung cũ');
    expect(VoiceQuestion.append('', 'Hỏi đáp'), 'Hỏi đáp');
  });
  test('Chỉ trang Hỏi đáp của hệ thống nhận nội dung', () {
    expect(VoiceQuestion.isSupportPage(AppConfig.urlHoiDap), isTrue);
    expect(
      VoiceQuestion.isSupportPage('${AppConfig.baseUrl}/index.php'),
      isTrue,
    );
    for (final url in [
      'https://example.invalid/index.php?hoi_dap=1',
      '${AppConfig.baseUrl}:444/index.php?hoi_dap=1',
      '${AppConfig.baseUrl}/app-session-login.php',
      '${AppConfig.baseUrl}/index.php?chuyen_trang=1',
      AppConfig.urlHoiDap.replaceFirst('https://', 'http://'),
    ]) {
      expect(VoiceQuestion.isSupportPage(url), isFalse);
    }
    final script = VoiceQuestion.fill('Nói "xin chào"\ndòng mới');
    expect(script, contains('location.origin'));
    expect(script, contains('vkvFillQuestion'));
    expect(script, isNot(contains('.submit(')));
    expect(script, isNot(contains('.click(')));
  });

  for (final width in [320.0, 390.0, 900.0]) {
    testWidgets('Linh vật và nhập bằng giọng nói ở màn hình $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 600);
      addTearDown(tester.view.reset);
      final draft = TextEditingController();
      final focus = FocusNode();
      int audio = 0, asks = 0, sent = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            floatingActionButton: AskMascot(
              animate: false,
              onPressed: () => asks++,
            ),
            body: ChatComposer(
              controller: draft,
              focus: focus,
              busy: false,
              emoji: false,
              compact: false,
              hint: 'Hỏi @Chat',
              onAdd: () {},
              onSend: () => sent++,
              onMic: () => audio++,
              onDictate: () => draft.text = VoiceQuestion.append(
                draft.text,
                'Cước Internet',
              ),
              onEmoji: () {},
              onTap: () {},
              onCancel: () {},
              onChanged: (_) {},
              onHold: (_) {},
              onDrag: (_) {},
              onRelease: (_) {},
            ),
          ),
        ),
      );
      expect(find.byType(VkvRobot), findsOneWidget);
      final mascot = find.byType(AskMascot);
      expect(tester.getSize(mascot).height, lessThanOrEqualTo(88));
      await tester.tap(mascot);
      expect(asks, 1);
      await tester.tap(find.byTooltip('Đọc câu hỏi bằng tiếng Việt'));
      await tester.pump();
      expect(draft.text, 'Cước Internet');
      expect(audio, 0);
      expect(sent, 0);
      await tester.enterText(find.byType(TextField), 'Cước Internet gia đình');
      await tester.pump();
      expect(sent, 0);
      await tester.tap(find.byTooltip('Gửi · Ctrl + Enter'));
      expect(sent, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      draft.dispose();
      focus.dispose();
      expect(tester.takeException(), isNull);
    });
  }
}
