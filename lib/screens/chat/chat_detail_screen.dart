import '../../services/voice_question.dart';
import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';

import 'chat_timeline.dart';
import 'chat_photo_editor.dart';
import 'chat_calls.dart';
import 'chat_poll_form.dart';
import 'chat_outbox.dart';
import '../../widgets/vkv_stickers.dart';
import '../../models/sticker.dart';
import 'chat_wallpaper.dart';
import 'chat_composer.dart';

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
import '../../appearance.dart';

import 'nhom_chat_screen.dart';
import 'thanh_vien_screen.dart';
import 'chat_media_screen.dart';
import 'chon_nen_chat_screen.dart';
import 'chon_sticker_sheet.dart';
import '../../models/chat_background.dart';
import '../../widgets/chat_ai_ui.dart';
import 'oa_bai_screen.dart';
import '../../services/chon_tep_service.dart';
import '../../services/chat_may_nay.dart';
import '../../widgets/anh_dai_dien.dart';
import 'tuong_tac.dart';

class ChatDetailScreen extends StatefulWidget {
  final ChatConversation conversation;

  /// v3: điền sẵn nội dung vào ô soạn (VD "Cho em hỏi về bài …" khi mở từ trình đọc bài OA)
  final String? vanBanMoDau;
  const ChatDetailScreen({
    super.key,
    required this.conversation,
    this.vanBanMoDau,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen>
    with WidgetsBindingObserver {
  final _tinNhanCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();
  final _timeline = ChatTimeline();
  List<ChatMessage> get _tinNhan => _timeline.messages;
  final _thichDangCho = <int>{};
  bool _hienCuon = false;
  bool _dangTaiCu = false;
  bool _conCu = true;
  bool _hienThi = true;
  bool _dangKiemGo = false;
  bool _dangDoc = false;
  int _mocDoc = 0;
  int _soLanLoi = 0;
  DateTime _nhanhDen = DateTime.now().add(const Duration(seconds: 25));
  DateTime _lanKiemGo = DateTime(2000);
  final _outbox = ChatOutbox();
  StreamSubscription<int>? _updates;
  DateTime _lanKiemToi = DateTime(2000);
  bool _kiemBu = false;
  bool _dangXuLyAm = false;
  String? _userIdHienTai;
  String? _tenHienTai;
  bool _laQuanTriChat = false;
  bool _dangGoiYAi = false;
  Timer? _pollTimer;
  bool _dangKiemTin = false;
  Timer? _typingTimer;
  List<String> _dangGoNguoiKhac = [];
  bool _dangTaiBanDau = true;
  bool _hienEmoji = false;
  ChatMessage?
  _dangTraLoi; // tin nhắn đang được trả lời trích dẫn (null = không trả lời)
  bool _dangChinhCoChu = false;
  double _coChuHienTai = 15;
  double? _viTriYbatDau;
  final _recorder = AudioRecorder();
  bool _dangGhiAm = false;
  int _giayGhiAm = 0;
  Timer? _timerGhiAm;
  String? _duongDanGhiAm;
  ChatBackground? _nenChat; // null giữ nền đồng bộ theo giao diện ứng dụng.
  bool _nguoiKiaDangOnline = false; // chỉ có ý nghĩa với chat 1-1
  String? _anhNguoiKia;
  late String _ten = widget.conversation.ten;
  late String? _anh = widget.conversation.anhDaiDien;
  List<ChatGroupMember> _thanhVienNhom = [];
  ChatMayNay? _mayNay;
  int _mocXoa = 0;
  Set<int>? _dangChon; // khác null: đang chọn nhiều tin

  bool get _coTrangThongTin {
    final c = widget.conversation;
    return (c.loai == 'nhom' || c.loai == 'ca_nhan') &&
        !c.laTroLy &&
        !c.laOa &&
        !c.laHopThuOa &&
        !c.laCloud;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.vanBanMoDau != null && widget.vanBanMoDau!.isNotEmpty) {
      _tinNhanCtrl.text = widget.vanBanMoDau!;
      _tinNhanCtrl.selection = TextSelection.collapsed(
        offset: _tinNhanCtrl.text.length,
      );
    }
    _updates = ChatService.updates.listen((id) {
      if (id == widget.conversation.id && _dangXem) {
        _tangTocNhanTin(20);
        _henKiemTra(ngay: true);
      }
    });
    _scrollCtrl.addListener(_viTriDoc);
    _khoiTao();
    _taiNenChat();
  }

  Future<void> _taiTrangThaiOnlineNguoiKia() async {
    final ds = await ChatService.layThanhVienNhom(
      widget.conversation.id,
    ).catchError((_) => <ChatGroupMember>[]);
    if (!mounted) return;
    // Chat 1-1 chỉ có đúng 2 thành viên - lấy đúng NGƯỜI KIA (khác ID của
    // mình, _userIdHienTai đã có sẵn từ _khoiTao()) để biết họ có online không.
    final nguoiKia = ds.where((tv) => '${tv.customerId}' != _userIdHienTai);
    if (mounted && nguoiKia.isNotEmpty)
      setState(() {
        _nguoiKiaDangOnline = nguoiKia.first.dangOnline;
        _anhNguoiKia = nguoiKia.first.avatarUrl;
      });
  }

  Future<void> _taiThanhVienNhom() async {
    final ds = await ChatService.layThanhVienNhom(
      widget.conversation.id,
    ).catchError((_) => <ChatGroupMember>[]);
    if (mounted && ds.isNotEmpty) setState(() => _thanhVienNhom = ds);
  }

  /// Mốc xoá lịch sử trên máy; mở lại cuộc đã ẩn thì hiện lại trong danh sách.
  Future<void> _taiMayNay() async {
    try {
      final m = _mayNay ??= await ChatMayNay.mo();
      final moc = m.mocXoa(widget.conversation.id);
      if (m.an.contains(widget.conversation.id)) {
        await m.datAn(widget.conversation.id, false);
      }
      if (mounted && moc != _mocXoa) setState(() => _mocXoa = moc);
    } catch (_) {
      // Không đọc được thì hiện đủ lịch sử.
    }
  }

  Future<void> _taiNenChat() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final id = prefs.getString('nen_chat_${widget.conversation.id}');
      final saved = id == null ? null : ChatBackground.tuId(id);
      if (_nenChat != saved) setState(() => _nenChat = saved);
    } catch (_) {
      // Nếu không đọc được tùy chọn, tiếp tục hiển thị nền hiện tại.
    }
  }

