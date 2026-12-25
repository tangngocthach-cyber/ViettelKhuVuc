import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/services/access_status.dart';
import 'package:vinhhung_app/services/bang_tin_service.dart';
import 'package:vinhhung_app/services/cham_tu_service.dart';
import 'package:vinhhung_app/services/cong_cu_app_service.dart';
import 'package:vinhhung_app/services/notice_route.dart';
import 'package:vinhhung_app/services/workspace_access.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Phân quyền đúng tài khoản, tách riêng quyền hạ tầng', () {
    const fixture = '{"success":true,"user":{"id":10,"features":'
        '{"kpi":true,"result":false,"crm":"true","hopCap":true,'
        '"chamTu":true},"cham_tu_admin":true}}';
    final allowed = WorkspaceAccess.decode(200, fixture, '10');
    expect(allowed.status, AccessStatus.ok);
    expect(allowed.allows('kpi'), isTrue);
    expect(allowed.allows('chamTu'), isTrue);
    for (final key in ['hopCap', 'crm', 'result', 'unknown']) {
      expect(allowed.allows(key), isFalse, reason: key);
    }
    expect(WorkspaceAccess.decode(200, fixture, '11').allows('kpi'), isFalse);
    expect(WorkspaceAccess.decode(200, '{}', '10').status, AccessStatus.invalid);
    expect(WorkspaceAccess.decode(401, fixture, '10').status, AccessStatus.session);
    expect(WorkspaceAccess.decode(403, fixture, '10').status, AccessStatus.denied);
  });

  test('Phân biệt danh mục bán hàng đã tắt và dữ liệu thiếu', () {
    WorkspaceAccess catalog(String items) => WorkspaceAccess.decode(200,
        '{"success":true,"user":{"id":1,"features":{"numbers":true},"categories":$items}}', '1');
    expect(catalog('[]').categories, isEmpty);
    expect(catalog('null').categories, isNull);
    expect(catalog('[{"id":18,"name":"Test"}]').categories, {18: 'Test'});
    expect(catalog('[{"id":"?","name":"Test"}]').categories, isNull);
    expect(catalog('[]').allows('numbers'), isTrue);
  });

  test('Chấm tủ chỉ báo rỗng sau phản hồi hợp lệ', () async {
    Future<AccessStatus> read(int code, String body) async {
      final response = await ChamTuService.layDanhSach(
        readToken: () async => 'test',
        client: MockClient((req) async {
          expect(req.url.queryParameters['tu_khoa'], 'xã mẫu');
          expect(req.url.queryParameters['loai_tu'], 'tu_8');
          return http.Response(body, code);
        }),
        tuKhoa: 'xã mẫu', loaiTu: 'tu_8',
      );
      expect(response.danhSach, isEmpty);
      return response.status;
    }
    const empty = '{"success":true,"data":[]}';
    expect(await read(200, empty), AccessStatus.ok);
    expect(await read(200, '{"success":true}'), AccessStatus.invalid);
    expect(await read(200, 'invalid'), AccessStatus.invalid);
    expect(await read(503, empty), AccessStatus.invalid);
    expect(await read(401, empty), AccessStatus.session);
    expect(await read(403, empty), AccessStatus.denied);
    final offline = await ChamTuService.layDanhSach(
      readToken: () async => 'test',
      client: MockClient((_) async => throw TimeoutException('offline')),
    );
    expect(offline.status, AccessStatus.network);
    var token = 'one';
    final expired = await ChamTuService.layDanhSach(
      readToken: () async => token,
      client: MockClient((_) async {
        token = 'two';
        return http.Response(empty, 200);
      }),
    );
    expect(expired.status, AccessStatus.session);
  });

  test('Danh mục được tắt khác với chưa đồng bộ hoặc lỗi định dạng', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await CongCuAppService.docDaLuu(), isNull);
    expect(CongCuAppService.parse([]), isEmpty);
    expect(CongCuAppService.parse({}), isNull);
    final item = CongCuAppService.macDinh.first.toJson();
    expect(CongCuAppService.parse([item]), hasLength(1));
    expect(CongCuAppService.parse([{...item, 'url': 'https://example.invalid'}]), isNull);
    expect(CongCuAppService.parse([item, {}]), isNull);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cong_cu_app_ds_v1', '[]');
    expect(await CongCuAppService.docDaLuu(), isEmpty);
  });

  test('Bảng tin phân biệt mất kết nối với bị thu hồi', () async {
    Future<AccessStatus> access(MockClient client) =>
        BangTinService.check(client: client, readToken: () async => 'test');
    expect(await access(MockClient((_) async => throw http.ClientException('offline'))),
        AccessStatus.network);
    expect(await access(MockClient((_) async => http.Response('', 403))), AccessStatus.denied);
    expect(await access(MockClient((_) async => http.Response('', 401))), AccessStatus.session);
    expect(await access(MockClient((_) async => http.Response('{}', 200))), AccessStatus.invalid);
  });

  test('Thông báo chỉ đi đến màn có sẵn, chỉ chấp nhận ngày hợp lệ', () {
    for (final route in {
      'bang_tin': AppConfig.urlBangTin,
      'giao_viec': AppConfig.urlNhapKetQua,
      'checklist': AppConfig.urlChecklistHangNgay,
    }.entries) {
      expect(NoticeRoute.parse({'type': route.key})?.url, route.value);
      expect(NoticeRoute.parse({'type': route.key, 'ngay': '2028-02-29',
        'url': 'https://example.invalid'})?.url, '${route.value}?ngay=2028-02-29');
    }
    for (final day in ['2027-02-29', '2026-01-01&id=4', 'abc', '2026-13-01']) {
      expect(NoticeRoute.parse({'type': 'giao_viec', 'ngay': day}), isNull);
    }
    expect(NoticeRoute.parse({'type': 'https://example.invalid'}), isNull);
    expect(NoticeRoute.parse({'type': 'bang_tin', 'conversation_id': '2'}), isNull);
  });
}
