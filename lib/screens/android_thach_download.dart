import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';

/// Static, public destinations only. No login, session ticket or device identifier is forwarded.
class AndroidThachDownload extends StatelessWidget {
  const AndroidThachDownload({super.key});
  static const icon = 'assets/images/android-thach-204.png';
  static const module = 'tool:android-thach';
  static const title = 'Android Thạch';
  static const site = '${AppConfig.baseUrl}/tai-android-thach.php';
  static const apk =
      'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/7beec8c95535636b8d55d18c425e771b0eba4048/phan-mem/android-thach/AndroidThach-2.0.5.apk';
  static const github =
      'https://github.com/tangngocthach-cyber/ViettelKhuVuc/tree/bo-cai-android-thach-211-20270101/phan-mem/android-thach';

  static Future<void> show(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const AndroidThachDownload(),
    );
  }

  Future<void> _open(BuildContext context, String url) async {
    if (!const [site, apk, github].contains(url)) return;
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // The system browser may be unavailable or disabled by device policy.
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chưa mở được trình duyệt'),
        content: SelectableText(url),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Chép liên kết'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = defaultTargetPlatform == TargetPlatform.android;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(icon, width: 56, height: 56),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text('2.0.5 · Bản thử nghiệm tiếng Việt'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Trên máy tính, bạn có thể chạy máy ảo, xoay ngang toàn màn hình và kéo thả APK để cài.',
            ),
            if (phone) ...[
              const SizedBox(height: 12),
              const Text(
                'APK thử 2.0.5 dùng chữ ký mới, không cài đè lên 2.0.4. Hãy sao lưu hồ sơ công việc trước khi gỡ bản cũ. Nếu đang sử dụng ổn định, anh chị có thể giữ bản hiện tại.',
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => _open(context, apk),
                icon: const Icon(Icons.android_rounded),
                label: const Text('Tải APK cho Android'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFCC002D),
                  foregroundColor: Colors.white,
                ),
              ),
              const Text(
                'Android 8 trở lên · Chữ ký thử nghiệm',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _open(context, site),
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Tất cả bộ cài và hướng dẫn'),
            ),
            const Text(
              'Windows · Ubuntu · Linux · macOS · Android',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _open(context, github),
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Xem trên GitHub'),
            ),
          ],
        ),
      ),
    );
  }
}
