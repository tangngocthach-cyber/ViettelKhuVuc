import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/chat_detail_screen.dart';
import 'package:vinhhung_app/screens/chat/chat_outbox.dart';
import 'package:vinhhung_app/screens/chat/chat_timeline.dart';
import 'package:vinhhung_app/screens/chat/chon_sticker_sheet.dart';
import 'package:vinhhung_app/services/chat_service.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/message_bubble.dart';
import 'package:vinhhung_app/widgets/vkv_stickers.dart';

Map<String, dynamic> _row(
  int id, {
  String? key,
  String text = 'Alo',
  int sender = 1,
  int room = 17,
}) => {
  'id': id,
  'conversation_id': room,
  'sender_id': sender,
  'loai': 'text',
  'noi_dung': text,
  if (key != null) 'client_message_id': key,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final posts = <Completer<http.Response>>[];
  final keys = <String>[];
  final remote = <Map<String, dynamic>>[];
  http.Response reply(Object data) =>
      http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  final mock = MockClient((request) async {
    if (request.url.path.endsWith('/send.php')) {
      final pending = Completer<http.Response>();
      posts.add(pending);
      final match = RegExp(
        r'name="client_message_id"\r\n\r\n([0-9a-f]{32})',
      ).firstMatch(utf8.decode(request.bodyBytes));
      keys.add(match?[1] ?? '');
      return pending.future;
    }
    final cursor =
        int.tryParse(request.url.queryParameters['after_id'] ?? '') ?? 0;
    return reply({
      'success': true,
      'data': remote.where((m) => (m['id'] as int) > cursor).toList(),
      'dang_nhap': [],
    });
  });

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({
      'user_id': '1',
      'user_name': 'Thành viên',
    });
    SharedPreferences.setMockInitialValues({});
    await http.runWithClient(() => ChatService.getMessages(17), () => mock);
  });

  test(
    'Tin giống nhau, phản hồi đảo thứ tự, không nhầm tài khoản hoặc phòng',
    () {
      final queue = ChatOutbox();
      final a = PendingSend(conversationId: 17, afterId: 10, text: 'Alo');
      final b = PendingSend(conversationId: 17, afterId: 10, text: 'Alo');
      queue.pending.addAll([a, b]);
      expect(a.clientId, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(a.clientId, isNot(b.clientId));
      final timeline = ChatTimeline();
      void read(List<Map<String, dynamic>> data) {
        final fresh = timeline.merge(
          data.map(ChatMessage.fromJson),
          polled: true,
        );
        queue.reconcile(fresh, '1');
      }

      read([_row(10), _row(11, sender: 2), _row(12, room: 18)]);
      expect(queue.pending, [a, b]);
      read([_row(13, key: b.clientId), _row(13, key: b.clientId)]);
      expect(queue.pending, [a]);
      a.state = SendState.uncertain;
      read([_row(14, key: a.clientId)]);
      expect(queue.pending, isEmpty);
      expect(timeline.cursor, 14);
    },
  );

  test('Máy chủ cũ phân biệt một xác nhận với hai câu trùng nội dung', () {
    final queue = ChatOutbox();
    final a = PendingSend(conversationId: 17, afterId: 1, text: 'Alo');
    final b = PendingSend(conversationId: 17, afterId: 1, text: 'Alo');
    queue.pending.addAll([a, b]);
    queue.reconcile([ChatMessage.fromJson(_row(2))], '1');
    expect(queue.pending, [b]);
    queue.reconcile([ChatMessage.fromJson(_row(3, sender: 2))], '1');
    expect(queue.pending, [b]);
    queue.reconcile([ChatMessage.fromJson(_row(4))], '1');
    expect(queue.pending, isEmpty);
  });

  test('Không nhận nhầm tệp và trích dẫn trên máy chủ cũ', () {
    final queue = ChatOutbox();
    final file = PendingSend(
      conversationId: 17,
      afterId: 10,
      text: 'Alo',
      attachment: 'Ảnh',
    );
    final reply = PendingSend(
      conversationId: 17,
      afterId: 10,
      text: 'Alo',
      replyId: 8,
    );
    queue.pending.addAll([file, reply]);
    queue.reconcile([
      ChatMessage.fromJson(_row(11)),
      ChatMessage.fromJson({
        ..._row(12),
        'reply_to': {'id': 7},
      }),
      ChatMessage.fromJson(_row(13, key: '00000000000000000000000000000000')),
    ], '1');
    expect(queue.pending, [file, reply]);
    queue.reconcile([
      ChatMessage.fromJson({
        ..._row(14),
        'reply_to': {'id': 8},
      }),
    ], '1');
    expect(queue.pending, [file]);
    queue.reconcile([
      ChatMessage.fromJson({..._row(15, key: file.clientId), 'loai': 'image'}),
    ], '1');
    expect(queue.pending, isEmpty);
  });

  test('Nội dung nhập tay không trùng nhãn giữ nguyên dạng chữ', () {
    for (final text in [
      '[VKV:00] Xin chào',
      '[VKV:01] Xin chào mọi người',
      '[VKV:101] Xin chào',
      '[VKV:01] <i>Xin chào</i>',
      '[VKV:01] Xin chào\nAlo',
    ]) {
      expect(VkvStickers.parse(text), isNull);
    }
  });

  testWidgets('Gửi kế tiếp ngay, GET xác nhận trước khi POST hết hạn', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChatDetailScreen(
          conversation: ChatConversation(
            id: 17,
            ten: 'Trợ lý @Chat',
            loai: 'tro_ly',
            soTinChuaDoc: 0,
            soThanhVien: 2,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final input = find.byType(TextField);
    for (final word in ['Alo bạn ơi', 'Alo']) {
      await tester.enterText(input, word);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
    }
    expect(posts.length, 2);
    expect(keys.toSet().length, 2);
    expect(keys.every((k) => k.length == 32), isTrue);
    await tester.enterText(input, 'Bản nháp mới');
    remote.addAll([
      _row(4, key: keys[0], text: 'Alo bạn ơi'),
      _row(5, key: keys[1]),
    ]);
    ChatService.notifyMessage(17);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MessageBubble), findsNWidgets(2));
    posts[1].complete(reply({'success': true, 'message': remote.last}));
    await tester.pump();
    await tester.pump(const Duration(seconds: 19));
    expect(find.byType(MessageBubble), findsNWidgets(2));
    expect(find.text('Đang kiểm tra xác nhận'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.widget<TextField>(input).controller!.text, 'Bản nháp mới');
    expect(posts.length, 2);
    posts.first.complete(reply({'success': true, 'message': remote.first}));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('100 nhãn dán có mã và nội dung đối ứng duy nhất', () {
    expect(VkvStickers.list.length, 100);
    expect(VkvStickers.list.map((s) => s.id).toSet().length, 100);
    for (final s in VkvStickers.list) {
      expect(VkvStickers.parse(s.message)?.id, s.id);
    }
    expect(VkvStickers.parse('Alo'), isNull);
  });

  testWidgets('Bảng nhãn dán hiển thị trên điện thoại nhỏ và trả về mã gửi', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 530);
    addTearDown(tester.view.reset);
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                chosen = await moChonSticker(context);
              },
              child: const Text('Nhãn dán'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Nhãn dán'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(VkvSticker), findsWidgets);
    await tester.tap(find.byType(VkvSticker).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(chosen, VkvStickers.list.first.message);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
