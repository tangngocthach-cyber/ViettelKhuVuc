import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/screens/congdong_tab.dart';
import 'package:vinhhung_app/screens/trangchu_tab.dart';
import 'package:vinhhung_app/services/bang_tin_service.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/utils/workspace_web.dart';

void main() {
  test('Không gọi máy chủ nếu chưa đăng nhập', () async {
    var hits = 0;
    final api = MockClient((_) async {
      hits++;
      return http.Response('{}', 200);
    });
    expect(await BangTinService.duocXem(client: api, readToken: () async => null), isFalse);
    expect(hits, 0);
  });

  test('Quyền phải đúng tài khoản, đúng kiểu và còn hiệu lực', () async {
    var session = 'test-a';
    const grant = '{"success":true,"visible":true}';
    var status = 200;
    var body = grant;
    late Uri requested;
    String? auth;
    final api = MockClient((req) async {
      requested = req.url;
      auth = req.headers['Authorization'];
      return http.Response(body, status);
    });
    Future<bool> check() => BangTinService.duocXem(client: api, readToken: () async => session);
    expect(await check(), isTrue);
    expect(requested.toString(), '${AppConfig.baseUrl}/api/auth/bang-tin.php');
    expect(auth, 'Bearer test-a');
    for (final denied in ['{}', 'invalid', '{"success":true,"visible":false}',
      '{"success":true,"visible":1}', '{"success":false,"visible":true}']) {
      body = denied;
      expect(await check(), isFalse);
    }
    body = grant;
    for (final code in [302, 401, 403, 500]) {
      status = code;
      expect(await check(), isFalse);
    }
    final other = MockClient((_) async {
      session = 'test-b';
      return http.Response(grant, 200);
    });
    expect(await BangTinService.duocXem(client: other, readToken: () async => session), isFalse);
    final offline = MockClient((_) async => throw http.ClientException('offline'));
    expect(await BangTinService.duocXem(client: offline, readToken: () async => session), isFalse);
  });

  test('Mở kỳ hôm nay qua phiên web của app', () {
    final page = Uri.parse(WorkspaceWeb.embedded(AppConfig.urlBangTin, true));
    expect(WorkspaceWeb.title(page), 'Bảng tin điều hành');
    expect(page.queryParameters['app'], '1');
    expect(page.queryParameters.containsKey('ngay'), isFalse);
    expect(WorkspaceWeb.login(page, 'test').queryParameters['redirect'], startsWith('/bang-tin.php?'));
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(1366, 768)]) {
    testWidgets('Cộng đồng ẩn, hiện, thu hồi Bảng tin tại ${size.width}', (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      Future<void> show(bool active) async {
        await t.pumpWidget(MaterialApp(
          theme: size.width == 320 ? AppTheme.dark : AppTheme.light,
          home: CongDongTab(hienBangTin: active),
        ));
        await t.pump(const Duration(milliseconds: 200));
      }
      await show(false);
      await t.enterText(find.byType(TextField), 'bang tin');
      await t.pump();
      expect(find.text('Bảng tin điều hành'), findsNothing);
      await show(true);
      expect(find.text('Bảng tin điều hành'), findsOneWidget);
      await show(false);
      expect(find.text('Bảng tin điều hành'), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets('Lối vào Trang chủ tại ${size.width}', (t) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: LoiVaoBangTin())));
      expect(find.text('Bảng tin điều hành'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
