import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config.dart';
import 'auth_service.dart';

/// Không lưu quyền trên máy. Máy chủ luôn kiểm tra lại khi mở trang.
class BangTinService {
  static Future<bool> duocXem({
    http.Client? client,
    Future<String?> Function()? readToken,
  }) async {
    final tokenForSession = readToken ?? AuthService.getToken;
    final httpClient = client ?? http.Client();
    try {
      final token = await tokenForSession();
      if (token == null || token.trim().isEmpty) return false;
      final request = http.Request('GET', Uri.parse(AppConfig.apiBangTin))
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'application/json';
      final response = await httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return false;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return data is Map &&
          data['success'] == true &&
          data['visible'] == true &&
          await tokenForSession() == token;
    } catch (_) {
      return false;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
