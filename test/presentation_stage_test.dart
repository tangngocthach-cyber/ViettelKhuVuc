import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/config.dart';
import 'package:vinhhung_app/screens/webview_screen.dart';
import 'package:vinhhung_app/utils/workspace_web.dart';

void main() {
  const site = AppConfig.baseUrl;
  const admin = '$site/admin/thu-cuoc-dashboard.php';

  test('Chỉ Bảng tin được xoay ngang. PDF giữ hướng của thiết bị', () {
    for (final raw in [
      '$site/bang-tin.php?app=1#slide',
      '$admin?ngay=2026-01-01&bangtin=1&app=1',
    ]) {
      final page = Uri.parse(raw);
      expect(WorkspaceWeb.stageMode(page), 'landscape');
      expect(WorkspaceWeb.stageCheck(page, 'landscape'), isNotNull);
      expect(WorkspaceWeb.stageCheck(page, 'full'), isNull);
      expect(WorkspaceWeb.stageCheck(page, 'exit'), isNotNull);
      expect(WorkspaceWeb.stageCheck(page, 'reload'), isNull);
      expect(WorkspaceWeb.leaveStage(page), contains('window.VkvExitStage'));
    }
    final lesson = Uri.parse('$site/khoa-hoc-chi-tiet.php?id=7&app=1');
    expect(WorkspaceWeb.stageMode(lesson), 'full');
    expect(WorkspaceWeb.stageCheck(lesson, 'landscape'), isNull);
    expect(WorkspaceWeb.stageCheck(lesson, 'full'), isNotNull);
    expect(WorkspaceWeb.stageCheck(lesson, 'exit'), isNotNull);
    expect(WorkspaceWeb.leaveStage(lesson), contains('document.exitFullscreen'));
  });

  test('Không bật kênh ở trang khác, tên miền khác hay tham số mơ hồ', () {
    expect(WorkspaceWeb.stageMode(null), isNull);
    final origin = Uri.parse(site);
    for (final raw in [
      '$site/bang-tin.php/extra',
      '$site/tai-lieu-xem.php',
      '$site/bang-tin-cau-hinh.php',
      '$site/e-hoc-lam-bai.php?id=3',
      admin,
      '$admin?bangtin=0',
      '$admin?bangtin=1&bangtin=0',
      '$admin?bangtin=1&bangtin=1',
      '$admin?bangtin=1x',
      'http://${origin.host}/bang-tin.php',
      'https://${origin.host}.example.org/bang-tin.php',
      'https://${origin.host}:8443/bang-tin.php',
      'https://invalid@${origin.host}/khoa-hoc-chi-tiet.php',
    ]) {
      final page = Uri.parse(raw);
      expect(WorkspaceWeb.stageMode(page), isNull, reason: raw);
      expect(WorkspaceWeb.leaveStage(page), isNull);
      for (final command in ['landscape', 'full', 'exit']) {
        expect(WorkspaceWeb.stageCheck(page, command), isNull);
      }
    }
  });

  test('Lệnh chỉ kiểm tra tài liệu chính và không sao chép tham số', () {
    final page = Uri.parse('$admin?bangtin=1&filter=do-not-copy');
    final script = WorkspaceWeb.stageCheck(page, 'landscape')!;
    expect(script, contains('window.top !== window'));
    expect(script, contains('location.origin'));
    expect(script, contains('location.pathname'));
    expect(script, contains('dataset.vkvStage'));
    expect(script, isNot(contains('do-not-copy')));
    expect(WorkspaceWeb.stageCheck(page, 'landscape;alert(1)'), isNull);
  });

  testWidgets('Thoát trả lại xoay tự động và thanh hệ thống', (tester) async {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await WebViewScreen.setStageChrome('invalid');
    expect(calls, isEmpty);
    for (final mode in <String?>['landscape', null, 'full', null]) {
      calls.clear();
      await WebViewScreen.setStageChrome(mode);
      final args = {for (final c in calls) c.method: c.arguments};
      expect(args['SystemChrome.setPreferredOrientations'], mode == 'landscape'
          ? ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight']
          : <String>[]);
      expect(args['SystemChrome.setEnabledSystemUIMode'], mode == null
          ? 'SystemUiMode.edgeToEdge'
          : 'SystemUiMode.immersiveSticky');
    }
  });
}
