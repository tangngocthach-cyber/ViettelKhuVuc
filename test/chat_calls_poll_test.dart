import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/chat_calls.dart';
import 'package:vinhhung_app/screens/chat/chat_poll_form.dart';
import 'package:vinhhung_app/screens/chat/chat_timeline.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/chat_poll_card.dart';
import 'package:vinhhung_app/widgets/message_bubble.dart';

Map<String, dynamic> sample({bool empty = false}) => {
  'id': '34',
  'conversation_id': '8',
  'sender_id': '1',
  'loai': 'poll',
  'noi_dung': 'Bạn chọn buổi nào?',
  'is_pinned': '0',
  'poll': {
    'poll_id': '11',
    'cau_hoi': 'Bạn chọn buổi nào?',
    'cho_phep_chon_nhieu': '1',
    'da_ket_thuc': '0',
    'options': empty
        ? []
        : [
            {
              'id': '101',
              'noi_dung': 'Buổi sáng',
              'so_phieu': '0',
              'toi_da_chon': '0',
            },
            {
              'id': 102,
              'noi_dung': 'Buổi chiều',
              'so_phieu': 0,
              'toi_da_chon': false,
            },
          ],
  },
};
ChatConversation conv(String type) => ChatConversation(
  id: 8,
  ten: 'Nhóm kỹ thuật',
  loai: type,
  soTinChuaDoc: 0,
  soThanhVien: 2,
);
Widget app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);
void small(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 630);
  addTearDown(tester.view.reset);
}

