import '../widgets/windows_workspace.dart';
import '../widgets/studio_icon.dart';
import 'dart:io';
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
import '../appearance.dart';
import '../theme.dart';
import '../widgets/studio_backdrop.dart';
import '../widgets/icon_grid_view.dart' show ModuleGlyph;
import 'appearance_screen.dart';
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
  KieuMoKhoa? _kieu;
  bool _khoa = false;
  bool _dangSua = false;
  bool _dangThoat = false;
  bool _dangTaiAnh = false;
  bool get _ban => _dangSua || _dangThoat || _dangTaiAnh;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _bao(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _load({bool dongBo = false}) async {
    if (_ban) return;
    setState(() => _dangSua = true);
    try {
      // Splash/login đã gọi apiMe. Chỉ tải lại khi người dùng yêu cầu.
      if (dongBo && !await AuthService.validateSession()) {
        if (!mounted) return;
        FcmService.datSanSangMoThongBao(false);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
        return;
      }
      await AuthService.getAvatarUrl();
      final user = await AuthService.getCurrentUser();
      final khoa = await AuthService.isBiometricEnabled();
      final kieu = await BiometricService.kiemTra();
      String phienBan = '';
      try {
        phienBan = (await PackageInfo.fromPlatform()).version;
      } catch (_) {
        // Một số nền tảng không trả số phiên bản.
      }
      if (!mounted) return;
      setState(() {
        _user = user;
        _versionName = phienBan;
        _kieu = kieu;
        _khoa = khoa;
      });
    } catch (_) {
      if (mounted) setState(() => _kieu = KieuMoKhoa.unavailable);
      _bao('Chưa thể đọc thông tin tài khoản. Hãy làm mới để thử lại.');
    } finally {
      if (mounted) setState(() => _dangSua = false);
    }
  }

  Future<void> _doiKhoa(bool bat) async {
    if (_ban) return;
    setState(() => _dangSua = true);
    try {
      final ketQua = await BiometricService.xacThuc(
        lyDo:
            bat
                ? 'Xác nhận bật khóa Viettel Khu Vực'
                : 'Xác nhận tắt khóa Viettel Khu Vực',
      );
      if (!mounted) return;
      if (!ketQua.thanhCong) {
        _bao(ketQua.lyDoLoi ?? 'Chưa xác thực được. Cài đặt vẫn giữ nguyên.');
        return;
      }
      await AuthService.setBiometricEnabled(bat);
      if (!mounted) return;
      setState(() => _khoa = bat);
      _bao(bat ? 'Đã bật khóa ứng dụng.' : 'Đã tắt khóa ứng dụng.');
    } catch (_) {
      _bao('Chưa lưu được cài đặt khóa. Hãy thử lại.');
    } finally {
      if (mounted) setState(() => _dangSua = false);
    }
  }

  Widget _giaoDien(Appearance a) {
    final mode = switch (themeController.themeMode) {
      ThemeMode.light => 'Sáng',
      ThemeMode.dark => 'Tối',
      ThemeMode.system => 'Theo hệ thống',
    };
    final stops = [...a.colors, a.glow];
    return Material(
      color: context.mauNenThe,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(a.radius),
        side: BorderSide(color: a.accent.withValues(alpha: .24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              a.accent.withValues(alpha: .08),
              a.accent.withValues(alpha: 0),
            ],
          ),
        ),
        child: InkWell(
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppearanceScreen(),
                ),
              ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
            child: Row(
              children: [
                Column(
                  children: [
                    ModuleGlyph(icon: Icons.palette_rounded, tint: a.primary),
                    const SizedBox(height: 7),
                    SizedBox(
                      width: 47,
                      height: 14,
                      child: Stack(
                        children: [
                          for (var i = 0; i < stops.length; i++)
                            Positioned(
                              left: 11.0 * i,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: context.mauNenThe,
                                    width: 1.4,
                                  ),
                                  color: stops[i],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giao diện',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: context.mauChuChinh,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [a.name, if (a.custom) 'Tùy chỉnh', mode].join(' · '),
                        style: TextStyle(
                          color: a.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Biểu tượng · ' + a.iconLabel,
                        style: TextStyle(
                          color: context.mauChuPhu,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                StudioIcon(Icons.chevron_right_rounded, color: a.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _khoaNgay() {
    FcmService.datSanSangMoThongBao(false);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const BiometricLockScreen(tuDong: false),
      ),
      (route) => false,
    );
  }

  Future<void> _dangXuat() async {
    if (_ban) return;
    final xacNhan = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Đăng xuất khỏi thiết bị?'),
            content: Text(
              _khoa
                  ? 'Ứng dụng sẽ kết thúc phiên, tắt khóa và quên mật khẩu đã lưu. Chọn Khóa ngay trong Tài khoản nếu muốn giữ phiên.'
                  : 'Ứng dụng sẽ kết thúc phiên trên máy này. Mật khẩu được giữ nếu bạn đã chọn ghi nhớ.',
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
    if (xacNhan != true || !mounted || _ban) return;
    setState(() => _dangThoat = true);
    FcmService.datSanSangMoThongBao(false);
    try {
      await FcmService.huyDangKy();
      await AuthService.logout(forgetPassword: _khoa);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _dangThoat = false);
      _bao('Chưa thể xóa phiên trên máy. Vui lòng thử lại.');
    }
  }

  /// v3.1: đổi ảnh đại diện – lưu lên máy chủ, Website/Chat thấy ngay ảnh mới
  Future<void> _doiAvatar() async {
    final coAnh = AuthService.avatarUrl.value != null;
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (_) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Ảnh đại diện',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                if (Platform.isAndroid || Platform.isIOS)
                  ListTile(
                    leading: _IconTron(
                      icon: Icons.photo_camera_rounded,
                      mau: Appearance.of(context).primary,
                    ),
                    title: const Text('Chụp ảnh mới'),
                    onTap: () => Navigator.pop(context, 'chup'),
                  ),
                ListTile(
                  leading: const _IconTron(
                    icon: Icons.photo_library_rounded,
                    mau: Color(0xFF2563EB),
                  ),
                  title: const Text('Chọn từ thư viện'),
                  onTap: () => Navigator.pop(context, 'thu_vien'),
                ),
                if (coAnh)
                  ListTile(
                    leading: const _IconTron(
                      icon: Icons.delete_outline_rounded,
                      mau: Color(0xFF64748B),
                    ),
                    title: const Text('Gỡ ảnh đại diện'),
                    onTap: () => Navigator.pop(context, 'go'),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
    if (chon == null || !mounted || _ban) return;
    String? loi;
    setState(() => _dangTaiAnh = true);
    try {
      if (chon == 'go') {
        loi = await AuthService.removeAvatar();
      } else {
        final anh = await ImagePicker().pickImage(
          source: chon == 'chup' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1280,
          maxHeight: 1280,
          imageQuality: 88,
        );
        if (anh == null || !mounted) return;
        loi = await AuthService.uploadAvatar(anh.path);
      }
    } catch (_) {
      loi = 'Chưa mở được ảnh. Hãy kiểm tra quyền truy cập và thử lại.';
    } finally {
      if (mounted) setState(() => _dangTaiAnh = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          loi ??
              (chon == 'go'
                  ? 'Đã gỡ ảnh đại diện.'
                  : 'Đã cập nhật ảnh đại diện – Website và Chat đồng bộ ngay.'),
        ),
      ),
    );
  }

  Widget _anhDaiDien(double r) {
    return ValueListenableBuilder<String?>(
      valueListenable: AuthService.avatarUrl,
      builder: (context, url, _) {
        final chu = _chuCaiDau();
        final macDinh = Container(
          width: r * 2,
          height: r * 2,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: Appearance.of(context).colors.reversed.toList(),
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child:
              chu.isEmpty
                  ? StudioIcon(
                    Icons.person_rounded,
                    color: Colors.white,
                    size: r,
                  )
                  : Text(
                    chu,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: r * .7,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
        );
        if (url == null) return macDinh;
        return ClipOval(
          child: CachedNetworkImage(
            imageUrl: url,
            width: r * 2,
            height: r * 2,
            fit: BoxFit.cover,
            placeholder: (_, __) => macDinh,
            errorWidget: (_, __, ___) => macDinh,
          ),
        );
      },
    );
  }

  /// Chữ cái đầu của tên
  String _chuCaiDau() {
    final cacTu =
        (_user['name'] ?? '')
            .trim()
            .split(RegExp(r'\s+'))
            .where((t) => t.isNotEmpty)
            .toList();
    if (cacTu.isEmpty) return '';
    if (cacTu.length == 1) return cacTu.first.characters.first.toUpperCase();
    return (cacTu.first.characters.first + cacTu.last.characters.first)
        .toUpperCase();
  }

  Future<void> _kiemTraCapNhat() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đang kiểm tra phiên bản mới...')),
    );
    bool current = false;
    final info = await VersionService.checkForUpdate(onCurrent: () => current = true);
    if (!mounted) return;
    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            current ? 'Bạn đang dùng phiên bản mới nhất.'
                : 'Chưa kiểm tra được phiên bản. Kiểm tra mạng và thử lại.',
          ),
        ),
      );
    } else {
      showDialog(
        context: context,
        barrierDismissible: !info.forceUpdate,
        builder: (_) => UpdateDialog(info: info),
      );
    }
  }

  Widget _nhom(String ten, List<Widget> cacMuc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(4, isWindowsWorkspace(context) ? 10 : 24, 4, 10),
          child: Semantics(
            header: true,
            child: Text(
              ten,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.mauChuChinh,
              ),
            ),
          ),
        ),
        Material(
          color: context.mauNenThe,
          borderRadius: BorderRadius.circular(Appearance.of(context).radius),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < cacMuc.length; i++) ...[
                if (i != 0) const Divider(height: 1, indent: 16, endIndent: 16),
                cacMuc[i],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _hoSo() {
    final compact =
        MediaQuery.sizeOf(context).width < 390 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final avatar = Semantics(
      button: true,
      label: 'Thay ảnh đại diện',
      child: InkWell(
        onTap: _ban ? null : _doiAvatar,
        customBorder: const CircleBorder(),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: _anhDaiDien(36),
            ),
            if (_dangTaiAnh)
              const Positioned.fill(
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Colors.white,
                ),
              ),
            Positioned(
              right: -2,
              bottom: -2,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: Colors.white,
                child: StudioIcon(
                  Icons.photo_camera_rounded,
                  size: 17,
                  color: Appearance.of(context).primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _user['name'] ?? 'Tài khoản',
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 5),
        for (final field in ['email', 'phone'])
          if ((_user[field] ?? '').isNotEmpty)
            Text(
              _user[field]!,
              style: const TextStyle(color: Colors.white, height: 1.55),
            ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: _ban ? null : _doiAvatar,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white70,
            backgroundColor: Colors.white.withValues(alpha: .16),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: const Text('Đổi ảnh đại diện'),
        ),
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Appearance.of(context).radius),
      child: StudioBackdrop(
        compact: true,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child:
              compact
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [avatar, const SizedBox(height: 16), details],
                  )
                  : Row(
                    children: [
                      avatar,
                      const SizedBox(width: 20),
                      Expanded(child: details),
                    ],
                  ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kieu = _kieu;
    final desktop = isWindowsWorkspace(context);
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final a = Appearance.of(context);
    final accent = a.accent;
    Widget? icon(IconData data, Color color) =>
        compact ? null : _IconTron(icon: data, mau: color);
    final blue = Theme.of(context).colorScheme.secondary;
    final purple = Theme.of(context).colorScheme.tertiary;
    final profile = <Widget>[
                  _hoSo(),
                  const SizedBox(height: 14),
                  // Đổi từ Theo hệ thống sang Sáng có thể giữ nguyên ThemeData.
                  ListenableBuilder(
                    listenable: themeController,
                    builder: (_, __) => _giaoDien(a),
                  ),
                  if (_dangSua)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(),
                    ),
    ];
    final settings = <Widget>[
                  _nhom('Bảo mật', [
                    SwitchListTile(
                      secondary: icon(
                        kieu == KieuMoKhoa.fingerprint
                            ? Icons.fingerprint
                            : Icons.face_rounded,
                        accent,
                      ),
                      title: Text(kieu?.ten ?? 'Khóa ứng dụng'),
                      subtitle: Text(
                        kieu == null
                            ? 'Đang kiểm tra thiết bị…'
                            : kieu.sanSang
                            ? '${kieu.moTa} Khóa khi mở ứng dụng và sau 3 phút ở nền.'
                            : kieu.moTa,
                      ),
                      value: _khoa,
                      onChanged:
                          _ban || kieu == null || !kieu.sanSang
                              ? null
                              : _doiKhoa,
                    ),
                    if (kieu != null && !kieu.sanSang)
                      ListTile(
                        leading: icon(Icons.refresh_rounded, blue),
                        title: const Text('Kiểm tra lại thiết bị'),
                        onTap: _ban ? null : () => _load(),
                      ),
                    if (_khoa)
                      ListTile(
                        leading: icon(Icons.lock_clock_outlined, blue),
                        title: const Text('Khóa ngay'),
                        subtitle: const Text(
                          'Giữ phiên đăng nhập trên thiết bị này',
                        ),
                        onTap: _ban ? null : _khoaNgay,
                      ),
                    ListTile(
                      leading: icon(Icons.key_rounded, purple),
                      title: const Text('Đổi mật khẩu'),
                      subtitle: const Text('Áp dụng cho ứng dụng và website'),
                      trailing: const StudioIcon(Icons.chevron_right_rounded),
                      onTap:
                          _ban
                              ? null
                              : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const DoiMatKhauScreen(),
                                ),
                              ),
                    ),
                  ]),
                  _nhom('Cá nhân hóa', [
                    AnimatedBuilder(
                      animation: hoiDapBubbleController,
                      builder:
                          (_, __) => SwitchListTile(
                            secondary: icon(Icons.forum_outlined, blue),
                            title: const Text('Nút nổi Hỏi đáp'),
                            subtitle: const Text(
                              'Truy cập trợ lý khi đang làm việc',
                            ),
                            value: hoiDapBubbleController.hienThi,
                            onChanged: hoiDapBubbleController.doiTrangThai,
                          ),
                    ),
                  ]),
                  _nhom('Ứng dụng và hỗ trợ', [
                    ListTile(
                      leading: icon(Icons.system_update_alt_rounded, blue),
                      title: Text(
                        Platform.isAndroid
                            ? 'Kiểm tra cập nhật'
                            : 'Viettel Khu Vực',
                      ),
                      subtitle: Text(
                        _versionName.isEmpty
                            ? 'Thông tin phiên bản'
                            : 'Phiên bản $_versionName',
                      ),
                      onTap: Platform.isAndroid ? _kiemTraCapNhat : null,
                    ),
                    Builder(
                      builder:
                          (ctx) => ListTile(
                            leading: icon(Icons.ios_share_rounded, purple),
                            title: const Text('Chia sẻ liên kết cài đặt'),
                            onTap: () async {
                              final box = ctx.findRenderObject() as RenderBox?;
                              try {
                                await Share.share(
                                  'Cài đặt Viettel Khu Vực tại ${AppConfig.baseUrl}/tai-app.php',
                                  sharePositionOrigin:
                                      box == null
                                          ? null
                                          : box.localToGlobal(Offset.zero) &
                                              box.size,
                                );
                              } catch (_) {
                                _bao('Thiết bị chưa mở được trình chia sẻ.');
                              }
                            },
                          ),
                    ),
                    ListTile(
                      leading: icon(Icons.call_outlined, accent),
                      title: const Text('Liên hệ hỗ trợ'),
                      subtitle: const Text('Xem số điện thoại và kênh hỗ trợ hiện hành'),
                      onTap: () async {
                        try {
                          if (await launchUrl(Uri.parse(AppConfig.urlLienHe))) {
                            return;
                          }
                        } catch (_) {}
                        if (mounted) _bao('Chưa mở được trang hỗ trợ. Vui lòng thử lại.');
                      },
                    ),
                  ]),
                  const SizedBox(height: 22),
                  OutlinedButton(
                    onPressed: _ban ? null : _dangXuat,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      side: BorderSide(color: accent),
                      minimumSize: const Size(0, 50),
                    ),
                    child: Text(_dangThoat ? 'Đang đăng xuất…' : 'Đăng xuất'),
                  ),
    ];
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: desktop ? null : const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        backgroundColor: desktop ? context.mauNenThe : null,
        foregroundColor: desktop ? context.mauChuChinh : null,
        titleTextStyle: desktop ? Theme.of(context).textTheme.titleLarge : null,

        title: const Text('Tài khoản'),
        centerTitle: !desktop,
        actions: [
          IconButton(
            tooltip: 'Đồng bộ tài khoản',
            onPressed: _ban ? null : () => _load(dongBo: true),
            icon: const StudioIcon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: desktop ? 1440 : 760),
            child: RefreshIndicator(
              onRefresh: () => _load(dongBo: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  if (desktop && MediaQuery.sizeOf(context).width >= 1100)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: profile)),
                      const SizedBox(width: 22),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: settings)),
                    ])
                  else ...[...profile, ...settings],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconTron extends StatelessWidget {
  final IconData icon;
  final Color mau;
  const _IconTron({required this.icon, required this.mau});
  @override
  Widget build(BuildContext context) => ModuleGlyph(icon: icon, tint: mau);
}
