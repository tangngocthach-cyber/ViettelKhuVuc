import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/chat_background.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/chat_composer.dart';
import 'package:vinhhung_app/screens/chat/chat_timeline.dart';
import 'package:vinhhung_app/screens/chat/chat_wallpaper.dart';

ChatMessage _message(int id) => ChatMessage(
  id: id,
  conversationId: 4,
  senderId: 2,
  senderName: 'Thành viên',
  loai: 'text',
  createdAt: DateTime(2026, 12, 21),
);

void main() {
  test('POST về trước GET không bỏ sót tin xen giữa', () {
    final timeline = ChatTimeline();
    timeline.merge([_message(40)], polled: true);
    timeline.merge([_message(42)]);
    expect(timeline.cursor, 40);
    final fresh = timeline.merge([_message(41), _message(42)], polled: true);
    expect(fresh.map((m) => m.id), [41]);
    expect(timeline.messages.map((m) => m.id), [40, 41, 42]);
    expect(timeline.cursor, 42);
    timeline.merge([_message(39), _message(40)]);
    expect(timeline.cursor, 42);
    expect(timeline.messages.map((m) => m.id), [39, 40, 41, 42]);
  });

  test('Cuộc trò chuyện trống, phản hồi lặp và dữ liệu không hợp lệ', () {
    final timeline = ChatTimeline();
    expect(timeline.merge([], polled: true), isEmpty);
    final first = _message(2)..isPinned = true;
    timeline.merge([first, _message(2), _message(0)], polled: true);
    expect(timeline.merge([_message(2)]), isEmpty);
    expect(timeline.messages.single.isPinned, true);
    expect(timeline.cursor, 2);
  });

  test('Tìm kiếm tiếng Việt không dấu, chữ hoa và Unicode tổ hợp', () {
    expect(chatSearchKey('  Đỗ Thị Ánh  '), 'do thi anh');
    expect(chatSearchKey('Tie\u0302\u0301n'), 'tien');
  });

  testWidgets('Mỗi mã nền cũ mở được trong cả hai chế độ', (tester) async {
    final themes = ChatBackground.tatCa;
    expect(themes.map((e) => e.id).toSet().length, themes.length);
    expect(ChatBackground.tuId('suong_som').id, 'suong_som');
    expect(ChatBackground.tuId('invalid'), ChatBackground.macDinh);
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: Wrap(
              children: [
                for (final bg in themes)
                  SizedBox(width: 90, height: 90, child: ChatWallpaper(background: bg)),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  for (final width in [320.0, 375.0, 900.0]) {
    testWidgets('Ô nhập $width rộng, đổi mic, Enter xuống dòng và Ctrl+Enter gửi', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 580);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final text = TextEditingController();
      final focus = FocusNode();
      final sent = <String>[];
      var added = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatComposer(
              controller: text,
              focus: focus,
              busy: false,
              emoji: false,
              compact: false,
              hint: 'Tin nhắn',
              onAdd: () => added = true,
              onSend: () => sent.add(text.text),
              onMic: () {},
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
      final input = find.byType(TextField);
      expect(tester.getSize(input).width, greaterThan(width * .60));
      expect(find.byTooltip('Ghi âm'), findsOneWidget);
      await tester.tap(find.byTooltip('Đính kèm và nhãn dán'));
      expect(added, isTrue);
      final before = tester.getSize(input).height;
      await tester.enterText(input, 'Chào bạn\nHẹn lúc 9h');
      await tester.pump();
      expect(tester.getSize(input).height, greaterThan(before));
      expect(find.byTooltip('Ghi âm'), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(sent, ['Chào bạn\nHẹn lúc 9h']);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      text.dispose();
      focus.dispose();
    });
  }
}
