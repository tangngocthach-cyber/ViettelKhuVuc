import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/screens/android_thach_download.dart';

void main() {
  test(
    'Tải bản Android công khai đúng nguồn và không đính kèm dữ liệu đăng nhập',
    () {
      final apk = Uri.parse(AndroidThachDownload.apk);
      expect(apk.scheme, 'https');
      expect(apk.host, 'raw.githubusercontent.com');
      expect(
        apk.path,
        endsWith('/phan-mem/android-thach/AndroidThach-2.0.4.apk'),
      );
      expect(apk.hasQuery, isFalse);
      expect(apk.userInfo, isEmpty);
      expect(
        Uri.parse(AndroidThachDownload.site).path,
        '/tai-android-thach.php',
      );
      expect(Uri.parse(AndroidThachDownload.github).host, 'github.com');
    },
  );

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.windows,
  ]) {
    testWidgets('Hiển thị bộ cài phù hợp trên $platform', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: AndroidThachDownload())),
        );
        await tester.pumpAndSettle();
        expect(find.text('Android Thạch'), findsOneWidget);
        expect(
          find.text('Tải APK cho Android'),
          platform == TargetPlatform.android ? findsOneWidget : findsNothing,
        );
        expect(find.text('Tất cả bộ cài và hướng dẫn'), findsOneWidget);
        expect(find.text('Xem trên GitHub'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
