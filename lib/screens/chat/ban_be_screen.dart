import 'package:flutter/material.dart';

import '../../models/chat_models.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/anh_dai_dien.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import '../qr_scanner_screen.dart';
import 'chat_detail_screen.dart';
import 'ma_qr_screen.dart';
import 'tuong_tac.dart';

/// Hiện mã QR kết bạn của người đang đăng nhập.
Future<void> moMaCuaToi(BuildContext context) async {
  try {
    final ma = await ChatService.maKetBan();
    final toi = await AuthService.getCurrentUser();
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MaQrScreen(
          tieuDe: 'Mã QR của tôi',
          ten: toi['name'] ?? 'Tôi',
          anh: AuthService.avatarUrl.value,
          noiDung: '$tienToQrBan$ma',
          huongDan:
              'Đưa mã này cho đồng nghiệp: vào Chat → Danh bạ → Quét mã để '
              'gửi lời mời kết bạn.',
        ),
      ),
    );
  } catch (e) {
    if (context.mounted) baoChat(context, ChatService.loiChu(e));
  }
}

/// Xử lý nội dung đã quét hoặc dán: mã kết bạn hoặc mã vào nhóm.
Future<void> xuLyMaChat(BuildContext context, String noiDung) async {
  final maBan = tachMa(noiDung, tienToQrBan);
  final maNhom = tachMa(noiDung, tienToQrNhom);
  try {
    if (maBan != null) {
      final nguoi = await ChatService.xemMaBan(maBan);
      if (!context.mounted) return;
      if (nguoi.quanHe == 'ban') {
        await moTheNguoi(
          context,
          id: nguoi.id,
          ten: nguoi.name,
          anh: nguoi.avatarUrl,
          quanHe: 'ban',
        );
        return;
      }
      if (!await hoiLai(
        context,
        tieuDe: 'Kết bạn',
        noiDung: 'Gửi lời mời kết bạn đến ${nguoi.name}?',
        dongY: 'Gửi lời mời',
      )) {
        return;
      }
      final kq = await ChatService.moiKetBan(ma: maBan);
      if (context.mounted) {
        baoChat(
          context,
          kq == 'ban'
              ? 'Đã trở thành bạn bè với ${nguoi.name}.'
              : 'Đã gửi lời mời đến ${nguoi.name}.',
        );
      }
    } else if (maNhom != null) {
      await _vaoNhom(context, maNhom);
    } else {
      baoChat(context, 'Đây không phải mã kết bạn hay mã nhóm của Chat.');
    }
  } catch (e) {
    if (context.mounted) baoChat(context, ChatService.loiChu(e));
  }
}

Future<void> _vaoNhom(BuildContext context, String ma) async {
  final n = await ChatService.xemMaNhom(ma);
  if (!context.mounted) return;
  final ten = '${n['ten'] ?? 'Nhóm'}';
  var id = int.tryParse('${n['conversation_id']}') ?? 0;
  if (n['da_o_trong'] != true) {
    if (!await hoiLai(
      context,
      tieuDe: 'Vào nhóm',
      noiDung: 'Tham gia nhóm "$ten" (${n['so_thanh_vien']} thành viên)?',
      dongY: 'Tham gia',
    )) {
      return;
    }
    id = await ChatService.thamGiaNhom(ma);
  }
  if (id <= 0 || !context.mounted) return;
  final cuoc = await layCuoc(id, ten: ten, loai: 'nhom');
  if (!context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ChatDetailScreen(conversation: cuoc)),
  );
}

/// Quét mã bằng camera hoặc chọn ảnh, rồi xử lý.
Future<void> quetMaChat(BuildContext context) async {
  final noiDung = await Navigator.push<String>(
    context,
    MaterialPageRoute(builder: (_) => const QrScannerScreen(traKetQua: true)),
  );
  if (noiDung == null || !context.mounted) return;
  await xuLyMaChat(context, noiDung);
}

/// Thêm bạn theo số điện thoại hoặc email chính xác.
Future<void> moThemBan(BuildContext context, {VoidCallback? sauKhiDoi}) async {
  final q = await nhapChu(
    context,
    tieuDe: 'Thêm bạn',
    goiY: 'Số điện thoại hoặc email đã đăng ký',
    dongY: 'Tìm',
  );
  if (q == null || q.isEmpty || !context.mounted) return;
  try {
    final ds = await ChatService.timBan(q);
    if (!context.mounted) return;
    if (ds.isEmpty) {
      baoChat(context, 'Không tìm thấy tài khoản nào khớp chính xác.');
      return;
    }
    final n = ds.first;
    await moTheNguoi(
      context,
      id: n.id,
      ten: n.name,
      anh: n.avatarUrl,
      quanHe: n.quanHe,
      sauKhiDoi: sauKhiDoi,
    );
  } catch (e) {
    if (context.mounted) baoChat(context, ChatService.loiChu(e));
  }
}

