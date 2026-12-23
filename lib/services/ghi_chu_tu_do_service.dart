import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ghi_chu_tu_do.dart';

/// A single writer for the original JSON notebook. Failed parsing must never
/// be treated as an empty notebook by a subsequent save.
class GhiChuTuDoService {
  static Future<void> _queue = Future.value();
  static Future<T> _serial<T>(Future<T> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  static Future<File> _fileDuLieu() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/so_ghi_chu_tu_do.json');
  }

  static Future<Directory> _thuMucTepDinhKem() async {
    final dir = await getApplicationDocumentsDirectory();
    return Directory('${dir.path}/ghi_chu_tu_do_dinh_kem').create(recursive: true);
  }

  static Future<List<GhiChuTuDo>> _read() async {
    final file = await _fileDuLieu();
    if (!await file.exists()) return [];
    final rows = jsonDecode(await file.readAsString()) as List;
    final notes = rows.map((e) => GhiChuTuDo.fromJson(e)).toList();
    if (notes.map((n) => n.id).toSet().length != notes.length) {
      throw const FormatException('Có ghi chú trùng mã');
    }
    notes.sort((a, b) => a.ghim == b.ghim
        ? b.ngayCapNhat.compareTo(a.ngayCapNhat)
        : a.ghim ? -1 : 1);
    return notes;
  }

  static Future<List<GhiChuTuDo>> layDanhSach() => _serial(_read);

