import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';
import '../theme.dart';
import 'home_screen.dart';

/// v1.3.1 – Khung chung cho các màn Đăng ký / Đổi mật khẩu: đầu trang đỏ thương hiệu + thẻ form bo tròn
class _KhungForm extends StatelessWidget {
  final String tieuDe;
  final String moTa;
  final IconData icon;
  final List<Widget> children;
  const _KhungForm({
    required this.tieuDe,
    required this.moTa,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final toi = context.laCheDoToi;
    return Scaffold(
      backgroundColor: toi ? AppTheme.bgDark : AppTheme.bgLight,
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: Text(tieuDe),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                decoration: BoxDecoration(
                  color: context.mauNenThe,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: toi ? .3 : .07),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFFF7A66),
                            ),
                            child: StudioIcon(
                              icon,
                              color: Colors.white,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              moTa,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: context.mauChuPhu,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _O extends StatelessWidget {
  final TextEditingController ctrl;
  final String nhan;
  final IconData icon;
  final bool matKhau;
  final bool an;
  final VoidCallback? doiAn;
  final TextInputType? kieu;
  final Iterable<String>? goiY;
  final bool bat;
  const _O({
    required this.ctrl,
    required this.nhan,
    required this.icon,
    this.matKhau = false,
    this.an = true,
    this.doiAn,
    this.kieu,
    this.goiY,
    this.bat = true,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: ctrl,
      enabled: bat,
      obscureText: matKhau && an,
      keyboardType: kieu,
      autocorrect: false,
      enableSuggestions: !matKhau,
      autofillHints: goiY,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: nhan,
        prefixIcon: StudioIcon(icon),
        fillColor: context.mauNenO,
        suffixIcon:
            matKhau
                ? IconButton(
                  icon: StudioIcon(
                    an ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: doiAn,
                )
                : null,
      ),
    ),
  );
}

Widget _hopLoi(
  BuildContext context,
  String? loi, {
  bool tot = false,
}) => AnimatedSize(
  duration: const Duration(milliseconds: 180),
  child:
      loi == null
          ? const SizedBox(width: double.infinity)
          : Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: (tot ? Colors.green : Colors.red).withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                StudioIcon(
                  tot ? Icons.check_circle_outline : Icons.error_outline,
                  color: tot ? Colors.green : Colors.red,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    loi,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: tot ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),
);

Widget _nutChinh(String chu, bool dangChay, VoidCallback onTap) => SizedBox(
  height: 52,
  child: ElevatedButton(
    onPressed: dangChay ? null : onTap,
    child:
        dangChay
            ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.4,
              ),
            )
            : Text(chu),
  ),
);

// ============================================================================ ĐĂNG KÝ
class DangKyScreen extends StatefulWidget {
  const DangKyScreen({super.key});
  @override
  State<DangKyScreen> createState() => _DangKyScreenState();
}

class _DangKyScreenState extends State<DangKyScreen> {
  final _ten = TextEditingController(),
      _email = TextEditingController(),
      _sdt = TextEditingController(),
      _mk = TextEditingController(),
      _mk2 = TextEditingController();
  bool _an = true, _dangChay = false, _ghiNho = true;
  String? _loi;

