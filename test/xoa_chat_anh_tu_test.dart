import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/models/cham_tu.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/chat_list_screen.dart';
import 'package:vinhhung_app/screens/chat/chat_media_screen.dart';
import 'package:vinhhung_app/services/chat_service.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/widgets/album_tu.dart';
import 'package:vinhhung_app/widgets/cham_tu_card.dart';

/// Toàn bộ dữ liệu trong tệp này là dữ liệu giả.
http.Response _json(Object data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200);

Map<String, dynamic> _tu(int soAnh) => {
  'id': 7,
  'loai_tu': 'tu_cung',
  'latitude': 10.88,
  'longitude': 105.78,
  'dia_chi': 'Đường mẫu, ấp Bến Phố, xã Vĩnh Hưng, tỉnh Tây Ninh',
  'trang_thai': 'da_duyet',
  'customer_id': 1,
  'ten_nguoi_tao': 'Người Tạo Mẫu',
  'ngay_tao': '2026-12-30 09:15:00',
  'anh_ds': [
    for (var i = 1; i <= soAnh; i++)
      {'ma': '$i', 'rieng': true, 'url': ''},
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final daXoa = <int>[];

  final mock = MockClient((r) async {
    final path = r.url.path;
    if (path.endsWith('/conversations.php')) {
      return _json({
        'success': true,
        'data': [
          for (final c in [
            (17, 'Nhóm mẫu', 'nhom'),
            (21, 'Đồng Nghiệp Mẫu', 'ca_nhan'),
          ])
            if (!daXoa.contains(c.$1))
              {'id': c.$1, 'ten': c.$2, 'loai': c.$3, 'last_message_id': 5},
          {
            'id': 30,
            'ten': 'Đoạn đã xoá từ trước',
            'loai': 'ca_nhan',
            'last_message_id': 9,
            'xoa_toi': 9,
          },
        ],
      });
    }
    if (path.endsWith('/tuy_chon.php')) {
      final body = jsonDecode(r.body) as Map;
      final ids = [for (final i in body['conversation_ids'] as List) i as int];
      daXoa.addAll(ids);
      return _json({'success': true, 'da_xoa': ids});
    }
    if (path.endsWith('/media_files.php')) {
      return _json({
        'success': true,
        'data': [],
        'links': [
          {
            'id': 4,
            'noi_dung': 'Xem tại https://viettelkhuvuc.com/tin-mau nhé',
            'sender_name': 'Đồng Nghiệp Mẫu',
          },
          {'id': 3, 'noi_dung': 'Bản 1.4.19 nhé', 'sender_name': 'Người Mẫu'},
        ],
      });
    }
    return _json({'success': true, 'data': []});
  });

  Future<T> chay<T>(Future<T> Function() viec) =>
      http.runWithClient(viec, () => mock);

  Future<void> dung(WidgetTester t, Widget man) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 780);
    addTearDown(t.view.reset);
    await chay(() async {
      await t.pumpWidget(MaterialApp(theme: AppTheme.light, home: man));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    });
  }

  /// Danh sách hội thoại có ghi ra đĩa (vào/ra thật) nên phải chờ thật.
  Future<void> choDen(WidgetTester t, Finder f) => chay(() async {
    for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(f, findsWidgets);
  });

  Future<void> cham(WidgetTester t, Finder f) => chay(() async {
    await t.tap(f);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  });

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'phien-1',
      'user_id': '1',
    });
    SharedPreferences.setMockInitialValues({});
    // Tạo client dùng chung của ChatService bên trong máy chủ giả.
    await chay(() => ChatService.getMessages(17));
  });

  test('Đoạn đã xoá chỉ hiện lại khi có tin mới', () {
    ChatConversation c(Object? cuoi, Object? xoa) => ChatConversation.fromJson({
      'id': 1,
      'ten': 'Mẫu',
      'loai': 'ca_nhan',
      'last_message_id': cuoi,
      'xoa_toi': xoa,
    });
    expect(c(9, 9).daXoa, isTrue);
    expect(c(null, 0).daXoa, isTrue);
    expect(c(10, 9).daXoa, isFalse);
    expect(c(10, null).daXoa, isFalse);
  });

  testWidgets('Chọn nhiều đoạn chat rồi xoá', (t) async {
    daXoa.clear();
    await dung(t, const ChatListScreen());
    await choDen(t, find.text('Nhóm mẫu'));
    expect(find.text('Đoạn đã xoá từ trước'), findsNothing);
    await chay(() async {
      await t.longPress(find.text('Nhóm mẫu'));
      await t.pump(const Duration(seconds: 1));
    });
    await cham(t, find.text('Chọn nhiều đoạn chat'));
    expect(find.text('Đã chọn 1'), findsOneWidget);
    await cham(t, find.text('Đồng Nghiệp Mẫu'));
    expect(find.text('Đã chọn 2'), findsOneWidget);
    await cham(t, find.byTooltip('Xoá đoạn chat đã chọn'));
    expect(find.text('Xoá 2 đoạn chat?'), findsOneWidget);
    await cham(t, find.text('Xoá'));
    for (var i = 0; i < 30 && find.text('Nhóm mẫu').evaluate().isNotEmpty; i++) {
      await chay(() async {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await t.pump(const Duration(milliseconds: 100));
      });
    }
    expect(daXoa, unorderedEquals([17, 21]));
    expect(find.text('Nhóm mẫu'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Thông tin nhóm có link lấy từ máy chủ', (t) async {
    await dung(t, const ChatMediaScreen(conversationId: 17));
    await choDen(t, find.text('Link'));
    await cham(t, find.text('Link'));
    expect(find.textContaining('viettelkhuvuc.com/tin-mau'), findsWidgets);
    expect(find.textContaining('1.4.19'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Tủ nhiều ảnh hiện đủ, có nút xoá và thêm', (t) async {
    final ct = ChamTu.fromJson(_tu(4));
    expect(ct.dsAnh, hasLength(4));
    await dung(
      t,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            ChamTuCard(record: ct, onTap: () {}, onMap: () {}),
            AlbumTu(deXuatId: ct.id, ds: ct.dsAnh, duocSua: true),
          ],
        ),
      ),
    );
    expect(find.text('4 ảnh'), findsOneWidget);
    expect(find.byTooltip('Xoá ảnh'), findsNWidgets(4));
    expect(find.byKey(const ValueKey('them-anh-tu')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 5));
  });
}
