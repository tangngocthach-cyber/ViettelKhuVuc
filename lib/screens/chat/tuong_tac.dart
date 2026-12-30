import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/anh_dai_dien.dart';
import '../../widgets/studio_icon.dart';
import 'chat_calls.dart';
import 'chat_detail_screen.dart';

/// Nút tròn có nhãn (Nhắn tin, Gọi điện, Gọi video…). Tự chia đều theo hàng.
class NutTron extends StatelessWidget {
  final IconData icon;
  final String nhan;
  final VoidCallback? onTap;
  const NutTron({super.key, required this.icon, required this.nhan, this.onTap});

  @override
  Widget build(BuildContext context) {
    final mau = Appearance.of(context).accent;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              Container(
                height: 48, width: 48, alignment: Alignment.center,
                decoration: BoxDecoration(color: mau.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(16), border: Border.all(color: mau.withValues(alpha:.11))),
                child: StudioIcon(icon, size: 23, color: mau),
              ),
              const SizedBox(height: 7),
              Text(
                nhan,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(fontSize: 12.5, color: context.mauChuChinh),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Khối thẻ bo tròn chứa các dòng chức năng.
class TheKhoi extends StatelessWidget {
  final List<Widget> children;
  const TheKhoi({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.mauNenThe,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// Một dòng chức năng trong [TheKhoi].
class DongChucNang extends StatelessWidget {
  final IconData icon;
  final String nhan;
  final String? phu;
  final Widget? cuoi;
  final VoidCallback? onTap;
  final bool nguyHiem;
  const DongChucNang({
    super.key,
    required this.icon,
    required this.nhan,
    this.phu,
    this.cuoi,
    this.onTap,
    this.nguyHiem = false,
  });

  @override
  Widget build(BuildContext context) {
    final mau = nguyHiem ? const Color(0xFFDC2626) : context.mauChuChinh;
    return ListTile(
      leading: StudioIcon(icon, color: mau, size: 23),
      title: Text(nhan, style: TextStyle(color: mau, fontSize: 15)),
      subtitle: phu == null ? null : Text(phu!),
      trailing:
          cuoi ??
          (nguyHiem || onTap == null
              ? null
              : Icon(Icons.chevron_right_rounded, color: context.mauChuPhu)),
      onTap: onTap,
    );
  }
}

void baoChat(BuildContext context, String chu) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(chu)));
  }
}

Future<bool> hoiLai(
  BuildContext context, {
  required String tieuDe,
  required String noiDung,
  String dongY = 'Đồng ý',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tieuDe),
        content: Text(noiDung),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(dongY),
          ),
        ],
      ),
    ) ??
    false;

/// Hỏi một dòng chữ (tên nhóm, mô tả, số điện thoại…).
Future<String?> nhapChu(
  BuildContext context, {
  required String tieuDe,
  String banDau = '',
  String? goiY,
  String dongY = 'Lưu',
  int soDong = 1,
  int? toiDa,
}) => showDialog<String>(
  context: context,
  builder: (_) => _HopNhap(
    tieuDe: tieuDe,
    banDau: banDau,
    goiY: goiY,
    dongY: dongY,
    soDong: soDong,
    toiDa: toiDa,
  ),
);

class _HopNhap extends StatefulWidget {
  final String tieuDe, banDau, dongY;
  final String? goiY;
  final int soDong;
  final int? toiDa;
  const _HopNhap({
    required this.tieuDe,
    required this.banDau,
    required this.dongY,
    required this.soDong,
    this.goiY,
    this.toiDa,
  });
  @override
  State<_HopNhap> createState() => _HopNhapState();
}

class _HopNhapState extends State<_HopNhap> {
  late final _o = TextEditingController(text: widget.banDau);
  @override
  void dispose() {
    _o.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.tieuDe),
    content: TextField(
      controller: _o,
      autofocus: true,
      minLines: 1,
      maxLines: widget.soDong,
      maxLength: widget.toiDa,
      decoration: InputDecoration(
        hintText: widget.goiY,
        border: const OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _o.text.trim()),
        child: Text(widget.dongY),
      ),
    ],
  );
}

