import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/chat_detail_screen.dart';
import 'package:vinhhung_app/services/chat_service.dart';
import 'package:vinhhung_app/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sent = <Completer<http.Response>>[];
  http.Response reply(Object data) =>
      http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
  final mock = MockClient((r) async {
    if (r.url.path.endsWith('/send.php')) {
      final request = Completer<http.Response>();
      sent.add(request);
      return request.future;
    }
    return reply({'success': true, 'data': [], 'dang_nhap': []});
  });

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({
      'user_id': '1',
      'user_name': 'Thành viên',
    });
    SharedPreferences.setMockInitialValues({});
    await http.runWithClient(() => ChatService.getMessages(17), () => mock);
  });

  for (final w in [320.0, 390.0, 1024.0]) {
    testWidgets('Giữ bản nháp khi chờ máy chủ ở chiều rộng $w', (tester) async {
      sent.clear();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(w, 700);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ChatDetailScreen(
            conversation: ChatConversation(
              id: 17,
              ten: 'Nhóm học tập',
              loai: 'nhom',
              soTinChuaDoc: 0,
              soThanhVien: 12,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      tester.view.viewInsets = const FakeViewPadding(bottom: 290);
      await tester.pump();
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      await tester.enterText(field, 'Bài học số 1');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      expect(sent, hasLength(1));
      await tester.enterText(field, 'Nội dung đang gõ');
      await tester.pump();
      sent.single.complete(
        reply({
          'success': true,
          'message': {
            'id': 4,
            'conversation_id': 17,
            'loai': 'text',
            'sender_id': 1,
            'noi_dung': 'Bài học số 1',
          },
        }),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        tester.widget<TextField>(field).controller!.text,
        'Nội dung đang gõ',
      );
      expect(find.text('Bài học số 1'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      expect(sent, hasLength(2));
      sent.last.complete(reply({'success': false}));
      await tester.pump();
      expect(
        tester.widget<TextField>(field).controller!.text,
        'Nội dung đang gõ',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