  Future<void> _moChonNenChat() async {
    final coDoi = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ChonNenChatScreen(conversationId: widget.conversation.id),
      ),
    );
    if (mounted && coDoi == true) _taiNenChat();
  }

  bool _loiTaiBanDau = false;
  Future<void> _khoiTao() async {
    setState(() {
      _dangTaiBanDau = true;
      _loiTaiBanDau = false;
    });
    try {
      final (user, admin, ds) = await (
        AuthService.getCurrentUser(),
        AuthService.isChatAdmin(),
        ChatService.getMessages(widget.conversation.id),
      ).wait;
      if (!mounted) return;
      setState(() {
        _userIdHienTai = user['id'];
        _tenHienTai = user['name'];
        _laQuanTriChat = admin;
        _timeline.merge(ds, polled: true);
        _conCu = ds.length >= 30;
        _dangTaiBanDau = false;
      });
      _taiTinDaAn(user['id']);
      _taiMayNay();
      if (widget.conversation.loai == 'ca_nhan') _taiTrangThaiOnlineNguoiKia();
      if (widget.conversation.loai == 'nhom') _taiThanhVienNhom();
      _danhDauDaDoc();
      _tuDatLichNhacHen(ds);
      _henKiemTra();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dangTaiBanDau = false;
        _loiTaiBanDau = true;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _hienThi = state == AppLifecycleState.resumed;
    _pollTimer?.cancel();
    if (_hienThi) _henKiemTra(ngay: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _typingTimer?.cancel();
    _updates?.cancel();
    _tinNhanCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    _recorder.dispose();
    _timerGhiAm?.cancel();
    super.dispose();
  }

  bool get _dangXem =>
      mounted && _hienThi && (ModalRoute.of(context)?.isCurrent ?? true);

  void _henKiemTra({bool ngay = false, Duration? sau}) {
    if (!mounted || !_hienThi || _dangTaiBanDau || _loiTaiBanDau) return;
    if (_dangKiemTin) {
      if (ngay) _kiemBu = true;
      return;
    }
    final time = DateTime.now();
    final nhanh = _dangXem && time.isBefore(_nhanhDen);
    final tre = ngay
        ? Duration.zero
        : _soLanLoi > 0
        ? Duration(seconds: 3 << (_soLanLoi - 1).clamp(0, 3))
        : sau ??
              (nhanh
                  ? Duration(milliseconds: _outbox.waiting ? 650 : 950)
                  : const Duration(seconds: AppConfig.chatPollSeconds));
    final next = time.add(tre);
    if (_pollTimer?.isActive == true && !next.isBefore(_lanKiemToi)) return;
    _pollTimer?.cancel();
    _lanKiemToi = next;
    _pollTimer = Timer(tre, _kiemTraTinMoi);
  }

  Future<void> _kiemTraTinMoi() async {
    if (!mounted || _dangKiemTin) return;
    if (!_dangXem) {
      _henKiemTra();
      return;
    }
    _dangKiemTin = true;
    try {
      final now = DateTime.now();
      final kemTrangThai =
          !_dangKiemGo && now.difference(_lanKiemGo).inMilliseconds >= 2700;
      List<String>? nhap;
      final from = _timeline.cursor;
      final ds = await ChatService.getMessages(
        widget.conversation.id,
        afterId: from,
        onTyping: kemTrangThai
            ? (names) {
                nhap = names;
              }
            : null,
      );
      if (!_dangXem) return;
      if (kemTrangThai) {
        _lanKiemGo = now;
        if (nhap == null) {
          // Server cũ chưa gộp trạng thái gõ vào GET messages.
          _docNguoiDangGo();
        } else if (!listEquals(nhap, _dangGoNguoiKhac)) {
          setState(() => _dangGoNguoiKhac = nhap!);
        }
      }
      final truoc = _soLanLoi;
      _soLanLoi = 0;
      final them = _timeline.merge(ds, polled: true);
      _outbox.reconcile(them, _userIdHienTai);
      // Đọc ngay phần còn lại sau khi kết nối lại, chỉ khi con trỏ tiến.
      if (from > 0 && ds.length >= 30 && _timeline.cursor > from) {
        _kiemBu = true;
      }
      if (them.isNotEmpty || _timeline.pollUpdated || truoc > 0) {
        setState(() {});
        if (them.isNotEmpty) {
          _tangTocNhanTin(20);
          _tuDatLichNhacHen(them);
        }
      }
      _danhDauDaDoc();
    } catch (_) {
      if (mounted) setState(() => _soLanLoi++);
    } finally {
      _dangKiemTin = false;
      final ngay = _kiemBu && _soLanLoi == 0;
      _kiemBu = false;
      _henKiemTra(ngay: ngay);
    }
  }

  Future<void> _docNguoiDangGo() async {
    _dangKiemGo = true;
    var ten = <String>[];
    try {
      ten = await ChatService.getTypingUsers(widget.conversation.id);
    } catch (_) {
      // Trạng thái tạm thời hết hạn, không cản luồng nhận tin.
    } finally {
      _dangKiemGo = false;
      if (mounted && !listEquals(ten, _dangGoNguoiKhac))
        setState(() => _dangGoNguoiKhac = ten);
    }
  }

  Future<void> _taiCu() async {
    if (_dangTaiCu || !_conCu || _tinNhan.isEmpty) return;
    setState(() => _dangTaiCu = true);
    try {
      final ds = await ChatService.getMessages(
        widget.conversation.id,
        beforeId: _tinNhan.first.id,
      );
      if (mounted) _conCu = _timeline.merge(ds).length >= 30;
    } catch (_) {
      _baoLoi('Chưa tải được lịch sử. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _dangTaiCu = false);
    }
  }

  Future<void> _danhDauDaDoc() async {
    if (!_dangXem || _dangDoc || _hienCuon || _timeline.cursor <= _mocDoc)
      return;
    _dangDoc = true;
    final moc = _timeline.cursor;
    try {
      await ChatService.markRead(widget.conversation.id, moc);
      _mocDoc = moc;
    } catch (_) {
      // Chỉ tăng mốc sau xác nhận. Thử lại cùng vòng nhận tin kế tiếp.
    } finally {
      _dangDoc = false;
    }
  }

  void _viTriDoc() {
    final xa = _scrollCtrl.offset > 96;
    if (xa == _hienCuon) return;
    setState(() => _hienCuon = xa);
    if (!xa) _danhDauDaDoc();
  }

  void _cuonXuongCuoi() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _baoDangGo(String text) async {
    if (text.trim().isEmpty || (_typingTimer?.isActive ?? false)) return;
    _typingTimer = Timer(const Duration(seconds: 2), () => _typingTimer = null);
    try {
      await ChatService.sendTyping(widget.conversation.id);
    } catch (_) {
      // Không gửi lại trạng thái cũ khi mạng khôi phục.
    }
  }

  void _baoLoi(String loi) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(loi)));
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
    if (!_thichDangCho.add(tin.id)) return;
    final reactionsCu = Map<String, int>.of(tin.reactions);
    final reactionCu = tin.reactionCuaToi;
    setState(() {
      final soCu = tin.reactions[loaiReaction] ?? 0;
      if (reactionCu == loaiReaction) {
        tin.reactions[loaiReaction] = (soCu - 1).clamp(0, 999999);
        tin.reactionCuaToi = null;
      } else {
        if (reactionCu != null)
          tin.reactions[reactionCu] = ((tin.reactions[reactionCu] ?? 1) - 1)
              .clamp(0, 999999);
        tin.reactions[loaiReaction] = soCu + 1;
        tin.reactionCuaToi = loaiReaction;
      }
    });
    try {
      final ketQua = await ChatService.toggleReaction(tin.id, loaiReaction);
      if (!mounted) return;
      if (ketQua == null) throw StateError('reaction');
      final counts = ketQua['reactions'];
      final reactions = counts is Map
          ? counts.map<String, int>(
              (k, v) => MapEntry('$k', int.tryParse('$v') ?? 0),
            )
          : <String, int>{};
      setState(() {
        tin.reactionCuaToi = ketQua['reaction_cua_toi'];
        tin.reactions = reactions;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        tin.reactions = reactionsCu;
        tin.reactionCuaToi = reactionCu;
      });
      _baoLoi('Không cập nhật được cảm xúc.');
    } finally {
      _thichDangCho.remove(tin.id);
    }
  }

  Future<void> _xuLyThuHoi(ChatMessage tin) async {
    final thanhCong = await ChatService.recallMessage(
      tin.id,
    ).catchError((_) => false);
    if (thanhCong && mounted) {
      setState(() {
        final idx = _tinNhan.indexWhere((t) => t.id == tin.id);
        if (idx != -1) {
          _tinNhan[idx] = ChatMessage(
            id: tin.id,
            conversationId: tin.conversationId,
            senderId: tin.senderId,
            senderName: tin.senderName,
            loai: tin.loai,
            createdAt: tin.createdAt,
            daThuHoi: true,
          );
        }
      });
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể thu hồi tin nhắn này.')),
      );
    }
  }

  // ---------------------------------------------- Xóa ở phía tôi (chỉ trên máy này)
  Set<int> _anTin = {};
  String? _khoaAnTin;

  Future<void> _taiTinDaAn(String? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _khoaAnTin = 'an_tin_${userId ?? 0}_${widget.conversation.id}';
      final ds = prefs.getStringList(_khoaAnTin!) ?? const [];
      if (mounted && ds.isNotEmpty) {
        setState(() => _anTin = ds.map(int.tryParse).whereType<int>().toSet());
      }
    } catch (_) {
      // Không đọc được thì hiện đủ tin.
    }
  }

  Future<void> _luuTinDaAn() async {
    final khoa = _khoaAnTin;
    if (khoa == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(khoa, _anTin.map((e) => '$e').toList());
    } catch (_) {
      // Không lưu được: tin chỉ ẩn tới khi đóng màn chat.
    }
  }

  void _xoaOPhiaToi(ChatMessage tin) {
    setState(() => _anTin = {..._anTin, tin.id});
    _luuTinDaAn();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Đã xóa tin trên máy này.'),
        action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () {
            if (!mounted) return;
            setState(() => _anTin = {..._anTin}..remove(tin.id));
            _luuTinDaAn();
          },
        ),
      ),
    );
  }

  Future<void> _xuLyGhim(ChatMessage tin) async {
    final ketQua = await ChatService.togglePin(tin.id).catchError((_) => null);
    if (ketQua == null) _baoLoi("Không đổi được trạng thái ghim.");
    if (ketQua != null && mounted) {
      setState(() => tin.isPinned = ketQua);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ketQua ? 'Đã ghim tin nhắn.' : 'Đã bỏ ghim tin nhắn.'),
        ),
      );
    }
  }

  /// Chọn cuộc trò chuyện đích để chuyển tiếp.
  Future<ChatConversation?> _chonNoiChuyen() async {
    final List<ChatConversation> dsHoiThoai;
    try {
      dsHoiThoai = await ChatService.getConversations();
    } catch (_) {
      _baoLoi('Chưa tải được danh sách. Kiểm tra kết nối rồi thử lại.');
      return null;
    }
    if (!mounted) return null;
    final dsChon = dsHoiThoai
        .where((c) => c.id != widget.conversation.id && !c.laOa)
        .toList();
    if (dsChon.isEmpty) {
      _baoLoi('Chưa có cuộc trò chuyện nào khác để chuyển tiếp.');
      return null;
    }
    return showModalBottomSheet<ChatConversation>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: .5,
        maxChildSize: .85,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Chuyển tiếp đến...',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: dsChon.length,
                itemBuilder: (context, i) {
                  final c = dsChon[i];
                  return ListTile(
                    leading: AnhDaiDien(
                      ten: c.ten,
                      url: c.anhDaiDien,
                      bieuTuong: c.loai == 'nhom' &&
                              (c.anhDaiDien ?? '').isEmpty
                          ? Icons.groups
                          : null,
                    ),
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
  }

  Future<int> _chuyenNhieu(List<ChatMessage> ds, int dich) async {
    var dem = 0;
    for (final tin in ds) {
      final ok = await ChatService.forwardMessage(
        messageId: tin.id,
        targetConversationId: dich,
      ).catchError((_) => false);
      if (ok) dem++;
    }
    return dem;
  }

  Future<void> _xuLyChuyenTiep(ChatMessage tin) async {
    final dich = await _chonNoiChuyen();
    if (dich == null) return;
    final ok = await _chuyenNhieu([tin], dich.id) == 1;
    _baoLoi(
      ok
          ? 'Đã chuyển tiếp đến "${dich.ten}".'
          : 'Chuyển tiếp thất bại, thử lại sau.',
    );
  }

  Future<void> _luuVaoCloud(List<ChatMessage> ds) async {
    try {
      final cloud = await ChatService.cloudCuaToi();
      final dem = await _chuyenNhieu(ds, cloud);
      _baoLoi(
        dem == ds.length
            ? 'Đã lưu vào Cloud của tôi.'
            : 'Chỉ lưu được $dem/${ds.length} tin.',
      );
    } catch (e) {
      _baoLoi(ChatService.loiChu(e));
    }
  }

  // ---------------------------------------------- Chọn nhiều tin
  void _batDauChon(ChatMessage tin) {
    _focusNode.unfocus();
    setState(() {
      _dangChon = {tin.id};
      _hienEmoji = false;
    });
  }

  void _doiChon(int id) => setState(() {
    final ds = _dangChon!;
    if (!ds.remove(id)) ds.add(id);
  });

  List<ChatMessage> get _tinDaChon => _tinNhan
      .where((t) => _dangChon?.contains(t.id) ?? false)
      .toList();

  Future<void> _lamVoiTinChon(String viec) async {
    final ds = _tinDaChon;
    if (ds.isEmpty) return;
    final chuyenDuoc = ds
        .where((t) => !t.daThuHoi && t.loai != 'voice' && t.loai != 'poll')
        .toList();
    void xong() {
      if (mounted) setState(() => _dangChon = null);
    }

    switch (viec) {
      case 'chep':
        final chu = ds
            .where((t) => t.loai == 'text' && !t.daThuHoi)
            .map((t) => t.noiDung ?? '')
            .join('\n');
        if (chu.isEmpty) return _baoLoi('Không có tin chữ để sao chép.');
        await Clipboard.setData(ClipboardData(text: chu));
        _baoLoi('Đã sao chép.');
      case 'chuyen':
        if (chuyenDuoc.isEmpty) {
          return _baoLoi('Các tin đã chọn không chuyển tiếp được.');
        }
        final dich = await _chonNoiChuyen();
        if (dich == null) return;
        final dem = await _chuyenNhieu(chuyenDuoc, dich.id);
        _baoLoi('Đã chuyển tiếp $dem/${ds.length} tin đến "${dich.ten}".');
      case 'cloud':
        if (chuyenDuoc.isEmpty) {
          return _baoLoi('Các tin đã chọn không lưu được.');
        }
        await _luuVaoCloud(chuyenDuoc);
      case 'an':
        setState(() => _anTin = {..._anTin, ...ds.map((t) => t.id)});
        _luuTinDaAn();
        _baoLoi('Đã xóa ${ds.length} tin trên máy này.');
    }
    xong();
  }

  Widget _thanhChonNhieu() {
    final co = _dangChon!.isNotEmpty;
    Widget nut(String viec, IconData icon, String chu) => Expanded(
      child: InkWell(
        onTap: co ? () => _lamVoiTinChon(viec) : null,
        child: Opacity(
          opacity: co ? 1 : .4,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StudioIcon(icon, color: context.mauChuChinh),
                const SizedBox(height: 4),
                Text(
                  chu,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: context.mauChuChinh),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        nut('chep', Icons.copy_rounded, 'Sao chép'),
        nut('chuyen', Icons.forward, 'Chuyển tiếp'),
        nut('cloud', Icons.cloud_upload_outlined, 'Lưu Cloud'),
        nut('an', Icons.visibility_off_outlined, 'Xóa ở máy'),
      ],
    );
  }

  // ---------------------------------------------- Tương tác với thành viên
  bool _laNguoiThat(ChatMessage tin) =>
      !tin.laTuTroLy && !tin.laTuOa && tin.senderId > 0;

  void _chamNguoiGui(ChatMessage tin) {
    if (!_laNguoiThat(tin)) return;
    ChatGroupMember? tv;
    for (final m in _thanhVienNhom) {
      if (m.customerId == tin.senderId) tv = m;
    }
    moTheNguoi(
      context,
      id: tin.senderId,
      ten: tv?.name ?? tin.senderName,
      anh: tv?.avatarUrl ?? tin.senderAvatar,
      phuDe: tv == null
          ? null
          : tv.dangOnline
          ? '${tv.tenVaiTro} · Đang hoạt động'
          : tv.tenVaiTro,
    );
  }

  void _traLoiRieng(ChatMessage tin) {
    if (!_laNguoiThat(tin)) return;
    var trich = (tin.loai == 'text' ? tin.noiDung ?? '' : '[Tệp đính kèm]')
        .replaceAll('\n', ' ')
        .trim();
    if (trich.length > 80) trich = '${trich.substring(0, 80)}…';
    nhanTin(
      context,
      tin.senderId,
      tin.senderName,
      vanBan: '↪ Về tin trong "$_ten": "$trich"\n',
    );
  }

  Future<void> _xemAiDaXem(ChatMessage tin) async {
    final ds = await ChatService.layAiDaXem(tin.id);
    if (!mounted) return;
    _hienDanhSachNguoiXemThich(
      tieuDe: 'Đã xem',
      danhSach: ds,
      rong: 'Chưa có ai xem tin nhắn này.',
    );
  }

  Future<void> _xemAiDaThich(ChatMessage tin) async {
    final ds = await ChatService.layAiDaThich(tin.id).catchError((_) {
      _baoLoi('Chưa tải được cảm xúc.');
      return <Map<String, dynamic>>[];
    });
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
  void _hienDanhSachNguoiXemThich({
    required String tieuDe,
    required List<Map<String, dynamic>> danhSach,
    required String rong,
    bool hienReaction = false,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tieuDe,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              if (danhSach.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    rong,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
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
                        leading: const CircleAvatar(
                          child: StudioIcon(Icons.person),
                        ),
                        title: Text('${nguoi['name'] ?? ''}'),
                        trailing: hienReaction && loaiReaction != null
                            ? Text(
                                ChatReactions.emojiTheoLoai[loaiReaction] ?? '',
                                style: const TextStyle(fontSize: 20),
                              )
                            : null,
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

  bool get _voiceEnabled => Platform.isAndroid && widget.conversation.laTroLy;

  Future<void> _docCauHoi() async {
    if (!_voiceEnabled || _dangGhiAm || _dangXuLyAm) return;
    _focusNode.unfocus();
    if (_hienEmoji) setState(() => _hienEmoji = false);
    final text = await VoiceQuestion.listen(context);
    if (!mounted || ModalRoute.of(context)?.isCurrent == false || text == null)
      return;
    _datVanBan(VoiceQuestion.append(_tinNhanCtrl.text, text));
  }

  Future<void> _moGuiSticker() async {
    setState(() => _hienEmoji = false);
    FocusScope.of(context).unfocus();
    final encoded = await moChonSticker(context);
    if (encoded != null && mounted) await _guiTinNhan(noiDung: encoded);
  }

  void _tangTocNhanTin(int seconds) {
    final end = DateTime.now().add(Duration(seconds: seconds));
    if (end.isAfter(_nhanhDen)) _nhanhDen = end;
  }

  Future<void> _guiTinNhan({
    String? noiDung,
    String? filePath,
    int? coChu,
    int? giay,
  }) async {
    if (!mounted || _dangTaiBanDau || _loiTaiBanDau) return;
    final nhap = noiDung == null && filePath == null;
    final chu = nhap ? _tinNhanCtrl.text : noiDung;
    if ((chu ?? '').trim().isEmpty && filePath == null) return;
    final traLoi = _dangTraLoi;
    final c = widget.conversation;
    final pending = PendingSend(
      conversationId: c.id,
      afterId: _tinNhan.isEmpty ? 0 : _tinNhan.last.id,
      text: chu,
      replyId: traLoi?.id,
      attachment: filePath == null
          ? null
          : giay == null
          ? 'Tệp đính kèm'
          : 'Ghi âm',
    );
    if (nhap) _tinNhanCtrl.clear();
    setState(() {
      _outbox.pending.add(pending);
      _dangTraLoi = null;
    });
    _cuonXuongCuoi();
    final ai =
        c.laTroLy ||
        c.laHopThuOa ||
        RegExp(r'(^|\s)@chat\b', caseSensitive: false).hasMatch(chu ?? '');
    _tangTocNhanTin(ai ? 60 : 20);
    // Không chờ POST hoàn tất mới tìm xác nhận. Một máy chủ cũ có thể còn
    // đang tạo câu trả lời của @Chat sau khi đã lưu tin gửi đi.
    _henKiemTra(sau: const Duration(milliseconds: 450));

    try {
      final tin = await ChatService.sendMessage(
        conversationId: c.id,
        noiDung: chu,
        filePath: filePath,
        replyToMessageId: traLoi?.id,
        coChu: coChu,
        durationGiay: giay,
        clientMessageId: pending.clientId,
      );
      if (!mounted) return;
      if (tin == null) {
        if (!_outbox.pending.contains(pending)) return;
        // Chỉ khôi phục khi máy chủ từ chối rõ ràng, không ghi đè câu mới.
        if (nhap &&
            chu != null &&
            _tinNhanCtrl.text.isEmpty &&
            _dangTraLoi == null &&
            identical(_outbox.pending.last, pending)) {
          setState(() {
            _outbox.pending.remove(pending);
            _dangTraLoi = traLoi;
          });
          _datVanBan(chu);
          _baoLoi('Tin chưa gửi được. Nội dung đã trở lại ô soạn.');
        } else {
          setState(() => pending.state = SendState.rejected);
        }
        return;
      }
      if (tin.id <= 0 ||
          (tin.conversationId > 0 && tin.conversationId != c.id) ||
          (tin.clientMessageId?.isNotEmpty == true &&
              tin.clientMessageId != pending.clientId)) {
        throw const FormatException('Xác nhận không khớp');
      }
      final added = _timeline.merge([tin]);
      if (_outbox.pending.remove(pending) || added.isNotEmpty) setState(() {});
    } catch (_) {
      // GET có thể xác nhận trước hoặc sau timeout. Không gửi lại, không
      // tự điền tin cũ và không che ô soạn bằng thông báo toàn màn hình.
      if (mounted && _outbox.pending.contains(pending)) {
        setState(() => pending.state = SendState.uncertain);
      }
    } finally {
      if (mounted && _timeline.cursor <= pending.afterId) {
        _henKiemTra(ngay: true);
      }
    }
  }

  Widget _tinDangGui(PendingSend pending) {
    final text = pending.text ?? '';
    final sticker = VkvStickers.parse(text);
    final waiting = pending.state == SendState.sending;
    final label = switch (pending.state) {
      SendState.sending => 'Đang gửi',
      SendState.uncertain => 'Đang kiểm tra xác nhận',
      SendState.rejected => 'Không gửi được',
    };
    return Align(
      key: ValueKey<String>(pending.clientId),
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.fromLTRB(44, 3, 12, 3),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        decoration: BoxDecoration(
          color: waiting ? Appearance.of(context).primary : context.mauNenThe,
          borderRadius: BorderRadius.circular(Appearance.of(context).radius),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (sticker != null)
              VkvSticker(id: sticker.id, size: 76)
            else
              Text(
                pending.attachment ?? Sticker.giaiMa(text)?.chu ?? text,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: waiting ? Colors.white : context.mauChuChinh,
                  fontSize: 15,
                ),
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  waiting ? Icons.schedule : Icons.info_outline_rounded,
                  size: 14,
                  color: waiting ? Colors.white : context.mauChuPhu,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: waiting ? Colors.white : context.mauChuPhu,
                    ),
                  ),
                ),
              ],
            ),
            if (!waiting)
              Wrap(
                children: [
                  if (pending.state == SendState.uncertain)
                    IconButton(
                      tooltip: 'Kiểm tra lại từ máy chủ',
                      onPressed: () => _henKiemTra(ngay: true),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  if (text.isNotEmpty)
                    IconButton(
                      tooltip: 'Sao chép nội dung',
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: text)),
                      icon: const Icon(Icons.copy_rounded),
                    ),
                  IconButton(
                    tooltip: 'Ẩn trạng thái trên máy này',
                    onPressed: () =>
                        setState(() => _outbox.pending.remove(pending)),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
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
    final chenhLech =
        _viTriYbatDau! -
        details.globalPosition.dy; // kéo LÊN = dương = chữ TO hơn
    setState(() => _coChuHienTai = (15 + chenhLech / 4).clamp(10, 40));
  }

  Future<void> _thaNutGui(LongPressEndDetails details) async {
    if (!_dangChinhCoChu) return;
    final coChuGui = _coChuHienTai.round();
    setState(() => _dangChinhCoChu = false);
    _viTriYbatDau = null;
    await _guiTinNhan(coChu: coChuGui == 15 ? null : coChuGui);
  }

  Future<void> _chonAnh(ImageSource nguon) async {
    try {
      final anh = await ImagePicker().pickImage(
        source: nguon,
        imageQuality: 80,
      );
      if (anh == null || !mounted) return;
      final photo = await editChatPhoto(context, File(anh.path));
      if (photo == null || !mounted) return;
      await _guiTinNhan(filePath: photo.path);
    } catch (_) {
      _baoLoi(
        'Không mở được ảnh. Kiểm tra quyền camera hoặc chọn từ thư viện.',
      );
    }
  }

  Future<void> _chonFile() async {
    try {
      final (ds, bo) = await ChonTepService.chonTep(
        duoi: const {
          'pdf',
          'doc',
          'docx',
          'xls',
          'xlsx',
          'ppt',
          'pptx',
          'txt',
          'zip',
        },
      );
      if (bo > 0)
        _baoLoi('Chỉ gửi được tệp PDF, Word, Excel, PowerPoint, TXT, ZIP.');
      if (ds.isNotEmpty && mounted) await _guiTinNhan(filePath: ds.first);
    } catch (_) {
      _baoLoi('Không mở được tệp đã chọn.');
    }
  }

  final _pollBusy = <int>{};

  Future<void> _taiBinhChon(ChatMessage message) async {
    if (!_pollBusy.add(message.id)) return;
    try {
      final current = await ChatService.refreshPoll(message);
      if (!mounted) return;
      if (current == null) throw StateError('Bình chọn chưa sẵn sàng.');
      setState(() => message.poll = current);
    } finally {
      _pollBusy.remove(message.id);
    }
  }

  Future<void> _xuLyBinhChon(ChatMessage message, int optionId) async {
    final poll = message.poll;
    if (poll == null ||
        !poll.ready ||
        poll.daKetThuc ||
        message.daThuHoi ||
        !_pollBusy.add(message.id))
      return;
    try {
      final options = await ChatService.votePoll(optionId);
      if (!mounted) return;
      if (options == null ||
          options.length != poll.options.length ||
          !options
              .map((o) => o.id)
              .toSet()
              .containsAll(poll.options.map((o) => o.id)))
        throw StateError('Thiếu lựa chọn.');
      setState(() => poll.options = options);
      return;
    } catch (_) {
      // API là toggle. Chỉ đọc lại kết quả, không POST lại khi mất kết nối.
    } finally {
      _pollBusy.remove(message.id);
    }
    if (!mounted) return;
    await _taiBinhChon(message);
    _baoLoi('Đã tải lại kết quả. Hãy kiểm tra dấu chọn của bạn.');
  }

  /// Bắt đầu ghi âm tin nhắn thoại - tự xin quyền micro nếu chưa có
  Future<void> _batDauGhiAm() async {
    if (_dangXuLyAm || _dangGhiAm) return;
    _dangXuLyAm = true;
    try {
      if (!await _recorder.hasPermission()) {
        _baoLoi('Cần cấp quyền micro để ghi âm.');
        return;
      }
      final dir = await getTemporaryDirectory();
      if (!mounted) return;
      _duongDanGhiAm =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: _duongDanGhiAm!,
      );
      if (!mounted) return;
      setState(() {
        _dangGhiAm = true;
        _giayGhiAm = 0;
        _hienEmoji = false;
      });
      _timerGhiAm = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _giayGhiAm++);
        if (_giayGhiAm >= 600) _guiGhiAm();
      });
    } catch (_) {
      _baoLoi('Không mở được micro trên thiết bị này.');
    } finally {
      _dangXuLyAm = false;
    }
  }

  Future<void> _huyGhiAm() => _ketThucAm(false);
  Future<void> _guiGhiAm() => _ketThucAm(true);

  Future<void> _ketThucAm(bool gui) async {
    if (_dangXuLyAm || !_dangGhiAm) return;
    _dangXuLyAm = true;
    _timerGhiAm?.cancel();
    final giay = _giayGhiAm;
    try {
      final path = await _recorder.stop();
      if (!mounted) return;
      if (gui && path != null && giay >= 1) {
        await _guiTinNhan(filePath: path, giay: giay);
      } else if (gui) {
        _baoLoi('Ghi âm cần dài ít nhất một giây.');
      }
    } catch (_) {
      _baoLoi('Không lưu được bản ghi âm.');
    } finally {
      final duongDan = _duongDanGhiAm;
      _duongDanGhiAm = null;
      _dangXuLyAm = false;
      if (mounted) setState(() => _dangGhiAm = false);
      if (duongDan != null) {
        try {
          await File(duongDan).delete();
        } on FileSystemException {
          // Hệ điều hành có thể đã xóa tệp tạm.
        }
      }
    }
  }

  Future<void> _chiaSeViTri() async {
    try {
      var quyen = await Geolocator.checkPermission();
      if (quyen == LocationPermission.denied) {
        quyen = await Geolocator.requestPermission();
      }
      if (quyen == LocationPermission.denied ||
          quyen == LocationPermission.deniedForever) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cần cấp quyền vị trí để dùng tính năng này.'),
            ),
          );
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Vui lòng bật định vị (GPS) trên máy.'),
            ),
          );
        return;
      }
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đang lấy vị trí hiện tại...')),
        );
      final viTri = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
      final tin = await ChatService.sendLocation(
        conversationId: widget.conversation.id,
        lat: viTri.latitude,
        lng: viTri.longitude,
      );
      if (!mounted) return;
      if (tin != null) {
        setState(() {
          _timeline.merge([tin]);
        });
        _cuonXuongCuoi();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không gửi được vị trí, thử lại sau.')),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không lấy được vị trí, kiểm tra lại GPS/mạng.'),
          ),
        );
    }
  }

  Future<void> _moDialogTaoBinhChon() async {
    final cid = widget.conversation.id;
    final sender = _userIdHienTai;
    final after = _tinNhan.isEmpty ? 0 : _tinNhan.last.id;
    final message = await showModalBottomSheet<ChatMessage>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      constraints: const BoxConstraints(maxWidth: 580),
      builder: (_) => ChatPollForm(
        submit: (question, options, multi, checkOnly) async {
          if (!checkOnly) {
            try {
              return await ChatService.createPoll(
                conversationId: cid,
                cauHoi: question,
                options: options,
                choPhepChonNhieu: multi,
              );
            } catch (_) {
              /* Có thể đã lưu ở máy chủ. Chỉ đọc để đối chiếu. */
            }
          }
          final fresh = await ChatService.getMessages(
            cid,
            afterId: after,
            limit: 100,
          );
          for (final row in fresh) {
            final poll = row.poll;
            if (row.id > after &&
                row.conversationId == cid &&
                row.laCuaNguoi(sender) &&
                !row.daThuHoi &&
                row.loai == 'poll' &&
                poll != null &&
                poll.cauHoi == question &&
                poll.choPhepChonNhieu == multi &&
                listEquals(
                  poll.options.map((o) => o.noiDung).toList(),
                  options,
                ))
              return row;
          }
          throw StateError('Chưa xác nhận.');
        },
      ),
    );
    if (!mounted) return;
    if (message != null) {
      setState(() => _timeline.merge([message]));
      _cuonXuongCuoi();
    }
    _henKiemTra(ngay: true);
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
                TextField(
                  controller: tieuDeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tiêu đề (VD: Họp giao ban)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: moTaCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả (tùy chọn)',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const StudioIcon(Icons.calendar_today, size: 16),
                        label: Text(
                          ngayChon == null
                              ? 'Chọn ngày'
                              : DateFormat('dd/MM/yyyy').format(ngayChon!),
                        ),
                        onPressed: () async {
                          final chon = await showDatePicker(
                            context: dialogContext,
                            initialDate: DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (chon != null)
                            setDialogState(() => ngayChon = chon);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const StudioIcon(Icons.access_time, size: 16),
                        label: Text(
                          gioChon == null
                              ? 'Chọn giờ'
                              : gioChon!.format(dialogContext),
                        ),
                        onPressed: () async {
                          final chon = await showTimePicker(
                            context: dialogContext,
                            initialTime: TimeOfDay.now(),
                          );
                          if (chon != null)
                            setDialogState(() => gioChon = chon);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                final tieuDe = tieuDeCtrl.text.trim();
                if (tieuDe.isEmpty || ngayChon == null || gioChon == null) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Nhập tiêu đề, chọn ngày và giờ.'),
                    ),
                  );
                  return;
                }
                final thoiGian = DateTime(
                  ngayChon!.year,
                  ngayChon!.month,
                  ngayChon!.day,
                  gioChon!.hour,
                  gioChon!.minute,
                );
                if (thoiGian.isBefore(DateTime.now())) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Thời gian nhắc hẹn phải ở tương lai.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(dialogContext);
                final tin = await ChatService.createReminder(
                  conversationId: widget.conversation.id,
                  tieuDe: tieuDe,
                  moTa: moTaCtrl.text.trim().isEmpty
                      ? null
                      : moTaCtrl.text.trim(),
                  thoiGianNhac: thoiGian,
                ).catchError((_) => null);
                if (tin == null)
                  _baoLoi(
                    'Chưa tạo được nội dung. Kiểm tra trước khi thử lại.',
                  );
                if (tin != null && mounted) {
                  setState(() {
                    _timeline.merge([tin]);
                  });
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
    _focusNode.unfocus();
    setState(() => _hienEmoji = false);
    final tools = <(IconData, String, Color, VoidCallback)>[
      if (_voiceEnabled)
        (
          Icons.graphic_eq_rounded,
          'Gửi ghi âm',
          Appearance.of(context).accent,
          _batDauGhiAm,
        ),
      (
        Icons.image_rounded,
        'Ảnh',
        const Color(0xff1675cb),
        () => _chonAnh(ImageSource.gallery),
      ),
      if (Platform.isAndroid || Platform.isIOS)
        (
          Icons.photo_camera_rounded,
          'Máy ảnh',
          const Color(0xff345174),
          () => _chonAnh(ImageSource.camera),
        ),
      (
        Icons.insert_drive_file_rounded,
        'Tệp',
        const Color(0xff7050c9),
        _chonFile,
      ),
      (
        Icons.emoji_emotions_rounded,
        'Nhãn dán',
        const Color(0xffc46a08),
        _moGuiSticker,
      ),
      (
        Icons.poll_rounded,
        'Bình chọn',
        const Color(0xff078574),
        _moDialogTaoBinhChon,
      ),
      (
        Icons.location_on_rounded,
        'Vị trí',
        Appearance.of(context).accent,
        _chiaSeViTri,
      ),
      (
        Icons.alarm_rounded,
        'Nhắc hẹn',
        const Color(0xff2d69c4),
        _moDialogTaoNhacHen,
      ),
      if (!widget.conversation.laHopThuOa && !widget.conversation.laTroLy)
        (
          Icons.auto_awesome_rounded,
          'Hỏi @Chat',
          mauAiTim,
          () => _datVanBan('${_tinNhanCtrl.text} @Chat '.trimLeft()),
        ),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: GridView.extent(
          maxCrossAxisExtent: 136,
          mainAxisExtent: 100,
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
          children: [
            for (final tool in tools)
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  Navigator.pop(ctx);
                  tool.$4();
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: tool.$3.withValues(alpha: .14),
                      child: StudioIcon(tool.$1, color: tool.$3),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tool.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _moTimKiem() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ChatSearchScreen(conversationId: widget.conversation.id),
      ),
    );
  }

  Future<void> _moThongTin() async {
    final kq = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NhomChatScreen(conversation: widget.conversation),
      ),
    );
    if (!mounted) return;
    // Đã rời, giải tán hoặc ẩn cuộc trò chuyện: quay về danh sách.
    if (kq == 'roi') {
      Navigator.pop(context);
      return;
    }
    _taiNenChat(); // có thể vừa đổi hình nền
    await _taiMayNay();
    if (kq != false) await _lamMoiTieuDe();
    if (mounted && kq == 'ghim') _hienTinDaGhim();
  }

  Future<void> _lamMoiTieuDe() async {
    try {
      for (final c in await ChatService.getConversations()) {
        if (c.id == widget.conversation.id && mounted) {
          setState(() {
            _ten = c.ten;
            _anh = c.anhDaiDien;
          });
        }
      }
    } catch (_) {}
    if (mounted && widget.conversation.loai == 'nhom') {
      await _taiThanhVienNhom();
    }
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
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Tin nhắn đã ghim',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ds.isEmpty
                  ? const Center(
                      child: Text(
                        'Chưa có tin nhắn nào được ghim.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      itemCount: ds.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final tin = ds[i];
                        final thoiGian = DateTime.tryParse(
                          tin['created_at'] ?? '',
                        );
                        return ListTile(
                          leading: StudioIcon(
                            Icons.push_pin,
                            color: Appearance.of(context).accent,
                          ),
                          title: Text(
                            tin['sender_name'] ?? '',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            tin['noi_dung'] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: thoiGian != null
                              ? Text(
                                  DateFormat('dd/MM HH:mm').format(thoiGian),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _moTep() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatMediaScreen(
          conversationId: widget.conversation.id,
          tinNhanVanBanHienCo: _tinNhan,
        ),
      ),
    );
  }

  Widget _menu(bool rong) {
    final items = <(IconData, String, VoidCallback)>[
      if (!rong) ...[
        (Icons.push_pin_outlined, 'Tin đã ghim', _hienTinDaGhim),
        (Icons.perm_media_outlined, 'Ảnh, tệp và liên kết', _moTep),
        (Icons.wallpaper_rounded, 'Đổi nền chat', _moChonNenChat),
      ],
      if (_laNhanVienTrucOa) ...[
        if (!_dangGoiYAi) (Icons.auto_awesome, 'Gợi ý trả lời', _goiYAi),
        (
          Icons.check_circle_outline,
          'Đã xử lý xong',
          () => _hanhDongHopThu('xong'),
        ),
        (Icons.replay, 'Mở lại hội thoại', () => _hanhDongHopThu('mo_lai')),
        (
          Icons.pan_tool_outlined,
          'Tạm dừng AI',
          () => _hanhDongHopThu('tat_ai'),
        ),
        (
          Icons.smart_toy_outlined,
          'Bật lại AI',
          () => _hanhDongHopThu('bat_ai'),
        ),
      ],
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<int>(
      tooltip: 'Tùy chọn cuộc trò chuyện',
      icon: const StudioIcon(Icons.more_horiz_rounded),
      onSelected: (i) => items[i].$3(),
      itemBuilder: (_) => [
        for (int i = 0; i < items.length; i++)
          PopupMenuItem(
            value: i,
            child: Row(
              children: [
                StudioIcon(items[i].$1, color: context.mauChuChinh, size: 22),
                const SizedBox(width: 12),
                Flexible(child: Text(items[i].$2)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _lichSu(BuildContext context) {
    if (_dangTaiBanDau) return const Center(child: CircularProgressIndicator());
    if (_loiTaiBanDau) {
      return Center(
        child: FilledButton.icon(
          onPressed: _khoiTao,
          icon: const StudioIcon(Icons.refresh_rounded),
          label: const Text('Thử tải lại tin nhắn'),
        ),
      );
    }
    final tinHien = _anTin.isEmpty && _mocXoa == 0
        ? _tinNhan
        : _tinNhan
              .where(
                (t) =>
                    !_anTin.contains(t.id) && (t.id <= 0 || t.id > _mocXoa),
              )
              .toList();
    // Đã chạm mốc xoá lịch sử thì không còn gì cũ hơn để tải.
    final conCu =
        _conCu &&
        !(_mocXoa > 0 &&
            _tinNhan.isNotEmpty &&
            _tinNhan.first.id <= _mocXoa);
    if (tinHien.isEmpty && _outbox.pending.isEmpty && !conCu) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: context.mauNenThe,
                child: StudioIcon(
                  Icons.waving_hand_rounded,
                  color: Appearance.of(context).accent,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Gửi lời chào đầu tiên',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.mauChuChinh,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Stack(
      children: [
        ListView.builder(
          controller: _scrollCtrl,
          reverse: true,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.symmetric(vertical: 10),
          itemCount:
              tinHien.length + _outbox.pending.length + (conCu ? 1 : 0),
          findChildIndexCallback: (key) {
            if (key is ValueKey<String>) {
              final i = _outbox.pending.indexWhere(
                (tin) => tin.clientId == key.value,
              );
              return i < 0 ? null : _outbox.pending.length - 1 - i;
            }
            if (key is! ValueKey<int>) return null;
            final i = tinHien.indexWhere((tin) => tin.id == key.value);
            return i < 0
                ? null
                : _outbox.pending.length + tinHien.length - 1 - i;
          },
          itemBuilder: (context, pos) {
            final waiting = _outbox.pending.length;
            if (pos < waiting)
              return _tinDangGui(_outbox.pending[waiting - 1 - pos]);
            final i = tinHien.length + waiting - pos - 1;
            if (i < 0) {
              return Center(
                child: TextButton.icon(
                  onPressed: _dangTaiCu ? null : _taiCu,
                  icon: const StudioIcon(Icons.expand_less_rounded),
                  label: Text(_dangTaiCu ? 'Đang tải…' : 'Xem tin cũ hơn'),
                ),
              );
            }
            final tin = tinHien[i];
            final laCuaMinh = tin.laCuaNguoi(_userIdHienTai);
            final truoc = i > 0 ? tinHien[i - 1] : null;
            final ngayMoi =
                truoc == null ||
                !DateUtils.isSameDay(truoc.createdAt, tin.createdAt);
            final hienThiTen =
                ngayMoi ||
                truoc.senderId != tin.senderId ||
                truoc.senderHeThong != tin.senderHeThong;
            final sau = i + 1 < tinHien.length ? tinHien[i + 1] : null;
            // Cuối cụm (đổi người, đổi ngày hoặc cách quá 5 phút) mới hiện giờ.
            final cuoiCum =
                sau == null ||
                sau.senderId != tin.senderId ||
                sau.senderHeThong != tin.senderHeThong ||
                !DateUtils.isSameDay(sau.createdAt, tin.createdAt) ||
                sau.createdAt.difference(tin.createdAt).inMinutes >= 5;
            final laNhom = widget.conversation.loai == 'nhom';
            final dong = Column(
              children: [
                if (ngayMoi)
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    padding: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: context.mauNenThe.withValues(alpha: .86),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      DateUtils.isSameDay(tin.createdAt, DateTime.now())
                          ? 'Hôm nay'
                          : DateFormat('dd/MM/yyyy').format(tin.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.mauChuPhu,
                      ),
                    ),
                  ),
                MessageBubble(
                  message: tin,
                  laCuaMinh: laCuaMinh,
                  hienThiTen: hienThiTen,
                  hienGio: cuoiCum,
                  hienNutCamXuc: sau == null,
                  onTraLoiRieng: laNhom && _laNguoiThat(tin)
                      ? _traLoiRieng
                      : null,
                  onChamNguoiGui: laNhom && _laNguoiThat(tin)
                      ? _chamNguoiGui
                      : null,
                  onChonNhieu: _batDauChon,
                  onLuuCloud: widget.conversation.laCloud
                      ? null
                      : (t) => _luuVaoCloud([t]),
                  onMoCuocGoi: !_dangGhiAm && !_dangXuLyAm && canCall(widget.conversation)
                      ? (_, mode) =>
                            goiCuoc(context, widget.conversation.id, mode)
                      : null,
                  laQuanTriChat: _laQuanTriChat,
                  onReaction: _xuLyReaction,
                  onRecall: _xuLyThuHoi,
                  onPin: _xuLyGhim,
                  onTraLoi: _batDauTraLoi,
                  onVotePoll: _xuLyBinhChon,
                  onRefreshPoll: _taiBinhChon,
                  onForward: _xuLyChuyenTiep,
                  onXemAiDaXem: _xemAiDaXem,
                  onXemAiDaThich: _xemAiDaThich,
                  onAn: _xoaOPhiaToi,
                  onCapNhatViec: _capNhatViec,
                  onMoBaiOa: _moBaiOa,
                  userIdHienTai: _userIdHienTai,
                  tenHienTai: _tenHienTai,
                ),
              ],
            );
            if (_dangChon == null || tin.id <= 0) {
              return KeyedSubtree(key: ValueKey<int>(tin.id), child: dong);
            }
            final chon = _dangChon!.contains(tin.id);
            return InkWell(
              key: ValueKey<int>(tin.id),
              onTap: () => _doiChon(tin.id),
              child: ColoredBox(
                color: chon
                    ? Appearance.of(context).accent.withValues(alpha: .12)
                    : Colors.transparent,
                child: Row(
                  children: [
                    Checkbox(
                      value: chon,
                      onChanged: (_) => _doiChon(tin.id),
                    ),
                    Expanded(child: IgnorePointer(child: dong)),
                  ],
                ),
              ),
            );
          },
        ),
        if (_hienCuon)
          Positioned(
            bottom: 12,
            right: 14,
            child: FloatingActionButton.small(
              heroTag: null,
              tooltip: 'Đến tin mới nhất',
              onPressed: _cuonXuongCuoi,
              backgroundColor: context.mauNenThe,
              child: StudioIcon(
                Icons.arrow_downward_rounded,
                color: Appearance.of(context).accent,
              ),
            ),
          ),
      ],
    );
  }

  void _chenEmoji(String emoji) {
    final value = _tinNhanCtrl.value;
    final sel = value.selection;
    final start = sel.isValid ? sel.start : value.text.length;
    final end = sel.isValid ? sel.end : start;
    _tinNhanCtrl.value = TextEditingValue(
      text: value.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  Future<void> _openMembers() async {
    if (widget.conversation.loai != 'nhom' || _dangGhiAm || _dangXuLyAm) return;
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => ThanhVienScreen(conversation: widget.conversation)));
    if (mounted) await _lamMoiTieuDe();
  }

  Widget _shortcuts() {
    final actions = <(IconData, String, VoidCallback)>[
      (Icons.image_outlined, 'Chọn ảnh', () => _chonAnh(ImageSource.gallery)),
      (Icons.attach_file_rounded, 'Chọn tệp', _chonFile),
      (Icons.emoji_emotions_outlined, 'Chọn nhãn dán', _moGuiSticker),
      (Icons.poll_outlined, 'Tạo bình chọn', _moDialogTaoBinhChon),
      (Icons.alarm_add_rounded, 'Tạo nhắc hẹn', _moDialogTaoNhacHen),
      if (Platform.isAndroid || Platform.isIOS)
        (Icons.photo_camera_outlined, 'Chụp ảnh', () => _chonAnh(ImageSource.camera)),
    ];
    return SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: [
        for (final (icon, label, onTap) in actions)
          IconButton(tooltip: label, icon: Icon(icon, size: 21),
            color: context.mauChuPhu, onPressed: _dangXuLyAm ? null : onTap),
      ]));
  }

  Widget _toolsPanel() {
    final group = widget.conversation.loai == 'nhom';
    return Material(color: context.mauNenThe, child: SafeArea(top: false, child: SizedBox(width: 272, child:
      ListView(padding: const EdgeInsets.symmetric(vertical: 20,horizontal: 10),children: [
        Center(child: AnhDaiDien(ten: _ten, url: _anhNguoiKia ?? _anh, banKinh: 36,
          bieuTuong: group && (_anh ?? '').isEmpty ? Icons.groups_rounded : null)),
        const SizedBox(height: 10),
        Text(_ten, maxLines: 2,overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18,fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        DongChucNang(icon: Icons.search_rounded,nhan: 'Tìm trong cuộc trò chuyện', onTap: _moTimKiem),
        DongChucNang(icon: Icons.push_pin_outlined,nhan: 'Tin ghim', onTap: _hienTinDaGhim),
        DongChucNang(icon: Icons.perm_media_outlined,nhan: 'Ảnh và tài liệu',onTap: _moTep),
        DongChucNang(icon: Icons.wallpaper_outlined,nhan: 'Hình nền',onTap: _moChonNenChat),
        if (group) ...[
          const Divider(height: 26),
          DongChucNang(icon: Icons.groups_outlined, nhan: 'Thành viên',onTap: _openMembers),
          for (final tv in _thanhVienNhom.take(6))
            ListTile(leading: AnhDaiDien(ten: tv.name,url: tv.avatarUrl,online: tv.dangOnline,banKinh: 17),
              title: Text('${tv.name} · ${tv.tenVaiTro}',overflow: TextOverflow.ellipsis,maxLines: 1),
              subtitle: Text(tv.dangOnline ? 'Đang hoạt động' : 'Xem thông tin'),onTap: '${tv.customerId}' == _userIdHienTai ? null :
                () => moTheNguoi(context,id: tv.customerId,ten: tv.name,anh: tv.avatarUrl,phuDe: tv.tenVaiTro)),
        ],
      ]))));
  }

  @override
  Widget build(BuildContext context) {
    final rong = MediaQuery.sizeOf(context).width >= 720;
    final panel = MediaQuery.sizeOf(context).width >= 960 && _coTrangThongTin &&
        !_dangTaiBanDau && !_loiTaiBanDau && _dangChon == null && !_dangGhiAm && !_dangXuLyAm;
    return PopScope(
      canPop: _dangChon == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) setState(() => _dangChon = null);
      },
      child: Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        foregroundColor: Colors.white,
        backgroundColor: Appearance.of(context).primary,
        titleSpacing: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        toolbarHeight: MediaQuery.textScalerOf(context).scale(16) > 22
            ? 82
            : 62,
        leading: _dangChon == null
            ? null
            : IconButton(
                tooltip: 'Bỏ chọn',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() => _dangChon = null),
              ),
        title: _dangChon != null
            ? Text(
                'Đã chọn ${_dangChon!.length}',
                style: const TextStyle(fontSize: 17, color: Colors.white),
              )
            : InkWell(
          onTap: _coTrangThongTin && !_dangGhiAm && !_dangXuLyAm ? _moThongTin : null,
          child: Row(
            children: [
              if (widget.conversation.laTroLy)
                const AiAvatar(kichThuoc: 38)
              else if (widget.conversation.laHopThuOa && !_laNhanVienTrucOa)
                const OaAvatarChu(kichThuoc: 32)
              else
                AnhDaiDien(
                  ten: _ten,
                  url: widget.conversation.loai == 'ca_nhan'
                      ? _anhNguoiKia ?? _anh
                      : _anh,
                  banKinh: 18,
                  bieuTuong: widget.conversation.laCloud
                      ? Icons.cloud_rounded
                      : widget.conversation.loai == 'nhom' &&
                            (_anh ?? '').isEmpty
                      ? Icons.groups
                      : null,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _ten,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 16,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_soLanLoi > 0)
                      const Text(
                        'Đang kết nối lại…',
                        maxLines: 1,
                        style: TextStyle(fontSize: 12, color: Colors.white),
                      )
                    else if (_dangGoNguoiKhac.isNotEmpty)
                      Text(
                        '${_dangGoNguoiKhac.join(", ")} ${_dangGoNguoiKhac.any((t) => t.contains('@Chat') || t.contains('Trợ lý')) ? 'đang soạn câu trả lời...' : 'đang nhập...'}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.white70,
                        ),
                        overflow: TextOverflow.ellipsis,
                      )
                    else if (widget.conversation.laTroLy)
                      const Text(
                        'Trợ lý AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: Colors.white70),
                      )
                    else if (widget.conversation.laHopThuOa)
                      Text(
                        _laNhanVienTrucOa
                            ? 'Đang trực OA'
                            : 'Tài khoản chính thức',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.white70,
                        ),
                      )
                    else if (widget.conversation.loai != 'nhom' &&
                        _nguoiKiaDangOnline)
                      const Text(
                        'Đang hoạt động',maxLines: 1,overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: Colors.white70),
                      )
                    else if (widget.conversation.loai == 'nhom')
                      Text(
                        '${_thanhVienNhom.isEmpty ? widget.conversation.soThanhVien : _thanhVienNhom.length} thành viên',
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.white70,
                        ),
                      )
                    else if (widget.conversation.laCloud)
                      const Text(
                        'Chỉ mình bạn thấy',
                        maxLines: 1,
                        style: TextStyle(fontSize: 11.5, color: Colors.white70),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: _dangChon != null ? const [] : [
          if (rong && !_coTrangThongTin) ...[
            IconButton(
              icon: const StudioIcon(Icons.push_pin_outlined),
              tooltip: 'Tin đã ghim',
              onPressed: _hienTinDaGhim,
            ),
            IconButton(
              icon: const StudioIcon(Icons.perm_media_outlined),
              tooltip: 'Ảnh, tệp và liên kết',
              onPressed: _moTep,
            ),
            IconButton(
              icon: const StudioIcon(Icons.wallpaper_rounded),
              tooltip: 'Đổi nền chat',
              onPressed: _moChonNenChat,
            ),
          ],
          if (_voiceEnabled && !_dangTaiBanDau && !_loiTaiBanDau)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _tinNhanCtrl,
              builder: (context, value, _) => value.text.trim().isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Đọc thêm câu hỏi bằng tiếng Việt',
                      icon: const Icon(Icons.record_voice_over_rounded),
                      onPressed: _dangGhiAm ? null : _docCauHoi,
                    ),
            ),
          if (!_dangTaiBanDau && !_loiTaiBanDau)
            NutGoiTieuDe(
              conversation: widget.conversation,
              memberCount: _thanhVienNhom.isEmpty ? null : _thanhVienNhom.length,
              request: ChatService.callRequest,
              dangGhiAm: () => _dangGhiAm || _dangXuLyAm,
            ),
          if (widget.conversation.loai == 'nhom' && _coTrangThongTin && MediaQuery.sizeOf(context).width >= 388)
            IconButton(tooltip: 'Mở thành viên nhóm',onPressed: _dangGhiAm || _dangXuLyAm ? null : _openMembers,
              icon: const Icon(Icons.group_outlined)),
          if (_coTrangThongTin)
            IconButton(
              icon: const Icon(Icons.info_outline_rounded),
              tooltip: 'Thông tin cuộc trò chuyện',
              onPressed: _dangGhiAm || _dangXuLyAm ? null : _moThongTin,
            )
          else ...[
            IconButton(
              icon: const StudioIcon(Icons.search_rounded),
              tooltip: 'Tìm tin nhắn',
              onPressed: _moTimKiem,
            ),
            _menu(rong),
          ],
        ],
      ),
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
        Expanded(child: Stack(
        fit: StackFit.expand,
        children: [
          ChatWallpaper(
            background:
                _nenChat ??
                ChatBackground.tuId(Appearance.of(context).wallpaperId),
          ),
          SafeArea(
            top: false,
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: LayoutBuilder(
                  builder: (context, size) {
                    final compact = size.maxHeight < 350;
                    final hideCalls = size.maxHeight < 230;
                    final showCalls =
                        !_dangTaiBanDau &&
                        !_loiTaiBanDau &&
                        canCall(widget.conversation);
                    final composerSpace =
                        (size.maxHeight - (showCalls && !hideCalls ? 64 : 0))
                            .clamp(0.0, size.maxHeight)
                            .toDouble();
                    return Column(
                      children: [
                        if (showCalls)
                          ChatCalls(
                            key: ValueKey(widget.conversation.id),
                            conversation: widget.conversation,
                            compact: hideCalls,
                            recording: _dangGhiAm || _dangXuLyAm,
                            request: ChatService.callRequest,
                          ),
                        Expanded(child: _lichSu(context)),
                        Material(
                          color: context.mauNenThe,
                          elevation: 3,
                          child: SafeArea(
                            top: false,
                            left: false,
                            right: false,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: composerSpace * .80,
                              ),
                              child: SingleChildScrollView(
                                reverse: true,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_dangTraLoi != null &&
                                        _dangChon == null)
                                      _khungDangTraLoi(),
                                    if (!compact &&
                                        !_hienEmoji &&
                                        _dangChon == null)
                                      ValueListenableBuilder<TextEditingValue>(
                                        valueListenable: _tinNhanCtrl,
                                        builder: (_, __, ___) => _thanhGoiYAi(),
                                      ),
                                    if (!compact && !_hienEmoji && _dangChon == null && !_dangGhiAm &&
                                        !_loiTaiBanDau && !_dangTaiBanDau && !widget.conversation.laTroLy &&
                                        !widget.conversation.laHopThuOa && size.maxHeight > 426)
                                      _shortcuts(),
                                    if (_dangChon != null)
                                      _thanhChonNhieu()
                                    else if (_dangGhiAm)
                                      _thanhDangGhiAm()
                                    else if (!_loiTaiBanDau && !_dangTaiBanDau)
                                      ChatComposer(
                                        controller: _tinNhanCtrl,
                                        focus: _focusNode,
                                        busy: false,
                                        emoji: _hienEmoji,
                                        compact: compact,
                                        hint: _goiYNhap,
                                        onChanged: _baoDangGo,
                                        onSend: () => _guiTinNhan(),
                                        onMic: _batDauGhiAm,
                                        onDictate: _voiceEnabled
                                            ? _docCauHoi
                                            : null,
                                        onHold: _batDauGiuNutGui,
                                        onDrag: _keoNutGui,
                                        onRelease: _thaNutGui,
                                        onCancel: () {
                                          if (_dangChinhCoChu)
                                            setState(
                                              () => _dangChinhCoChu = false,
                                            );
                                        },
                                        onAdd: _hienMenuDinhKem,
                                        onTap: () {
                                          if (_hienEmoji)
                                            setState(() => _hienEmoji = false);
                                        },
                                        onEmoji: () {
                                          setState(
                                            () => _hienEmoji = !_hienEmoji,
                                          );
                                          if (_hienEmoji) {
                                            _focusNode.unfocus();
                                          } else {
                                            _focusNode.requestFocus();
                                          }
                                        },
                                      ),
                                    if (_hienEmoji)
                                      TextButton.icon(
                                        onPressed: _moGuiSticker,
                                        icon: const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('100 nhãn dán động'),
                                      ),
                                    if (_hienEmoji)
                                      SizedBox(
                                        height: 260,
                                        child: EmojiPicker(
                                          onEmojiSelected: (_, emoji) =>
                                              _chenEmoji(emoji.emoji),
                                          config: const Config(
                                            emojiViewConfig: EmojiViewConfig(
                                              columns: 8,
                                              emojiSizeMax: 28,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          if (_dangChinhCoChu)
            IgnorePointer(
              child: Center(
                child: Card(
                  color: Appearance.of(context).colors.first,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '${_coChuHienTai.round()} · ${_tinNhanCtrl.text}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: _coChuHienTai,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      )),
      if (panel) ...[const VerticalDivider(width: 1), _toolsPanel()],
      ]),
      ),
    );
  }

  // ------------------------------------------------------------------ v3: Trợ lý @Chat, OA, Việc
  /// Nhân viên đang trực hộp thư OA (mở từ Hộp thư OA – không phải khách tự nhắn)
  bool get _laNhanVienTrucOa =>
      widget.conversation.laHopThuOa &&
      _laQuanTriChat &&
      widget.conversation.khachId != null &&
      '${widget.conversation.khachId}' != _userIdHienTai;

  String get _goiYNhap {
    final c = widget.conversation;
    if (c.laTroLy) return 'Hỏi @Chat';
    if (_laNhanVienTrucOa) return 'Trả lời qua OA';
    if (c.laHopThuOa) return 'Nhắn tới OA';
    return 'Tin nhắn';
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

  /// Danh sách chọn người để nhắc tên (kiểu Zalo): @Chat trên cùng, sau đó
  /// là thành viên có ảnh đại diện; lọc theo chữ đang gõ sau dấu "@".
  Widget _danhSachNhacTen(String t, String dangGo) {
    final khoa = chatSearchKey(dangGo);
    final truoc = t.substring(0, t.length - dangGo.length - 1);
    final daGoiChat = RegExp(
      r'(^|\s)@chat\s',
      caseSensitive: false,
    ).hasMatch(t);
    final coChat = !daGoiChat && 'chat'.startsWith(khoa);
    final nguoi = [
      for (final m in _thanhVienNhom)
        if ('${m.customerId}' != _userIdHienTai &&
            (khoa.isEmpty || chatSearchKey(m.name).contains(khoa)))
          m,
    ];
    if (!coChat && nguoi.isEmpty) return const SizedBox.shrink();
    return Material(
      color: context.mauNenThe,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (MediaQuery.sizeOf(context).height * .28).clamp(
            112.0,
            220.0,
          ),
        ),
        child: ListView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: nguoi.length + (coChat ? 1 : 0),
          itemBuilder: (_, i) {
            if (coChat && i == 0) {
              return ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: Appearance.of(context).primary,
                  child: const Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                title: const Text(
                  '@Chat – nhờ Trợ lý AI',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                onTap: () => _datVanBan('$truoc@Chat '),
              );
            }
            final m = nguoi[i - (coChat ? 1 : 0)];
            return ListTile(
              dense: true,
              leading: AnhDaiDien(ten: m.name, url: m.avatarUrl, banKinh: 16),
              title: Text(
                m.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => _datVanBan('$truoc@${m.name} '),
            );
          },
        ),
      ),
    );
  }

  /// Thanh gợi ý phía trên ô soạn: gõ "@" -> gợi ý @Chat; sau "@Chat " -> chip câu lệnh; hộp Trợ lý trống -> câu hỏi mẫu
  Widget _thanhGoiYAi() {
    if (_dangGhiAm || widget.conversation.laHopThuOa)
      return const SizedBox.shrink();
    final t = _tinNhanCtrl.text;
    final List<Widget> chips = [];
    final nhac = widget.conversation.loai == 'nhom'
        ? RegExp(r'(^|\s)@([^\s@]*)$').firstMatch(t)
        : null;
    if (nhac != null) {
      // Gõ "@" trong nhóm: hiện danh sách dọc, @Chat đứng đầu.
      return _danhSachNhacTen(t, nhac.group(2)!);
    } else if (widget.conversation.laTroLy) {
      if (t.trim().isNotEmpty || _outbox.waiting || _tinNhan.length > 3)
        return const SizedBox.shrink();
      for (final g in _goiYTroLy) {
        chips.add(
          _chipAi(g, Icons.auto_awesome, () => _guiTinNhan(noiDung: g)),
        );
      }
    } else if (t.trim().isEmpty) {
      // Ô soạn trống: nút @Chat nổi bật luôn ở ngay trên bàn phím.
      chips.add(_nutGoiTroLy());
      for (final l in _lenhAi) {
        if (l[0].endsWith('@')) continue;
        chips.add(_chipAi(l[1], Icons.bolt, () => _datVanBan('@Chat ${l[0]}')));
      }
    } else if (RegExp(r'(^|\s)@[cC]?[hH]?[aA]?[tT]?$').hasMatch(t) &&
        !RegExp(r'(^|\s)@chat\s', caseSensitive: false).hasMatch(t)) {
      chips.add(
        _chipAi('@Chat – nhờ Trợ lý AI', Icons.auto_awesome, () {
          final moi = t.replaceFirst(
            RegExp(r'@[cC]?[hH]?[aA]?[tT]?$'),
            '@Chat ',
          );
          _datVanBan(moi);
        }),
      );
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

  Widget _nutGoiTroLy() => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      label: 'Gọi trợ lý @Chat',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [mauAiTim, Color(0xFFDB2777)]),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('goi-tro-ly'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => _datVanBan('@Chat '),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    '@Chat',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _chipAi(String chu, IconData icon, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: mauAiTim.withValues(alpha: .35)),
          color: mauAiTim.withValues(alpha: .06),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StudioIcon(icon, size: 14, color: mauAiTim),
            const SizedBox(width: 5),
            Text(
              chu,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.mauChuChinh,
              ),
            ),
          ],
        ),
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

  Future<void> _capNhatViec(
    ChatMessage tin,
    int viecId,
    String trangThai,
  ) async {
    try {
      await ChatService.capNhatViec(viecId, trangThai);
      if (!mounted) return;
      setState(() => tin.meta?['trang_thai'] = trangThai);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trangThai == 'xong' ? 'Đã đánh dấu hoàn thành' : 'Đã cập nhật việc',
          ),
        ),
      );
      _kiemTraTinMoi();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
        );
    }
  }

  void _moBaiOa(int newsId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OaBaiScreen(newsId: newsId)),
    );
  }

  Future<void> _goiYAi() async {
    setState(() => _dangGoiYAi = true);
    try {
      final g = await ChatService.goiYTraLoi(widget.conversation.id);
      if (!mounted) return;
      _datVanBan(g);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('AI đã soạn gợi ý – kiểm tra trước khi gửi'),
        ),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
        );
    } finally {
      if (mounted) setState(() => _dangGoiYAi = false);
    }
  }

  Future<void> _hanhDongHopThu(String hd) async {
    try {
      await ChatService.hanhDongHopThu(widget.conversation.id, hd);
      if (!mounted) return;
      const tb = {
        'xong': 'Đã đánh dấu xử lý xong',
        'mo_lai': 'Đã mở lại hội thoại',
        'tat_ai': 'Đã tạm dừng AI ở hội thoại này',
        'bat_ai': 'AI tự trả lời đã bật lại',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tb[hd] ?? 'Đã cập nhật')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
        );
    }
  }

  /// Thanh hiển thị khi đang ghi âm - thay thế thanh soạn tin bình thường
  Widget _thanhDangGhiAm() {
    final phut = _giayGhiAm ~/ 60;
    final giay = _giayGhiAm % 60;
    return Row(
      children: [
        IconButton(
          icon: const StudioIcon(Icons.delete_outline, color: Colors.grey),
          onPressed: _huyGhiAm,
        ),
        const SizedBox(width: 4),
        const StudioIcon(
          Icons.fiber_manual_record,
          color: Colors.red,
          size: 14,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Đang ghi âm... $phut:${giay.toString().padLeft(2, '0')}',
            style: TextStyle(color: context.mauChuPhu),
          ),
        ),
        _dangXuLyAm
            ? const Padding(
                padding: EdgeInsets.all(10),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              )
            : IconButton(
                icon: CircleAvatar(
                  backgroundColor: Appearance.of(context).primary,
                  child: const StudioIcon(
                    Icons.send,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                onPressed: _guiGhiAm,
              ),
      ],
    );
  }

  /// Khung nhỏ hiện phía trên ô soạn tin khi đang trả lời trích dẫn 1 tin cụ thể
  Widget _khungDangTraLoi() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: context.mauNenO,
        border: Border(top: BorderSide(color: context.mauVien)),
      ),
      child: Row(
        children: [
          Container(width: 3, height: 32, color: Appearance.of(context).accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Trả lời ${_dangTraLoi!.senderName}',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: Appearance.of(context).accent,
                  ),
                ),
                Text(
                  _dangTraLoi!.loai == 'image'
                      ? '[Hình ảnh]'
                      : (_dangTraLoi!.loai == 'file'
                            ? '[Tệp đính kèm]'
                            : (VkvStickers.parse(
                                    _dangTraLoi!.noiDung ?? '',
                                  )?.label ??
                                  _dangTraLoi!.noiDung ??
                                  '')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: context.mauChuPhu),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const StudioIcon(Icons.close, size: 18),
            onPressed: () => setState(() => _dangTraLoi = null),
          ),
        ],
      ),
    );
  }
}
