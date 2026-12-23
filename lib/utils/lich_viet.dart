import 'am_lich.dart';
import 'ngay_le.dart';

/// Days are civil dates in Vietnam. Use UTC midnight for date arithmetic so
/// crossing a DST transition on the device cannot skip or duplicate a day.
abstract final class LichViet {
  static DateTime homNay([DateTime? now]) {
    final local = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
    return DateTime.utc(local.year, local.month, local.day);
  }

  static DateTime? tim(int day, int month, int year, {bool am = false, bool nhuan = false}) {
    if (day < 1 || day > 31 || month < 1 || month > 12 ||
        year < (am ? 1899 : 1900) || year > 2100) return null;
    if (!am) {
      final date = DateTime.utc(year, month, day);
      return date.month == month ? date : null;
    }
    // Find the requested lunar month and verify its length. A regular and a
    // leap month can have the same number but never share a starting day.
    var d = DateTime.utc(year, 1, 1);
    final until = DateTime.utc(year + 1, 3, 1);
    while (d.isBefore(until)) {
      final lunar = AmLich.duongSangAm(d.day, d.month, d.year);
      if (lunar[0] == day && lunar[1] == month && lunar[2] == year &&
          (lunar[3] == 1) == nhuan && d.year >= 1900 && d.year <= 2100) return d;
      d = d.add(const Duration(days: 1));
    }
    return null;
  }

  static List<NgayLe> ngayLe(DateTime solar, List<int> lunar) {
    final events = NgayLe.timTheoDuong(solar.day, solar.month);
    if (lunar[3] != 0) return events;
    events.addAll(NgayLe.timTheoAm(lunar[0], lunar[1]));
    if (lunar[1] == 12 && lunar[0] == 29) {
      final tomorrow = DateTime.utc(solar.year, solar.month, solar.day + 1);
      final next = AmLich.duongSangAm(tomorrow.day, tomorrow.month, tomorrow.year);
      if (next[0] == 1 && next[1] == 1) {
        events.add(const NgayLe(29, 12, 'Giao thừa', amLich: true));
      }
    }
    return events;
  }
}
