import 'studio_icon.dart';
import 'package:flutter/material.dart';
import '../appearance.dart';

/// Thành phần giao diện dùng chung cho Trợ lý @Chat và OA (v3)

/// Dải màu đặc trưng của Trợ lý AI (tím → hồng → cam)
const LinearGradient mauAiGradient = LinearGradient(
  colors: [Color(0xFF7C3AED), Color(0xFFDB2777), Color(0xFFF97316)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Dải màu OA Viettel Vĩnh Hưng
const LinearGradient mauOaGradient = LinearGradient(
  colors: [Color(0xFFEE0033), Color(0xFFFF6A3D)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const Color mauAiTim = Color(0xFF7C3AED);
const Color mauTichXanh = Color(0xFF1D9BF0);

/// Ảnh đại diện tròn của Trợ lý @Chat
class AiAvatar extends StatelessWidget {
  final double kichThuoc;
  const AiAvatar({super.key, this.kichThuoc = 28});

  @override
  Widget build(BuildContext context) => Container(
    width: kichThuoc,
    height: kichThuoc,
    decoration: BoxDecoration(
      gradient: mauAiGradient,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: const Color(0xFFDB2777).withValues(alpha: .3),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: StudioIcon(
      Icons.auto_awesome,
      color: Colors.white,
      size: kichThuoc * .55,
    ),
  );
}

/// Ảnh đại diện OA (logo Viettel Khu Vực có sẵn trong app – dùng ở danh sách / bong bóng khi chưa tải hồ sơ OA)
class OaAvatarChu extends StatelessWidget {
  final double kichThuoc;
  final bool hienTich;
  const OaAvatarChu({super.key, this.kichThuoc = 28, this.hienTich = true});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: kichThuoc,
    height: kichThuoc,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: kichThuoc,
          height: kichThuoc,
          decoration: const BoxDecoration(
            gradient: mauOaGradient,
            shape: BoxShape.circle,
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/images/logo-vinhhung.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        if (hienTich)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                shape: BoxShape.circle,
              ),
              child: StudioIcon(
                Icons.verified,
                color: mauTichXanh,
                size: kichThuoc * .36,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Nhãn nhỏ (AI, OA, Trả lời tự động…)
class NhanNho extends StatelessWidget {
  final String chu;
  final bool laAi;
  final Color? mau;
  const NhanNho({super.key, required this.chu, this.laAi = false, this.mau});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      gradient: laAi ? mauAiGradient : null,
      color:
          laAi
              ? null
              : (mau ?? Appearance.of(context).accent).withValues(alpha: .12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      chu,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: laAi ? Colors.white : (mau ?? Appearance.of(context).accent),
      ),
    ),
  );
}
