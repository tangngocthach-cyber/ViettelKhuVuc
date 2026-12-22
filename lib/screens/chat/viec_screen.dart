import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/chat_ai_ui.dart';
import 'chat_detail_screen.dart';

/// VIỆC ĐƯỢC GIAO QUA @Chat – "Việc của tôi" / "Tôi đã giao": quá hạn · đang làm · hoàn thành.
class ViecScreen extends StatefulWidget {
  const ViecScreen({super.key});

  @override
  State<ViecScreen> createState() => _ViecScreenState();
}

class _ViecScreenState extends State<ViecScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);
  final Map<String, List<ChatViec>> _ds = {'cua_toi': [], 'toi_giao': []};
  final Map<String, bool> _dangTai = {'cua_toi': true, 'toi_giao': true};
  String? _loi;

  @override
  void initState() {
    super.initState();
    _tai('cua_toi');
    _tai('toi_giao');
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _tai(String loai) async {
    try {
      final ds = await ChatService.layViec(loai: loai);
      if (!mounted) return;
      setState(() {
        _ds[loai] = ds;
        _dangTai[loai] = false;
        _loi = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dangTai[loai] = false;
        _loi = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _doi(ChatViec v, String tt) async {
    try {
      await ChatService.capNhatViec(v.id, tt);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tt == 'xong' ? 'Đã đánh dấu hoàn thành' : 'Đã cập nhật việc',
            ),
          ),
        );
      _tai('cua_toi');
      _tai('toi_giao');
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
        );
    }
  }

  Future<void> _moCuoc(ChatViec v) async {
    final ds = await ChatService.getConversations();
    final c = ds.where((x) => x.id == v.conversationId).toList();
    if (!mounted || c.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatDetailScreen(conversation: c.first),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        title: const Text('Việc được giao'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [Tab(text: 'Việc của tôi'), Tab(text: 'Tôi đã giao')],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [_danhSach('cua_toi'), _danhSach('toi_giao')],
      ),
    );
  }

  Widget _danhSach(String loai) {
    if (_dangTai[loai] == true)
      return Center(
        child: CircularProgressIndicator(color: Appearance.of(context).accent),
      );
    final ds = _ds[loai] ?? [];
    final quaHan = ds.where((v) => v.trangThai != 'xong' && v.quaHan).toList();
    final dang = ds.where((v) => v.trangThai != 'xong' && !v.quaHan).toList();
    final xong = ds.where((v) => v.trangThai == 'xong').toList();
    return RefreshIndicator(
      color: Appearance.of(context).accent,
      onRefresh: () => _tai(loai),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          if (_loi != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _loi!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (ds.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      gradient: mauAiGradient,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const StudioIcon(
                      Icons.checklist_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Chưa có việc nào',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.mauChuChinh,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Trong nhóm, gõ:\n@Chat giao @Tên người chăm sóc 10 khách trước 17h thứ Sáu',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.mauChuPhu, fontSize: 13),
                  ),
                ],
              ),
            ),
          ..._nhom(
            'Quá hạn',
            quaHan,
            Theme.of(context).colorScheme.error,
            loai,
          ),
          ..._nhom('Đang thực hiện', dang, Colors.blueGrey, loai),
          ..._nhom('Đã hoàn thành', xong, const Color(0xFF10B981), loai),
        ],
      ),
    );
  }

  List<Widget> _nhom(String tieuDe, List<ChatViec> ds, Color mau, String loai) {
    if (ds.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text(
          '${tieuDe.toUpperCase()} · ${ds.length}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: .5,
            color: mau,
          ),
        ),
      ),
      ...ds.map((v) => _the(v, loai)),
    ];
  }

  Widget _the(ChatViec v, String loai) {
    final xong = v.trangThai == 'xong';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
        child: Row(
          children: [
            IconButton(
              icon: StudioIcon(
                xong ? Icons.check_circle : Icons.radio_button_unchecked,
                color: xong ? const Color(0xFF10B981) : Colors.grey,
              ),
              tooltip: xong ? 'Mở lại' : 'Đánh dấu xong',
              onPressed: () => _doi(v, xong ? 'dang_lam' : 'xong'),
            ),
            Expanded(
              child: InkWell(
                onTap: () => _moCuoc(v),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.noiDung,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        decoration: xong ? TextDecoration.lineThrough : null,
                        color: xong ? Colors.grey : context.mauChuChinh,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${loai == 'cua_toi' ? 'Giao bởi ${v.nguoiGiao}' : 'Giao cho ${v.nguoiNhan}'}${v.cuocTroChuyen.isNotEmpty ? ' · ${v.cuocTroChuyen}' : ''}',
                      style: TextStyle(fontSize: 12, color: context.mauChuPhu),
                    ),
                    if (v.han != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          'Hạn: ${DateFormat('HH:mm · dd/MM/yyyy').format(v.han!)}${v.quaHan ? ' · QUÁ HẠN' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color:
                                v.quaHan
                                    ? Theme.of(context).colorScheme.error
                                    : context.mauChuPhu,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (v.trangThai == 'moi')
              TextButton(
                onPressed: () => _doi(v, 'dang_lam'),
                child: const Text('Bắt đầu'),
              ),
            if (v.trangThai == 'dang_lam')
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Đang làm',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.blue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
