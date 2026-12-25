import 'dart:async';
import 'dart:convert';
import 'access_status.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import 'auth_service.dart';

/// Không lưu quyền trên máy. Máy chủ luôn kiểm tra lại khi mở trang.
class BangTinService {
  static Future<bool> duocXem({
    http.Client? client,
    Future<String?> Function()? readToken,
  }) async {
    return await check(client: client, readToken: readToken) == AccessStatus.ok;
  }

  static Future<AccessStatus> check({
    http.Client? client,
    Future<String?> Function()? readToken,
  }) async {
    final tokenForSession = readToken ?? AuthService.getToken;
    final httpClient = client ?? http.Client();
    try {
      final token = await tokenForSession();
      if (token == null || token.trim().isEmpty) return AccessStatus.session;
      final request = http.Request('GET', Uri.parse(AppConfig.apiBangTin))
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'application/json';
      final response = await httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 8));
      if (token != await tokenForSession()) return AccessStatus.session;
      final status = AccessStatus.httpStatus(response.statusCode);
      if (status != AccessStatus.ok) return status;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map || data['success'] != true || data['visible'] is! bool) {
        return AccessStatus.invalid;
      }
      return data['visible'] == true ? AccessStatus.ok : AccessStatus.denied;
    } on TimeoutException {
      return AccessStatus.network;
    } on http.ClientException {
      return AccessStatus.network;
    } catch (_) {
      return AccessStatus.invalid;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
