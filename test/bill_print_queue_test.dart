import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/services/bill_print_queue.dart';

void main() {
  late Directory sandbox;
  late BillPrintQueue queue;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('bill-outbox-');
    queue = BillPrintQueue(sandbox, 11);
  });
  tearDown(() async {
    await sandbox.delete(recursive: true);
  });

  test('Chưa xác nhận giấy thì không gửi, kể cả mở lại ứng dụng', () async {
    final event = await queue.prepare(7, 41, 'first');
    final restart = BillPrintQueue(sandbox, 11);
    final events = await restart.list();
    expect(events.single.key, event.key);
    expect(events.single.fields.containsKey('paper_ok'), isFalse);
    expect((await restart.sync((_) async => fail('Chưa kiểm tra bản giấy'))).saved, 0);
    await restart.resolve(events.single, paperOK: false);
    expect(await restart.list(), isEmpty);
  });

  test('Mất ACK sau khi web nhận, thử lại cùng mã, không ghi hai lượt', () async {
    final event = await queue.prepare(7, 41, 'first');
    await queue.resolve(event, paperOK: true);
    final received = <String>{};
    final first = await queue.sync((item) async {
      expect(item.fields['paper_ok'], '1');
      received.add(item.key);
      return BillAck.retry;
    });
    expect(first.saved, 0);
    final restart = BillPrintQueue(sandbox, 11);
    final second = await restart.sync((item) async {
      received.add(item.key);
      return BillAck.saved;
    });
    expect(second.saved, 1);
    expect(received, {event.key});
    expect(await restart.list(), isEmpty);
    expect((await restart.sync((_) async => fail('Đã có ACK'))).saved, 0);
  });

  test('Tách tài khoản, không xóa nhật ký khi hết phiên hoặc sai kỳ', () async {
    final event = await queue.prepare(7, 41, 'first');
    final other = BillPrintQueue(sandbox, 22);
    expect(await other.list(), isEmpty);
    await expectLater(other.resolve(event, paperOK: true), throwsStateError);
    await queue.resolve(event, paperOK: true);
    for (final error in [BillAck.signIn, BillAck.review]) {
      expect((await queue.sync((_) async => error)).status, error);
      expect((await queue.list()).single.key, event.key);
    }
    expect(await other.list(), isEmpty);
  });

  test('Gửi lô chỉ lấy bản đủ giấy, in thêm có mã và lý do riêng', () async {
    final a = await queue.prepare(7, 41, 'first');
    final b = await queue.prepare(7, 42, 'first');
    await queue.resolve(a, paperOK: true);
    final ack = await queue.sync((e) async {
      expect(e.key, a.key);
      return BillAck.saved;
    });
    expect(ack.saved, 1);
    expect((await queue.list()).single.key, b.key);
    final c = await queue.prepare(7, 41, 'request');
    expect(c.key, isNot(a.key));
    expect(c.fields['reason'], 'request');
    expect(c.fields.keys, unorderedEquals(
        ['owner_id', 'kh_id', 'ky_id', 'event_id', 'reason', 'printed_at']));
  });

  test('Không tạo nhật ký với dữ liệu sai', () async {
    expect(() => BillPrintQueue(sandbox, 0), throwsArgumentError);
    await expectLater(queue.prepare(0, 41, 'first'), throwsArgumentError);
    await expectLater(queue.prepare(1, 0, 'first'), throwsArgumentError);
    await expectLater(queue.prepare(1, 41, 'bad'), throwsArgumentError);
    expect(await queue.list(), isEmpty);
  });
}
