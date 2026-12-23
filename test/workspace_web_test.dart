import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/utils/workspace_web.dart';

void main() {
  const base = AppConfig.baseUrl;

  test('Các trang nhúng giữ bộ lọc, mã bài, màu và mục đang xem', () {
    for (final path in WorkspaceWeb.titles.keys) {
      final page = Uri.parse(WorkspaceWeb.embedded(
          '$base$path?id=5&filter=A&filter=B&app=0#bai-2', true));
      expect(page.queryParameters['app'], '1');
      expect(page.queryParameters['giao_dien'], 'toi');
      expect(page.queryParameters['id'], '5');
      expect(page.queryParametersAll['filter'], ['A', 'B']);
      expect(page.fragment, 'bai-2');
      expect(WorkspaceWeb.title(page), WorkspaceWeb.titles[path]);
    }
  });

  test('Không thay đổi màn khác, liên kết bên ngoài hay URL tải', () {
    for (final raw in [
      '$base/index.php?hoi_dap=1',
      '$base/ban-do-hop-cap.php',
      '$base/excel-tai-xuong.php?id=3',
      'https://example.org/khoa-hoc.php',
      'https://user@viettelkhuvuc.com/khoa-hoc.php',
      'https://viettelkhuvuc.com:8443/e-tai-lieu.php',
      'http://viettelkhuvuc.com/khoa-hoc.php',
    ]) {
      expect(WorkspaceWeb.embedded(raw, false), raw);
    }
  });

  test('Phân biệt xem trước HTML, tải Excel và ảnh chứng chỉ', () {
    for (final item in [
      '/tai-lieu-tai-xuong.php?id=1&file=2', '/excel-tai-xuong.php?id=42',
      '/assets/certificate.png', '/bai-giang.mp4', '/Dulieu.XLSX?ver=2',
    ]) {
      expect(WorkspaceWeb.download(Uri.parse('$base$item')), isTrue);
    }
    for (final item in [
      '$base/tai-lieu-xem.php?id=1&file=2', '$base/tien-ich-noi-bo.php',
      'https://example.org/tai-lieu-tai-xuong.php?id=1', '$base/other.php?id=report.pdf',
    ]) {
      expect(WorkspaceWeb.download(Uri.parse(item)), isFalse);
    }
  });

  test('Giữ chính xác đích xác thực, không phát vé ra ngoài hệ thống', () {
    final target = Uri.parse('$base/tai-lieu-xem.php?id=42&file=0#p1');
    final gate = WorkspaceWeb.login(target, 'one+use/value=');
    expect(gate.queryParameters['ticket'], 'one+use/value=');
    expect(gate.queryParameters['redirect'], '/tai-lieu-xem.php?id=42&file=0#p1');
    expect(() => WorkspaceWeb.login(Uri.parse('https://example.org/page.php'), 'one'), throwsFormatException);
    expect(() => WorkspaceWeb.login(target, ''), throwsFormatException);
  });

  test('Tên tệp tiếng Việt, tên dành riêng và đường dẫn không hợp lệ', () {
    final source = Uri.parse('$base/excel-tai-xuong.php?id=2');
    expect(WorkspaceWeb.filename(source, "attachment; filename*=UTF-8''B%C3%A1o%20c%C3%A1o.xlsx", null),
        'Báo cáo.xlsx');
    expect(WorkspaceWeb.filename(source, 'attachment; filename="../CON.xlsx"', null), 'vkv-CON.xlsx');
    expect(WorkspaceWeb.filename(source, null, 'application/pdf'), 'tai-lieu.pdf');
    expect(() => WorkspaceWeb.filename(source, 'filename="abc.exe"', null), throwsFormatException);
  });

  test('Chỉ chặn rời trang làm bài, không chặn xem kết quả', () {
    expect(WorkspaceWeb.quiz(Uri.parse('$base/e-hoc-lam-bai.php?id=1')), isTrue);
    expect(WorkspaceWeb.quiz(Uri.parse('$base/e-hoc-ket-qua.php?response_id=1')), isFalse);
  });
}
