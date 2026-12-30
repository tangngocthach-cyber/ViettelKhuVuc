import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/screens/chan_doan_screen.dart';

void main() {
  test('chỉ dọn tệp tạm đã cũ', () async {
    final d = await Directory.systemTemp.createTemp('vkv');
    addTearDown(() => d.delete(recursive: true));
    final cu = await File('${d.path}/cu.tmp').writeAsBytes(List.filled(100, 1));
    await cu.setLastModified(DateTime.now().subtract(const Duration(days: 3)));
    final moi = await File('${d.path}/moi.tmp').writeAsBytes(List.filled(50, 1));

    expect(await donTepTam(d, chiDem: true), (1, 100));
    expect(cu.existsSync(), isTrue);
    expect(await donTepTam(d), (1, 100));
    expect(cu.existsSync(), isFalse);
    expect(moi.existsSync(), isTrue);
  });

  testWidgets('hiện kết quả, sửa rồi kiểm tra lại', (t) async {
    var daSua = false;
    await t.pumpWidget(MaterialApp(
      home: ChanDoanScreen(cacMuc: [
        (
          ten: 'Định vị GPS',
          chay: (_) async => daSua
              ? const KetQua('Định vị GPS', MucDo.tot, 'Đang bật')
              : KetQua('Định vị GPS', MucDo.loi, 'Đang tắt', nut: 'Bật định vị', sua: () async => daSua = true),
        ),
        (ten: 'Mục hỏng', chay: (_) async => throw StateError('x')),
      ]),
    ));
    await t.pumpAndSettle();
    expect(find.text('2 mục cần xem.'), findsOneWidget);
    expect(find.text('Không kiểm tra được trên máy này.'), findsOneWidget);

    await t.tap(find.text('Bật định vị'));
    await t.pumpAndSettle();
    expect(find.text('Đang bật'), findsOneWidget);
    expect(find.text('1 mục cần xem.'), findsOneWidget);
  });
}
