import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/screens/congdong_tab.dart';
import 'package:vinhhung_app/screens/qr_scanner_screen.dart';
import 'package:vinhhung_app/services/qr_service.dart';
import 'package:vinhhung_app/theme.dart';
import 'package:zxing2/qrcode.dart' as zx;

void main() {
  test('Chỉ cho phép xem trước URL web có tên miền rõ ràng', () {
    for (final text in [
      'javascript:alert(1)',
      'tel:0123',
      'file:///tmp/test',
      'https://user@site.vn',
      'https://@site.vn',
      'https://site.vn:77777',
      'https://site.vn\u202e.com',
      '//site.vn',
      r'https://abc\@def',
      'WIFI:T:WPA;S:Test;;',
    ]) {
      expect(qrWebLink(text), isNull, reason: text);
    }
    expect(
      qrWebLink('https://viettelkhuvuc.com/a?b=24')?.host,
      'viettelkhuvuc.com',
    );
    expect(qrWebLink('http://example.org')?.scheme, 'http');
  });

  test('Đọc QR thực từ JPG và PNG, cả mã đảo màu', () {
    const label = 'https://viettelkhuvuc.com/khoa-hoc.php';
    final code = zx.Encoder.encode(label, zx.ErrorCorrectionLevel.m).matrix!;
    for (final dark in [false, true]) {
      final source = img.Image(
        width: (code.width + 8) * 6,
        height: (code.height + 8) * 6,
      );
      for (final p in source) {
        final x = p.x ~/ 6 - 4, y = p.y ~/ 6 - 4;
        final ink =
            x >= 0 &&
            y >= 0 &&
            x < code.width &&
            y < code.height &&
            code.get(x, y) == 1;
        final v = ink == dark ? 255 : 0;
        p
          ..r = v
          ..g = v
          ..b = v;
      }
      expect(readQrBytes(img.encodePng(source)), label);
      expect(readQrBytes(img.encodeJpg(source)), label);
    }
  });

  test('Ảnh không chứa mã không tạo kết quả giả', () {
    expect(
      readQrBytes(img.encodePng(img.Image(width: 90, height: 90))),
      isNull,
    );
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(1366, 768)]) {
    testWidgets('Lọc tiện ích và đọc QR tại ${size.width}', (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: size.width == 320 ? AppTheme.dark : AppTheme.light,
          home: const CongDongTab(),
        ),
      );
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField), 'quet ma');
      await t.pump();
      expect(find.text('Quét mã QR'), findsOneWidget);
      expect(find.text('Chấm tủ đề xuất'), findsNothing);
      await t.tap(find.text('Quét mã QR'));
      await t.pumpAndSettle();
      expect(find.byType(QrScannerScreen), findsOneWidget);
      expect(find.text('Chọn ảnh có mã QR'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
