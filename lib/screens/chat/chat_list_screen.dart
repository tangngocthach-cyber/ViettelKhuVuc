import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import '../../widgets/chat_ai_ui.dart';
import 'chat_detail_screen.dart';
import 'tao_nhom_chat_screen.dart';
import 'oa_screen.dart';
import 'viec_screen.dart';
import 'hop_thu_oa_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<ChatConversation> _dsHoiThoai = [];
  bool _dangTai = true;
  Timer? _timerPing;
  Timer? _timerDs;

  @override
  void initState() {
    super.initState();
    _taiDuLieu();
    // v3: tự làm mới danh sách (OA có bài mới, Trợ lý trả lời…) mỗi 20 giây khi đang mở màn Chat
    _timerDs = Timer.periodic(const Duration(seconds: 20), (_) => _taiDuLieu(im: true));
    // Báo "đang hoạt động" ngay lúc mở, rồi lặp lại mỗi 30s trong lúc còn ở màn Chat
    ChatService.ping();
    _timerPing = Timer.periodic(const Duration(seconds: 30), (_) => ChatService.ping());
  }

  @override
  void dispose() {
    _timerPing?.cancel();
    _timerDs?.cancel();
    super.dispose();
  }

  Future<void> _taiDuLieu({bool im = false}) async {
    if (!im) setState(() => _dangTai = _dsHoiThoai.isEmpty);
    final ds = await ChatService.getConversations();
    if (!mounted) return;
    setState(() {
      _dsHoiThoai = ds;
      _dangTai = false;
    });
  }

  Future<void> _moTaoNhom() async {
    final convId = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const TaoNhomChatScreen()));
    if (convId == null) return;
    await _taiDuLieu();
    if (!mounted) return;
    // Tạo xong -> mở thẳng vào nhóm mới luôn, đỡ phải tự tìm trong danh sách
    final nhomMoiTao = _dsHoiThoai.where((c) => c.id == convId);
    if (nhomMoiTao.isNotEmpty) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatDetailScreen(conversation: nhomMoiTao.first)));
      _taiDuLieu();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat Vĩnh Hưng'),
        actions: [
          IconButton(
            icon: const Icon(Icons.checklist_rounded),
            tooltip: 'Việc được giao qua @Chat',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ViecScreen())),
          ),
          if (ChatService.thongTinDs['la_nv_oa'] == true)
            IconButton(
              tooltip: 'Hộp thư OA – khách nhắn',
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const HopThuOaScreen()));
                _taiDuLieu(im: true);
              },
              icon: Badge(
                isLabelVisible: _soHopThuCho > 0,
                label: Text('$_soHopThuCho'),
                child: const Icon(Icons.inbox_rounded),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _taiDuLieu(im: true),
              color: AppTheme.viettelRed,
              child: _dangTai
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.viettelRed))
                  : _dsHoiThoai.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 120),
                            Center(child: Icon(Icons.chat_bubble_outline, size: 56, color: Colors.grey)),
                            SizedBox(height: 12),
                            Center(child: Text('Chưa có cuộc trò chuyện nào.\nLiên hệ Admin để được thêm vào nhóm.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: _dsHoiThoai.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, indent: 76),
                          itemBuilder: (context, i) {
                            final c = _dsHoiThoai[i];
                            if (c.laOa || c.laTroLy) return _oDacBiet(c);
                            final coTinChuaDoc = c.soTinChuaDoc > 0;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        leading: CircleAvatar(
                          radius: 26,
                          backgroundColor: AppTheme.viettelRed.withValues(alpha: .12),
                          backgroundImage: c.anhDaiDien != null && c.anhDaiDien!.isNotEmpty
                              ? NetworkImage('${AppConfig.baseUrl}${c.anhDaiDien}')
                              : null,
                          child: (c.anhDaiDien == null || c.anhDaiDien!.isEmpty)
                              ? Icon(c.loai == 'nhom' ? Icons.groups : Icons.person, color: AppTheme.viettelRed)
                              : null,
                        ),
                        title: Text(c.ten, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          c.lastMessagePreview != null
                              ? '${c.lastMessageSender != null ? "${c.lastMessageSender}: " : ""}${c.lastMessagePreview}'
                              : 'Chưa có tin nhắn',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: coTinChuaDoc ? context.mauChuChinh : Colors.grey, fontWeight: coTinChuaDoc ? FontWeight.w600 : FontWeight.normal),
                        ),
                        trailing: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (c.lastMessageTime != null)
                              Text(_dinhDangGio(c.lastMessageTime!), style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                            const SizedBox(height: 6),
                            if (coTinChuaDoc)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: AppTheme.viettelRed, borderRadius: BorderRadius.circular(10)),
                                child: Text('${c.soTinChuaDoc}', style: const TextStyle(color: Colors.white, fontSize: 11)),
                              ),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatDetailScreen(conversation: c)));
                          _taiDuLieu(); // Cập nhật lại số tin chưa đọc sau khi quay lại
                        },
                      );
                    },
                  ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.viettelRed,
        tooltip: 'Tạo nhóm mới',
        onPressed: _moTaoNhom,
        child: const Icon(Icons.group_add, color: Colors.white),
      ),
    );
  }

  int get _soHopThuCho {
    final v = ChatService.thongTinDs['hop_thu_oa_cho'];
    return v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
  }

  /// Ô ghim đầu danh sách: OA Viettel Vĩnh Hưng (mở trang OA) và Trợ lý @Chat
  Widget _oDacBiet(ChatConversation c) {
    final oa = c.laOa;
    final chuaDoc = oa ? c.soTinChuaDoc + c.soTinChuaDocHotro : c.soTinChuaDoc;
    final mauNen = oa ? AppTheme.viettelRed.withValues(alpha: .06) : mauAiTim.withValues(alpha: .06);
    return Material(
      color: mauNen,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: oa ? const OaAvatarChu(kichThuoc: 52) : const AiAvatar(kichThuoc: 52),
        title: Row(children: [
          Flexible(child: Text(c.ten, style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 4),
          if (oa) const Icon(Icons.verified, size: 16, color: mauTichXanh),
          const SizedBox(width: 4),
          oa ? const NhanNho(chu: 'OA') : const NhanNho(chu: 'AI', laAi: true),
        ]),
        subtitle: Text(
          oa ? (c.lastMessagePreview ?? 'Tin tức Viettel Khu vực Vĩnh Hưng') : (c.lastMessagePreview ?? 'Hỏi đáp, tóm tắt, soạn tin, nhắc việc, giao việc…'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: chuaDoc > 0 ? context.mauChuChinh : Colors.grey, fontWeight: chuaDoc > 0 ? FontWeight.w600 : FontWeight.normal),
        ),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (c.lastMessageTime != null) Text(_dinhDangGio(c.lastMessageTime!), style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
            const SizedBox(height: 6),
            if (chuaDoc > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: AppTheme.viettelRed, borderRadius: BorderRadius.circular(10)),
                child: Text('$chuaDoc', style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
          ],
        ),
        onTap: () async {
          if (oa) {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const OaScreen()));
          } else {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatDetailScreen(conversation: c)));
          }
          _taiDuLieu(im: true);
        },
      ),
    );
  }

  String _dinhDangGio(DateTime t) {
    final now = DateTime.now();
    if (t.year == now.year && t.month == now.month && t.day == now.day) return DateFormat('HH:mm').format(t);
    return DateFormat('dd/MM').format(t);
  }
}
