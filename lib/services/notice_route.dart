import '../config.dart';

/// Chỉ nhận loại nghiệp vụ và ngày. Địa chỉ đích do app chọn.
class NoticeRoute {
  const NoticeRoute(this.feature, this.title, this.url);
  final String feature;
  final String title;
  final String url;

  static NoticeRoute? parse(Map<String, dynamic> data) {
    final target = switch (data['type']) {
      'bang_tin' => ('news', 'Bảng tin điều hành', AppConfig.urlBangTin),
      'giao_viec' => ('result', 'Nhập kết quả giao việc', AppConfig.urlNhapKetQua),
      'checklist' => ('checklist', 'Checklist việc hằng ngày', AppConfig.urlChecklistHangNgay),
      _ => null,
    };
    if (target == null || data.containsKey('conversation_id')) return null;
    var uri = Uri.parse(target.$3);
    if (data.containsKey('ngay')) {
      final day = data['ngay'];
      if (day is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) return null;
      final date = DateTime.tryParse('${day}T00:00:00Z');
      if (date == null || date.year < 1 ||
          date.toIso8601String().substring(0, 10) != day) return null;
      uri = uri.replace(queryParameters: {...uri.queryParameters, 'ngay': day});
    }
    return NoticeRoute(target.$1, target.$2, uri.toString());
  }
}
