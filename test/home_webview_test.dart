import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/services/cong_cu_app_service.dart';
import 'package:vinhhung_app/screens/trangchu_tab.dart';
import 'package:vinhhung_app/services/access_status.dart';
import 'package:vinhhung_app/services/workspace_access.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:vinhhung_app/utils/workspace_web.dart';

void main() {
  const base = AppConfig.baseUrl;
  test('Các lối vào Trang chủ giữ tiêu đề gốc và nhận chế độ nhúng', () {
    for (final path in WorkspaceWeb.homePages) {
      for (final dark in [true, false]) {
        final raw = '$base$path?cat=6&filter=A&filter=B&app=0#camera';
        final page = Uri.parse(WorkspaceWeb.embedded(raw, dark));
        expect(page.queryParametersAll['app'], ['1']);
        expect(page.queryParameters['giao_dien'], dark ? 'toi' : 'sang');
        expect(page.queryParameters['cat'], '6');
        expect(page.queryParametersAll['filter'], ['A', 'B']);
        expect(page.fragment, 'camera');
        expect(WorkspaceWeb.title(page), isNull);
        expect(WorkspaceWeb.embedded(page.toString(), dark), page.toString());
      }
    }
  });
  test('Không sửa đường dẫn nhạy cảm, trình tải hoặc Hỏi đáp', () {
    for (final raw in [
      '$base/index.php?hoi_dap=1', '$base/index.php?chuyen_trang=1',
      '$base/tin-tuc.php?sig=123', '$base/lien-he.php?ticket=test',
      '$base/phan-mem/tai.php?pm=thachlink', '$base/api/cong-cu/ds-app.php',
      '$base:444/san-pham.php', 'https://example.org/gio-hang.php',
      'http://viettelkhuvuc.com/lien-he.php',
    ]) {
      expect(WorkspaceWeb.embedded(raw, true), raw);
    }
  });
  test('Tải bộ cài đúng máy chủ và đúng ba trường, không kèm vé', () {
    const link = '$base/phan-mem/tai.php?pm=thachlink&v=1.0.0-beta.2&tep=ThachLinkPro-1.0.0-beta.2-Android.apk';
    for (final suffix in ['apk', 'exe', 'dmg', 'deb', 'tar.xz', 'zip']) {
      expect(WorkspaceWeb.installer(Uri.parse(link.replaceFirst('.apk', '.$suffix'))), isTrue);
    }
    for (final raw in [
      '$link&ticket=123', '$link&tep=Hai.exe', '$link#ticket', '$link.php',
      link.replaceFirst('ThachLinkPro', '..%2Fdata'), link.replaceFirst('https:', 'http:'),
      link.replaceFirst(base, 'https://example.org'), link.replaceFirst(base, '$base:444'),
      link.replaceFirst('pm=', 'x='), link.replaceFirst('/phan-mem/', '/admin/'),
    ]) {
      expect(WorkspaceWeb.installer(Uri.parse(raw)), isFalse);
    }
  });

  test('Danh sách công cụ cũ và danh sách có Trung tâm đều hợp lệ', () {
    final old = CongCuAppService.macDinh.map((e) => e.toJson()).toList();
    final tools = CongCuAppService.parse([...old, {
      'ma':'trung-tam-phan-mem', 'ten':'Trung tâm phần mềm',
      'mo_ta':'ThachLink, ThachMedia, Android Thạch',
      'url':'$base/phan-mem/index.php?app=1',
    }]);
    expect(tools, hasLength(old.length + 1));
    expect(tools!.last.urlMo(true), '$base/phan-mem/index.php?app=1&giao_dien=toi');
    expect(CongCuAppService.parse(old)!.where((e)=>e.ma=='trung-tam-phan-mem'), isEmpty);
  });
  test('Giữ chế độ nhúng từ Camera đến chi tiết và tìm kiếm GET', () {
    final page = Uri.parse('$base/san-pham.php?cat=6&app=1');
    for (final dark in [true, false]) {
      final script = WorkspaceWeb.homeNavigation(page, dark)!;
      expect(script, contains('/san-pham-chi-tiet.php'));
      expect(script, contains(dark ? "const theme = 'toi'" : "const theme = 'sang'"));
      expect(script, contains("params.set('app', '1')"));
      expect(script, contains("form.method !== 'get'"));
      expect(script, isNot(contains('cat=6')));
    }
  });
  test('Chỉ gắn điều hướng trên trang nhúng nội bộ hợp lệ', () {
    expect(WorkspaceWeb.homeNavigation(null, false), isNull);
    for (final url in [
      '$base/san-pham.php?cat=6', '$base/san-pham.php?app=0',
      '$base/index.php?app=1&hoi_dap=1', '$base/tin-tuc.php?app=1&Ticket=abc',
      '$base/phan-mem/index.php?app=1', '$base/admin/index.php?app=1',
      '$base/san-pham.php?app=1&action=submit', '$base:444/tin-tuc.php?app=1',
      'https://example.org/gio-hang.php?app=1',
    ]) {
      expect(WorkspaceWeb.homeNavigation(Uri.parse(url), true), isNull);
    }
  });
  const capture = bool.fromEnvironment('VKV_PREVIEW');
  testWidgets('Trang chủ có Camera, Giỏ hàng và đủ ba nút thông tin', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final boundary = GlobalKey();
    if (capture) {
      await t.runAsync(() async {
        final root = Platform.environment['FLUTTER_ROOT'];
        final dir = Directory('$root/bin/cache/artifacts/material_fonts');
        if (dir.existsSync()) {
          for (final family in ['Roboto', 'MaterialIcons']) {
            final loader = FontLoader(family);
            for (final file in dir.listSync().whereType<File>()) {
              final name = file.uri.pathSegments.last;
              if (name.startsWith('$family-') &&
                  !name.contains('Italic') &&
                  (name.endsWith('.ttf') || name.endsWith('.otf'))) {
                loader.addFont(
                  Future.value(ByteData.sublistView(file.readAsBytesSync())),
                );
              }
            }
            await loader.load();
          }
        }
      });
    }


    Future<void> save(String name) async {
      if (!capture) return;
      final view =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await view.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/utility-preview')
          ..createSync(recursive: true);
        File(
          '${dir.path}/$name.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }


    for (final width in [320.0, 390.0, 430.0, 844.0]) {
      for (final dark in [false, true]) {
        t.view.physicalSize = Size(width, width == 844 ? 390 : 844);
        await t.pumpWidget(RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark : AppTheme.light,
            home: const TrangChuTab(catalog: WorkspaceAccess(AccessStatus.ok, {'numbers'}, {
              6:'Camera an ninh Home Camera', 1:'Internet Cáp Quang FTTH',
              2:'Combo Internet - Truyền hình - Camera', 3:'Di động trả trước',
              4:'Di động trả sau', 5:'Dịch vụ 5G', 7:'Thiết bị đầu cuối Viettel',
              8:'Giải pháp Doanh nghiệp',
            })),
          ),
        ));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        final list = find.byType(ListView).first;
        final scroll = find.descendant(of: list, matching: find.byType(Scrollable)).first;
        final pos = t.state<ScrollableState>(scroll).position;
        pos.jumpTo(0);
        await t.pump();
        expect(find.text('Camera an ninh Home Camera'), findsWidgets);
        expect(find.text('Sơ đồ trang chủ'), findsNothing);
        expect(find.text('Xem chức năng theo nhóm'), findsNothing);
        final grid = t.widget<GridView>(find.byType(GridView).first);
        final layout = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(layout.crossAxisCount, width == 320 ? 3 : width == 844 ? 5 : 4);
        expect(layout.mainAxisExtent, lessThan(114));
        final name = 'Trang-chu-${width.toInt()}-${dark ? 'toi' : 'sang'}';
        if (width == 390 || width == 844) await save(name);
        if (width == 390) expect(find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == 'Tài khoản'), findsWidgets);
        pos.jumpTo(pos.maxScrollExtent);
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        for (final title in ['Tin tức','Chính sách','Liên hệ','Trung tâm Hướng dẫn','Trung tâm phần mềm']) {
          expect(find.text(title), findsWidgets);
        }
        if (width == 390) {
          final box = t.getRect(find.text('Liên hệ').first);
          expect(box.right, lessThanOrEqualTo(width));
        }
        await t.scrollUntilVisible(find.text('Giỏ hàng'), -140, scrollable: scroll);
        if (width == 390) await save('$name-thong-tin');
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
