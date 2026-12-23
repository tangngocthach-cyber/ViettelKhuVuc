import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config.dart';
import '../utils/workspace_web.dart';

/// Nhận dạng theo thao tác chạm, không chạy nền và không tự gửi.
class VoiceQuestion {
  static const _channel = MethodChannel('vkv/voice_question');
  static bool _busy = false;

  static String append(String current, String spoken) {
    final addition = spoken.trim();
    if (addition.isEmpty) return current;
    final gap = current.isEmpty || RegExp(r'\s$').hasMatch(current) ? '' : ' ';
    return '$current$gap$addition';
  }

  static Future<String?> listen(BuildContext context) async {
    if (_busy || !Platform.isAndroid) return null;
    _busy = true;
    try {
      final permission = await Permission.microphone.request();
      if (!context.mounted || ModalRoute.of(context)?.isCurrent == false)
        return null;
      if (!permission.isGranted) {
        if (permission.isPermanentlyDenied) {
          final open = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Nhập bằng giọng nói'),
              content: const Text(
                'Để đọc câu hỏi, hãy mở quyền micrô trong cài đặt ứng dụng. Bạn vẫn có thể gõ bằng bàn phím.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Để sau'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Mở cài đặt'),
                ),
              ],
            ),
          );
          if (open == true) await openAppSettings();
        } else {
          _notice(context, 'Chưa có quyền micrô. Bạn có thể gõ câu hỏi.');
        }
        return null;
      }
      final result = await _channel.invokeMethod<String>('dictate');
      if (result == null || result.trim().isEmpty) return null;
      return result.trim();
    } on PlatformException catch (failure) {
      if (context.mounted) {
        _notice(context, switch (failure.code) {
          'unsupported' =>
            'Thiết bị chưa có dịch vụ nhận dạng giọng nói. Bạn có thể dùng bàn phím.',
          'denied' =>
            'Không thể sử dụng micrô. Vui lòng kiểm tra quyền trong cài đặt.',
          'no_speech' =>
            'Chưa nghe rõ. Bạn hãy thử nói lại hoặc nhập bằng bàn phím.',
          _ => 'Không mở được nhận dạng giọng nói. Bạn có thể dùng bàn phím.',
        });
      }
    } catch (_) {
      if (context.mounted)
        _notice(context, 'Thiết bị chưa hỗ trợ. Hãy nhập bằng bàn phím.');
    } finally {
      _busy = false;
    }
    return null;
  }

  static void _notice(BuildContext context, String line) {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(line)));
  }

  // Chỉ bật trên trang hỗ trợ được mở từ nút Hỏi đáp. Website có thể
  // xóa cờ hoi_dap bằng replaceState sau khi mở khung trò chuyện.
  static bool isSupportPage(String? url) {
    final page = Uri.tryParse(url ?? '');
    if (page == null || !WorkspaceWeb.own(page)) return false;
    if (!['/', '/index.php'].contains(page.path)) return false;
    return !page.hasQuery || page.queryParameters['hoi_dap'] == '1';
  }

  static String _guard() =>
      '''
    if (window.top !== window || location.origin !== ${jsonEncode(Uri.parse(AppConfig.baseUrl).origin)} ||
        !['/', '/index.php'].includes(location.pathname) ||
        (location.search && new URLSearchParams(location.search).get('hoi_dap') !== '1')) return false;
  ''';

  static String exposeMic() =>
      '''
    (() => {
      ${_guard()}
      if (typeof window.vkvNativeMic === 'function') window.vkvNativeMic(true);
      return true;
    })()
  ''';

  static String fill(String text) =>
      '''
    (() => {
      ${_guard()}
      const text = ${jsonEncode(text)};
      if (typeof window.vkvFillQuestion === 'function') return window.vkvFillQuestion(text) === true;
      const input = document.getElementById('vtChatbotInput');
      if (!input || !input.getClientRects().length || input.disabled || input.readOnly) return false;
      const next = input.value + (input.value ? ' ' : '') + text;
      if (input.maxLength > 0 && next.length > input.maxLength) return false;
      input.value = next;
      input.dispatchEvent(new Event('input', {bubbles:true}));
      input.focus();
      return true;
    })()
  ''';
}
