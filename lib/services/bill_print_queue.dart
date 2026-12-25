import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Chỉ lưu mã nghiệp vụ trong thư mục riêng của ứng dụng.
/// Không lưu nội dung bill, ảnh, tên, số điện thoại hay mã đăng nhập.
class BillPrintEvent {
  const BillPrintEvent._(this.owner, this.period, this.bill, this.key,
      this.seconds, this.reason, this.confirmed);
  final int owner, period, bill, seconds;
  final String key, reason;
  final bool confirmed;

  Map<String, String> get fields => {
    'owner_id': '$owner',
    'kh_id': '$bill',
    'ky_id': '$period',
    'event_id': key,
    'reason': reason,
    'printed_at': '$seconds',
    if (confirmed) 'paper_ok': '1',
  };
}

enum BillAck { saved, retry, review, signIn }

/// Mỗi lần in có mã riêng. Tệp được ghi bền trước khi gửi Bluetooth.
/// .check chờ người in kiểm tra bản giấy, .ready chỉ gửi nhật ký.
class BillPrintQueue {
  BillPrintQueue(Directory support, this.owner)
      : _folder = Directory('${support.path}/bill-log-v1/$owner') {
    if (owner < 1) throw ArgumentError('Tài khoản chưa hợp lệ.');
  }

  final Directory _folder;
  final int owner;
  static final _keyPattern = RegExp(r'^[a-f0-9]{32}$');
  static const _reasons = {'first', 'paper', 'request', 'extra'};

  File _file(String key, bool ready) =>
      File('${_folder.path}/$key.${ready ? 'ready' : 'check'}');

  Future<BillPrintEvent> prepare(int period, int bill, String reason) async {
    if (period < 1 || bill < 1 || !_reasons.contains(reason)) {
      throw ArgumentError('Thông tin lần in chưa hợp lệ.');
    }
    final random = Random.secure();
    final key = List.generate(16, (_) =>
      random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    final item = BillPrintEvent._(owner, period, bill, key,
        DateTime.now().millisecondsSinceEpoch ~/ 1000, reason, false);
    await _folder.create(recursive: true);
    final tmp = File('${_folder.path}/$key.tmp');
    await tmp.writeAsString(jsonEncode(item.fields), flush: true);
    await tmp.rename(_file(key, false).path);
    return item;
  }

  Future<List<BillPrintEvent>> list() async {
    final items = <BillPrintEvent>[];
    if (!await _folder.exists()) return items;
    await for (final entry in _folder.list(followLinks: false)) {
      if (entry is! File) continue;
      final ready = entry.path.endsWith('.ready');
      if (!ready && !entry.path.endsWith('.check')) continue;
      final values = jsonDecode(await entry.readAsString()) as Map<String, dynamic>;
      final key = values['event_id'] as String;
      final bill = int.parse(values['kh_id'] as String);
      final period = int.parse(values['ky_id'] as String);
      final seconds = int.parse(values['printed_at'] as String);
      final reason = values['reason'] as String;
      if (values['owner_id'] != '$owner' || !_keyPattern.hasMatch(key) ||
          !entry.path.endsWith('$key.${ready ? 'ready' : 'check'}') ||
          bill <= 0 || period <= 0 || !_reasons.contains(reason)) {
        throw const FormatException('Nhật ký in cần kiểm tra.');
      }
      items.add(BillPrintEvent._(owner, period, bill, key, seconds, reason, ready));
    }
    return items..sort((a,b) => a.seconds.compareTo(b.seconds));
  }

  Future<void> resolve(BillPrintEvent event, {required bool paperOK}) async {
    if (event.owner != owner || event.confirmed) {
      throw StateError('Cần kiểm tra lại trạng thái bản giấy.');
    }
    final file = _file(event.key, false);
    if (paperOK) {
      await file.rename(_file(event.key, true).path);
    } else {
      await file.delete();
    }
  }

  Future<({int saved, BillAck status})> sync(
      Future<BillAck> Function(BillPrintEvent) send) async {
    int saved = 0;
    var status = BillAck.saved;
    for (final event in await list()) {
      if (!event.confirmed) continue;
      final result = await send(event);
      if (result == BillAck.saved) {
        await _file(event.key, true).delete();
        saved++;
      } else {
        status = result;
        if (result != BillAck.review) break;
      }
    }
    return (saved: saved, status: status);
  }
}
