import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/bill_cuoc_khach_hang.dart';
import 'package:vinhhung_app/widgets/bill_subscriber_detail.dart';
import 'package:vinhhung_app/widgets/cabinet_photo.dart';
import 'package:vinhhung_app/theme.dart';

void main() {
  test('Số HĐ và mã HĐ là hai trường độc lập', () {
    final kh = BillCuocKhachHang.fromJson({'so_hop_dong': 'HD-TEST-01', 'ma_hop_dong': 'MA-TEST-99'});
    expect(kh.soHopDong, 'HD-TEST-01');
    expect(kh.maHopDong, 'MA-TEST-99');
    expect(BillCuocKhachHang.fromJson({'so_hop_dong':'HD-TEST-01'}).maHopDong, isEmpty);
  });
  test('Ảnh cục bộ, Drive, dữ liệu thiếu và URL không tin cậy', () {
    expect(CabinetPhotoSource.parse('/uploads/demo.jpg').kind, CabinetPhotoKind.image);
    expect(CabinetPhotoSource.parse('https://drive.google.com/file/d/DEMO_FILE_123456/view').kind, CabinetPhotoKind.drive);
    expect(CabinetPhotoSource.parse('https://drive.google.com/open?id=DEMO_FILE_123456').uri!.path, '/file/d/DEMO_FILE_123456/view');
    final shared = CabinetPhotoSource.parse('https://drive.google.com/uc?export=view&id=DEMO_FILE_123456');
    expect(shared.previewUri?.host, 'drive.google.com');
    expect(shared.previewUri?.path, '/thumbnail');
    expect(shared.previewUri?.queryParameters['id'], 'DEMO_FILE_123456');
    expect(CabinetPhotoSource.parse('https://drive.google.com/file/d/DEMO_FILE_123456/view').previewUri, isNull);
    for (final value in ['', '//evil.example/x.png', 'https://evil.example/x.png', 'http://viettelkhuvuc.com/x.png', 'https://drive.google.com.evil.example/file/d/DEMO_FILE_123456/view', 'https://viettelkhuvuc.com/admin/action.php']) {
      expect(CabinetPhotoSource.parse(value).kind, CabinetPhotoKind.unavailable);
    }
  });
  testWidgets('Chi tiết thuê bao, bố cục nhỏ và ảnh Drive có thông báo', (t) async {
    const capture = bool.fromEnvironment('VKV_PREVIEW');
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final boundary = GlobalKey();
    if (capture) {
      await t.runAsync(() async {
        final dir = Directory('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts');
        if (dir.existsSync()) {
          for (final family in ['Roboto', 'MaterialIcons']) {
            final loader = FontLoader(family);
            for (final file in dir.listSync().whereType<File>()) {
              if (file.uri.pathSegments.last.startsWith('$family-') && file.path.endsWith('.ttf') && !file.path.contains('Italic')) {
                loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
              }
            }
            await loader.load();
          }
        }
      });
    }
    Future<void> open(Widget child) async {
      await t.pumpWidget(RepaintBoundary(key: boundary, child: MaterialApp(theme: AppTheme.light, home: Scaffold(body: child))));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    Future<void> save(String name) async {
      if (!capture) return;
      final view = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await view.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/utility-preview')..createSync(recursive: true);
        File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    final customer = BillCuocKhachHang.fromJson({
      'ten_khach_hang':'KHÁCH HÀNG MẪU', 'so_tb':'TB-DEMO-01',
      'so_hop_dong':'HD-TEST-01', 'ma_hop_dong':'MA-TEST-99',
      'dich_vu':'Internet mẫu', 'loai_thue_bao':'FTTH', 'ma_hop_cap':'TEST-01',
      'tong_cuoc':180000, 'da_thu':1,
    });
    await open(BillSubscriberDetail(customer: customer));
    expect(find.text('Số HĐ'), findsOneWidget);
    expect(find.text('Mã HĐ'), findsOneWidget);
    expect(find.text('MA-TEST-99'), findsOneWidget);
    await save('08-Chi-tiet-thue-bao');
    await open(const Center(child: CabinetPhoto(raw: 'https://drive.google.com/file/d/DEMO_FILE_123456/view', width: 240, height: 220, full: true)));
    expect(find.text('Mở ảnh Google Drive'), findsOneWidget);
    await save('09-Anh-Drive-trang-thai-quyen');
    await open(const Center(child: CabinetPhoto(raw: '', width: 96, height: 108)));
    expect(find.text('Chưa có ảnh'), findsOneWidget);
  });
}
