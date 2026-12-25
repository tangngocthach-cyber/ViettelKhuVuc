import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import 'auth_service.dart';
import 'access_status.dart';

/// Danh mục chỉ điều khiển lối vào. Trang và API luôn kiểm tra quyền riêng.
class WorkspaceAccess {
  final AccessStatus status;
  final Set<String> _allowed;
  final Map<int, String>? categories;
  const WorkspaceAccess(this.status, [this._allowed = const <String>{}, this.categories]);

  static Map<int, String>? _catalog(Object? raw) {
    if (raw is! List) return null;
    final result = <int, String>{};
    for (final item in raw) {
      if (item is! Map) return null;
      final id = int.tryParse('${item['id']}');
      final name = item['name'];
      if (id == null || id <= 0 || result.containsKey(id) ||
          name is! String || name.trim().isEmpty) return null;
      result[id] = name.trim();
    }
    return result;
  }

  bool allows(String feature) =>
      status == AccessStatus.ok && _allowed.contains(feature);

  static WorkspaceAccess decode(int code, String body, String userId) {
    final status = AccessStatus.httpStatus(code);
    if (status != AccessStatus.ok) return WorkspaceAccess(status);
    const invalid = WorkspaceAccess(AccessStatus.invalid);
    try {
      final data = jsonDecode(body);
      if (data is! Map || data['success'] != true) return invalid;
      final user = data['user'];
      if (user is! Map || user['features'] is! Map) return invalid;
      if ((int.tryParse(userId) ?? 0) <= 0 || userId != '${user['id']}') {
        return const WorkspaceAccess(AccessStatus.session);
      }
      final features = user['features'] as Map;
      return WorkspaceAccess(AccessStatus.ok, {
        for (final entry in features.entries)
          if (entry.value == true && entry.key != 'chamTu' &&
              entry.key != 'hopCap') entry.key as String,
        if (user['hop_cap_gpon_access'] == true) 'hopCap',
        if (user['cham_tu_access'] == true || user['cham_tu_admin'] == true)
          'chamTu',
      }, _catalog(user['categories']));
    } catch (_) {
      return invalid;
    }
  }

  static Future<WorkspaceAccess> load() async {
    final client = http.Client();
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        return const WorkspaceAccess(AccessStatus.session);
      }
      final request = http.Request(
        'GET', Uri.parse('${AppConfig.baseUrl}/api/auth/tien-ich.php'),
      )
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'application/json';
      final response = await client.send(request)
          .then(http.Response.fromStream).timeout(const Duration(seconds: 10));
      final user = await AuthService.getCurrentUser();
      if (token != await AuthService.getToken()) {
        return const WorkspaceAccess(AccessStatus.session);
      }
      return decode(response.statusCode,
          utf8.decode(response.bodyBytes), user['id'] ?? '');
    } on TimeoutException {
      return const WorkspaceAccess(AccessStatus.network);
    } on http.ClientException {
      return const WorkspaceAccess(AccessStatus.network);
    } catch (_) {
      return const WorkspaceAccess(AccessStatus.invalid);
    } finally {
      client.close();
    }
  }
}
