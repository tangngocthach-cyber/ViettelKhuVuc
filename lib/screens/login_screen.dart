import '../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../appearance.dart';
import '../config.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';
import '../theme.dart';
import '../widgets/access_brand.dart';
import 'appearance_screen.dart';
import 'home_screen.dart';
import 'tai_khoan_form_screen.dart';
import 'webview_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _dangDangNhap = false;
  bool _anMatKhau = true;
  bool _ghiNho = true;
  bool _daSua = false;
  bool _matKhauCu = false;
  String? _loi;

  @override
  void initState() {
    super.initState();
    _docGhiNho();
  }

  Future<void> _docGhiNho() async {
    try {
      final n = await AuthService.thongTinGhiNho();
      if (!mounted ||
          _daSua ||
          _dangDangNhap ||
          _emailCtrl.text.isNotEmpty ||
          _passCtrl.text.isNotEmpty)
        return;
      setState(() {
        _emailCtrl.text = n.email;
        _passCtrl.text = n.matKhau;
        _matKhauCu = n.matKhau.isNotEmpty;
        _ghiNho = n.bat;
      });
    } catch (_) {
      if (mounted && !_daSua) setState(() => _ghiNho = false);
    }
  }

  void _nhap({required bool email}) {
    _daSua = true;
    if (_matKhauCu && email) _passCtrl.clear();
    if (_matKhauCu || _loi != null) {
      setState(() {
        _matKhauCu = false;
        _loi = null;
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _dangNhap() async {
    if (_dangDangNhap) return;
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _loi = 'Vui lòng nhập đầy đủ email và mật khẩu.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _dangDangNhap = true;
      _anMatKhau = true;
      _loi = null;
    });
    String? loi;
    try {
      loi = await AuthService.login(email, pass, ghiNho: _ghiNho);
    } catch (_) {
      loi = 'Chưa thể đăng nhập. Vui lòng kiểm tra kết nối rồi thử lại.';
    }
    if (!mounted) return;
    if (loi != null) {
      setState(() {
        _dangDangNhap = false;
        _loi = loi;
      });
      return;
    }
    TextInput.finishAutofillContext(shouldSave: _ghiNho);
    FcmService.khoiTaoSauDangNhap();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> _doiMatKhau() async {
    final email = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder:
            (_) => DoiMatKhauScreen(
              emailBanDau: _emailCtrl.text.trim(),
              tuManDangNhap: true,
            ),
      ),
    );
    if (email == null || !mounted) return;
    setState(() {
      _daSua = true;
      _emailCtrl.text = email;
      _passCtrl.clear();
      _matKhauCu = false;
      _loi = null;
      _anMatKhau = true;
    });
  }

  void _giaoDien() {
    if (_dangDangNhap) return;
    FocusScope.of(context).unfocus();
    if (!_anMatKhau) setState(() => _anMatKhau = true);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AppearanceScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final ink = context.mauChuChinh;
    final accent = a.accent;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(a.radius * .75),
      borderSide: BorderSide(color: ink.withValues(alpha: .13)),
    );
    InputDecoration field(
      String title,
      IconData icon, {
      Widget? suffix,
    }) => InputDecoration(
      labelText: title,
      filled: true,
      labelStyle: TextStyle(color: context.mauChuPhu, fontSize: 15),
      floatingLabelStyle: TextStyle(color: accent, fontWeight: FontWeight.w700),
      fillColor: Color.lerp(
        context.mauNenThe,
        context.mauNenO,
        a.dark ? .71 : .52,
      ),
      enabledBorder: border,
      border: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      prefixIcon: StudioIcon(icon, size: 21, color: accent),
      suffixIcon: suffix,
    );
    final goodToGo = !_dangDangNhap;
    final linkStyle = TextButton.styleFrom(
      foregroundColor: accent,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      minimumSize: const Size(44, 48),
    );
    return AccessShell(
      onAppearance: _giaoDien,
      child: AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Đăng nhập',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  letterSpacing: -.6,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Dùng tài khoản trên viettelkhuvuc.com',
              style: TextStyle(color: context.mauChuPhu),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _emailCtrl,
              onChanged: (_) => _nhap(email: true),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              enabled: goodToGo,
              cursorColor: accent,
              decoration: field('Email', Icons.alternate_email_rounded),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passCtrl,
              onChanged: (_) => _nhap(email: false),
              obscureText: _anMatKhau,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.password],
              enabled: goodToGo,
              onSubmitted: (_) => _dangNhap(),
              cursorColor: accent,
              decoration: field(
                'Mật khẩu',
                Icons.lock_outline_rounded,
                suffix: IconButton(
                  tooltip: _anMatKhau ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  icon: StudioIcon(
                    _anMatKhau
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed:
                      goodToGo
                          ? () => setState(() => _anMatKhau = !_anMatKhau)
                          : null,
                ),
              ),
            ),
            if (_loi != null) AccessNotice(_loi!),
            CheckboxListTile(
              value: _ghiNho,
              activeColor: a.primary,
              checkboxShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
              checkColor: Colors.white,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Ghi nhớ đăng nhập',
                style: TextStyle(
                  fontSize: 14,
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Chỉ bật trên máy cá nhân',
                style: TextStyle(fontSize: 12, color: context.mauChuPhu),
              ),
              onChanged:
                  goodToGo
                      ? (v) => setState(() {
                        _ghiNho = v == true;
                        _daSua = true;
                      })
                      : null,
            ),
            const SizedBox(height: 8),
            AccessAction(
              label: goodToGo ? 'Đăng nhập' : 'Đang đăng nhập…',
              onPressed: goodToGo ? _dangNhap : null,
              busy: !goodToGo,
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  style: linkStyle,
                  onPressed:
                      goodToGo
                          ? () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => const WebViewScreen(
                                    url:
                                        '${AppConfig.baseUrl}/tai-khoan-quen-mat-khau.php',
                                    title: 'Quên mật khẩu',
                                  ),
                            ),
                          )
                          : null,
                  child: const Text('Quên mật khẩu?'),
                ),
                TextButton(
                  style: linkStyle,
                  onPressed: goodToGo ? _doiMatKhau : null,
                  child: const Text('Đổi mật khẩu'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed:
                  goodToGo
                      ? () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DangKyScreen()),
                      )
                      : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: ink,
                side: BorderSide(color: ink.withValues(alpha: .22)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(a.radius * .8),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 10,
                ),
                minimumSize: const Size(0, 50),
              ),
              child: const Text(
                'Đăng ký tài khoản mới',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
