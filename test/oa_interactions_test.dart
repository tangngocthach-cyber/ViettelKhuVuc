import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vinhhung_app/screens/chat/oa_interactions.dart';
import 'package:vinhhung_app/screens/chat/oa_screen.dart';

Map<String, dynamic> _item(int id, [String mine = '', int comments = 0]) => {
  'news_id': id,
  'likes': mine == 'like' ? 3 : 2,
  'hearts': mine == 'heart' ? 5 : 4,
  'comment_count': comments,
  'mine': mine,
};

Map<String, dynamic> _comment(int id) => {
  'id': id,
  'author': 'Tài khoản mẫu',
  'body': 'Chào OA 👋',
  'created_at': '2026-12-23 10:20:30',
  'can_delete': true,
};

http.Response _ok(Map<String, dynamic> data) => http.Response.bytes(
  utf8.encode(jsonEncode({'success': true, ...data})),
  200,
);

OaInteractions _store(Future<http.Response> Function(http.Request) reply) {
  final store = OaInteractions(
    getToken: () async => 'demo',
    client: MockClient((r) {
      expect(r.url.path, '/api/chat/oa_tuong_tac.php');
      expect(r.headers['Authorization'], 'Bearer demo');
      return reply(r);
    }),
  );
  addTearDown(store.dispose);
  return store;
}

void main() {
  test(
    'OA batches unique IDs and does not issue one request per post',
    () async {
      final sizes = <int>[];
      final store = _store((r) async {
        final ids = r.url.queryParameters['ids']!.split(',').map(int.parse);
        sizes.add(ids.length);
        return _ok({'items': ids.map((id) => _item(id)).toList()});
      });
      await store.load([0, 3, 3, ...List.generate(52, (i) => i + 1)]);
      expect(sizes, [50, 2]);
      expect(store.counts(0), isNull);
      expect(store.counts(52)?.likes, 2);
    },
  );

  test('OA switch, remove, rollback and ignore stale reads', () async {
    final delayed = Completer<http.Response>();
    var reads = 0;
    var fail = false;
    final reactions = <String>[];
    final store = _store((r) async {
      if (r.method == 'GET') {
        if (++reads == 2) return delayed.future;
        return _ok({
          'items': [_item(3)],
        });
      }
      final body = jsonDecode(r.body);
      expect(body['news_id'], 3);
      expect(body['action'], 'react');
      final next = body['reaction'] as String;
      reactions.add(next);
      if (fail) return http.Response('{"success":false}', 403);
      return _ok({'item': _item(3, next)});
    });
    await store.load([3]);
    final late = store.load([3]);
    final writing = store.react(3, 'like');
    expect(store.counts(3)?.likes, 3);
    await store.react(3, 'like');
    await writing;
    delayed.complete(
      _ok({
        'items': [_item(3)],
      }),
    );
    await late;
    expect(store.counts(3)?.mine, 'like');
    await store.react(3, 'heart');
    expect(store.counts(3)?.likes, 2);
    expect(store.counts(3)?.hearts, 5);
    await store.react(3, 'heart');
    expect(store.counts(3)?.hearts, 4);
    expect(reactions, ['like', 'heart', '']);
    fail = true;
    await expectLater(store.react(3, 'like'), throwsException);
    expect(store.busy(3), isFalse);
    expect(store.counts(3)?.mine, '');
  });

  test(
    'Comments keep a stable retry key and honor pagination and ownership',
    () async {
      final keys = <String>[];
      final store = _store((r) async {
        if (r.method == 'GET') {
          expect(r.url.queryParameters, {'news_id': '8', 'before_id': '9'});
          return _ok({
            'item': _item(8, '', 1),
            'comments': [_comment(4)],
            'has_more': false,
          });
        }
        final body = jsonDecode(utf8.decode(r.bodyBytes));
        expect(body['news_id'], 8);
        if (body['action'] == 'delete') {
          expect(body['comment_id'], 4);
          return _ok({'item': _item(8)});
        }
        expect(body['action'], 'comment');
        expect(body['body'], 'Chào OA 👋');
        keys.add(body['client_id'] as String);
        if (keys.length == 1) throw TimeoutException('demo');
        return _ok({'item': _item(8, '', 1), 'comment': _comment(4)});
      });
      await expectLater(store.send(8, '   '), throwsException);
      await expectLater(
        store.send(8, List.filled(1501, 'a').join()),
        throwsException,
      );
      await expectLater(
        store.send(8, ' Chào OA 👋 '),
        throwsA(isA<TimeoutException>()),
      );
      final sent = await store.send(8, 'Chào OA 👋');
      expect(sent.body, 'Chào OA 👋');
      expect(keys.first, matches(RegExp(r'^[A-Za-z0-9_-]{12,80}$')));
      expect(keys.last, keys.first);
      expect(store.counts(8)?.comments, 1);
      final page = await store.comments(8, before: 9);
      expect(page.rows.single.id, 4);
      expect(page.more, isFalse);
      final other = OaComment.fromJson({..._comment(8), 'can_delete': false});
      await expectLater(store.remove(8, other), throwsException);
      await store.remove(8, page.rows.single);
      expect(store.counts(8)?.comments, 0);
    },
  );

  test('Guest session cannot submit a comment or call the endpoint', () async {
    var calls = 0;
    final store = OaInteractions(
      getToken: () async => null,
      client: MockClient((r) async {
        calls++;
        return _ok({});
      }),
    );
    addTearDown(store.dispose);
    await store.load([1]);
    expect(store.problem(1), contains('đăng nhập'));
    await expectLater(store.send(1, 'xin chào'), throwsException);
    expect(calls, 0);
  });

  for (final width in [320.0, 390.0, 900.0]) {
    testWidgets('OA $width, safe header, full 3:1 banner and actions', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 660);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      const title = 'Viettel Vĩnh Hưng';
      final image = MemoryImage(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAMAAAABCAIAAACUgoPjAAAADklEQVR4nGP4z8DAAMYADvsC/gkcFjQAAAAASUVORK5CYII=',
        ),
      );
      final store = _store((r) async {
        if (r.url.queryParameters.containsKey('ids'))
          return _ok({
            'items': [_item(1)],
          });
        return _ok({'item': _item(1), 'comments': [], 'has_more': false});
      });
      await store.load([1]);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.runAsync(
        () => precacheImage(image, tester.element(find.byType(Navigator))),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 660),
              padding: const EdgeInsets.only(top: 36, bottom: 24),
            ),
            child: OaFeedFrame(
              title: title,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: OaCover(image: image)),
                  SliverToBoxAdapter(child: OaActions(store: store, id: 1)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final cover = find.descendant(
        of: find.byType(OaCover),
        matching: find.byType(Image),
      );
      final banner = tester.getRect(cover);
      expect(banner.top, greaterThanOrEqualTo(36 + 52));
      expect(
        tester.getRect(find.text(title)).bottom,
        lessThanOrEqualTo(banner.top),
      );
      expect(tester.widget<Image>(cover).fit, BoxFit.contain);
      expect(banner.width, closeTo(width, 0.1));
      expect(banner.height, closeTo(width / 3, 0.1));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Bình luận 0'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byTooltip('Gửi bình luận'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