Future<void> goiCuoc(BuildContext context, int conversationId, String mode) async {
  final route = ModalRoute.of(context);
  final ok = await moCuocGoi(conversationId, mode, ChatService.callRequest,
    open: (uri) async {
      if (!context.mounted || !(route?.isCurrent ?? true)) return false;
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    });
  if (!ok && context.mounted) {
    baoChat(context, 'Không mở được cuộc gọi. Kiểm tra kết nối rồi thử lại.');
  }
}

/// Cuộc trò chuyện theo mã; chưa thấy trong danh sách thì dựng tạm để mở.
Future<ChatConversation> layCuoc(
  int id, {
  required String ten,
  String loai = 'ca_nhan',
}) async {
  try {
    final ds = await ChatService.getConversations();
    for (final c in ds) {
      if (c.id == id) return c;
    }
  } catch (_) {}
  return ChatConversation(
    id: id,
    ten: ten,
    loai: loai,
    soTinChuaDoc: 0,
    soThanhVien: 2,
  );
}

/// Trò chuyện riêng với một người (tạo nếu chưa có). Trả null và báo lý do
/// nếu không được phép hoặc máy chủ chưa hỗ trợ mà chưa có cuộc cũ.
Future<ChatConversation?> timHoacTaoChatRieng(
  BuildContext context,
  int customerId,
  String ten,
) async {
  try {
    final id = await ChatService.moChatRieng(customerId);
    return await layCuoc(id, ten: ten);
  } catch (e) {
    // Máy chủ cũ: dùng lại cuộc 1-1 đã có (đối chiếu mã khách để không
    // mở nhầm người trùng tên).
    if (ChatService.loiChu(e) == ChatService.mayChuCu) {
      try {
        for (final c in await ChatService.getConversations()) {
          if (c.loai != 'ca_nhan' || c.ten.trim() != ten.trim()) continue;
          final tv = await ChatService.layThanhVienNhom(c.id);
          if (tv.any((m) => m.customerId == customerId)) return c;
        }
      } catch (_) {}
    }
    if (context.mounted) baoChat(context, ChatService.loiChu(e));
    return null;
  }
}

Future<void> nhanTin(
  BuildContext context,
  int customerId,
  String ten, {
  String? vanBan,
}) async {
  final c = await timHoacTaoChatRieng(context, customerId, ten);
  if (c == null || !context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChatDetailScreen(conversation: c, vanBanMoDau: vanBan),
    ),
  );
}

Future<void> goiNguoi(
  BuildContext context,
  int customerId,
  String ten,
  String mode,
) async {
  final c = await timHoacTaoChatRieng(context, customerId, ten);
  if (c == null || !context.mounted) return;
  await goiCuoc(context, c.id, mode);
}

/// Thao tác quản trị hiện thêm ở thẻ thành viên.
class ViecQuanTri {
  final IconData icon;
  final String nhan;
  final bool nguyHiem;
  final VoidCallback lam;
  const ViecQuanTri(this.icon, this.nhan, this.lam, {this.nguyHiem = false});
}

/// Thẻ một người: Nhắn tin, Gọi điện, Gọi video, kết bạn và quản trị nhóm.
Future<void> moTheNguoi(
  BuildContext context, {
  required int id,
  required String ten,
  String? anh,
  String? phuDe,
  List<ViecQuanTri> quanTri = const [],
  String? quanHe,
  VoidCallback? sauKhiDoi,
}) async {
  final chon = await showModalBottomSheet<VoidCallback>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TheNguoi(
      id: id,
      ten: ten,
      anh: anh,
      phuDe: phuDe,
      quanTri: quanTri,
      quanHe: quanHe,
      manHinh: context,
      sauKhiDoi: sauKhiDoi,
    ),
  );
  chon?.call();
}

class _TheNguoi extends StatefulWidget {
  final int id;
  final String ten;
  final String? anh, phuDe, quanHe;
  final List<ViecQuanTri> quanTri;
  final BuildContext manHinh;
  final VoidCallback? sauKhiDoi;
  const _TheNguoi({
    required this.id,
    required this.ten,
    required this.quanTri,
    required this.manHinh,
    this.anh,
    this.phuDe,
    this.quanHe,
    this.sauKhiDoi,
  });
  @override
  State<_TheNguoi> createState() => _TheNguoiState();
}