void main() {
  test('Bổ sung phương án qua GET nhưng không nhân đôi poll đã gửi', () {
    final message = ChatMessage.fromJson(sample(empty: true));
    final chat = ChatTimeline();
    chat.merge([message]);
    final fresh = ChatMessage.fromJson({
      ...sample(),
      'poll': jsonEncode(sample()['poll']),
    });
    expect(chat.merge([fresh], polled: true), isEmpty);
    expect(chat.messages, hasLength(1));
    expect(chat.cursor, 34);
    expect(message.poll!.choPhepChonNhieu, isTrue);
    expect(message.poll!.daKetThuc, isFalse);
    expect(message.poll!.options.map((o) => o.id), [101, 102]);
    message.poll!.options.first.soPhieu = 1;
    chat.merge([ChatMessage.fromJson(sample())], polled: true);
    expect(message.poll!.tongLuotBinhChon, 1);
    expect(
      PollOption.readList([
        null,
        {},
        'x',
        {'id': '5', 'noi_dung': 'Đồng ý', 'toi_da_chon': 1},
        {'id': 5, 'noi_dung': 'trùng'},
      ]).single.toiDaChon,
      isTrue,
    );
    expect(ChatMessage.fromJson({...sample(), 'poll': 'lỗi'}).poll, isNull);
  });
  for (final own in [false, true]) {
    testWidgets(
      'Hai lựa chọn 0 phiếu đều có chiều rộng và bấm được, chủ tin $own',
      (tester) async {
        small(tester);
        final message = ChatMessage.fromJson(sample());
        final actions = <int>[];
        final first = Completer<void>();
        await tester.pumpWidget(
          app(
            MessageBubble(
              message: message,
              laCuaMinh: own,
              onVotePoll: (_, id) async {
                actions.add(id);
                if (id == 101) await first.future;
              },
            ),
          ),
        );
        for (final label in ['Buổi sáng', 'Buổi chiều']) {
          expect(find.text(label), findsOneWidget);
          expect(tester.getSize(find.text(label)).width, greaterThan(55));
        }
        await tester.tap(find.text('Buổi sáng'));
        await tester.pump();
        await tester.tap(find.text('Buổi chiều'));
        await tester.pump();
        expect(actions, [101]);
        first.complete();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buổi chiều'));
        await tester.pumpAndSettle();
        expect(actions, [101, 102]);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('Thiếu dữ liệu thì tải bổ sung một lần, không gửi lại', (
    tester,
  ) async {
    final msg = ChatMessage.fromJson(sample(empty: true));
    int hits = 0;
    await tester.pumpWidget(
      app(
        ChatPollCard(
          message: msg,
          onRefresh: (item) async {
            hits++;
            item.poll = ChatMessage.fromJson(sample()).poll;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(hits, 1);
    expect(find.text('Buổi sáng'), findsOneWidget);
  });
  testWidgets(
    'Biểu mẫu giữ bản nháp, kiểm tra lựa chọn trùng và khóa tạo hai lần',
    (tester) async {
      small(tester);
      int posts = 0;
      final result = Completer<ChatMessage?>();
      await tester.pumpWidget(
        app(
          ChatPollForm(
            submit: (question, options, multi, checkOnly) async {
              posts++;
              return result.future;
            },
          ),
        ),
      );
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Buổi nào?');
      await tester.enterText(fields.at(1), 'Sáng');
      await tester.enterText(fields.at(2), ' sáng ');
      final save = find.byType(FilledButton);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(posts, 0);
      expect(find.text('Các lựa chọn phải khác nhau.'), findsOneWidget);
      await tester.enterText(fields.at(2), 'Chiều');
      await tester.tap(save);
      await tester.pump();
      await tester.tap(save);
      await tester.pump();
      expect(posts, 1);
      result.complete(null);
      await tester.pumpAndSettle();
      expect(find.text('Chiều'), findsOneWidget);
    },
  );
  testWidgets('Chọn nhanh ngay dưới tin, đổi và gỡ, chạm đúp thả tim', (
    tester,
  ) async {
    small(tester);
    final message = ChatMessage.fromJson({
      'id': 34,
      'loai': 'text',
      'noi_dung': 'Chào nhóm',
    });
    final calls = <String>[];
    Widget bubble() => app(
      MessageBubble(
        message: message,
        laCuaMinh: true,
        onReaction: (msg, r) async {
          calls.add(r);
          msg.reactionCuaToi = msg.reactionCuaToi == r ? null : r;
        },
      ),
    );
    await tester.pumpWidget(bubble());
    for (final key in ['thich', 'haha', 'remove']) {
      await tester.tap(find.byKey(const ValueKey('react-34')));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      for (final item in ChatReactions.emojiTheoLoai.keys) {
        expect(find.byKey(ValueKey('reaction-$item')), findsOneWidget);
      }
      await tester.tap(find.byKey(ValueKey('reaction-$key')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(bubble());
    }
    expect(calls, ['thich', 'haha', 'haha']);
    expect(message.reactionCuaToi, isNull);
    await tester.tap(find.text('Chào nhóm'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Chào nhóm'));
    await tester.pumpAndSettle();
    expect(calls.last, 'yeu');
    await tester.longPress(find.text('Chào nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Sao chép tin nhắn'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  final ticket = List.filled(64, 'a').join();
  test('Vé một lần chỉ trong fragment và chỉ mở đúng trang gọi', () {
    final uri = callLink(8, 'video', ticket);
    expect(
      uri.toString(),
      'https://viettelkhuvuc.com/goi-nhom.php?cid=8&mode=video#ticket=$ticket',
    );
    expect(() => callLink(8, 'audio', 'Bearer demo'), throwsFormatException);
    expect(() => callLink(8, 'invalid', ticket), throwsFormatException);
    for (final t in ['oa', 'oa_hotro', 'tro_ly', 'other']) {
      expect(canCall(conv(t)), isFalse);
    }
    expect(canCall(conv('nhom')), isTrue);
    expect(canCall(conv('ca_nhan')), isTrue);
  });
  testWidgets('Nút gọi trên đầu khung: nhóm mở danh sách, chat riêng hai nút', (
    tester,
  ) async {
    small(tester);
    final actions = <String>[], links = <Uri>[];
    Future<Map<String, dynamic>> request(int id, String action) async {
      actions.add(action);
      return {'success': true, 'ticket': ticket};
    }

    Future<bool> open(Uri url) async {
      links.add(url);
      return true;
    }

    await tester.pumpWidget(
      app(
        NutGoiTieuDe(
          conversation: conv('nhom'),
          request: request,
          open: open,
        ),
      ),
    );
    expect(actions, isEmpty);
    for (final mode in ['audio', 'video', 'schedule']) {
      await tester.tap(find.byKey(const ValueKey('goi-nhom')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('call-$mode')));
      await tester.pumpAndSettle();
      expect(links.last.queryParameters['mode'], mode);
    }
    await tester.pumpWidget(
      app(
        NutGoiTieuDe(
          conversation: conv('ca_nhan'),
          request: request,
          open: open,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('goi-nhom')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('call-video')));
    await tester.pumpAndSettle();
    expect(links.last.queryParameters['mode'], 'video');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Thanh phòng chỉ hiện khi có cuộc gọi hoặc lịch, chỉ xin vé khi bấm',
    (tester) async {
      small(tester);
      final actions = <String>[], links = <Uri>[];
      Map<String, dynamic>? room;
      await tester.pumpWidget(
        app(
          ChatCalls(
            conversation: conv('nhom'),
            request: (id, action) async {
              actions.add(action);
              if (action == 'ticket')
                return {'success': true, 'ticket': ticket};
              return {
                'success': true,
                'now': 100,
                'conversation': {'id': 8},
                'room': room,
              };
            },
            open: (url) async {
              links.add(url);
              return true;
            },
          ),
        ),
      );
      await tester.pump();
      expect(actions, ['status']);
      expect(links, isEmpty);
      expect(find.byType(TextButton), findsNothing);
      room = {
        'state': 'scheduled',
        'mode': 'audio',
        'host_name': 'Hà',
        'scheduled_at': 200,
      };
      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      expect(find.text('Xem lịch'), findsOneWidget);
      room = {'state': 'active', 'mode': 'audio', 'host_name': 'Hà'};
      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      expect(find.text('Tham gia'), findsOneWidget);
      expect(links, isEmpty);
      await tester.tap(find.text('Tham gia'));
      await tester.pumpAndSettle();
      expect(links.last.queryParameters['mode'], 'join');
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
