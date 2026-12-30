import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/ban_be_screen.dart';
import 'package:vinhhung_app/screens/chat/chat_detail_screen.dart';
import 'package:vinhhung_app/screens/chat/chat_list_screen.dart';
import 'package:vinhhung_app/screens/chat/ma_qr_screen.dart';
import 'package:vinhhung_app/screens/chat/nhom_chat_screen.dart';
import 'package:vinhhung_app/services/auth_service.dart';
import 'package:vinhhung_app/services/chat_service.dart';
import 'package:vinhhung_app/theme.dart';

import 'xem_truoc.dart';

/// Toàn bộ dữ liệu trong tệp này là dữ liệu giả.
http.Response _json(Object data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var phienHopLe = 'phien-1';
  var matKhauDung = 'mat-khau-mau';
  var loginLoiMang = false;
  var soLanDangNhap = 0;
  final guiVoiPhien = <String>[];

  String phien(http.BaseRequest r) =>
      (r.headers['Authorization'] ?? '').replaceFirst('Bearer ', '');

  final mock = MockClient((r) async {
    final path = r.url.path;
    if (path.endsWith('/auth/login.php')) {
      soLanDangNhap++;
      if (loginLoiMang) throw http.ClientException('mất mạng');
      final body = jsonDecode(r.body) as Map;
      if (body['password'] != matKhauDung) {
        return _json({'success': false, 'message': 'Sai mật khẩu.'}, 401);
      }
      phienHopLe = 'phien-${soLanDangNhap + 1}';
      return _json({
        'success': true,
        'token': phienHopLe,
        'user': {'id': 1, 'name': 'Người Mẫu'},
      });
    }
    if (path.endsWith('/send.php')) guiVoiPhien.add(phien(r));
    if (path.contains('/api/') && phien(r) != phienHopLe) {
      return _json({'success': false}, 401);
    }
    if (path.endsWith('/send.php')) {
      return _json({
        'success': true,
        'message': {
          'id': 9,
          'conversation_id': 17,
          'loai': 'text',
          'sender_id': 1,
          'noi_dung': 'Xin chào',
        },
      });
    }
    if (path.endsWith('/conversations.php')) {
      return _json({
        'success': true,
        'data': [
          {'id': 17, 'ten': 'Nhóm mẫu', 'loai': 'nhom'},
          {'id': 21, 'ten': 'Đồng Nghiệp Mẫu', 'loai': 'ca_nhan'},
        ],
      });
    }
    if (path.endsWith('/ban_be.php')) {
      if (r.method == 'POST') {
        return _json({'success': true, 'conversation_id': 21});
      }
      return _json({
        'success': true,
        'ban': [
          {'id': 2, 'name': 'Đồng Nghiệp Mẫu'},
        ],
        'den': [
          {'id': 3, 'name': 'Người Mời Mẫu'},
        ],
        'di': [],
      });
    }
    if (path.endsWith('/tuy_chon.php')) {
      return _json({
        'success': true,
        'tat_bao': false,
        'mo_ta': 'Nhóm trao đổi công việc mẫu',
        'quan_ly': false,
        'cho_tham_gia': false,
        'ma': null,
      });
    }
    if (path.endsWith('/thanh_vien.php')) {
      return _json({
        'success': true,
        'data': [
          {'customer_id': 1, 'name': 'Người Mẫu', 'vai_tro': 'thanh_vien'},
          {
            'customer_id': 2,
            'name': 'Đồng Nghiệp Mẫu',
            'vai_tro': 'truong_nhom',
            'dang_online': 1,
          },
        ],
      });
    }
    if (path.endsWith('/messages.php') &&
        (r.url.queryParameters['after_id'] ?? '0') == '0') {
      return _json({
        'success': true,
        'data': [
          {
            'id': 3,
            'conversation_id': 17,
            'loai': 'text',
            'sender_id': 2,
            'sender_name': 'Đồng Nghiệp Mẫu',
            'noi_dung': 'Tin cần ẩn',
          },
          {
            'id': 4,
            'conversation_id': 17,
            'loai': 'text',
            'sender_id': 2,
            'sender_name': 'Đồng Nghiệp Mẫu',
            'noi_dung':
                '📞 Cuộc gọi thoại\nhttps://viettelkhuvuc.com/goi-nhom.php?cid=17',
            'meta': {'the': 'call', 'mode': 'audio'},
          },
        ],
      });
    }
    return _json({'success': true, 'data': [], 'dang_nhap': []});
  });

  Future<T> chay<T>(Future<T> Function() viec) =>
      http.runWithClient(viec, () => mock);

  void datPhienCu() {
    phienHopLe = 'phien-moi-tren-may-chu';
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'phien-het-han',
      'user_id': '1',
      'user_name': 'Người Mẫu',
      'nho_email': 'mau@example.test',
      'nho_mat_khau': 'mat-khau-mau',
      'nho_dang_nhap': 'true',
    });
  }

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'phien-1'});
    SharedPreferences.setMockInitialValues({});
    // Tạo client dùng chung của ChatService bên trong máy chủ giả.
    await chay(() => ChatService.getMessages(17));
  });

  test('Phiên hết hạn: đăng nhập lại ngầm một lần rồi tải được danh sách', () async {
    datPhienCu();
    soLanDangNhap = 0;
    final ketQua = await chay(
      () => Future.wait([
        AuthService.lamMoiPhien(),
        AuthService.lamMoiPhien(),
      ]),
    );
    expect(ketQua, [true, true]);
    expect(soLanDangNhap, 1);

    datPhienCu();
    final ds = await chay(ChatService.getConversations);
    expect(ds.map((c) => c.ten), contains('Nhóm mẫu'));
    expect(await AuthService.getToken(), phienHopLe);
  });

  test('Gửi tin khi phiên hết hạn: gửi lại đúng một lần bằng phiên mới', () async {
    datPhienCu();
    guiVoiPhien.clear();
    final tin = await chay(
      () => ChatService.sendMessage(conversationId: 17, noiDung: 'Xin chào'),
    );
    expect(tin?.id, 9);
    expect(guiVoiPhien, ['phien-het-han', phienHopLe]);
  });

  test('Mất mạng khi đăng nhập lại thì giữ phiên và thử lại được', () async {
    datPhienCu();
    loginLoiMang = true;
    expect(await chay(AuthService.lamMoiPhien), isFalse);
    expect(await AuthService.getToken(), 'phien-het-han');
    loginLoiMang = false;
    expect(await chay(AuthService.lamMoiPhien), isTrue);
  });

  test('Mật khẩu bị từ chối thì không thử đi thử lại', () async {
    datPhienCu();
    matKhauDung = 'da-doi';
    soLanDangNhap = 0;
    expect(await chay(AuthService.lamMoiPhien), isFalse);
    expect(await chay(AuthService.lamMoiPhien), isFalse);
    expect(soLanDangNhap, 1);
    matKhauDung = 'mat-khau-mau';
    // Người dùng tự đăng nhập lại thì mở khóa tự động.
    expect(
      await chay(() => AuthService.login('mau@example.test', 'mat-khau-mau')),
      isNull,
    );
  });

  ChatConversation nhom() => ChatConversation(
    id: 17,
    ten: 'Nhóm mẫu',
    loai: 'nhom',
    soTinChuaDoc: 0,
    soThanhVien: 3,
  );

  /// Dựng một màn hình với phiên giả ở bề rộng cho trước.
  Future<GlobalKey> dung(WidgetTester t, double rong, Widget man) async {
    phienHopLe = 'phien-1';
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'phien-1',
      'user_id': '1',
      'user_name': 'Người Mẫu',
    });
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(rong, 760);
    addTearDown(t.view.reset);
    await napPhong(t);
    final khung = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: khung,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: man,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    return khung;
  }

  /// Danh sách hội thoại có ghi bộ nhớ đệm ra đĩa (vào/ra thật) nên phải chờ.
  Future<void> choDen(WidgetTester t, Finder f) async {
    for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(f, findsWidgets);
  }

  for (final rong in [320.0, 390.0, 1024.0]) {
    testWidgets('Nút @Chat nổi bật và Xóa ở phía tôi, rộng $rong', (t) async {
      phienHopLe = 'phien-1';
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': 'phien-1',
        'user_id': '1',
        'user_name': 'Người Mẫu',
      });
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(rong, 760);
      addTearDown(t.view.reset);
      await napPhong(t);
      final khung = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: khung,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: ChatDetailScreen(conversation: nhom()),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));

      final nut = find.byKey(const ValueKey('goi-tro-ly'));
      expect(nut, findsOneWidget);
      await luuAnh(t, khung, 'chat-nut-tro-ly-${rong.toInt()}');
      await t.tap(nut);
      await t.pump();
      final o = t.widget<TextField>(find.byType(TextField));
      expect(o.controller!.text, '@Chat ');
      expect(find.text('Tóm tắt'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'đang gõ dở');
      await t.pump();
      expect(nut, findsNothing);

      await t.longPress(find.text('Tin cần ẩn'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('menu-reaction-yeu')), findsOneWidget);
      await luuAnh(t, khung, 'chat-menu-tin-${rong.toInt()}');
      await t.ensureVisible(find.text('Xóa ở phía tôi'));
      await t.tap(find.text('Xóa ở phía tôi'));
      await t.pumpAndSettle();
      expect(find.text('Tin cần ẩn'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('an_tin_1_17'), ['3']);
      await t.tap(find.text('Hoàn tác'));
      await t.pumpAndSettle();
      expect(find.text('Tin cần ẩn'), findsOneWidget);
      expect(prefs.getStringList('an_tin_1_17'), isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('Thông tin nhóm, thành viên và thẻ tương tác, rộng $rong', (
      t,
    ) async {
      final khung = await dung(t, rong, NhomChatScreen(conversation: nhom()));
      await choDen(t, find.text('Tìm tin nhắn'));
      for (final nhan in [
        'Nhắn tin',
        'Gọi điện',
        'Gọi video',
        'Tạo họp',
        'Tìm tin nhắn',
        'Tin đã ghim',
        'Thông báo tin mới',
        'Ảnh, liên kết và tài liệu',
        'Đổi hình nền',
      ]) {
        expect(find.text(nhan), findsOneWidget, reason: nhan);
      }
      // Thành viên thường không thấy nút quản lý.
      expect(find.text('Thêm thành viên mới'), findsNothing);
      await luuAnh(t, khung, 'chat-thong-tin-nhom-${rong.toInt()}');

      final xem = find.text('Xem thành viên (2)');
      await t.scrollUntilVisible(xem, 200);
      await t.pumpAndSettle();
      await luuAnh(t, khung, 'chat-thong-tin-nhom-duoi-${rong.toInt()}');
      expect(find.text('Rời nhóm', skipOffstage: false), findsWidgets);
      await t.tap(xem);
      await t.pumpAndSettle();
      await choDen(t, find.text('Đồng Nghiệp Mẫu'));
      expect(find.byTooltip('Nhắn tin cho Đồng Nghiệp Mẫu'), findsOneWidget);
      expect(find.byTooltip('Gọi cho Đồng Nghiệp Mẫu'), findsOneWidget);
      await luuAnh(t, khung, 'chat-thanh-vien-${rong.toInt()}');

      await t.tap(find.text('Đồng Nghiệp Mẫu'));
      await t.pump();
      await choDen(t, find.text('Huỷ kết bạn'));
      expect(find.text('Nhắn tin'), findsOneWidget);
      expect(find.text('Gọi điện'), findsOneWidget);
      expect(find.text('Gọi video'), findsOneWidget);
      expect(find.text('Xóa khỏi nhóm'), findsNothing);
      await luuAnh(t, khung, 'chat-the-thanh-vien-${rong.toInt()}');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Đầu khung gọn, thẻ cuộc gọi, nhắc tên, chọn nhiều $rong', (
      t,
    ) async {
      final khung = await dung(t, rong, ChatDetailScreen(conversation: nhom()));
      await choDen(t, find.text('Tin cần ẩn'));
      // Một nút gọi và một nút thông tin, không còn hàng nút chồng lấn.
      expect(find.byKey(const ValueKey('goi-nhom')), findsOneWidget);
      expect(find.byTooltip('Thông tin cuộc trò chuyện'), findsOneWidget);
      expect(find.byTooltip('Tìm tin nhắn'), findsNothing);
      expect(find.text('Hẹn họp'), findsNothing);
      // Tin cuộc gọi là thẻ có nút, không lộ đường link.
      expect(find.byKey(const ValueKey('the-goi-4')), findsOneWidget);
      expect(find.textContaining('goi-nhom.php'), findsNothing);
      // Chỉ tin mới nhất có nút bày tỏ cảm xúc.
      expect(find.byKey(const ValueKey('react-3')), findsNothing);
      expect(find.byKey(const ValueKey('react-4')), findsOneWidget);
      await luuAnh(t, khung, 'chat-man-hinh-nhom-${rong.toInt()}');

      await t.tap(find.byKey(const ValueKey('goi-nhom')));
      await t.pumpAndSettle();
      for (final label in ['Gọi thoại', 'Gọi video', 'Hẹn họp']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('3 thành viên'), findsNothing);
      expect(find.text('2 thành viên'), findsWidgets);
      await luuAnh(t, khung, 'chat-chon-cuoc-goi-${rong.toInt()}');
      Navigator.of(t.element(find.text('Hẹn họp'))).pop();
      await t.pumpAndSettle();
      expect(find.text('Hẹn họp'), findsNothing);
      await t.enterText(find.byType(TextField), 'nhờ @');
      await t.pump();
      expect(find.text('@Chat – nhờ Trợ lý AI'), findsOneWidget);
      await luuAnh(t, khung, 'chat-nhac-ten-${rong.toInt()}');
      final ten = find.text('Đồng Nghiệp Mẫu').last;
      await t.ensureVisible(ten);
      await t.tap(ten);
      await t.pump();
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'nhờ @Đồng Nghiệp Mẫu ',
      );

      await t.longPress(find.text('Tin cần ẩn'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Thêm…'));
      await t.tap(find.text('Thêm…'));
      await t.pumpAndSettle();
      await t.tap(find.text('Chọn nhiều'));
      await t.pumpAndSettle();
      expect(find.text('Đã chọn 1'), findsOneWidget);
      await luuAnh(t, khung, 'chat-chon-nhieu-${rong.toInt()}');
      await t.tap(find.byTooltip('Bỏ chọn'));
      await t.pumpAndSettle();
      expect(find.text('Đã chọn 1'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('Danh bạ, mã QR của tôi và danh sách trò chuyện $rong', (
      t,
    ) async {
      var khung = await dung(t, rong, const BanBeScreen());
      await choDen(t, find.text('Bạn bè (1)'));
      expect(find.text('Lời mời (1)'), findsOneWidget);
      expect(find.byTooltip('Gọi video cho Đồng Nghiệp Mẫu'), findsOneWidget);
      await luuAnh(t, khung, 'chat-danh-ba-${rong.toInt()}');
      await t.tap(find.text('Lời mời (1)'));
      await t.pumpAndSettle();
      expect(find.text('Đồng ý'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());

      khung = await dung(
        t,
        rong,
        MaQrScreen(
          tieuDe: 'Mã QR của tôi',
          ten: 'Người Mẫu',
          noiDung: '$tienToQrBan${'a' * 32}',
          huongDan: 'Đưa mã này cho đồng nghiệp để kết bạn.',
        ),
      );
      await t.pumpAndSettle();
      await luuAnh(t, khung, 'chat-ma-qr-${rong.toInt()}');
      await t.pumpWidget(const SizedBox.shrink());

      khung = await dung(t, rong, const ChatListScreen());
      await choDen(t, find.text('Nhóm mẫu'));
      expect(find.byType(FloatingActionButton), findsNothing);
      await luuAnh(t, khung, 'chat-hop-thu-${rong.toInt()}');
      await t.tap(find.byKey(const ValueKey('chat-them')));
      await t.pumpAndSettle();
      for (final muc in [
        'Thêm bạn',
        'Tạo nhóm',
        'Quét mã QR',
        'Mã QR của tôi',
        'Cloud của tôi',
      ]) {
        expect(find.text(muc), findsOneWidget, reason: muc);
      }
      await luuAnh(t, khung, 'chat-danh-sach-${rong.toInt()}');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 5));
    });
  }

  test('Mã QR Chat chỉ nhận đúng tiền tố và 32 ký tự', () {
    final ma = 'ab12' * 8;
    expect(tachMa(' $tienToQrBan$ma ', tienToQrBan), ma);
    expect(tachMa('$tienToQrNhom$ma', tienToQrBan), isNull);
    expect(tachMa('$tienToQrBan${ma}0', tienToQrBan), isNull);
    expect(tachMa('https://viettelkhuvuc.com/', tienToQrNhom), isNull);
  });
}
