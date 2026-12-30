import 'package:flutter/material.dart';

import '../config.dart';

const _mau = [
  Color(0xFF2E7D57),
  Color(0xFF1F6FB2),
  Color(0xFF7A4FC0),
  Color(0xFFB4532A),
  Color(0xFFAD2E5B),
  Color(0xFF00796B),
  Color(0xFF5D6B82),
];

/// Ảnh đại diện tròn dùng chung cho Chat (đồng bộ với Website). Chưa có ảnh
/// hoặc tải lỗi thì hiện chữ cái tên trên nền màu cố định theo người đó.
class AnhDaiDien extends StatelessWidget {
  /// Đường dẫn đầy đủ hoặc tương đối tính từ trang web.
  final String? url;
  final String ten;
  final double banKinh;
  final IconData? bieuTuong;
  final bool online;
  const AnhDaiDien({
    super.key,
    required this.ten,
    this.url,
    this.banKinh = 22,
    this.bieuTuong,
    this.online = false,
  });

  static String? diaChi(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    return url.startsWith('http') ? url : '${AppConfig.baseUrl}$url';
  }

  @override
  Widget build(BuildContext context) {
    final tu = ten.trim().isEmpty
        ? '?'
        : ten.trim().split(RegExp(r'\s+')).last.characters.first.toUpperCase();
    final link = diaChi(url);
    final mau = _mau[ten.runes.fold<int>(0, (a, b) => a + b) % _mau.length];
    Widget anh = CircleAvatar(
      radius: banKinh,
      backgroundColor: mau,
      foregroundImage: link == null ? null : NetworkImage(link),
      onForegroundImageError: link == null ? null : (_, __) {},
      child: bieuTuong != null
          ? Icon(bieuTuong, color: Colors.white, size: banKinh)
          : Text(
              tu,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: Colors.white,
                fontSize: banKinh * .82,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
    if (!online) return anh;
    final cham = (banKinh * .56).clamp(10.0, 18.0).toDouble();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        anh,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: cham,
            height: cham,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E),
              shape: BoxShape.circle,
              border: Border.all(
                color: Theme.of(context).colorScheme.surface,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
