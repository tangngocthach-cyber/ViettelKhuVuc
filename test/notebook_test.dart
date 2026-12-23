import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/models/ghi_chu_tu_do.dart';
import 'package:vinhhung_app/screens/ghi_chu_tu_do_editor.dart';
import 'package:vinhhung_app/services/ghi_chu_tu_do_service.dart';
import 'package:vinhhung_app/theme.dart';

class _NotebookPaths extends PathProviderPlatform {
  _NotebookPaths(this.root);
  final Directory root;

  @override
  Future<String> getApplicationDocumentsPath() async => root.path;

  @override
  Future<String> getTemporaryPath() async => root.path;
}

GhiChuTuDo _note(int id, {String? text, bool pinned = false, bool trash = false}) =>
    GhiChuTuDo(
      id: id,
      noiDung: text ?? 'Ghi chú $id',
      ngayTao: DateTime(2026, 1, 1),
      ngayCapNhat: DateTime(2026, 1, 1, 0, id),
      ghim: pinned,
      daXoa: trash,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Sổ ghi chú ngoại tuyến', () {
    late Directory root;
    late File data;
    late PathProviderPlatform original;

    setUp(() {
      original = PathProviderPlatform.instance;
      root = Directory.systemTemp.createTempSync('vkv-notebook-');
      PathProviderPlatform.instance = _NotebookPaths(root);
      SharedPreferences.setMockInitialValues({});
      data = File('${root.path}/so_ghi_chu_tu_do.json');
    });

    tearDown(() {
      PathProviderPlatform.instance = original;
      root.deleteSync(recursive: true);
    });

    test('Đọc sổ 1.4.1, tìm không dấu và giữ ngày sau khi ghim', () async {
      final old = {
        'id': 7,
        'tieu_de': '',
        'noi_dung': '  Điện lực Vĩnh Hưng\nHọp đội kỹ thuật',
        'duong_dan_ve_tay': null,
        'duong_dan_ghi_am': null,
        'giay_ghi_am': null,
        'ngay_tao': '2026-10-22T00:00:00.000',
        'ngay_cap_nhat': '2026-11-03T01:02:03.000',
      };
      await data.writeAsString(jsonEncode([old]));
      final n = (await GhiChuTuDoService.layDanhSach()).single;
      expect(n.ghim, isFalse);
      expect(n.daXoa, isFalse);
      expect(n.ngayLich, isNull);
      expect(n.tieuDeHienThi, 'Điện lực Vĩnh Hưng');
      expect(GhiChuTuDo.boDau(n.noiDung), contains('dien luc vinh hung'));
      expect(GhiChuTuDo.boDau('  ĐỘI KỸ THUẬT  '), 'doi ky thuat');
      expect(GhiChuTuDo.boDau('Vi\u0303nh Hu\u031Bng'), 'vinh hung');
      final dated = GhiChuTuDo.fromJson({...old, 'ngay_lich': '2026-12-23'});
      await GhiChuTuDoService.luu(dated.trangThai(ghim: true));
      final updated = (await GhiChuTuDoService.layDanhSach()).single;
      expect(updated.ghim, isTrue);
      expect(updated.ngayLich, '2026-12-23');
      expect(updated.ngayTao, n.ngayTao);
      expect(updated.noiDung, n.noiDung);
      expect(
        () => GhiChuTuDo.fromJson({...old, 'ngay_lich': '2026-02-30'}),
        throwsFormatException,
      );
    });

    test('Không ghi đè sổ hỏng và tiếp tục sau khi sửa tệp', () async {
      for (final raw in ['[{"id":', jsonEncode([_note(1), _note(1)])]) {
        await data.writeAsString(raw);
        await expectLater(GhiChuTuDoService.layDanhSach(), throwsFormatException);
        await expectLater(GhiChuTuDoService.luu(_note(2)), throwsFormatException);
        await expectLater(GhiChuTuDoService.xoa(1), throwsFormatException);
        expect(await data.readAsString(), raw);
      }
      await data.writeAsString('[]');
      await GhiChuTuDoService.luu(_note(3));
      expect((await GhiChuTuDoService.layDanhSach()).single.id, 3);
    });

    test('Ghi đồng thời không mất dòng, lần ghi cuối thắng, ưu tiên ghim', () async {
      await Future.wait([
        for (var i = 0; i < 12; i++) GhiChuTuDoService.luu(_note(i)),
        GhiChuTuDoService.luu(_note(0, text: 'Mới', pinned: true)),
      ]);
      final notes = await GhiChuTuDoService.layDanhSach();
      expect(notes.length, 12);
      expect(notes.first.id, 0);
      expect(notes.first.noiDung, 'Mới');
      expect(notes[1].id, 11);
      expect(notes.last.id, 1);
      expect(await File('${data.path}.tmp').exists(), isFalse);
    });

    test('Chỉ xóa hẳn trong Thùng rác và giữ tệp còn được dùng', () async {
      final drawing = File(await GhiChuTuDoService.duongDanTepMoi('png'));
      await drawing.writeAsBytes([1, 2, 3]);
      GhiChuTuDo shared(int id) => GhiChuTuDo.fromJson({
        ..._note(id).toJson(),
        'duong_dan_ve_tay': drawing.path,
      });
      await GhiChuTuDoService.luu(shared(1));
      await GhiChuTuDoService.xoa(1);
      expect((await GhiChuTuDoService.layDanhSach()).single.daXoa, isFalse);
      await GhiChuTuDoService.luu(shared(1).trangThai(daXoa: true));
      await GhiChuTuDoService.luu(shared(2));
      await GhiChuTuDoService.xoa(1);
      expect(await drawing.exists(), isTrue);
      final trash = shared(2).trangThai(daXoa: true);
      await GhiChuTuDoService.luu(trash);
      await GhiChuTuDoService.luu(trash.trangThai(daXoa: false));
      expect((await GhiChuTuDoService.layDanhSach()).single.daXoa, isFalse);
      await GhiChuTuDoService.luu(trash);
      await GhiChuTuDoService.xoa(2);
      expect(await drawing.exists(), isFalse);
      expect(await GhiChuTuDoService.layDanhSach(), isEmpty);
    });

    test('Sao lưu qua nhiều khối, giữ chữ, ghi âm, nét vẽ và bỏ thùng rác', () async {
      final png = File(await GhiChuTuDoService.duongDanTepMoi('png'));
      final audio = File(await GhiChuTuDoService.duongDanTepMoi('m4a'));
      await png.writeAsBytes([137, 80, 78, 71, 12]);
      await audio.writeAsBytes([0, 1, 2, 3, 254, 255]);
      final content = 'Họp "A", {1}, [2] \\ nhóm\n' * 3200;
      final note = GhiChuTuDo.fromJson({
        ..._note(1, text: content, pinned: true).toJson(),
        'ngay_lich': '2026-12-23',
        'duong_dan_ve_tay': png.path,
        'duong_dan_ghi_am': audio.path,
        'giay_ghi_am': 15,
      });
      await GhiChuTuDoService.luu(note);
      await GhiChuTuDoService.luu(_note(2, trash: true));
      await GhiChuTuDoService.luu(_note(3));
      final file = await GhiChuTuDoService.xuatBackup();
      final rows = jsonDecode(await file.readAsString()) as List;
      expect(rows.map((n) => n['id']), [1, 3]);
      expect(rows.first.containsKey('duong_dan_ve_tay'), isFalse);
      expect(rows.first.containsKey('duong_dan_ghi_am'), isFalse);
      expect(await GhiChuTuDoService.layLanSaoLuuCuoi(), isNull);
      await GhiChuTuDoService.danhDauSaoLuu();
      expect(await GhiChuTuDoService.layLanSaoLuuCuoi(), isNotNull);
      await data.delete();
      await png.delete();
      await audio.delete();
      await GhiChuTuDoService.luu(_note(4));
      expect(await GhiChuTuDoService.khoiPhucTuFile(file), 2);
      expect(await GhiChuTuDoService.khoiPhucTuFile(file), 0);
      final restored = await GhiChuTuDoService.layDanhSach();
      expect(restored.map((n) => n.id), [1, 4, 3]);
      final first = restored.first;
      expect(first.ghim, isTrue);
      expect(first.ngayLich, note.ngayLich);
      expect(first.noiDung, content);
      expect(first.giayGhiAm, 15);
      expect(await File(first.duongDanVeTay!).readAsBytes(), [137, 80, 78, 71, 12]);
      expect(await File(first.duongDanGhiAm!).readAsBytes(), [0, 1, 2, 3, 254, 255]);
    });

    test('Nhập bản sao 1.4.1 và giữ phiên bản có thời điểm mới hơn', () async {
      final file = File('${root.path}/legacy.json');
      final old = {
        'id': 10,
        'tieu_de': 'Họp cũ',
        'noi_dung': '',
        'duong_dan_ve_tay': '/old/device/drawing.png',
        've_tay_base64': base64Encode([4, 5, 6]),
        've_tay_duoi_file': 'png',
        'ngay_tao': '2025-01-02T00:00:00.000',
        'ngay_cap_nhat': '2025-01-03T00:00:00.000',
      };
      await file.writeAsString(jsonEncode([old]));
      expect(await GhiChuTuDoService.khoiPhucTuFile(file), 1);
      final restored = (await GhiChuTuDoService.layDanhSach()).single;
      expect(restored.duongDanVeTay, isNot(old['duong_dan_ve_tay']));
      expect(await File(restored.duongDanVeTay!).readAsBytes(), [4, 5, 6]);
      await GhiChuTuDoService.luu(_note(10, text: 'Đã đổi lịch'));
      expect(await GhiChuTuDoService.khoiPhucTuFile(file), 0);
      final result = (await GhiChuTuDoService.layDanhSach()).single;
      expect(result.noiDung, 'Đã đổi lịch');
      expect(result.coVeTay, isFalse);
    });

    test('Bản sao hỏng giữa chừng không sửa sổ và không để lại tệp đính kèm', () async {
      await GhiChuTuDoService.luu(_note(8));
      final before = await data.readAsString();
      final file = File('${root.path}/import.json');
      final first = {..._note(1).toJson(), 've_tay_base64': base64Encode([1, 2, 3])};
      final attachments = File(await GhiChuTuDoService.duongDanTepMoi('png')).parent;
      for (final broken in [
        '[${jsonEncode(first)},',
        jsonEncode([first, first]),
        jsonEncode([first, {..._note(2).toJson(), 'ghi_am_base64': '!!!'}]),
      ]) {
        await file.writeAsString(broken);
        await expectLater(GhiChuTuDoService.khoiPhucTuFile(file), throwsFormatException);
        expect(await data.readAsString(), before);
        expect(attachments.listSync(), isEmpty);
      }
    });
  });

  testWidgets('Soạn ghi chú có ngày, ghim, sửa và trở lại trên màn hình nhỏ', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: GhiChuTuDoChiTietScreen(ghiChu: _note(1), day: DateTime(2026, 12, 23)),
    ));
    expect(find.text('23/12/2026'), findsOneWidget);
    expect(find.byTooltip('Ghim'), findsOneWidget);
    await t.tap(find.byTooltip('Ghim'));
    await t.pump();
    expect(find.byTooltip('Bỏ ghim'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Lịch làm việc');
    await t.pump();
    expect(find.text('Đang lưu…'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '');
    await t.enterText(find.byType(TextField).last, '');
    await t.pump();
    await t.tap(find.byTooltip('Lưu và đóng'));
    await t.pumpAndSettle();
    expect(find.text('Ghi chú đang trống'), findsOneWidget);
    await t.tap(find.text('Viết tiếp'));
    await t.pumpAndSettle();
    expect(find.text('Ghi chú đang trống'), findsNothing);
    expect(find.byType(GhiChuTuDoChiTietScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.takeException(), isNull);
  });
}
