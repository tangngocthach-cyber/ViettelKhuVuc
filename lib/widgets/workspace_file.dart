import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show getSaveLocation;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/auth_service.dart';
import '../utils/workspace_web.dart';

Future<bool> canLeaveQuiz(BuildContext context, Uri? page) async {
  if (!WorkspaceWeb.quiz(page)) return true;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Rời bài làm?'),
      content: const Text('Câu trả lời chưa nộp có thể bị mất.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Rời bài')),
        FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ở lại')),
      ],
    ),
  );
  return result == true;
}

/// Keep access credentials out of platform viewers. Only the downloaded file
/// is handed off, and only after the user selects an explicit action.
Future<void> openWorkspaceFile(BuildContext context, HttpClient client, Uri url) async {
  Directory? folder;
  var keep = false;
  void notify(String message) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  try {
    final ticket = await AuthService.getWebTicket();
    if (ticket == null && (await AuthService.getToken() ?? '').isNotEmpty) {
      throw const FormatException();
    }
    if (!context.mounted) return;
    final temp = await getTemporaryDirectory();
    folder = await temp.createTemp('vkv-workspace-');
    final file = await WorkspaceWeb.fetch(client, url, ticket, folder);
    final name = file.uri.pathSegments.last;
    final size = await file.length();
    final info = size < 1048576
        ? '${(size / 1024).ceil()} KB'
        : '${(size / 1048576).toStringAsFixed(1)} MB';
    final image = RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(name);
    final text = RegExp(r'\.(csv|txt)$', caseSensitive: false).hasMatch(name);
    String? excerpt;
    if (text) {
      final prefix = await file.openRead(0, size > 8192 ? 8192 : size).expand((e) => e).toList();
      excerpt = utf8.decode(prefix, allowMalformed: true);
    }
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final result = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('${name.split('.').last.toUpperCase()}  ·  $info'),
              if (image)
                SizedBox(
                  height: MediaQuery.sizeOf(ctx).height * .45,
                  child: InteractiveViewer(
                    child: Image.file(file, cacheWidth: 1440, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Center(child: Text('Không thể xem trước ảnh.')),
                    ),
                  ),
                ),
              if (excerpt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(excerpt!, maxLines: 12, overflow: TextOverflow.ellipsis),
                ),
              const SizedBox(height: 20),
              if (Platform.isWindows)
                FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Lưu vào máy'))
              else ...[
                FilledButton(onPressed: () => Navigator.pop(ctx, 'open'), child: const Text('Mở bằng ứng dụng')),
                TextButton(onPressed: () => Navigator.pop(ctx, 'share'), child: const Text('Lưu hoặc chia sẻ')),
              ],
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (result == 'save') {
      final dest = await getSaveLocation(suggestedName: name);
      if (dest != null && context.mounted) {
        await file.copy(dest.path);
        notify('Đã lưu tài liệu.');
      }
    } else if (result == 'share') {
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles([XFile(file.path)],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
      keep = true;
    } else if (result == 'open') {
      final opened = await OpenFilex.open(file.path);
      keep = opened.type == ResultType.done;
      if (!keep) notify('Chưa mở được tệp. Hãy chọn Lưu hoặc chia sẻ để dùng ứng dụng khác.');
    }
  } on FileTooLarge {
    notify('Tệp vượt giới hạn tải 256 MB.');
  } on FormatException {
    notify('Không nhận được tài liệu. Kiểm tra phiên đăng nhập và quyền truy cập rồi thử lại.');
  } catch (_) {
    notify('Không thể tải hoặc mở tài liệu. Kiểm tra mạng và dung lượng máy rồi thử lại.');
  } finally {
    client.close(force: true);
    if (!keep) {
      try { await folder?.delete(recursive: true); } catch (_) {}
    }
  }
}
