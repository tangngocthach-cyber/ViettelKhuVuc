import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/chat_ai_ui.dart';
import 'chat_detail_screen.dart';
import 'oa_screen.dart';

/// HỘP THƯ OA – dành cho nhân viên được cấp quyền: khách nhắn OA Vĩnh Hưng hiện ở đây.
/// Trả lời trong cuộc trò chuyện sẽ hiển thị với khách dưới tên OA; AI tự tạm dừng khi nhân viên đang trực.
class HopThuOaScreen extends StatefulWidget {
  const HopThuOaScreen({super.key});

  @override
  State<HopThuOaScreen> createState() => _HopThuOaScreenState();
}

class _HopThuOaScreenState extends State<HopThuOaScreen> {
  static const _loc = [
    ['cho', 'Chờ xử lý'],
    ['da_tra_loi', 'Đã trả lời'],
    ['xong', 'Xong'],
    ['tat_ca', 'Tất cả'],
  ];
  String _trangThai = 'cho';
  String _tuKhoa = '';
  List<HopThuOa> _ds = [];
  Map<String, dynamic> _dem = {};
  bool _dangTai = true;
  String? _loi;
  Timer? _hoan;
  Timer? _lap;

  @override
  void initState() {
    super.initState();
    _tai();
    _lap = Timer.periodic(const Duration(seconds: 20), (_) => _tai(im: true));
  }

  @override
  void dispose() {
    _hoan?.cancel();
    _lap?.cancel();
    super.dispose();
  }

  Future<void> _tai({bool im = false}) async {
    if (!im) setState(() => _dangTai = _ds.isEmpty);
    try {
      final kq = await ChatService.layHopThuOa(
        trangThai: _trangThai,
        tuKhoa: _tuKhoa,
      );
      if (!mounted) return;
      setState(() {
        _ds = List<HopThuOa>.from(kq['ds'] as List);
        _dem = Map<String, dynamic>.from(kq['dem'] as Map);
        _dangTai = false;
        _loi = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dangTai = false;
        _loi = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _mo(HopThuOa h) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => ChatDetailScreen(
              conversation: ChatConversation(
                id: h.id,
                ten: h.khachTen,
                loai: 'oa_hotro',
                soTinChuaDoc: 0,
                soThanhVien: 2,
                khachId: h.khachId,
                trangThai: h.trangThai,
              ),
            ),
      ),
    );
    if (mounted) _tai(im: true);
  }

  String _tenTt(String t) =>
      const {
        'mo': 'Đang chờ',
        'cho_nv': 'Chờ nhân viên',
        'da_tra_loi': 'Đã trả lời',
        'xong': 'Đã xong',
      }[t] ??
      'Đang chờ';
  Color _mauTt(String t) =>
      t == 'xong'
          ? const Color(0xFF10B981)
          : (t == 'da_tra_loi' ? Colors.blue : const Color(0xFFD97706));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: const Text('Hộp thư OA'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Tìm khách: tên, SĐT, email',
                prefixIcon: const StudioIcon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: context.mauNenO,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (v) {
                _hoan?.cancel();
                _hoan = Timer(const Duration(milliseconds: 400), () {
                  _tuKhoa = v.trim();
                  _tai();
                });
              },
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children:
                  _loc.map((x) {
                    final chon = x[0] == _trangThai;
                    final so = _dem[x[0]];
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          so != null && '$so' != '0' ? '${x[1]} ($so)' : x[1],
                        ),
                        selected: chon,
                        showCheckmark: false,
                        selectedColor: Appearance.of(context).primary,
                        labelStyle: TextStyle(
                          color: chon ? Colors.white : context.mauChuChinh,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                        onSelected: (_) {
                          setState(() => _trangThai = x[0]);
                          _tai();
                        },
                      ),
                    );
                  }).toList(),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: Appearance.of(context).accent,
              onRefresh: _tai,
              child:
                  _dangTai
                      ? Center(
                        child: CircularProgressIndicator(
                          color: Appearance.of(context).accent,
                        ),
                      )
                      : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: _ds.isEmpty ? 1 : _ds.length,
                        separatorBuilder:
                            (_, __) => const Divider(height: 1, indent: 76),
                        itemBuilder: (_, i) {
                          if (_ds.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 90),
                              child: Column(
                                children: [
                                  StudioIcon(
                                    Icons.inbox_outlined,
                                    size: 52,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _loi ??
                                        (_trangThai == 'cho'
                                            ? 'Không có khách đang chờ'
                                            : 'Không có hội thoại'),
                                    style: TextStyle(color: context.mauChuPhu),
                                  ),
                                ],
                              ),
                            );
                          }
                          final h = _ds[i];
                          final moi = h.khachNhanCuoi && h.trangThai != 'xong';
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            leading: CircleAvatar(
                              radius: 25,
                              backgroundColor:
                                  Colors.primaries[h.khachId.abs() %
                                      Colors.primaries.length],
                              child: Text(
                                h.khachTen.isNotEmpty
                                    ? h.khachTen[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    h.khachTen,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (h.lucCuoi != null)
                                  Text(
                                    dinhDangNgayOa(h.lucCuoi!),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color:
                                          moi
                                              ? Appearance.of(context).accent
                                              : Colors.grey,
                                      fontWeight:
                                          moi
                                              ? FontWeight.w700
                                              : FontWeight.normal,
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${h.khachNhanCuoi ? '' : 'OA: '}${h.tinCuoi}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color:
                                        moi ? context.mauChuChinh : Colors.grey,
                                    fontWeight:
                                        moi
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    NhanNho(
                                      chu: _tenTt(h.trangThai),
                                      mau: _mauTt(h.trangThai),
                                    ),
                                    h.aiDangTamDung
                                        ? const NhanNho(
                                          chu: 'AI tạm dừng',
                                          mau: Colors.grey,
                                        )
                                        : const NhanNho(
                                          chu: 'AI đang trực',
                                          laAi: true,
                                        ),
                                    if (h.tenPhuTrach.isNotEmpty)
                                      Text(
                                        '· ${h.tenPhuTrach}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            onTap: () => _mo(h),
                          );
                        },
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