/// Danh bạ Chat: bạn bè (nhắn tin, gọi, gọi video) và lời mời kết bạn.
class BanBeScreen extends StatefulWidget {
  const BanBeScreen({super.key});
  @override
  State<BanBeScreen> createState() => _BanBeScreenState();
}

class _BanBeScreenState extends State<BanBeScreen> {
  DanhBa _db = const DanhBa();
  bool _dangTai = true;
  String? _loi;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    try {
      final db = await ChatService.layDanhBa();
      if (mounted) {
        setState(() {
          _db = db;
          _loi = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loi = ChatService.loiChu(e));
    } finally {
      if (mounted) setState(() => _dangTai = false);
    }
  }

  Future<void> _lam(Future<void> Function() viec) async {
    try {
      await viec();
    } catch (e) {
      if (mounted) baoChat(context, ChatService.loiChu(e));
    }
    await _tai();
  }

  void _moThe(NguoiBan n) => moTheNguoi(
    context,
    id: n.id,
    ten: n.name,
    anh: n.avatarUrl,
    quanHe: n.quanHe,
    sauKhiDoi: _tai,
  );

  Widget _trong(String chu) => ListView(
    children: [
      Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          chu,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.mauChuPhu),
        ),
      ),
    ],
  );

  Widget _dong(NguoiBan n, String? phu, Widget cuoi) => ListTile(
    contentPadding: const EdgeInsets.only(left: 14, right: 4),
    leading: AnhDaiDien(ten: n.name, url: n.avatarUrl),
    title: Text(n.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: phu == null ? null : Text(phu),
    trailing: cuoi,
    onTap: () => _moThe(n),
  );

  Widget _nut(IconData icon, String chu, VoidCallback lam) => IconButton(
    tooltip: chu,
    onPressed: lam,
    icon: StudioIcon(icon),
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: const Text('Danh bạ'),
        actions: [
          IconButton(
            tooltip: 'Mã QR của tôi',
            onPressed: () => moMaCuaToi(context),
            icon: const StudioIcon(Icons.qr_code_rounded),
          ),
          IconButton(
            tooltip: 'Quét mã',
            onPressed: () async {
              await quetMaChat(context);
              await _tai();
            },
            icon: const StudioIcon(Icons.qr_code_scanner_rounded),
          ),
          IconButton(
            tooltip: 'Thêm bạn',
            onPressed: () => moThemBan(context, sauKhiDoi: _tai),
            icon: const StudioIcon(Icons.person_add_alt_1_rounded),
          ),
        ],
        bottom: TabBar(
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [
            Tab(text: 'Bạn bè (${_db.ban.length})'),
            Tab(text: 'Lời mời (${_db.den.length})'),
          ],
        ),
      ),
      body: SafeArea(
        child: _dangTai
            ? const Center(child: CircularProgressIndicator())
            : _loi != null
            ? _trong(_loi!)
            : TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: _tai,
                    child: _db.ban.isEmpty
                        ? _trong(
                            'Chưa có bạn bè. Bấm biểu tượng thêm bạn hoặc '
                            'quét mã QR của đồng nghiệp.',
                          )
                        : ListView(
                            children: [
                              for (final n in _db.ban)
                                _dong(
                                  n,
                                  null,
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _nut(
                                        Icons.chat_bubble_outline_rounded,
                                        'Nhắn tin cho ${n.name}',
                                        () => nhanTin(context, n.id, n.name),
                                      ),
                                      _nut(
                                        Icons.call_rounded,
                                        'Gọi cho ${n.name}',
                                        () => goiNguoi(
                                          context,
                                          n.id,
                                          n.name,
                                          'audio',
                                        ),
                                      ),
                                      _nut(
                                        Icons.videocam_rounded,
                                        'Gọi video cho ${n.name}',
                                        () => goiNguoi(
                                          context,
                                          n.id,
                                          n.name,
                                          'video',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),
                  RefreshIndicator(
                    onRefresh: _tai,
                    child: _db.den.isEmpty && _db.di.isEmpty
                        ? _trong('Không có lời mời nào đang chờ.')
                        : ListView(
                            children: [
                              for (final n in _db.den)
                                _dong(
                                  n,
                                  'Muốn kết bạn với bạn',
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _nut(
                                        Icons.close_rounded,
                                        'Từ chối ${n.name}',
                                        () => _lam(
                                          () => ChatService.goBan(n.id),
                                        ),
                                      ),
                                      FilledButton(
                                        onPressed: () => _lam(
                                          () => ChatService.chapNhanBan(n.id),
                                        ),
                                        child: const Text('Đồng ý'),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                  ),
                                ),
                              for (final n in _db.di)
                                _dong(
                                  n,
                                  'Bạn đã gửi lời mời',
                                  TextButton(
                                    onPressed: () =>
                                        _lam(() => ChatService.goBan(n.id)),
                                    child: const Text('Thu hồi'),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
      ),
    ),
  );
}
