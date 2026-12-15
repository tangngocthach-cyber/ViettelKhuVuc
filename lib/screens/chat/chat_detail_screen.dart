import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../../config.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../services/auth_service.dart';
import '../../services/reminder_notification_service.dart';
import '../../theme.dart';
import '../../widgets/message_bubble.dart';
import 'chat_search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'nhom_chat_screen.dart';
import 'chat_media_screen.dart';
import 'chon_nen_chat_screen.dart';
import 'chon_sticker_sheet.dart';
import '../../models/chat_background.dart';
import '../../widgets/chat_ai_ui.dart';
import 'oa_bai_screen.dart';
import '../../services/chon_tep_service.dart';

class ChatDetailScreen extends StatefulWidget {
  final ChatConversation conversation;
  /// v3: điền sẵn nội dung vào ô soạn (VD "Cho em hỏi về bài …" khi mở từ trình đọc bài OA)
  final String? vanBanMoDau;
  const ChatDetailScreen({super.key, required this.conversation, this.vanBanMoDau});

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> with WidgetsBindingObserver {
  final _tinNhanCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();
  final List<ChatMessage> _tinNhan = [];
  String? _userIdHienTai;
  String? _tenHienTai;
  bool _laQuanTriChat = false;
  bool _dangGoiYAi = false;
  Timer? _pollTimer;
  Timer? _pollNhanh; // v3.1: hỏi nhanh 1,2 giây/lần trong lúc chờ Trợ lý trả lời
  int _demNhanh = 0;
  bool _dangKiemTin = false;
  Timer? _typingTimer;
  List<String> _dangGoNguoiKhac = [];
  bool _dangTaiBanDau = true;
  bool _dangGui = false;
  bool _hienEmoji = false;
  ChatMessage? _dangTraLoi; // tin nhắn đang được trả lời trích dẫn (null = không trả lời)
  bool _dangChinhCoChu = false;
  double _coChuHienTai = 15;
  double? _viTriYbatDau;
  final _recorder = AudioRecorder();
  bool _dangGhiAm = false;
  int _giayGhiAm = 0;
  Timer? _timerGhiAm;
  String? _duongDanGhiAm;
  ChatBackground _nenChat = ChatBackground.macDinh;
  bool _nguoiKiaDangOnline = false; // chỉ có ý nghĩa với chat 1-1

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.vanBanMoDau != null && widget.vanBanMoDau!.isNotEmpty) {
      _tinNhanCtrl.text = widget.vanBanMoDau!;
      _tinNhanCtrl.selection = TextSelection.collapsed(offset: _tinNhanCtrl.text.length);
    }
    _khoiTao();
    _taiNenChat();
  }

  Future<void> _taiTrangThaiOnlineNguoiKia() async {
    final ds = await ChatService.layThanhVienNhom(widget.conversation.id);
    if (!mounted) return;
    // Chat 1-1 chỉ có đúng 2 thành viên - lấy đúng NGƯỜI KIA (khác ID của
    // mình, _userIdHienTai đã có sẵn từ _khoiTao()) để biết họ có online không.
    final nguoiKia = ds.where((tv) => '${tv.customerId}' != _userIdHienTai);
    if (mounted && nguoiKia.isNotEmpty) setState(() => _nguoiKiaDangOnline = nguoiKia.first.dangOnline);
  }

  Future<void> _taiNenChat() async {
    final prefs = await SharedPreferences.getInstance();
    final idDaLuu = prefs.getString('nen_chat_${widget.conversation.id}');
    if (idDaLuu != null && mounted) setState(() => _nenChat = ChatBackground.tuId(idDaLuu));
  }

  Future<void> _moChonNenChat() async {
    final coDoi = await Navigator.push(context, MaterialPageRoute(builder: (_) => ChonNenChatScreen(conversationId: widget.conversation.id)));
    if (coDoi == true) _taiNenChat();
  }

  bool _loiTaiBanDau = false;
  String? _noiDungLoi;

  Future<void> _khoiTao() async {
    setState(() {
      _dangTaiBanDau = true;
      _loiTaiBanDau = false;
      _noiDungLoi = null;
    });
    try {
      final user = await AuthService.getCurrentUser();
      _userIdHienTai = user['id'];
      _tenHienTai = user['name'];
      _laQuanTriChat = await AuthService.isChatAdmin();
      if (widget.conversation.loai == 'ca_nhan') _taiTrangThaiOnlineNguoiKia();
      final ds = await ChatService.getMessages(widget.conversation.id);
      if (!mounted) return;
      setState(() {
        _tinNhan.clear();
        _tinNhan.addAll(ds);
        _dangTaiBanDau = false;
      });
      _danhDauDaDoc();
      _cuonXuongCuoi();
      _tuDatLichNhacHen(ds);
      // Polling tin nhắn mới mỗi vài giây (đủ dùng cho quy mô nội bộ nhỏ, không
      // cần hạ tầng WebSocket riêng - đơn giản, dễ bảo trì, đúng tinh thần dự án)
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(const Duration(seconds: AppConfig.chatPollSeconds), (_) => _kiemTraTinMoi());
    } catch (e) {
      // QUAN TRỌNG: nếu API lỗi (VD backend chưa cập nhật đủ), KHÔNG được để
      // màn hình xoay vòng mãi mãi - phải báo lỗi rõ ràng + cho thử lại, VÀ
      // hiện NGUYÊN VĂN lỗi thật để người dùng chụp lại gửi đi chẩn đoán được.
      if (!mounted) return;
      setState(() {
        _dangTaiBanDau = false;
        _loiTaiBanDau = true;
        _noiDungLoi = e.toString();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _pollNhanh?.cancel();
    _typingTimer?.cancel();
    _tinNhanCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    _recorder.dispose();
    _timerGhiAm?.cancel();
    super.dispose();
  }

  Future<void> _kiemTraTinMoi() async {
    if (_tinNhan.isEmpty || _dangKiemTin) return;
    _dangKiemTin = true;
    try {
      final idCuoi = _tinNhan.last.id;
      final daCo = _tinNhan.map((m) => m.id).toSet();
      final tinMoi = (await ChatService.getMessages(widget.conversation.id, afterId: idCuoi)).where((m) => !daCo.contains(m.id)).toList();
      final dangGo = await ChatService.getTypingUsers(widget.conversation.id);
      if (!mounted) return;
      setState(() {
        if (tinMoi.isNotEmpty) _tinNhan.addAll(tinMoi);
        _dangGoNguoiKhac = dangGo;
      });
      if (tinMoi.isNotEmpty) {
        _danhDauDaDoc();
        _cuonXuongCuoi();
        _tuDatLichNhacHen(tinMoi);
      }
    } catch (e) {
      // Lỗi mạng tạm thời khi polling - bỏ qua, thử lại ở lần polling kế tiếp
      // (KHÔNG được để crash hay dừng hẳn timer chỉ vì 1 lần lỗi thoáng qua).
    } finally {
      _dangKiemTin = false;
    }
  }

  /// v3.1: sau khi hỏi Trợ lý (@Chat, hộp Trợ lý riêng, nhắn OA) – hỏi máy chủ dồn dập để câu trả lời hiện ngay khi có
  void _batPollNhanh() {
    _pollNhanh?.cancel();
    _demNhanh = 0;
    final truoc = _tinNhan.isEmpty ? 0 : _tinNhan.last.id;
    _pollNhanh = Timer.periodic(const Duration(milliseconds: 1200), (t) async {
      _demNhanh++;
      await _kiemTraTinMoi();
      final coTraLoi = _tinNhan.any((m) => m.id > truoc && (m.laTuTroLy || m.laTuOa));
      if (coTraLoi || _demNhanh > 75 || !mounted) t.cancel();
    });
  }

  void _danhDauDaDoc() {
    if (_tinNhan.isEmpty) return;
    ChatService.markRead(widget.conversation.id, _tinNhan.last.id);
  }

  void _cuonXuongCuoi() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  void _baoDangGo() {
    ChatService.sendTyping(widget.conversation.id);
  }

  /// Quét danh sách tin nhắn, tự đặt lịch thông báo cục bộ cho MỌI tin loại
  /// "reminder" chưa qua giờ - gọi lại nhiều lần AN TOÀN (dùng messageId làm
  /// ID lịch, tự ghi đè chứ không nhân đôi thông báo).
  void _tuDatLichNhacHen(List<ChatMessage> ds) {
    for (final tin in ds) {
      if (tin.loai == 'reminder' && tin.reminder != null && !tin.daThuHoi) {
        ReminderNotificationService.datLich(
          messageId: tin.id,
          tieuDe: tin.reminder!.tieuDe,
          moTa: tin.reminder!.moTa,
          thoiGianNhac: tin.reminder!.thoiGianNhac,
        );
      }
    }
  }

  Future<void> _xuLyReaction(ChatMessage tin, String loaiReaction) async {
    // Cập nhật ngay trên giao diện trước (mượt hơn), rồi gọi API phía sau
    final reactionCu = tin.reactionCuaToi;
    setState(() {
      final soCu = tin.reactions[loaiReaction] ?? 0;
      if (reactionCu == loaiReaction) {
        tin.reactions[loaiReaction] = (soCu - 1).clamp(0, 999999);
        tin.reactionCuaToi = null;
      } else {
        if (reactionCu != null) tin.reactions[reactionCu] = ((tin.reactions[reactionCu] ?? 1) - 1).clamp(0, 999999);
        tin.reactions[loaiReaction] = soCu + 1;
        tin.reactionCuaToi = loaiReaction;
      }
    });
    final ketQua = await ChatService.toggleReaction(tin.id, loaiReaction);
    if (ketQua != null && mounted) {
      setState(() {
        tin.reactionCuaToi = ketQua['reaction_cua_toi'];
        tin.reactions = Map<String, int>.from(ketQua['reactions'] ?? {});
      });
    }
  }

  Future<void> _xuLyThuHoi(ChatMessage tin) async {
    final thanhCong = await ChatService.recallMessage(tin.id);
    if (thanhCong && mounted) {
      setState(() {
        final idx = _tinNhan.indexWhere((t) => t.id == tin.id);
        if (idx != -1) {
          _tinNhan[idx] = ChatMessage(
            id: tin.id, conversationId: tin.conversationId, senderId: tin.senderId, senderName: tin.senderName,
            loai: tin.loai, createdAt: tin.createdAt, daThuHoi: true,
          );
        }
      });
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không thể thu hồi tin nhắn này.')));
    }
  }

  Future<void> _xuLyGhim(ChatMessage tin) async {
    final ketQua = await ChatService.togglePin(tin.id);
    if (ketQua != null && mounted) {
      setState(() => tin.isPinned = ketQua);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ketQua ? 'Đã ghim tin nhắn.' : 'Đã bỏ ghim tin nhắn.')));
    }
  }

  /// Mở dialog chọn cuộc trò chuyện đích để chuyển tiếp tin nhắn
  Future<void> _xuLyChuyenTiep(ChatMessage tin) async {
    final dsHoiThoai = await ChatService.getConversations();
    if (!mounted) return;
    final dsChon = dsHoiThoai.where((c) => c.id != widget.conversation.id).toList();
    if (dsChon.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chưa có cuộc trò chuyện nào khác để chuyển tiếp.')));
      return;
    }
    final dichChon = await showModalBottomSheet<ChatConversation>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: .5,
        maxChildSize: .85,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            const Padding(padding: EdgeInsets.all(12), child: Text('Chuyển tiếp đến...', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: dsChon.length,
                itemBuilder: (context, i) {
                  final c = dsChon[i];
                  return ListTile(
                    leading: CircleAvatar(backgroundColor: AppTheme.viettelRed.withValues(alpha: .12), child: Icon(c.loai == 'nhom' ? Icons.groups : Icons.person, color: AppTheme.viettelRed)),
                    title: Text(c.ten),
                    onTap: () => Navigator.pop(context, c),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (dichChon == null) return;
    final thanhCong = await ChatService.forwardMessage(messageId: tin.id, targetConversationId: dichChon.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(thanhCong ? 'Đã chuyển tiếp đến "${dichChon.ten}".' : 'Chuyển tiếp thất bại, thử lại sau.')));
  }

  Future<void> _xemAiDaXem(ChatMessage tin) async {
    final ds = await ChatService.layAiDaXem(tin.id);
    if (!mounted) return;
    _hienDanhSachNguoiXemThich(tieuDe: 'Đã xem', danhSach: ds, rong: 'Chưa có ai xem tin nhắn này.');
  }

  Future<void> _xemAiDaThich(ChatMessage tin) async {
    final ds = await ChatService.layAiDaThich(tin.id);
    if (!mounted) return;
    _hienDanhSachNguoiXemThich(
      tieuDe: 'Đã bày tỏ cảm xúc',
      danhSach: ds,
      rong: 'Chưa có ai bày tỏ cảm xúc.',
      hienReaction: true,
    );
  }

  /// Hiện bottom sheet danh sách "ai đã xem" hoặc "ai đã thích" - dùng chung
  /// 1 giao diện, chỉ khác có hiện emoji reaction hay không.
  void _hienDanhSachNguoiXemThich({required String tieuDe, required List<Map<String, dynamic>> danhSach, required String rong, bool hienReaction = false}) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tieuDe, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (danhSach.isEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(rong, style: TextStyle(color: Colors.grey.shade600)))
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: danhSach.length,
                    itemBuilder: (context, i) {
                      final nguoi = danhSach[i];
                      final loaiReaction = nguoi['loai_reaction'] as String?;
                      return ListTile(
                        dense: true,
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text('${nguoi['name'] ?? ''}'),
                        trailing: hienReaction && loaiReaction != null ? Text(ChatReactions.emojiTheoLoai[loaiReaction] ?? '', style: const TextStyle(fontSize: 20)) : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _batDauTraLoi(ChatMessage tin) {
    setState(() {
      _dangTraLoi = tin;
      _hienEmoji = false;
    });
    _focusNode.requestFocus();
  }

  /// Mở bảng chọn sticker - chọn xong GỬI NGAY qua đúng luồng _guiTinNhan có
  /// sẵn (sticker thực chất là 1 tin nhắn văn bản mã hóa đặc biệt, message_
  /// bubble.dart tự nhận diện và hiển thị thành thẻ lớn).
  Future<void> _moGuiSticker() async {
    setState(() => _hienEmoji = false);
    FocusScope.of(context).unfocus();
    final sticker = await moChonSticker(context);
    if (sticker != null) _guiTinNhan(noiDung: sticker.maHoaGui);
  }

  Future<void> _guiTinNhan({String? noiDung, String? filePath}) async {
    if ((noiDung == null || noiDung.trim().isEmpty) && filePath == null) return;
    setState(() => _dangGui = true);
    try {
      final tin = await ChatService.sendMessage(
        conversationId: widget.conversation.id,
        noiDung: noiDung,
        filePath: filePath,
        replyToMessageId: _dangTraLoi?.id,
      );
      if (!mounted) return;
      setState(() {
        if (tin != null && !_tinNhan.any((m) => m.id == tin.id)) _tinNhan.add(tin);
        _tinNhanCtrl.clear();
        _dangTraLoi = null;
      });
      _cuonXuongCuoi();
      final c = widget.conversation;
      if (c.laTroLy || (c.laHopThuOa && !_laNhanVienTrucOa) || RegExp(r'(^|\s)@chat\b', caseSensitive: false).hasMatch(noiDung ?? '')) _batPollNhanh();
    } catch (e) {
      // Mất mạng/timeout khi gửi: KHÔNG được để nút Gửi quay vòng vĩnh viễn -
      // báo lỗi rõ ràng để người dùng biết cần gửi lại (bug thật đã gặp).
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gửi tin nhắn thất bại, kiểm tra lại mạng và thử lại.')));
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  /// Giữ tay vào nút Gửi (không nhấc lên) rồi kéo lên/xuống để chọn cỡ chữ to/nhỏ
  /// hơn cho CHÍNH tin nhắn sắp gửi - nhả tay ra là gửi luôn với cỡ chữ đã chọn.
  void _batDauGiuNutGui(LongPressStartDetails details) {
    if (_tinNhanCtrl.text.trim().isEmpty) return;
    setState(() {
      _dangChinhCoChu = true;
      _coChuHienTai = 15;
      _viTriYbatDau = details.globalPosition.dy;
    });
  }

  void _keoNutGui(LongPressMoveUpdateDetails details) {
    if (_viTriYbatDau == null) return;
    final chenhLech = _viTriYbatDau! - details.globalPosition.dy; // kéo LÊN = dương = chữ TO hơn
    setState(() => _coChuHienTai = (15 + chenhLech / 4).clamp(10, 40));
  }

  Future<void> _thaNutGui(LongPressEndDetails details) async {
    if (!_dangChinhCoChu) return;
    final coChuGui = _coChuHienTai.round();
    setState(() => _dangChinhCoChu = false);
    if ((_tinNhanCtrl.text.trim().isEmpty)) return;
    setState(() => _dangGui = true);
    try {
      final tin = await ChatService.sendMessage(
        conversationId: widget.conversation.id,
        noiDung: _tinNhanCtrl.text,
        replyToMessageId: _dangTraLoi?.id,
        coChu: coChuGui == 15 ? null : coChuGui,
      );
      if (!mounted) return;
      setState(() {
        if (tin != null) _tinNhan.add(tin);
        _tinNhanCtrl.clear();
        _dangTraLoi = null;
      });
      _cuonXuongCuoi();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gửi tin nhắn thất bại, kiểm tra lại mạng và thử lại.')));
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  Future<void> _chonAnh(ImageSource nguon) async {
    final picker = ImagePicker();
    final anh = await picker.pickImage(source: nguon, imageQuality: 80);
    if (anh != null) await _guiTinNhan(filePath: anh.path);
  }

  Future<void> _chonFile() async {
    // v1.3.5: trình chọn tệp hệ thống (Gần đây, sắp xếp, tìm kiếm) thay màn duyệt thư mục của MIUI
    final (ds, bo) = await ChonTepService.chonTep(duoi: const {'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'zip'});
    if (bo > 0 && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chỉ gửi được tệp PDF, Word, Excel, PowerPoint, TXT, ZIP.')));
    if (ds.isNotEmpty) await _guiTinNhan(filePath: ds.first);
  }

  Future<void> _xuLyBinhChon(ChatMessage tin, int optionId) async {
    final ketQua = await ChatService.votePoll(optionId);
    if (ketQua != null && mounted) {
      setState(() => tin.poll?.options = ketQua);
    }
  }

  /// Bắt đầu ghi âm tin nhắn thoại - tự xin quyền micro nếu chưa có
  Future<void> _batDauGhiAm() async {
    if (!await _recorder.hasPermission()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cần cấp quyền micro để ghi âm.')));
      return;
    }
    final dir = await getTemporaryDirectory();
    _duongDanGhiAm = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _duongDanGhiAm!);
    setState(() {
      _dangGhiAm = true;
      _giayGhiAm = 0;
      _hienEmoji = false;
    });
    _timerGhiAm = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _giayGhiAm++);
      // Tự dừng ở mốc 10 phút (giới hạn cùng phía backend) - tránh ghi âm quá dài
      if (_giayGhiAm >= 600) _guiGhiAm();
    });
  }

  /// Hủy ghi âm - xóa file tạm, không gửi
  Future<void> _huyGhiAm() async {
    _timerGhiAm?.cancel();
    if (await _recorder.isRecording()) await _recorder.stop();
    if (_duongDanGhiAm != null) {
      final f = File(_duongDanGhiAm!);
      if (await f.exists()) await f.delete();
    }
    setState(() {
      _dangGhiAm = false;
      _giayGhiAm = 0;
      _duongDanGhiAm = null;
    });
  }

  /// Dừng ghi âm và gửi luôn
  Future<void> _guiGhiAm() async {
    _timerGhiAm?.cancel();
    final duongDan = await _recorder.stop();
    final thoiLuong = _giayGhiAm;
    setState(() {
      _dangGhiAm = false;
      _giayGhiAm = 0;
    });
    // Ghi âm quá ngắn (dưới 1 giây, thường do bấm nhầm) - hủy luôn, không gửi
    if (duongDan == null || thoiLuong < 1) {
      if (duongDan != null) {
        final f = File(duongDan);
        if (await f.exists()) await f.delete();
      }
      return;
    }
    setState(() => _dangGui = true);
    try {
      final tin = await ChatService.sendMessage(
        conversationId: widget.conversation.id,
        filePath: duongDan,
        durationGiay: thoiLuong,
        replyToMessageId: _dangTraLoi?.id,
      );
      if (!mounted) return;
      setState(() {
        if (tin != null) _tinNhan.add(tin);
        _dangTraLoi = null;
      });
      _cuonXuongCuoi();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gửi tin nhắn thoại thất bại, kiểm tra lại mạng và thử lại.')));
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }
  /// ràng nếu người dùng từ chối hoặc tắt GPS (không để treo im lặng).
  Future<void> _chiaSeViTri() async {
    try {
      var quyen = await Geolocator.checkPermission();
      if (quyen == LocationPermission.denied) {
        quyen = await Geolocator.requestPermission();
      }
      if (quyen == LocationPermission.denied || quyen == LocationPermission.deniedForever) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cần cấp quyền vị trí để dùng tính năng này.')));
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng bật định vị (GPS) trên máy.')));
        return;
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đang lấy vị trí hiện tại...')));
      final viTri = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      final tin = await ChatService.sendLocation(conversationId: widget.conversation.id, lat: viTri.latitude, lng: viTri.longitude);
      if (!mounted) return;
      if (tin != null) {
        setState(() => _tinNhan.add(tin));
        _cuonXuongCuoi();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không gửi được vị trí, thử lại sau.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không lấy được vị trí, kiểm tra lại GPS/mạng.')));
    }
  }

  /// Mở dialog tạo Bình chọn mới - nhập câu hỏi + tối thiểu 2 lựa chọn
  void _moDialogTaoBinhChon() {
    final cauHoiCtrl = TextEditingController();
    final optionCtrls = [TextEditingController(), TextEditingController()];
    bool choPhepChonNhieu = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Tạo bình chọn'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: cauHoiCtrl, decoration: const InputDecoration(labelText: 'Câu hỏi')),
                const SizedBox(height: 12),
                ...optionCtrls.asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(controller: e.value, decoration: InputDecoration(labelText: 'Lựa chọn ${e.key + 1}')),
                    )),
                TextButton.icon(
                  onPressed: optionCtrls.length >= 10 ? null : () => setDialogState(() => optionCtrls.add(TextEditingController())),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Thêm lựa chọn'),
                ),
                Row(
                  children: [
                    Checkbox(value: choPhepChonNhieu, onChanged: (v) => setDialogState(() => choPhepChonNhieu = v ?? false)),
                    const Expanded(child: Text('Cho phép chọn nhiều lựa chọn', style: TextStyle(fontSize: 13))),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () async {
                final cauHoi = cauHoiCtrl.text.trim();
                final options = optionCtrls.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList();
                if (cauHoi.isEmpty || options.length < 2) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Nhập câu hỏi và ít nhất 2 lựa chọn.')));
                  return;
                }
                Navigator.pop(dialogContext);
                final tin = await ChatService.createPoll(conversationId: widget.conversation.id, cauHoi: cauHoi, options: options, choPhepChonNhieu: choPhepChonNhieu);
                if (tin != null && mounted) {
                  setState(() => _tinNhan.add(tin));
                  _cuonXuongCuoi();
                }
              },
              child: const Text('Tạo'),
            ),
          ],
        ),
      ),
    );
  }

  /// Mở dialog tạo Nhắc hẹn mới - nhập tiêu đề, mô tả, chọn ngày + giờ
  void _moDialogTaoNhacHen() async {
    final tieuDeCtrl = TextEditingController();
    final moTaCtrl = TextEditingController();
    DateTime? ngayChon;
    TimeOfDay? gioChon;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Tạo nhắc hẹn'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: tieuDeCtrl, decoration: const InputDecoration(labelText: 'Tiêu đề (VD: Họp giao ban)')),
                const SizedBox(height: 12),
                TextField(controller: moTaCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Mô tả (tùy chọn)')),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(ngayChon == null ? 'Chọn ngày' : DateFormat('dd/MM/yyyy').format(ngayChon!)),
                        onPressed: () async {
                          final chon = await showDatePicker(
                            context: dialogContext, initialDate: DateTime.now(),
                            firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (chon != null) setDialogState(() => ngayChon = chon);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(gioChon == null ? 'Chọn giờ' : gioChon!.format(dialogContext)),
                        onPressed: () async {
                          final chon = await showTimePicker(context: dialogContext, initialTime: TimeOfDay.now());
                          if (chon != null) setDialogState(() => gioChon = chon);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () async {
                final tieuDe = tieuDeCtrl.text.trim();
                if (tieuDe.isEmpty || ngayChon == null || gioChon == null) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Nhập tiêu đề, chọn ngày và giờ.')));
                  return;
                }
                final thoiGian = DateTime(ngayChon!.year, ngayChon!.month, ngayChon!.day, gioChon!.hour, gioChon!.minute);
                if (thoiGian.isBefore(DateTime.now())) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Thời gian nhắc hẹn phải ở tương lai.')));
                  return;
                }
                Navigator.pop(dialogContext);
                final tin = await ChatService.createReminder(
                  conversationId: widget.conversation.id, tieuDe: tieuDe,
                  moTa: moTaCtrl.text.trim().isEmpty ? null : moTaCtrl.text.trim(), thoiGianNhac: thoiGian,
                );
                if (tin != null && mounted) {
                  setState(() => _tinNhan.add(tin));
                  _cuonXuongCuoi();
                  _tuDatLichNhacHen([tin]);
                }
              },
              child: const Text('Tạo'),
            ),
          ],
        ),
      ),
    );
  }

  void _hienMenuDinhKem() {
    setState(() => _hienEmoji = false);
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(leading: const Icon(Icons.photo_camera, color: AppTheme.viettelRed), title: const Text('Chụp ảnh'), onTap: () { Navigator.pop(context); _chonAnh(ImageSource.camera); }),
            ListTile(leading: const Icon(Icons.photo_library, color: AppTheme.viettelRed), title: const Text('Chọn ảnh từ thư viện'), onTap: () { Navigator.pop(context); _chonAnh(ImageSource.gallery); }),
            ListTile(leading: const Icon(Icons.attach_file, color: AppTheme.viettelRed), title: const Text('Tệp đính kèm (docx, xlsx, pdf...)'), onTap: () { Navigator.pop(context); _chonFile(); }),
            ListTile(leading: const Icon(Icons.poll, color: AppTheme.viettelRed), title: const Text('Tạo bình chọn'), onTap: () { Navigator.pop(context); _moDialogTaoBinhChon(); }),
            ListTile(leading: const Icon(Icons.location_on, color: AppTheme.viettelRed), title: const Text('Chia sẻ vị trí hiện tại'), onTap: () { Navigator.pop(context); _chiaSeViTri(); }),
            ListTile(leading: const Icon(Icons.notifications_active_outlined, color: AppTheme.viettelRed), title: const Text('Tạo nhắc hẹn'), onTap: () { Navigator.pop(context); _moDialogTaoNhacHen(); }),
          ],
        ),
      ),
    );
  }

  void _moTimKiem() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ChatSearchScreen(conversationId: widget.conversation.id)));
  }

  Future<void> _moQuanLyNhom() async {
    // Trả về true nếu có đổi tên/ảnh nhóm/rời-giải tán nhóm - lúc đó nên quay
    // lại danh sách hội thoại để thấy đúng thông tin mới nhất thay vì đứng
    // yên tại màn chat với tên/ảnh nhóm CŨ đã lưu sẵn trong widget.conversation.
    final coThayDoi = await Navigator.push(context, MaterialPageRoute(builder: (_) => NhomChatScreen(conversation: widget.conversation)));
    if (coThayDoi == true && mounted) Navigator.pop(context);
  }

  Future<void> _hienTinDaGhim() async {
    final ds = await ChatService.getPinnedMessages(widget.conversation.id);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: .5,
        maxChildSize: .85,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            const Padding(padding: EdgeInsets.all(12), child: Text('Tin nhắn đã ghim', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            const Divider(height: 1),
            Expanded(
              child: ds.isEmpty
                  ? const Center(child: Text('Chưa có tin nhắn nào được ghim.', style: TextStyle(color: Colors.grey)))
                  : ListView.separated(
                      controller: scrollController,
                      itemCount: ds.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final tin = ds[i];
                        final thoiGian = DateTime.tryParse(tin['created_at'] ?? '');
                        return ListTile(
                          leading: const Icon(Icons.push_pin, color: AppTheme.viettelRed),
                          title: Text(tin['sender_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                          subtitle: Text(tin['noi_dung'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: thoiGian != null ? Text(DateFormat('dd/MM HH:mm').format(thoiGian), style: const TextStyle(fontSize: 11, color: Colors.grey)) : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Đảm bảo Scaffold tự đẩy nội dung lên khi bàn phím/thanh điều hướng
      // che khuất - khai báo TƯỜNG MINH thay vì để mặc định, phòng trường
      // hợp thanh điều hướng dạng cử chỉ (gesture nav) của 1 số dòng máy
      // không được tính đúng vào vùng an toàn nếu chỉ dựa vào giá trị ngầm định.
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: InkWell(
          onTap: widget.conversation.loai == 'nhom' ? _moQuanLyNhom : null,
          child: Row(
            children: [
              if (widget.conversation.laTroLy)
                const AiAvatar(kichThuoc: 32)
              else if (widget.conversation.laHopThuOa && !_laNhanVienTrucOa)
                const OaAvatarChu(kichThuoc: 32)
              else
              CircleAvatar(
                radius: 16,
                backgroundColor: Colors.white24,
                backgroundImage: widget.conversation.anhDaiDien != null && widget.conversation.anhDaiDien!.isNotEmpty
                    ? NetworkImage('${AppConfig.baseUrl}${widget.conversation.anhDaiDien}')
                    : null,
                child: (widget.conversation.anhDaiDien == null || widget.conversation.anhDaiDien!.isEmpty)
                    ? Icon(widget.conversation.loai == 'nhom' ? Icons.groups : Icons.person, color: Colors.white, size: 16)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.conversation.ten, style: const TextStyle(fontSize: 16), overflow: TextOverflow.ellipsis),
                    if (_dangGoNguoiKhac.isNotEmpty)
                      Text('${_dangGoNguoiKhac.join(", ")} ${_dangGoNguoiKhac.any((t) => t.contains('@Chat') || t.contains('Trợ lý')) ? 'đang soạn câu trả lời...' : 'đang nhập...'}', style: const TextStyle(fontSize: 11.5, color: Colors.white70), overflow: TextOverflow.ellipsis)
                    else if (widget.conversation.laTroLy)
                      const Text('Trợ lý AI · luôn sẵn sàng', style: TextStyle(fontSize: 11.5, color: Colors.white70))
                    else if (widget.conversation.laHopThuOa)
                      Text(_laNhanVienTrucOa ? 'Khách nhắn OA · bạn trả lời dưới tên OA' : 'Tài khoản chính thức · có trợ lý 24/7', style: const TextStyle(fontSize: 11.5, color: Colors.white70))
                    else if (widget.conversation.loai != 'nhom' && _nguoiKiaDangOnline)
                      const Text('🟢 Đang hoạt động', style: TextStyle(fontSize: 11.5, color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (_laNhanVienTrucOa) ...[
            IconButton(
              tooltip: 'AI gợi ý câu trả lời',
              onPressed: _dangGoiYAi ? null : _goiYAi,
              icon: _dangGoiYAi ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_awesome),
            ),
            PopupMenuButton<String>(
              tooltip: 'Xử lý hội thoại',
              onSelected: _hanhDongHopThu,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'xong', child: ListTile(leading: Icon(Icons.check_circle_outline), title: Text('Đánh dấu xử lý xong'))),
                PopupMenuItem(value: 'mo_lai', child: ListTile(leading: Icon(Icons.replay), title: Text('Mở lại hội thoại'))),
                PopupMenuItem(value: 'tat_ai', child: ListTile(leading: Icon(Icons.pan_tool_outlined), title: Text('Tạm dừng AI tự trả lời'))),
                PopupMenuItem(value: 'bat_ai', child: ListTile(leading: Icon(Icons.smart_toy_outlined), title: Text('Bật lại AI tự trả lời'))),
              ],
            ),
          ] else ...[
          IconButton(icon: const Icon(Icons.push_pin_outlined), tooltip: 'Tin nhắn đã ghim', onPressed: _hienTinDaGhim),
          IconButton(
            icon: const Icon(Icons.perm_media_outlined),
            tooltip: 'Ảnh, File, Link',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatMediaScreen(conversationId: widget.conversation.id, tinNhanVanBanHienCo: _tinNhan))),
          ),
          IconButton(
            icon: const Icon(Icons.wallpaper),
            tooltip: 'Đổi nền chat',
            onPressed: _moChonNenChat,
          ),
          IconButton(icon: const Icon(Icons.search), tooltip: 'Tìm kiếm', onPressed: _moTimKiem),
          ],
        ],
      ),
      body: Stack(
        children: [
          Container(width: double.infinity, height: double.infinity, decoration: _nenChat.decoration),
          Column(
            children: [
              Expanded(
                child: _dangTaiBanDau
                    ? const Center(child: CircularProgressIndicator(color: AppTheme.viettelRed))
                    : _loiTaiBanDau
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline, size: 48, color: Colors.grey),
                                  const SizedBox(height: 12),
                                  const Text('Không tải được tin nhắn.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                                  if (_noiDungLoi != null) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                                      child: SelectableText(_noiDungLoi!, style: const TextStyle(fontSize: 11.5, color: Colors.black54, fontFamily: 'monospace')),
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  ElevatedButton(onPressed: _khoiTao, child: const Text('Thử lại')),
                                ],
                              ),
                            ),
                          )
                        : _tinNhan.isEmpty
                        ? const Center(child: Text('Chưa có tin nhắn - gửi lời chào đầu tiên!', style: TextStyle(color: Colors.grey)))
                        : ListView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            itemCount: _tinNhan.length,
                            itemBuilder: (context, i) {
                              final tin = _tinNhan[i];
                              final laCuaMinh = tin.laCuaNguoi(_userIdHienTai);
                              final tinTruoc = i > 0 ? _tinNhan[i - 1] : null;
                              final hienThiTen = tinTruoc == null || tinTruoc.senderId != tin.senderId;
                              final laTinCuoiCuaMinh = laCuaMinh && i == _tinNhan.length - 1;
                              return MessageBubble(
                                message: tin,
                                laCuaMinh: laCuaMinh,
                                hienThiTen: hienThiTen,
                                daXem: laTinCuoiCuaMinh,
                                laQuanTriChat: _laQuanTriChat,
                                onReaction: _xuLyReaction,
                                onRecall: _xuLyThuHoi,
                                onPin: _xuLyGhim,
                                onTraLoi: _batDauTraLoi,
                                onVotePoll: _xuLyBinhChon,
                                onForward: _xuLyChuyenTiep,
                                onXemAiDaXem: _xemAiDaXem,
                                onXemAiDaThich: _xemAiDaThich,
                                onCapNhatViec: _capNhatViec,
                                onMoBaiOa: _moBaiOa,
                                userIdHienTai: _userIdHienTai,
                                tenHienTai: _tenHienTai,
                              );
                            },
                          ),
              ),
              if (_dangTraLoi != null) _khungDangTraLoi(),
              _thanhGoiYAi(),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 6, offset: const Offset(0, -2))]),
                  child: _dangGhiAm ? _thanhDangGhiAm() : Row(
                    children: [
                      IconButton(icon: const Icon(Icons.add_circle_outline, color: AppTheme.viettelRed), onPressed: _hienMenuDinhKem),
                      IconButton(
                        icon: Icon(_hienEmoji ? Icons.keyboard : Icons.emoji_emotions_outlined, color: AppTheme.viettelRed),
                        onPressed: () {
                          setState(() => _hienEmoji = !_hienEmoji);
                          if (_hienEmoji) { FocusScope.of(context).unfocus(); } else { _focusNode.requestFocus(); }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.emoji_emotions, color: AppTheme.viettelRed),
                        tooltip: 'Sticker',
                        onPressed: _moGuiSticker,
                      ),
                      Expanded(
                        child: TextField(
                          controller: _tinNhanCtrl,
                          focusNode: _focusNode,
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 1,
                          maxLines: 4,
                          onTap: () { if (_hienEmoji) setState(() => _hienEmoji = false); },
                          onChanged: (_) {
                            setState(() {}); // cập nhật lại hiện nút micro hay nút gửi
                            _typingTimer?.cancel();
                            _typingTimer = Timer(const Duration(milliseconds: 400), _baoDangGo);
                          },
                          decoration: InputDecoration(
                            hintText: _goiYNhap,
                            filled: true,
                            fillColor: const Color(0xFFF1F1F1),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _dangGui
                          ? const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)))
                          : _tinNhanCtrl.text.trim().isEmpty
                              ? IconButton(icon: const Icon(Icons.mic, color: AppTheme.viettelRed), onPressed: _batDauGhiAm)
                              : GestureDetector(
                                  onLongPressStart: _batDauGiuNutGui,
                                  onLongPressMoveUpdate: _keoNutGui,
                                  onLongPressEnd: _thaNutGui,
                                  child: IconButton(
                                    icon: const Icon(Icons.send, color: AppTheme.viettelRed),
                                    onPressed: () => _guiTinNhan(noiDung: _tinNhanCtrl.text),
                                  ),
                                ),
                    ],
                  ),
                ),
              ),
              Offstage(
                offstage: !_hienEmoji,
                child: SizedBox(
                  height: 260,
                  child: EmojiPicker(
                    onEmojiSelected: (category, emoji) {
                      _tinNhanCtrl.text += emoji.emoji;
                      _tinNhanCtrl.selection = TextSelection.fromPosition(TextPosition(offset: _tinNhanCtrl.text.length));
                    },
                    config: const Config(
                      emojiViewConfig: EmojiViewConfig(columns: 8, emojiSizeMax: 28),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Khung xem trước NỔI, chỉ hiện khi đang giữ-kéo nút Gửi để chỉnh cỡ chữ
          if (_dangChinhCoChu)
            Positioned(
              left: 16, right: 16, bottom: 90,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _tinNhanCtrl.text,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: _coChuHienTai),
                      ),
                      const SizedBox(height: 6),
                      Text('Cỡ chữ: ${_coChuHienTai.round()} · Kéo lên để to hơn, kéo xuống để nhỏ hơn', style: const TextStyle(color: Colors.white54, fontSize: 10.5)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ v3: Trợ lý @Chat, OA, Việc
  /// Nhân viên đang trực hộp thư OA (mở từ Hộp thư OA – không phải khách tự nhắn)
  bool get _laNhanVienTrucOa =>
      widget.conversation.laHopThuOa && _laQuanTriChat && widget.conversation.khachId != null && '${widget.conversation.khachId}' != _userIdHienTai;

  String get _goiYNhap {
    final c = widget.conversation;
    if (c.laTroLy) return 'Hỏi Trợ lý @Chat…';
    if (_laNhanVienTrucOa) return 'Trả lời khách dưới tên OA…';
    if (c.laHopThuOa) return 'Nhắn cho Viettel Vĩnh Hưng…';
    return 'Nhập tin nhắn · gõ @Chat nhờ trợ lý';
  }

  static const List<List<String>> _lenhAi = [
    ['tóm tắt 30 tin gần nhất', 'Tóm tắt'],
    ['soạn thông báo ', 'Soạn tin'],
    ['nhắc ', 'Nhắc việc'],
    ['giao @', 'Giao việc'],
    ['KPI tháng này', 'KPI'],
    ['thu cước hôm nay', 'Thu cước'],
  ];

  static const List<String> _goiYTroLy = [
    'Gói cước Internet cho gia đình 4 người?',
    'Soạn thông báo họp giao ban sáng thứ Hai',
    'Nhắc gọi lại khách hàng 9h sáng mai',
    'Tin tức mới nhất của KV Vĩnh Hưng?',
  ];

  /// Thanh gợi ý phía trên ô soạn: gõ "@" -> gợi ý @Chat; sau "@Chat " -> chip câu lệnh; hộp Trợ lý trống -> câu hỏi mẫu
  Widget _thanhGoiYAi() {
    if (_dangGhiAm || widget.conversation.laHopThuOa) return const SizedBox.shrink();
    final t = _tinNhanCtrl.text;
    final List<Widget> chips = [];
    if (widget.conversation.laTroLy) {
      if (t.trim().isNotEmpty || _tinNhan.length > 3) return const SizedBox.shrink();
      for (final g in _goiYTroLy) {
        chips.add(_chipAi(g, Icons.auto_awesome, () => _guiTinNhan(noiDung: g)));
      }
    } else if (RegExp(r'(^|\s)@[cC]?[hH]?[aA]?[tT]?$').hasMatch(t) && !RegExp(r'(^|\s)@chat\s', caseSensitive: false).hasMatch(t)) {
      chips.add(_chipAi('@Chat – nhờ Trợ lý AI', Icons.auto_awesome, () {
        final moi = t.replaceFirst(RegExp(r'@[cC]?[hH]?[aA]?[tT]?$'), '@Chat ');
        _datVanBan(moi);
      }));
    } else if (RegExp(r'(^|\s)@chat\s+$', caseSensitive: false).hasMatch(t)) {
      for (final l in _lenhAi) {
        chips.add(_chipAi(l[1], Icons.bolt, () => _datVanBan('$t${l[0]}')));
      }
    } else {
      return const SizedBox.shrink();
    }
    return Container(
      height: 46,
      color: context.mauNenThe,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        children: chips,
      ),
    );
  }

  Widget _chipAi(String chu, IconData icon, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: mauAiTim.withValues(alpha: .35)), color: mauAiTim.withValues(alpha: .06)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 14, color: mauAiTim),
              const SizedBox(width: 5),
              Text(chu, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: context.mauChuChinh)),
            ]),
          ),
        ),
      );

  void _datVanBan(String moi) {
    setState(() {
      _tinNhanCtrl.text = moi;
      _tinNhanCtrl.selection = TextSelection.collapsed(offset: moi.length);
    });
    _focusNode.requestFocus();
  }

  Future<void> _capNhatViec(ChatMessage tin, int viecId, String trangThai) async {
    try {
      await ChatService.capNhatViec(viecId, trangThai);
      if (!mounted) return;
      setState(() => tin.meta?['trang_thai'] = trangThai);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trangThai == 'xong' ? 'Đã đánh dấu hoàn thành' : 'Đã cập nhật việc')));
      _kiemTraTinMoi();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    }
  }

  void _moBaiOa(int newsId) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => OaBaiScreen(newsId: newsId)));
  }

  Future<void> _goiYAi() async {
    setState(() => _dangGoiYAi = true);
    try {
      final g = await ChatService.goiYTraLoi(widget.conversation.id);
      if (!mounted) return;
      _datVanBan(g);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI đã soạn gợi ý – kiểm tra trước khi gửi')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _dangGoiYAi = false);
    }
  }

  Future<void> _hanhDongHopThu(String hd) async {
    try {
      await ChatService.hanhDongHopThu(widget.conversation.id, hd);
      if (!mounted) return;
      const tb = {'xong': 'Đã đánh dấu xử lý xong', 'mo_lai': 'Đã mở lại hội thoại', 'tat_ai': 'Đã tạm dừng AI ở hội thoại này', 'bat_ai': 'AI tự trả lời đã bật lại'};
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tb[hd] ?? 'Đã cập nhật')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    }
  }

  /// Thanh hiển thị khi đang ghi âm - thay thế thanh soạn tin bình thường
  Widget _thanhDangGhiAm() {
    final phut = _giayGhiAm ~/ 60;
    final giay = _giayGhiAm % 60;
    return Row(
      children: [
        IconButton(icon: const Icon(Icons.delete_outline, color: Colors.grey), onPressed: _huyGhiAm),
        const SizedBox(width: 4),
        const Icon(Icons.fiber_manual_record, color: Colors.red, size: 14),
        const SizedBox(width: 8),
        Text('Đang ghi âm... $phut:${giay.toString().padLeft(2, '0')}', style: TextStyle(color: context.mauChuPhu)),
        const Spacer(),
        _dangGui
            ? const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)))
            : IconButton(
                icon: const CircleAvatar(backgroundColor: AppTheme.viettelRed, child: Icon(Icons.send, color: Colors.white, size: 18)),
                onPressed: _guiGhiAm,
              ),
      ],
    );
  }

  /// Khung nhỏ hiện phía trên ô soạn tin khi đang trả lời trích dẫn 1 tin cụ thể
  Widget _khungDangTraLoi() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: context.mauNenO, border: Border(top: BorderSide(color: context.mauVien))),
      child: Row(
        children: [
          Container(width: 3, height: 32, color: AppTheme.viettelRed),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Trả lời ${_dangTraLoi!.senderName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppTheme.viettelRed)),
                Text(
                  _dangTraLoi!.loai == 'image' ? '[Hình ảnh]' : (_dangTraLoi!.loai == 'file' ? '[Tệp đính kèm]' : (_dangTraLoi!.noiDung ?? '')),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: context.mauChuPhu),
                ),
              ],
            ),
          ),
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _dangTraLoi = null)),
        ],
      ),
    );
  }
}
