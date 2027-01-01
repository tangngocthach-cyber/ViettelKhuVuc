import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/utils/workspace_web.dart';

void main() {
  test('Hướng dẫn dùng đúng cổng web và không chuyển phiên ra ngoài', () {
    const link = AppConfig.urlTrungTamHuongDan;
    expect(link, 'https://viettelkhuvuc.com/huong-dan/index.php');
    expect(WorkspaceWeb.title(Uri.parse(link)), 'Trung tâm Hướng dẫn');
    expect(Uri.parse(WorkspaceWeb.embedded(link, false)).queryParameters['app'], '1');
    expect(WorkspaceWeb.title(Uri.parse('https://example.org/huong-dan/')), isNull);
  });
  test('Liên kết DEB phiên bản thử từ Trung tâm phần mềm', () {
    const link = 'https://viettelkhuvuc.com/phan-mem/tai.php?pm=thachlink&v=1.0.0-beta.8&tep=thachlink-pro_1.0.0~beta.8_amd64.deb';
    expect(WorkspaceWeb.installer(Uri.parse(link)), isTrue);
    expect(WorkspaceWeb.installer(Uri.parse('$link&token=x')), isFalse);
    expect(WorkspaceWeb.installer(Uri.parse(link.replaceAll('~', '/'))), isFalse);
  });
  const center = AppConfig.urlTrungTamPhanMem;
  test('Mở Trung tâm phần mềm trên tên miền chính thức', () {
    expect(center, 'https://viettelkhuvuc.com/phan-mem/index.php');
    expect(WorkspaceWeb.title(Uri.parse(center)), 'Trung tâm phần mềm');
    expect(WorkspaceWeb.title(Uri.parse('${AppConfig.baseUrl}/phan-mem/')), 'Trung tâm phần mềm');
  });

  test('Năm trang phần mềm có tiêu đề riêng', () {
    const titles = {
      'thachlink': 'ThachLink Pro',
      'thachvoice': 'Thạch Voice AI Studio',
      'thachvoice/dubbing': 'Thạch Dubbing Studio AI',
      'thachmedia': 'ThachMedia Pro',
      'androidthach': 'Android Thạch',
    };
    titles.forEach((slug, name) {
      final page = Uri.parse('${AppConfig.baseUrl}/phan-mem/$slug/?app=1');
      expect(WorkspaceWeb.title(page), name);
    });
  });

  test('Chế độ sáng và tối giữ lại phần mềm đã chọn', () {
    for (final dark in [false, true]) {
      final page = Uri.parse(WorkspaceWeb.embedded('$center?pm=thachlink', dark));
      expect(page.queryParameters['pm'], 'thachlink');
      expect(page.queryParameters['app'], '1');
      expect(page.queryParameters['giao_dien'], dark ? 'toi' : 'sang');
    }
  });

  test('Không gắn phiên ứng dụng vào liên kết bên ngoài', () {
    const outside = 'https://example.org/phan-mem/index.php';
    expect(WorkspaceWeb.title(Uri.parse(outside)), isNull);
    expect(WorkspaceWeb.embedded(outside, true), outside);
  });
}
