import '../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import '../appearance.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../services/fcm_service.dart';
import '../theme.dart';
import '../widgets/access_brand.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class BiometricLockScreen extends StatefulWidget {
  final bool moKhoaTaiCho;
  final bool tuDong;
  const BiometricLockScreen({
    super.key,
    this.moKhoaTaiCho = false,
    this.tuDong = true,
  });

  @override
  State<BiometricLockScreen> createState() => _BiometricLockScreenState();
}

class _BiometricLockScreenState extends State<BiometricLockScreen> {
  bool _dangXacThuc = false;
  bool _dangThoat = false;
  KieuMoKhoa _kieu = KieuMoKhoa.system;
  String? _loi;
  bool get _ban => _dangXacThuc || _dangThoat;

  @override
  void initState() {
    super.initState();
    FcmService.datSanSangMoThongBao(false);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final kieu = await BiometricService.kiemTra();
      if (!mounted || _ban) return;
      setState(() => _kieu = kieu);
      // Khóa thủ công phải chờ người dùng chủ động mở, tránh Face ID mở lại ngay.
      if (widget.tuDong && kieu.sanSang && _loi == null) _thuXacThuc();
    });
  }

  Future<void> _thuXacThuc() async {
    if (_ban) return;
    setState(() {
      _dangXacThuc = true;
      _loi = null;
    });
    final ketQua = await BiometricService.xacThuc();
    if (!mounted) return;
    if (!ketQua.thanhCong) {
      setState(() {
        _loi = ketQua.lyDoLoi;
        _dangXacThuc = false;
      });
      return;
    }
    bool conPhien;
    try {
      conPhien = await AuthService.isLoggedIn();
    } catch (_) {
      conPhien = false;
    }
    if (!mounted) return;
    if (!conPhien) {
      setState(() {
        _loi = 'Phiên đã hết hạn. Vui lòng đăng xuất và đăng nhập lại.';
        _dangXacThuc = false;
      });
      return;
    }
    if (widget.moKhoaTaiCho) {
      Navigator.of(context).pop(true);
    } else {
      FcmService.khoiTaoSauDangNhap();
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    }
  }

  Future<void> _dangXuat() async {
    if (_ban) return;
    setState(() => _dangThoat = true);
    final xacNhan = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Đăng xuất khỏi thiết bị?'),
            content: const Text(
              'Phiên hiện tại sẽ kết thúc và ứng dụng sẽ quên mật khẩu đã lưu.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Đăng xuất'),
              ),
            ],
          ),
    );
    if (!mounted) return;
    if (xacNhan != true) {
      setState(() => _dangThoat = false);
      return;
    }
    try {
      await FcmService.huyDangKy();
      await AuthService.logout(forgetPassword: true);
    } catch (_) {
      if (mounted)
        setState(() {
          _dangThoat = false;
          _loi = 'Chưa thể xóa phiên trên máy. Hãy thử lại.';
        });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final mau = a.accent;
    return PopScope(
      canPop: !widget.moKhoaTaiCho,
      child: AccessShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(a.radius + 6),
                  border: Border.all(color: mau.withValues(alpha: .2)),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      mau.withValues(alpha: .16),
                      mau.withValues(alpha: .04),
                    ],
                  ),
                ),
                child: StudioIcon(
                  switch (_kieu) {
                    KieuMoKhoa.face => Icons.face_rounded,
                    KieuMoKhoa.fingerprint => Icons.fingerprint,
                    _ => Icons.lock_outline_rounded,
                  },
                  size: 44,
                  color: mau,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Ứng dụng đã khóa',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              _kieu.moTa,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.mauChuPhu, height: 1.45),
            ),
            if (_loi != null) AccessNotice(_loi!),
            const SizedBox(height: 20),
            AccessAction(
              onPressed: _ban ? null : _thuXacThuc,
              busy: _dangXacThuc,
              label:
                  _dangXacThuc
                      ? 'Đang xác thực…'
                      : _loi == null
                      ? 'Mở khóa'
                      : 'Thử lại',
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _ban ? null : _dangXuat,
              style: TextButton.styleFrom(foregroundColor: mau),
              child: Text(
                _dangThoat ? 'Đang đăng xuất…' : 'Đăng xuất để dùng mật khẩu',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