  @override
  void dispose() {
    for (final c in [_ten, _email, _sdt, _mk, _mk2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _dangKy() async {
    final ten = _ten.text.trim(),
        email = _email.text.trim(),
        sdt = _sdt.text.trim();
    String? loi;
    if (ten.length < 2) {
      loi = 'Vui lòng nhập họ và tên.';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      loi = 'Email không hợp lệ.';
    } else if (sdt.isNotEmpty &&
        !RegExp(
          r'^\+?[0-9]{9,12}$',
        ).hasMatch(sdt.replaceAll(RegExp(r'[\s.]'), ''))) {
      loi = 'Số điện thoại không hợp lệ.';
    } else if (_mk.text.length < 6) {
      loi = 'Mật khẩu tối thiểu 6 ký tự.';
    } else if (_mk.text != _mk2.text) {
      loi = 'Nhập lại mật khẩu chưa khớp.';
    }
    if (loi != null) {
      setState(() => _loi = loi);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _dangChay = true;
      _loi = null;
    });
    final kq = await AuthService.register(
      name: ten,
      email: email,
      phone: sdt.replaceAll(RegExp(r'[\s.]'), ''),
      password: _mk.text,
      ghiNho: _ghiNho,
    );
    if (!mounted) return;
    setState(() => _dangChay = false);
    if (kq != null) {
      setState(() => _loi = kq);
      return;
    }
    TextInput.finishAutofillContext();
    FcmService.khoiTaoSauDangNhap();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) => _KhungForm(
    tieuDe: 'Đăng ký tài khoản',
    moTa:
        'Tài khoản dùng chung cho App và Website Viettel Khu Vực. Đăng ký xong là vào app ngay.',
    icon: Icons.person_add_alt_1_rounded,
    children: [
      _O(
        ctrl: _ten,
        nhan: 'Họ và tên *',
        icon: Icons.badge_outlined,
        goiY: const [AutofillHints.name],
        bat: !_dangChay,
      ),
      _O(
        ctrl: _email,
        nhan: 'Email *',
        icon: Icons.email_outlined,
        kieu: TextInputType.emailAddress,
        goiY: const [AutofillHints.email],
        bat: !_dangChay,
      ),
      _O(
        ctrl: _sdt,
        nhan: 'Số điện thoại',
        icon: Icons.phone_outlined,
        kieu: TextInputType.phone,
        goiY: const [AutofillHints.telephoneNumber],
        bat: !_dangChay,
      ),
      _O(
        ctrl: _mk,
        nhan: 'Mật khẩu * (từ 6 ký tự)',
        icon: Icons.lock_outline,
        matKhau: true,
        an: _an,
        doiAn: () => setState(() => _an = !_an),
        goiY: const [AutofillHints.newPassword],
        bat: !_dangChay,
      ),
      _O(
        ctrl: _mk2,
        nhan: 'Nhập lại mật khẩu *',
        icon: Icons.lock_reset_outlined,
        matKhau: true,
        an: _an,
        doiAn: () => setState(() => _an = !_an),
        bat: !_dangChay,
      ),
      CheckboxListTile(
        value: _ghiNho,
        onChanged:
            _dangChay ? null : (v) => setState(() => _ghiNho = v ?? true),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        dense: true,
        title: const Text('Ghi nhớ đăng nhập trên máy này'),
      ),
      _hopLoi(context, _loi),
      _nutChinh('Đăng ký', _dangChay, _dangKy),
      const SizedBox(height: 6),
      TextButton(
        onPressed: _dangChay ? null : () => Navigator.pop(context),
        child: const Text('Đã có tài khoản? Đăng nhập'),
      ),
    ],
  );
}

// ============================================================================ ĐỔI MẬT KHẨU
class DoiMatKhauScreen extends StatefulWidget {
  /// emailBanDau != null: mở từ màn Đăng nhập (chưa có phiên) – cần nhập email
  final String? emailBanDau;
  final bool tuManDangNhap;
  const DoiMatKhauScreen({
    super.key,
    this.emailBanDau,
    this.tuManDangNhap = false,
  });
  @override
  State<DoiMatKhauScreen> createState() => _DoiMatKhauScreenState();
}

class _DoiMatKhauScreenState extends State<DoiMatKhauScreen> {
  late final _email = TextEditingController(text: widget.emailBanDau ?? '');
  final _cu = TextEditingController(),
      _moi = TextEditingController(),
      _moi2 = TextEditingController();
  bool _an = true, _dangChay = false, _xong = false;
  String? _loi, _tot;

  @override
  void dispose() {
    for (final c in [_email, _cu, _moi, _moi2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _doi() async {
    String? loi;
    if (widget.tuManDangNhap &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      loi = 'Nhập email tài khoản.';
    } else if (_cu.text.isEmpty) {
      loi = 'Nhập mật khẩu hiện tại.';
    } else if (_moi.text.length < 6) {
      loi = 'Mật khẩu mới tối thiểu 6 ký tự.';
    } else if (_moi.text != _moi2.text) {
      loi = 'Nhập lại mật khẩu mới chưa khớp.';
    } else if (_moi.text == _cu.text) {
      loi = 'Mật khẩu mới phải khác mật khẩu hiện tại.';
    }
    if (loi != null) {
      setState(() => _loi = loi);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _dangChay = true;
      _loi = null;
    });
    final (l, tb) = await AuthService.changePassword(
      email: widget.tuManDangNhap ? _email.text.trim() : null,
      matKhauCu: _cu.text,
      matKhauMoi: _moi.text,
    );
    if (!mounted) return;
    setState(() {
      _dangChay = false;
      _loi = l;
      _tot = l == null ? tb : null;
      _xong = l == null;
    });
    if (l == null) TextInput.finishAutofillContext();
  }

  @override
  Widget build(BuildContext context) => _KhungForm(
    tieuDe: 'Đổi mật khẩu',
    moTa:
        'Mật khẩu mới dùng chung cho App và Website. Đổi xong, các thiết bị khác sẽ được đăng xuất.',
    icon: Icons.key_rounded,
    children: [
      if (widget.tuManDangNhap)
        _O(
          ctrl: _email,
          nhan: 'Email tài khoản',
          icon: Icons.email_outlined,
          kieu: TextInputType.emailAddress,
          goiY: const [AutofillHints.username],
          bat: !_dangChay && !_xong,
        ),
      _O(
        ctrl: _cu,
        nhan: 'Mật khẩu hiện tại',
        icon: Icons.lock_outline,
        matKhau: true,
        an: _an,
        doiAn: () => setState(() => _an = !_an),
        goiY: const [AutofillHints.password],
        bat: !_dangChay && !_xong,
      ),
      _O(
        ctrl: _moi,
        nhan: 'Mật khẩu mới (từ 6 ký tự)',
        icon: Icons.lock_reset_outlined,
        matKhau: true,
        an: _an,
        doiAn: () => setState(() => _an = !_an),
        goiY: const [AutofillHints.newPassword],
        bat: !_dangChay && !_xong,
      ),
      _O(
        ctrl: _moi2,
        nhan: 'Nhập lại mật khẩu mới',
        icon: Icons.lock_reset_outlined,
        matKhau: true,
        an: _an,
        doiAn: () => setState(() => _an = !_an),
        bat: !_dangChay && !_xong,
      ),
      _hopLoi(context, _loi),
      _hopLoi(context, _tot, tot: true),
      _xong
          ? _nutChinh(
            widget.tuManDangNhap ? 'Về Đăng nhập' : 'Xong',
            false,
            () => Navigator.pop(
              context,
              widget.tuManDangNhap ? _email.text.trim() : null,
            ),
          )
          : _nutChinh('Đổi mật khẩu', _dangChay, _doi),
    ],
  );
}
