import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/screens/congdong_tab.dart';
import 'package:vinhhung_app/utils/workspace_web.dart';

void main() {
  test('Ẩn cả bản đồ, tạo mới và danh sách khi chưa có quyền', () {
    expect(chamTuItems(canUse: false, openList: () {}), isEmpty);
  });

  test('Hai lối mở đúng trang web và một lối quản lý cũ', () {
    int opens = 0;
    final items = chamTuItems(canUse: true, openList: () => opens++);
    expect(items.map((i) => i.url), [
      AppConfig.urlBanDoChamTu, AppConfig.urlChonViTriChamTu, null,
    ]);
    expect(items.last.onTap, isNotNull);
    items.last.onTap!();
    expect(opens, 1);
    for (final i in items.take(2)) {
      expect(WorkspaceWeb.title(Uri.parse(i.url!)), i.label);
    }
  });

  test('Chấm tủ dùng vé mới, không đưa token cũ vào đích', () {
    for (final uri in [AppConfig.urlBanDoChamTu, AppConfig.urlChonViTriChamTu]) {
      final page = Uri.parse(WorkspaceWeb.embedded(
        '$uri?token=old&ticket=old&access_token=old&filter=x&filter=y', false,
      ));
      expect(WorkspaceWeb.cabinet(page), isTrue);
      expect(page.queryParameters['app'], '1');
      expect(page.queryParameters['giao_dien'], 'sang');
      expect(page.queryParametersAll['filter'], ['x', 'y']);
      expect(page.toString(), isNot(contains('old')));
      final login = WorkspaceWeb.login(page, 'one-use');
      expect(login.queryParameters['ticket'], 'one-use');
      expect(login.queryParameters['redirect'], startsWith(page.path));
      expect(login.queryParameters['redirect'], isNot(contains('one-use')));
    }
  });

  test('Phân biệt miền, trang admin và các bản đồ khác', () {
    for (final raw in [
      AppConfig.urlBanDoHopCap, AppConfig.urlBanDoKhachHang,
      AppConfig.urlChonViTriDonGian,
      '${AppConfig.baseUrl}/admin/ban-do-cham-tu.php',
      'https://example.org/chon-vi-tri-cham-tu.php',
      'http://viettelkhuvuc.com/ban-do-cham-tu.php',
    ]) {
      expect(WorkspaceWeb.cabinet(Uri.parse(raw)), isFalse);
      expect(WorkspaceWeb.embedded(raw, true), raw);
    }
  });
}