class _TheNguoiState extends State<_TheNguoi> {
  String? _quanHe; // null: đang tải hoặc máy chủ chưa hỗ trợ kết bạn
  bool _ban = false;

  @override
  void initState() {
    super.initState();
    _quanHe = widget.quanHe;
    if (_quanHe == null) _tai();
  }

  Future<void> _tai() async {
    try {
      final db = await ChatService.layDanhBa();
      if (mounted) setState(() => _quanHe = db.quanHeVoi(widget.id));
    } catch (_) {}
  }

  Future<void> _doi(Future<String> Function() lam) async {
    if (_ban) return;
    setState(() => _ban = true);
    try {
      final moi = await lam();
      widget.sauKhiDoi?.call();
      if (mounted) setState(() => _quanHe = moi);
    } catch (e) {
      if (widget.manHinh.mounted) {
        baoChat(widget.manHinh, ChatService.loiChu(e));
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _ban = false);
    }
  }

  void _dong(VoidCallback lam) => Navigator.pop<VoidCallback>(context, lam);

  List<Widget> _dongBanBe() {
    final id = widget.id;
    Future<String> go() async {
      await ChatService.goBan(id);
      return 'la';
    }

    switch (_quanHe) {
      case 'ban':
        return [
          DongChucNang(
            icon: Icons.person_off_outlined,
            nhan: 'Huỷ kết bạn',
            phu: 'Đang là bạn bè',
            cuoi: const SizedBox.shrink(),
            onTap: () async {
              if (await hoiLai(
                context,
                tieuDe: 'Huỷ kết bạn',
                noiDung: 'Huỷ kết bạn với ${widget.ten}?',
              )) {
                await _doi(go);
              }
            },
          ),
        ];
      case 'da_gui':
        return [
          DongChucNang(
            icon: Icons.hourglass_top_rounded,
            nhan: 'Thu hồi lời mời kết bạn',
            phu: 'Đang chờ đồng ý',
            cuoi: const SizedBox.shrink(),
            onTap: () => _doi(go),
          ),
        ];
      case 'cho_toi_duyet':
        return [
          DongChucNang(
            icon: Icons.how_to_reg_rounded,
            nhan: 'Chấp nhận kết bạn',
            onTap: () => _doi(() async {
              await ChatService.chapNhanBan(id);
              return 'ban';
            }),
          ),
          DongChucNang(
            icon: Icons.close_rounded,
            nhan: 'Từ chối lời mời',
            onTap: () => _doi(go),
          ),
        ];
      case 'la':
        return [
          DongChucNang(
            icon: Icons.person_add_alt_1_rounded,
            nhan: 'Kết bạn',
            onTap: () => _doi(() => ChatService.moiKetBan(id: id)),
          ),
        ];
      default:
        return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final man = widget.manHinh;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnhDaiDien(ten: widget.ten, url: widget.anh, banKinh: 40),
          const SizedBox(height: 10),
          Text(
            widget.ten,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          if (widget.phuDe != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                widget.phuDe!,
                style: TextStyle(color: context.mauChuPhu, fontSize: 13),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              NutTron(
                icon: Icons.chat_bubble_outline_rounded,
                nhan: 'Nhắn tin',
                onTap: () => _dong(() => nhanTin(man, widget.id, widget.ten)),
              ),
              NutTron(
                icon: Icons.call_rounded,
                nhan: 'Gọi điện',
                onTap: () => _dong(
                  () => goiNguoi(man, widget.id, widget.ten, 'audio'),
                ),
              ),
              NutTron(
                icon: Icons.videocam_rounded,
                nhan: 'Gọi video',
                onTap: () => _dong(
                  () => goiNguoi(man, widget.id, widget.ten, 'video'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TheKhoi(children: _dongBanBe()),
          if (widget.quanTri.isNotEmpty) ...[
            const Align(alignment: Alignment.centerLeft,child: Padding(padding: EdgeInsets.fromLTRB(14,0,12,8),
              child: Text('Quản lý thành viên',style: TextStyle(fontWeight: FontWeight.w800,fontSize: 14)))),
          ],
          TheKhoi(
            children: [
              for (final v in widget.quanTri)
                DongChucNang(
                  icon: v.icon,
                  nhan: v.nhan,
                  nguyHiem: v.nguyHiem,
                  onTap: () => _dong(v.lam),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