  static Future<void> _luuTatCa(List<GhiChuTuDo> ds) async {
    final file = await _fileDuLieu();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(ds), flush: true);
    await tmp.rename(file.path);
  }

  static Iterable<String> _paths(GhiChuTuDo n) =>
      [n.duongDanVeTay, n.duongDanGhiAm].whereType<String>();

  // Delete only managed files after their replacement has been committed.
  static Future<void> _cleanup(Iterable<String> paths, List<GhiChuTuDo> notes) async {
    final unused = paths.toSet()..removeAll(notes.expand(_paths));
    if (unused.isEmpty) return;
    try {
      final dir = await _thuMucTepDinhKem();
      for (final path in unused) {
        final f = File(path);
        if (f.parent.absolute.path == dir.absolute.path && await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {
      // A locked audio file should not turn a committed save into a failure.
    }
  }

  static Future<void> luu(GhiChuTuDo note) => _serial(() async {
    final notes = await _read();
    final old = notes.where((n) => n.id == note.id).firstOrNull;
    notes.removeWhere((n) => n.id == note.id);
    notes.add(note);
    await _luuTatCa(notes);
    if (old != null) await _cleanup(_paths(old), notes);
  });

  static Future<void> xoa(int id) => _serial(() async {
    final notes = await _read();
    final old = notes.where((n) => n.id == id && n.daXoa).firstOrNull;
    if (old == null) return;
    notes.remove(old);
    await _luuTatCa(notes);
    await _cleanup(_paths(old), notes);
  });

  static int _last = 0;
  static Future<String> duongDanTepMoi(String ext) async {
    if (ext != 'png' && ext != 'm4a') throw const FormatException();
    final dir = await _thuMucTepDinhKem();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    _last = stamp > _last ? stamp : _last + 1;
    return '${dir.path}/$_last.$ext';
  }

  static const _backupKey = 'so_ghi_chu_tu_do_lan_sao_luu_cuoi';
  static Future<void> danhDauSaoLuu() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_backupKey, DateTime.now().toIso8601String());
  }

  static Future<DateTime?> layLanSaoLuuCuoi() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return DateTime.tryParse(prefs.getString(_backupKey) ?? '');
    } catch (_) {
      return null;
    }
  }

  /// Export active notes only. Write each record separately so a large audio
  /// collection doesn't have to fit in memory as both bytes and JSON.
  static Future<File> xuatBackup() => _serial(() async {
    final notes = (await _read()).where((n) => !n.daXoa);
    if (notes.isEmpty) throw const FormatException('Sổ trống');
    final dir = await getTemporaryDirectory();
    // Keep recent files available to the system share sheet.
    final cutoff = DateTime.now().subtract(const Duration(days: 1));
    try {
      await for (final item in dir.list()) {
        if (item is File && RegExp(r'^sao-luu-so-ghi-chu-[0-9]+\.json$').hasMatch(item.uri.pathSegments.last) &&
            (await item.lastModified()).isBefore(cutoff)) {
          await item.delete();
        }
      }
    } on FileSystemException {
      // Cleanup is best-effort and independent from the new export.
    }
    final file = File('${dir.path}/sao-luu-so-ghi-chu-${DateTime.now().microsecondsSinceEpoch}.json');
    final pending = File('${file.path}.partial');
    final out = await pending.open(mode: FileMode.write);
    var complete = false;
    try {
      await out.writeString('[');
      var first = true;
      for (final n in notes) {
        final row = n.toJson()
          ..remove('duong_dan_ve_tay')
          ..remove('duong_dan_ghi_am');
        if (n.coVeTay) row['ve_tay_base64'] = base64Encode(await File(n.duongDanVeTay!).readAsBytes());
        if (n.coGhiAm) row['ghi_am_base64'] = base64Encode(await File(n.duongDanGhiAm!).readAsBytes());
        if (!first) await out.writeString(',');
        await out.writeString(jsonEncode(row));
        first = false;
      }
      await out.writeString(']');
      await out.flush();
      complete = true;
    } finally {
      await out.close();
      if (!complete && await pending.exists()) await pending.delete();
    }
    return pending.rename(file.path);
  });

  /// Read both the old single-array format and new backups, one JSON object at
  /// a time. Split only after a top-level object, never on commas inside text.
  static Stream<Map<String, dynamic>> _rows(File file) async* {
    final buf = StringBuffer();
    var started = false, ended = false, quoted = false, escaped = false;
    var depth = 0, count = 0;
    var needComma = false;
    await for (final chunk in file.openRead().transform(utf8.decoder)) {
      for (final code in chunk.codeUnits) {
        if (depth == 0) {
          if (code == 32 || code == 10 || code == 13 || code == 9) continue;
          if (ended) throw const FormatException();
          if (!started) {
            if (code != 91) throw const FormatException();
            started = true;
            continue;
          }
          if (needComma) {
            if (code == 93) {
              ended = true;
            } else if (code != 44) {
              throw const FormatException();
            }
            needComma = false;
            continue;
          }
          if (code != 123) throw const FormatException();
        }
        buf.writeCharCode(code);
        if (escaped) {
          escaped = false;
        } else if (quoted && code == 92) {
          escaped = true;
        } else if (code == 34) {
          quoted = !quoted;
        } else if (!quoted && code == 123) {
          depth++;
        } else if (!quoted && code == 125 && --depth == 0) {
          yield jsonDecode(buf.toString()) as Map<String, dynamic>;
          count++;
          buf.clear();
          needComma = true;
        }
      }
    }
    if (!ended || count == 0) throw const FormatException();
  }

  static Future<int> khoiPhucTuFile(File file) => _serial(() async {
    final notes = await _read();
    final merged = {for (final n in notes) n.id: n};
    final seen = <int>{};
    final created = <String>[], replaced = <String>[];
    var restored = 0;
    Future<String?> restoreMedia(Map<String, dynamic> row, String key, String ext) async {
      final data = row['${key}_base64'];
      if (data == null) {
        if (row['duong_dan_$key'] != null) throw const FormatException();
        return null;
      }
      final bytes = base64Decode(data);
      if (bytes.isEmpty) throw const FormatException();
      final path = await duongDanTepMoi(ext);
      created.add(path);
      await File(path).writeAsBytes(bytes, flush: true);
      return path;
    }

    try {
      await for (final row in _rows(file)) {
        final incoming = GhiChuTuDo.fromJson(row);
        if (!seen.add(incoming.id)) throw const FormatException();
        final old = merged[incoming.id];
        if (old != null && !incoming.ngayCapNhat.isAfter(old.ngayCapNhat)) continue;
        row['duong_dan_ve_tay'] = await restoreMedia(row, 've_tay', 'png');
        row['duong_dan_ghi_am'] = await restoreMedia(row, 'ghi_am', 'm4a');
        final note = GhiChuTuDo.fromJson(row);
        if (note.rong) throw const FormatException();
        if (old != null) replaced.addAll(_paths(old));
        merged[note.id] = note;
        restored++;
      }
      if (restored > 0) await _luuTatCa(merged.values.toList());
    } catch (_) {
      await _cleanup(created, notes);
      rethrow;
    }
    await _cleanup(replaced, merged.values.toList());
    return restored;
  });
}
