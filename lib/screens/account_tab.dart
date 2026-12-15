import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'tai_khoan_form_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../services/fcm_service.dart';
import '../services/version_service.dart';
import '../theme.dart';
import 'login_screen.dart';
import 'biometric_lock_screen.dart';
import 'update_dialog.dart';

class TaiKhoanTab extends StatefulWidget {
  const TaiKhoanTab({super.key});

  @override
  State<TaiKhoanTab> createState() => _TaiKhoanTabState();
}

class _TaiKhoanTabState extends State<TaiKhoanTab> {
  Map<String, String> _user = {};
  String _versionName = '';
  bool _coCamBienVanTay = false;
  bool _vanTayDangBat = false;
  bool _dangTaiAnh = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await AuthService.getAvatarUrl();
    AuthService.validateSession(); // chạy nền: lấy ảnh đại diện mới nhất nếu vừa đổi trên Website
    final user = await AuthService.getCurrentUser();
    final info = await PackageInfo.fromPlatform();
    final coCamBien = await BiometricService.coSanSang();
    final vanTayBat = await AuthService.isBiometricEnabled();
    if (!mounted) return;
    setState(() {
      _user = user;
      _versionName = info.version;
      _coCamBienVanTay = coCamBien;
      _vanTayDangBat = vanTayBat;
    });
  }

  Future<void> _doiVanTay(bool batLen) async {
    if (batLen) {
      // Bắt xác thực NGAY LÚC BẬT để chắc chắn máy đọc được vân tay/khuôn mặt
      // của đúng người đang cầm điện thoại - tránh trường hợp bật hộ nhầm.
      final ketQua = await BiometricService.xacThuc(lyDo: 'Xác thực để bật đăng nhập vân tay');
      if (!ketQua.thanhCong) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(ketQua.lyDoLoi ?? 'Xác thực không thành công, chưa bật được.'), duration: const Duration(seconds: 6)),
          );
        }
        return;
      }
    }
    await AuthService.setBiometricEnabled(batLen);
    if (!mounted) return;
    setState(() => _vanTayDangBat = batLen);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(batLen ? 'Đã bật đăng nhập vân tay.' : 'Đã tắt đăng nhập vân tay.')));
  }

  Future<void> _chonGiaoDien() async {
    final chon = await showDialog<ThemeMode>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Chọn giao diện'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(value: ThemeMode.light, groupValue: themeController.themeMode, title: const Text('Sáng'), onChanged: (v) => Navigator.pop(context, v)),
            RadioListTile(value: ThemeMode.dark, groupValue: themeController.themeMode, title: const Text('Tối'), onChanged: (v) => Navigator.pop(context, v)),
            RadioListTile(value: ThemeMode.system, groupValue: themeController.themeMode, title: const Text('Theo hệ thống'), onChanged: (v) => Navigator.pop(context, v)),
          ],
        ),
      ),
    );
    if (chon != null) await themeController.doiCheDo(chon);
  }

  Future<void> _dangXuat() async {
    final coVanTay = await AuthService.isBiometricEnabled();

    if (coVanTay) {
      // Đã bật vân tay -> cho chọn "Khóa" (giữ nguyên phiên đăng nhập, lần
      // sau mở app chỉ cần vân tay, KHÔNG cần gõ lại mật khẩu) hoặc
      // "Đăng xuất hẳn" (xóa phiên thật - dùng khi đổi máy/cho mượn máy).
      final luaChon = await showDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Thoát ứng dụng'),
          content: const Text(
            'Bạn đã bật đăng nhập vân tay. Chọn "Khóa" để lần sau mở app chỉ '
            'cần vân tay, không cần gõ lại mật khẩu - hoặc "Đăng xuất hẳn" nếu '
            'muốn xóa phiên đăng nhập thật sự (VD: đổi máy, cho mượn máy).',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, 'huy'), child: const Text('Hủy')),
            TextButton(onPressed: () => Navigator.pop(context, 'khoa'), child: const Text('Khóa')),
            TextButton(onPressed: () => Navigator.pop(context, 'dang_xuat'), child: const Text('Đăng xuất hẳn', style: TextStyle(color: Colors.red))),
          ],
        ),
      );

      if (luaChon == 'khoa') {
        // KHÔNG xóa gì cả - giữ nguyên token/phiên đăng nhập, chỉ điều hướng
        // về màn khóa vân tay. Lần mở lại chỉ cần xác thực vân tay là vào
        // thẳng app, không cần đăng nhập lại từ đầu.
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const BiometricLockScreen()), (route) => false);
      } else if (luaChon == 'dang_xuat') {
        await FcmService.huyDangKy();
        await AuthService.logout();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
      }
      return;
    }

    // Chưa bật vân tay -> hành vi cũ, đăng xuất thật, lần sau phải gõ mật khẩu
    final xacNhan = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc muốn đăng xuất khỏi app?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Đăng xuất', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (xacNhan != true) return;
    await FcmService.huyDangKy(); // PHẢI gọi trước khi xóa token, cần token còn hợp lệ
    await AuthService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
  }

  /// v3.1: đổi ảnh đại diện – lưu lên máy chủ, Website/Chat thấy ngay ảnh mới
  Future<void> _doiAvatar() async {
    final coAnh = AuthService.avatarUrl.value != null;
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Ảnh đại diện', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ListTile(leading: const _IconTron(icon: Icons.photo_camera_rounded, mau: Color(0xFFEE0033)), title: const Text('Chụp ảnh mới'), onTap: () => Navigator.pop(context, 'chup')),
          ListTile(leading: const _IconTron(icon: Icons.photo_library_rounded, mau: Color(0xFF2563EB)), title: const Text('Chọn từ thư viện'), onTap: () => Navigator.pop(context, 'thu_vien')),
          if (coAnh) ListTile(leading: const _IconTron(icon: Icons.delete_outline_rounded, mau: Color(0xFF64748B)), title: const Text('Gỡ ảnh đại diện'), onTap: () => Navigator.pop(context, 'go')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (chon == null || !mounted) return;
    String? loi;
    if (chon == 'go') {
      setState(() => _dangTaiAnh = true);
      loi = await AuthService.removeAvatar();
    } else {
      final anh = await ImagePicker().pickImage(source: chon == 'chup' ? ImageSource.camera : ImageSource.gallery, maxWidth: 1280, maxHeight: 1280, imageQuality: 88);
      if (anh == null || !mounted) return;
      setState(() => _dangTaiAnh = true);
      loi = await AuthService.uploadAvatar(anh.path);
    }
    if (!mounted) return;
    setState(() => _dangTaiAnh = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(loi ?? (chon == 'go' ? 'Đã gỡ ảnh đại diện.' : 'Đã cập nhật ảnh đại diện – Website và Chat đồng bộ ngay.'))));
  }

  Widget _anhDaiDien(double r) {
    return ValueListenableBuilder<String?>(
      valueListenable: AuthService.avatarUrl,
      builder: (context, url, _) {
        final chu = _chuCaiDau();
        final macDinh = Container(
          width: r * 2, height: r * 2, alignment: Alignment.center,
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFF4D6D), Color(0xFFB0001F)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
          child: chu.isEmpty ? Icon(Icons.person_rounded, color: Colors.white, size: r) : Text(chu, style: TextStyle(color: Colors.white, fontSize: r * .7, fontWeight: FontWeight.w800)),
        );
        if (url == null) return macDinh;
        return ClipOval(child: CachedNetworkImage(imageUrl: url, width: r * 2, height: r * 2, fit: BoxFit.cover, placeholder: (_, __) => macDinh, errorWidget: (_, __, ___) => macDinh));
      },
    );
  }

  /// Chữ cái đầu của tên (VD "Tăng Ngọc Thạch" -> "TT") cho ảnh đại diện
  String _chuCaiDau() {
    final cacTu = (_user['name'] ?? '').trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (cacTu.isEmpty) return '';
    if (cacTu.length == 1) return cacTu.first.substring(0, 1).toUpperCase();
    return (cacTu.first.substring(0, 1) + cacTu.last.substring(0, 1)).toUpperCase();
  }

  Future<void> _kiemTraCapNhat() async {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đang kiểm tra phiên bản mới...')));
    final info = await VersionService.checkForUpdate();
    if (!mounted) return;
    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bạn đang dùng phiên bản mới nhất.')));
    } else {
      showDialog(context: context, barrierDismissible: !info.forceUpdate, builder: (_) => UpdateDialog(info: info));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // v3.1: thẻ hồ sơ hiện đại – nền gradient Viettel, ảnh đại diện lớn, chạm để đổi ảnh (đồng bộ Website)
          Container(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(colors: [Color(0xFFEE0033), Color(0xFFB0001F), Color(0xFF7A0016)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              boxShadow: [BoxShadow(color: const Color(0xFFEE0033).withValues(alpha: .28), blurRadius: 22, offset: const Offset(0, 10))],
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _dangTaiAnh ? null : _doiAvatar,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .9)),
                      child: _anhDaiDien(40),
                    ),
                    if (_dangTaiAnh) const Positioned.fill(child: Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)))),
                    Positioned(
                      right: -2, bottom: -2,
                      child: Container(
                        width: 30, height: 30,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 6)]),
                        child: const Icon(Icons.photo_camera_rounded, size: 17, color: Color(0xFFEE0033)),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_user['name'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
                      const SizedBox(height: 6),
                      Text(_user['email'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: .85))),
                      if ((_user['phone'] ?? '').isNotEmpty) Text(_user['phone']!, style: TextStyle(color: Colors.white.withValues(alpha: .85))),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(20)),
                        child: const Text('Chạm ảnh để đổi · đồng bộ Website', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                AnimatedBuilder(
                  animation: themeController,
                  builder: (context, _) => ListTile(
                    leading: const Icon(Icons.dark_mode, color: AppTheme.viettelRed),
                    title: const Text('Giao diện'),
                    subtitle: Text(switch (themeController.themeMode) {
                      ThemeMode.light => 'Sáng',
                      ThemeMode.dark => 'Tối',
                      ThemeMode.system => 'Theo hệ thống',
                    }),
                    onTap: _chonGiaoDien,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.key_rounded, color: AppTheme.viettelRed),
                  title: const Text('Đổi mật khẩu'),
                  subtitle: const Text('Dùng chung cho App và Website'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoiMatKhauScreen())),
                ),
                if (_coCamBienVanTay) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.fingerprint, color: AppTheme.viettelRed),
                    title: const Text('Đăng nhập bằng vân tay'),
                    subtitle: const Text('Mở app nhanh không cần gõ mật khẩu'),
                    value: _vanTayDangBat,
                    onChanged: _doiVanTay,
                    activeThumbColor: AppTheme.viettelRed,
                  ),
                ],
                const Divider(height: 1),
                AnimatedBuilder(
                  animation: hoiDapBubbleController,
                  builder: (context, _) => SwitchListTile(
                    secondary: const Icon(Icons.chat_bubble, color: AppTheme.viettelRed),
                    title: const Text('Nút nổi "Hỏi đáp"'),
                    subtitle: const Text('Tắt đi nếu thấy che khuất tầm nhìn'),
                    value: hoiDapBubbleController.hienThi,
                    onChanged: hoiDapBubbleController.doiTrangThai,
                    activeThumbColor: AppTheme.viettelRed,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.system_update, color: AppTheme.viettelRed),
                  title: const Text('Kiểm tra cập nhật'),
                  subtitle: Text('Phiên bản hiện tại: $_versionName'),
                  onTap: _kiemTraCapNhat,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.share, color: AppTheme.viettelRed),
                  title: const Text('Chia sẻ link cài app'),
                  subtitle: const Text('Gửi cho đồng nghiệp qua Zalo, tin nhắn...'),
                  onTap: () => Share.share('Cài đặt app Viettel Khu Vực tại đây: ${AppConfig.baseUrl}/tai-app.php'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.call, color: AppTheme.viettelRed),
                  title: const Text('Hỗ trợ: 0968888005'),
                  subtitle: const Text('Admin: Tăng Ngọc Thạch · chạm để gọi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    try {
                      await launchUrl(Uri(scheme: 'tel', path: '0968888005'));
                    } catch (e) {
                      // Máy không có ứng dụng gọi điện (VD máy tính bảng) - bỏ qua
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _dangXuat,
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('Đăng xuất', style: TextStyle(color: Colors.red)),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red), padding: const EdgeInsets.symmetric(vertical: 14)),
          ),
        ],
      ),
    );
  }
}

class _IconTron extends StatelessWidget {
  final IconData icon;
  final Color mau;
  const _IconTron({required this.icon, required this.mau});
  @override
  Widget build(BuildContext context) => Container(
        width: 42, height: 42,
        decoration: BoxDecoration(color: mau.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: mau, size: 22),
      );
}
