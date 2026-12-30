import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';

enum CabinetPhotoKind { image, drive, unavailable }

class CabinetPhotoSource {
  const CabinetPhotoSource(this.kind, this.uri);
  final CabinetPhotoKind kind;
  final Uri? uri;

  factory CabinetPhotoSource.parse(String raw) {
    const unavailable = CabinetPhotoSource(CabinetPhotoKind.unavailable, null);
    if (raw.trim().isEmpty) return unavailable;
    final base = Uri.parse(AppConfig.baseUrl);
    final parsed = Uri.tryParse(raw.trim());
    if (parsed == null || raw.startsWith('//')) return unavailable;
    final uri = base.resolveUri(parsed);
    if (uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.port != 443) return unavailable;
    if (uri.host == base.host) {
      // Restrict to image files instead of requesting arbitrary application routes.
      if (RegExp(r'\.(jpe?g|png|webp|gif)$', caseSensitive: false).hasMatch(uri.path)) {
        return CabinetPhotoSource(CabinetPhotoKind.image, uri);
      }
      return unavailable;
    }
    if (uri.host == 'drive.google.com') {
      final parts = uri.pathSegments;
      final id = parts.length >= 3 && parts[0] == 'file' && parts[1] == 'd'
          ? parts[2]
          : (['/open', '/uc', '/thumbnail'].contains(uri.path) ? uri.queryParameters['id'] : null);
      if (id != null && RegExp(r'^[A-Za-z0-9_-]{10,}$').hasMatch(id)) {
        // No permissions changes, no token forwarding. Open only a canonical Drive file URL.
        final key = uri.queryParameters['resourcekey'];
        return CabinetPhotoSource(CabinetPhotoKind.drive, Uri.https('drive.google.com', '/file/d/$id/view', key == null ? null : {'resourcekey': key}));
      }
    }
    return unavailable;
  }
}

class CabinetPhoto extends StatelessWidget {
  const CabinetPhoto({super.key, required this.raw, required this.width, required this.height, this.full = false});
  final String raw;
  final double width;
  final double height;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final source = CabinetPhotoSource.parse(raw);
    Widget fallback(IconData icon, String label, {VoidCallback? action}) => SizedBox(
      width: width,
      height: height,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: InkWell(
          onTap: action,
          child: Center(child: Padding(
            padding: const EdgeInsets.all(5),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: full ? 32 : 22),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
            ]),
          )),
        ),
      ),
    );
    if (source.kind == CabinetPhotoKind.drive) {
      return fallback(Icons.image_outlined, 'Mở ảnh Google Drive', action: () async {
        bool ok = false;
        try { ok = await launchUrl(source.uri!, mode: LaunchMode.externalApplication); } catch (_) {}
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không mở được Drive. Kiểm tra ứng dụng và quyền truy cập.')));
        }
      });
    }
    if (source.kind == CabinetPhotoKind.unavailable) {
      return fallback(Icons.hide_image_outlined, raw.trim().isEmpty ? 'Chưa có ảnh' : 'Ảnh chưa hỗ trợ');
    }
    final photo = Image.network(source.uri!.toString(), width: width, height: height,
      fit: full ? BoxFit.contain : BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback(Icons.broken_image_outlined, 'Không tải được ảnh'),
      loadingBuilder: (_, child, progress) => progress == null ? child : SizedBox(
        width: width, height: height,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    );
    return full ? InteractiveViewer(child: photo) : photo;
  }
}
