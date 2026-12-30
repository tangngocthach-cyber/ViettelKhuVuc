import 'studio_icon.dart';
import 'chat_poll_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:open_filex/open_filex.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';
import '../appearance.dart';
import 'anh_dai_dien.dart';
import 'dart:io';
import '../models/chat_models.dart';
import '../models/sticker.dart';
import 'vkv_stickers.dart';
import '../theme.dart';
import '../utils/an_toan.dart';
import 'chat_ai_ui.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool laCuaMinh;
  final bool
  hienThiTen; // chỉ hiện tên người gửi ở tin đầu tiên của 1 cụm (nhóm chat)
  final bool daXem; // tin nhắn cuối cùng của mình đã được người khác đọc chưa
  final bool laQuanTriChat; // được phép xóa tin của BẤT KỲ AI (xóa đơn phương)
  final Future<void> Function(ChatMessage, String loaiReaction)? onReaction;
  final Future<void> Function(ChatMessage)? onRecall;
  final Future<void> Function(ChatMessage)? onPin;
  final void Function(ChatMessage)? onTraLoi;
  final Future<void> Function(ChatMessage, int optionId)? onVotePoll;
  final Future<void> Function(ChatMessage)? onRefreshPoll;
  final void Function(ChatMessage)? onForward;
  final void Function(ChatMessage)? onXemAiDaXem;
  final void Function(ChatMessage)? onXemAiDaThich;
  /// Xóa tin khỏi máy này (không ảnh hưởng người khác).
  final void Function(ChatMessage)? onAn;
  /// Nhóm: trả lời riêng người gửi. Chọn nhiều tin. Lưu vào Cloud của tôi.
  final void Function(ChatMessage)? onTraLoiRieng, onChonNhieu, onLuuCloud;
  /// Bấm vào ảnh đại diện người gửi.
  final void Function(ChatMessage)? onChamNguoiGui;
  /// Tham gia / gọi lại từ thẻ cuộc gọi ('join' | 'audio' | 'video' | 'lobby').
  final void Function(ChatMessage, String mode)? onMoCuocGoi;
  /// Nút bày tỏ cảm xúc cạnh giờ: màn chat chỉ bật ở tin mới nhất.
  final bool hienNutCamXuc;
  /// Giờ và dấu đã xem: màn chat chỉ bật ở tin cuối mỗi cụm.
  final bool hienGio;
  // v3: thẻ Việc (đổi trạng thái), thẻ bài OA (mở trình đọc), người dùng hiện tại
  final Future<void> Function(ChatMessage, int viecId, String trangThai)?
  onCapNhatViec;
  final void Function(int newsId)? onMoBaiOa;
  final String? userIdHienTai;
  final String? tenHienTai;

  const MessageBubble({
    super.key,
    required this.message,
    required this.laCuaMinh,
    this.hienThiTen = false,
    this.daXem = false,
    this.laQuanTriChat = false,
    this.onReaction,
    this.onRecall,
    this.onPin,
    this.onTraLoi,
    this.onVotePoll,
    this.onRefreshPoll,
    this.onForward,
    this.onXemAiDaXem,
    this.onXemAiDaThich,
    this.onAn,
    this.onTraLoiRieng,
    this.onChonNhieu,
    this.onLuuCloud,
    this.onChamNguoiGui,
    this.onMoCuocGoi,
    this.hienNutCamXuc = true,
    this.hienGio = true,
    this.onCapNhatViec,
    this.onMoBaiOa,
    this.userIdHienTai,
    this.tenHienTai,
  });

  bool get _canReact =>
      onReaction != null && !message.daThuHoi && message.id > 0;
  void _heart() {
    if (_canReact && message.reactionCuaToi != 'yeu')
      onReaction!(message, 'yeu');
  }

  Widget _reactionButton() => Builder(
    builder: (anchor) {
      final selected = ChatReactions.emojiTheoLoai[message.reactionCuaToi];
      return IconButton(
        key: ValueKey('react-${message.id}'),
        tooltip: selected == null ? 'Bày tỏ cảm xúc' : 'Đổi hoặc gỡ cảm xúc',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 36, height: 34),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: () => _hienThanhReactionNhanh(anchor),
        icon: selected == null
            ? Icon(
                Icons.add_reaction_outlined,
                color: anchor.mauChuPhu,
                size: 19,
              )
            : Text(
                selected,
                style: const TextStyle(fontSize: 17),
                textScaler: TextScaler.noScaling,
              ),
      );
    },
  );
  Future<void> _hienThanhReactionNhanh(BuildContext context) async {
    if (!_canReact) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final selected = message.reactionCuaToi;
    const labels = {
      'thich': 'Thích',
      'yeu': 'Yêu thích',
      'haha': 'Haha',
      'wow': 'Bất ngờ',
      'buon': 'Buồn',
    };
    final choice = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Đóng cảm xúc',
      barrierColor: Colors.black12,
      transitionDuration: const Duration(milliseconds: 135),
      pageBuilder: (overlay, _, __) {
        final mq = MediaQuery.of(overlay);
        final inset = mq.padding;
        final w = (mq.size.width - inset.horizontal - 16)
            .clamp(1.0, 300.0)
            .toDouble();
        final x = (rect.center.dx - w / 2)
            .clamp(
              inset.left + 8,
              (mq.size.width - inset.right - w - 8).clamp(
                inset.left + 8,
                double.infinity,
              ),
            )
            .toDouble();
        final minY = inset.top + 6;
        final maxY = (mq.size.height - inset.bottom - mq.viewInsets.bottom - 62)
            .clamp(minY, double.infinity)
            .toDouble();
        final y = (rect.top - 62 >= minY ? rect.top - 62 : rect.bottom + 6)
            .clamp(minY, maxY)
            .toDouble();
        final palette = Theme.of(overlay).colorScheme;
        return Stack(
          children: [
            Positioned(
              top: y,
              left: x,
              width: w,
              child: Material(
                elevation: 12,
                color: palette.surface,
                shape: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  child: Row(
                    children: [
                      for (final e in ChatReactions.emojiTheoLoai.entries)
                        Expanded(
                          child: Semantics(
                            selected: selected == e.key,
                            child: Tooltip(
                              message: selected == e.key
                                  ? 'Gỡ ${labels[e.key]}'
                                  : labels[e.key]!,
                              child: Material(
                                color: selected == e.key
                                    ? palette.primary.withValues(alpha: .14)
                                    : Colors.transparent,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  key: ValueKey('reaction-${e.key}'),
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.pop(overlay, e.key),
                                  child: SizedBox(
                                    height: 44,
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          e.value,
                                          textScaler: TextScaler.noScaling,
                                          style: const TextStyle(fontSize: 26),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: IconButton(
                          key: const ValueKey('reaction-remove'),
                          tooltip: selected == null ? 'Đóng' : 'Gỡ cảm xúc',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            height: 44,
                          ),
                          onPressed: () => Navigator.pop(overlay, selected),
                          icon: Icon(
                            selected == null
                                ? Icons.close_rounded
                                : Icons.remove_circle_outline_rounded,
                            size: 21,
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    if (choice != null && context.mounted && _canReact)
      await onReaction!(message, choice);
  }

  void _hienMenuHanhDong(BuildContext context) {
    final coTheXoa = laCuaMinh || laQuanTriChat;
    final manHinh = context;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (_canReact)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final e in ChatReactions.emojiTheoLoai.entries)
                      Semantics(
                        button: true,
                        label: 'Bày tỏ cảm xúc ${e.value}',
                        child: InkResponse(
                          key: ValueKey('menu-reaction-${e.key}'),
                          radius: 28,
                          onTap: () {
                            Navigator.pop(context);
                            onReaction!(message, e.key);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: message.reactionCuaToi == e.key
                                  ? Appearance.of(context)
                                      .accent
                                      .withValues(alpha: .18)
                                  : null,
                            ),
                            child: Text(e.value, style: const TextStyle(fontSize: 28)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ListTile(
              leading: StudioIcon(
                Icons.reply,
                color: Appearance.of(context).accent,
              ),
              title: const Text('Trả lời'),
              onTap: () {
                Navigator.pop(context);
                onTraLoi?.call(message);
              },
            ),
            if (onForward != null && _chuyenDuoc)
              ListTile(
                leading: StudioIcon(
                  Icons.forward,
                  color: Appearance.of(context).accent,
                ),
                title: const Text('Chuyển tiếp'),
                onTap: () {
                  Navigator.pop(context);
                  onForward!(message);
                },
              ),
            if (onTraLoiRieng != null && !laCuaMinh)
              ListTile(
                leading: StudioIcon(
                  Icons.reply_all_rounded,
                  color: Appearance.of(context).accent,
                ),
                title: const Text('Trả lời riêng'),
                onTap: () {
                  Navigator.pop(context);
                  onTraLoiRieng!(message);
                },
              ),
            if (_coChu)
              ListTile(
                leading: StudioIcon(
                  Icons.copy_rounded,
                  color: Appearance.of(context).accent,
                ),
                title: const Text('Sao chép tin nhắn'),
                onTap: () async {
                  Navigator.pop(context);
                  await Clipboard.setData(
                    ClipboardData(text: message.noiDung!),
                  );
                  if (context.mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã sao chép tin nhắn.')),
                    );
                },
              ),
            if (onAn != null && message.id > 0)
              ListTile(
                leading: StudioIcon(
                  Icons.visibility_off_outlined,
                  color: Appearance.of(context).accent,
                ),
                title: const Text('Xóa ở phía tôi'),
                onTap: () {
                  Navigator.pop(context);
                  onAn!(message);
                },
              ),
            if (coTheXoa && !message.daThuHoi)
              ListTile(
                leading: const StudioIcon(
                  Icons.delete_outline,
                  color: Colors.red,
                ),
                title: Text(
                  laCuaMinh
                      ? 'Thu hồi tin nhắn'
                      : 'Xóa tin nhắn này (Quản trị)',
                ),
                onTap: () async {
                  Navigator.pop(context);
                  final xacNhan = await showDialog<bool>(
                    context: context,
                    builder: (dialog) => AlertDialog(
                      title: const Text('Xác nhận'),
                      content: Text(
                        laCuaMinh
                            ? 'Thu hồi tin nhắn này? Mọi người sẽ không xem được nội dung nữa.'
                            : 'Xóa tin nhắn này của người khác? Đây là quyền Quản trị Chat.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, false),
                          child: const Text('Hủy'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: const Text(
                            'Xác nhận',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (xacNhan == true) onRecall?.call(message);
                },
              ),
            ListTile(
              leading: StudioIcon(
                Icons.more_horiz_rounded,
                color: Appearance.of(context).accent,
              ),
              title: const Text('Thêm…'),
              onTap: () {
                Navigator.pop(context);
                _hienMenuThem(manHinh);
              },
            ),
          ],
        ),
      ),
    );
  }

  bool get _coChu =>
      message.loai == 'text' &&
      !message.daThuHoi &&
      (message.noiDung?.trim().isNotEmpty ?? false);

  bool get _chuyenDuoc =>
      !message.daThuHoi && message.loai != 'voice' && message.loai != 'poll';

  /// Các thao tác ít dùng hơn.
  void _hienMenuThem(BuildContext context) {
    final accent = Appearance.of(context).accent;
    showModalBottomSheet(
      context: context,
      builder: (sheet) {
        ListTile dong(IconData icon, String chu, VoidCallback lam) => ListTile(
          leading: StudioIcon(icon, color: accent),
          title: Text(chu),
          onTap: () {
            Navigator.pop(sheet);
            lam();
          },
        );
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              if (onChonNhieu != null && message.id > 0)
                dong(
                  Icons.checklist_rounded,
                  'Chọn nhiều',
                  () => onChonNhieu!(message),
                ),
              if (onPin != null)
                dong(
                  message.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  message.isPinned ? 'Bỏ ghim' : 'Ghim tin nhắn',
                  () => onPin!(message),
                ),
              if (onLuuCloud != null && _chuyenDuoc && message.id > 0)
                dong(
                  Icons.cloud_upload_outlined,
                  'Lưu vào Cloud của tôi',
                  () => onLuuCloud!(message),
                ),
              // "Ai đã xem" chỉ có ý nghĩa với tin của chính mình.
              if (laCuaMinh && !message.daThuHoi && onXemAiDaXem != null)
                dong(
                  Icons.visibility_outlined,
                  'Xem ai đã xem',
                  () => onXemAiDaXem!(message),
                ),
              if (message.tongSoReaction > 0 && onXemAiDaThich != null)
                dong(
                  Icons.favorite_border,
                  'Xem ai đã bày tỏ cảm xúc',
                  () => onXemAiDaThich!(message),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // ---- v3: dòng hệ thống "đã hoàn thành việc…" (không phải bong bóng)
    if (message.theMeta == 'viec_cap_nhat' && !message.daThuHoi) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const StudioIcon(
                  Icons.check_circle,
                  size: 14,
                  color: Color(0xFF059669),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    message.noiDung ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF059669),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    // ---- Tin nhắn STICKER - hiện dạng thẻ emoji lớn, KHÔNG có bong bóng nền
    // như tin nhắn chữ thông thường (giống cách sticker hiển thị trong Zalo).
    final mia = message.loai == 'text' && !message.daThuHoi
        ? VkvStickers.parse(message.noiDung ?? '')
        : null;
    final sticker = message.loai == 'text' && !message.daThuHoi
        ? Sticker.giaiMa(message.noiDung)
        : null;
    if (sticker != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          crossAxisAlignment: laCuaMinh
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (hienThiTen && !laCuaMinh)
              Padding(
                padding: const EdgeInsets.only(left: 12, bottom: 2),
                child: Text(
                  message.senderName,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            GestureDetector(
              onLongPress: () => _hienMenuHanhDong(context),
              onDoubleTap: _canReact ? _heart : null,
              child: Column(
                crossAxisAlignment: laCuaMinh
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Text(sticker.emoji, style: const TextStyle(fontSize: 72)),
                  Text(
                    sticker.chu,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (_canReact)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.tongSoReaction > 0)
                    Text('${message.tongSoReaction}'),
                  if (hienNutCamXuc) _reactionButton(),
                ],
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Column(
        crossAxisAlignment: laCuaMinh
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (hienThiTen && !laCuaMinh)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 3),
              child: _nhanNguoiGui(context),
            ),
          if (laCuaMinh && message.theMeta == 'nv_oa' && hienThiTen)
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 3),
              child: Text(
                'Bạn · trả lời dưới tên ${message.senderName}',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (message.isPinned)
            Padding(
              padding: EdgeInsets.only(left: laCuaMinh ? 0 : 34, bottom: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  StudioIcon(Icons.push_pin, size: 11, color: Colors.grey),
                  SizedBox(width: 3),
                  Text(
                    'Đã ghim',
                    style: TextStyle(fontSize: 10.5, color: Colors.grey),
                  ),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: laCuaMinh
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!laCuaMinh) ...[
                _anhNguoiGui(context),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: GestureDetector(
                  onLongPress: message.daThuHoi
                      ? null
                      : () => _hienMenuHanhDong(context),
                  onDoubleTap:
                      _canReact &&
                          message.loai == 'text' &&
                          message.theMeta == null &&
                          !message.laTuTroLy
                      ? _heart
                      : null,
                  onSecondaryTap: message.daThuHoi
                      ? null
                      : () => _hienMenuHanhDong(context),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        crossAxisAlignment: laCuaMinh
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          if (message.replyTo != null) _khungTrichDan(context),
                          if (mia != null)
                            Column(
                              children: [
                                VkvSticker(id: mia.id, size: 116),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.mauNenThe.withValues(
                                      alpha: .94,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    mia.label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.mauChuChinh,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            _noiDungBongBong(context),
                        ],
                      ),
                      if (message.tongSoReaction > 0) _huyHieuReaction(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (hienGio ||
              message.tongSoReaction > 0 ||
              (hienNutCamXuc && _canReact))
          Padding(
            padding: EdgeInsets.only(
              top: message.tongSoReaction > 0 ? 14 : 3,
              left: laCuaMinh ? 0 : 34,
              right: laCuaMinh ? 4 : 0,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hienGio)
                  Text(
                    DateFormat('HH:mm').format(message.createdAt),
                    style: TextStyle(fontSize: 11, color: context.mauChuPhu),
                  ),
                if (hienNutCamXuc && _canReact) _reactionButton(),
                if (hienGio && laCuaMinh) ...[
                  const SizedBox(width: 4),
                  StudioIcon(
                    daXem ? Icons.done_all : Icons.done,
                    size: 13,
                    color: daXem ? Appearance.of(context).accent : Colors.grey,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _anhNguoiGui(BuildContext context) {
    if (message.laTuTroLy) return const AiAvatar(kichThuoc: 28);
    if (message.laTuOa) return const OaAvatarChu(kichThuoc: 28, hienTich: false);
    final anh = AnhDaiDien(
      ten: message.senderName,
      url: message.senderAvatar,
      banKinh: 14,
    );
    if (onChamNguoiGui == null) return anh;
    return Semantics(
      button: true,
      label: 'Xem ${message.senderName}',
      child: InkResponse(
        key: ValueKey('nguoi-gui-${message.id}'),
        radius: 22,
        onTap: () => onChamNguoiGui!(message),
        child: anh,
      ),
    );
  }

  /// Khung nhỏ hiện phía trên bong bóng khi tin nhắn này là TRẢ LỜI 1 tin khác
  Widget _khungTrichDan(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.mauNenThe.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(color: Appearance.of(context).accent, width: 3),
        ),
      ),
      constraints: const BoxConstraints(maxWidth: 220),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message.replyTo!.senderName,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Appearance.of(context).accent,
            ),
          ),
          Text(
            VkvStickers.parse(message.replyTo!.noiDung)?.label ??
                message.replyTo!.noiDung,
            style: TextStyle(fontSize: 12, color: context.mauChuPhu),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// Huy hiệu nhỏ hiện các emoji reaction + tổng số, đặt góc dưới bong bóng
  Widget _huyHieuReaction(BuildContext context) {
    final loaiCoNguoiBam =
        message.reactions.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final toiDa3Loai = loaiCoNguoiBam.take(3);
    return Positioned(
      bottom: -8,
      right: laCuaMinh ? null : -4,
      left: laCuaMinh ? -4 : null,
      child: GestureDetector(
        onTap: onXemAiDaThich == null ? null : () => onXemAiDaThich!(message),
        child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: context.mauNenThe,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .15),
              blurRadius: 2,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...toiDa3Loai.map(
              (e) => Text(
                ChatReactions.emojiTheoLoai[e.key] ?? '',
                style: const TextStyle(fontSize: 11),
              ),
            ),
            const SizedBox(width: 2),
            Text(
              '${message.tongSoReaction}',
              style: TextStyle(fontSize: 10, color: context.mauChuChinh),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _noiDungBongBong(BuildContext context) {
    final appearance = Appearance.of(context);
    final radius = Radius.circular(appearance.radius.clamp(14.0, 23.0).toDouble());
    final bo = BorderRadius.only(
      topLeft: radius,
      topRight: radius,
      bottomLeft: laCuaMinh ? radius : const Radius.circular(4),
      bottomRight: laCuaMinh ? const Radius.circular(4) : radius,
    );

    // Tin đã thu hồi/bị xóa - hiện placeholder xám, không còn nội dung thật
    if (message.daThuHoi) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: context.mauNenO, borderRadius: bo),
        child: Text(
          'Tin nhắn đã được thu hồi',
          style: TextStyle(
            color: context.mauChuPhu,
            fontStyle: FontStyle.italic,
            fontSize: 13.5,
          ),
        ),
      );
    }

    // Bong bóng người khác gửi: nền xám đậm ở chế độ Tối (trước đây luôn
    // trắng chói giữa nền đen).
    final toi = Theme.of(context).brightness == Brightness.dark;
    final mauNen = laCuaMinh ? appearance.primary : context.mauNenThe;
    final mauChu = laCuaMinh ? Colors.white : context.mauChuChinh;

    if (message.loai == 'image' && message.fileUrl != null) {
      return ClipRRect(
        borderRadius: bo,
        child: GestureDetector(
          onTap: () => showDialog(
            context: context,
            builder: (_) =>
                Dialog(child: CachedNetworkImage(imageUrl: message.fileUrl!)),
          ),
          child: CachedNetworkImage(
            imageUrl: message.fileUrl!,
            width: 190,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(
              width: 190,
              height: 140,
              color: context.mauNenO,
              child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            errorWidget: (_, __, ___) => Container(
              width: 190,
              height: 100,
              color: context.mauNenO,
              child: const StudioIcon(Icons.broken_image),
            ),
          ),
        ),
      );
    }

    if (message.loai == 'file' && message.fileUrl != null) {
      return InkWell(
        borderRadius: bo,
        onTap: () => _moFile(context),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: mauNen, borderRadius: bo),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StudioIcon(Icons.insert_drive_file, color: mauChu),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message.fileTenGoc ?? 'Tệp đính kèm',
                      style: TextStyle(
                        color: mauChu,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (message.fileSize != null)
                      Text(
                        _dinhDangDungLuong(message.fileSize!),
                        style: TextStyle(
                          color: mauChu.withValues(alpha: .7),
                          fontSize: 11,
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

    if (message.loai == 'voice' && message.fileUrl != null) {
      return _VoicePlayerBubble(
        fileUrl: message.fileUrl!,
        durationGiay: message.durationGiay ?? 0,
        mauNen: mauNen,
        mauChu: mauChu,
        bo: bo,
      );
    }

    if (message.loai == 'reminder' && message.reminder != null) {
      return _khungNhacHen(mauNen, mauChu, bo);
    }

    if (message.loai == 'poll') {
      return ChatPollCard(
        key: ValueKey(message.id),
        message: message,
        onVote: onVotePoll,
        onRefresh: onRefreshPoll,
        radius: bo,
      );
    }

    if (message.loai == 'location' &&
        message.lat != null &&
        message.lng != null) {
      return _khungViTri(context, bo);
    }

    // ---- v3: thẻ bài OA, thẻ Việc, từ chối an toàn, câu trả lời của Trợ lý
    if (message.theMeta == 'call') return _theCuocGoi(context, bo);
    if (message.theMeta == 'tin') return _theBaiOa(context);
    if (message.theMeta == 'viec') return _theViec(context, toi);
    if (message.theMeta == 'tu_choi') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withValues(alpha: toi ? .18 : .12),
          borderRadius: bo,
          border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: .4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StudioIcon(
              Icons.shield_outlined,
              size: 17,
              color: Color(0xFFB45309),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message.noiDung ?? '',
                style: TextStyle(color: mauChu, fontSize: 14.5, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }
    if (message.laTuTroLy && !laCuaMinh)
      return _bongBongAi(context, mauNen, mauChu, bo);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.sizeOf(context).width * .82)
            .clamp(160.0, 640.0)
            .toDouble(),
      ),
      decoration: BoxDecoration(
        color: mauNen,
        borderRadius: bo,
        gradient: laCuaMinh
            ? LinearGradient(
                colors: [
                  mauNen,
                  Color.lerp(mauNen, const Color(0xff241431), .14)!,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0e15243b),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        message.noiDung ?? '',
        style: TextStyle(
          color: mauChu,
          height: 1.35,
          fontSize: (message.coChu ?? 16).clamp(10, 40).toDouble(),
        ),
      ),
    );
  }

  /// Lời mời gọi / họp: thẻ có nút thay cho đường link thô.
  Widget _theCuocGoi(BuildContext context, BorderRadius bo) {
    final dong = (message.noiDung ?? '')
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && !e.startsWith('http'))
        .toList();
    final video = message.meta?['mode'] == 'video';
    final gio = int.tryParse('${message.meta?['scheduled_at']}') ?? 0;
    final hen = gio > 0;
    final chuaDenGio =
        hen && DateTime.now().millisecondsSinceEpoch < gio * 1000;
    // Lời mời còn mới hoặc lịch họp đã đến giờ thì "Tham gia"; cũ thì gọi lại.
    final age = DateTime.now().difference(message.createdAt);
    final conMoi = !age.isNegative && age.inMinutes < 60;
    final recentMeeting = hen && DateTime.now().millisecondsSinceEpoch - gio*1000 < const Duration(hours: 4).inMilliseconds;
    final mode = chuaDenGio
        ? 'lobby'
        : recentMeeting || conMoi
        ? 'join'
        : video
        ? 'video'
        : 'audio';
    final nhan = chuaDenGio
        ? 'Xem lịch'
        : recentMeeting || conMoi
        ? 'Tham gia'
        : 'Gọi lại';
    var tieuDe = dong.isEmpty
        ? (video ? 'Cuộc gọi video' : 'Cuộc gọi thoại')
        : dong.first.replaceFirst(RegExp(r'^[^\p{L}\p{N}]+', unicode: true), '');
    if (tieuDe.isEmpty) tieuDe = 'Cuộc gọi';
    final accent = Appearance.of(context).accent;
    return Container(
      width: 260,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.mauNenThe,
        borderRadius: bo,
        border: Border.all(color: accent.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: accent.withValues(alpha: .14),
                child: Icon(
                  hen
                      ? Icons.event_available_rounded
                      : video
                      ? Icons.videocam_rounded
                      : Icons.call_rounded,
                  size: 19,
                  color: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tieuDe,
                  style: TextStyle(
                    color: context.mauChuChinh,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          if (dong.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                dong.skip(1).join('\n'),
                style: TextStyle(fontSize: 12.5, color: context.mauChuPhu),
              ),
            ),
          if (onMoCuocGoi != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  key: ValueKey('the-goi-${message.id}'),
                  onPressed: () => onMoCuocGoi!(message, mode),
                  child: Text(nhan),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ v3
  /// Tên người gửi: Trợ lý (nhãn AI) · OA (tích xanh, "Trả lời tự động" / tên nhân viên) · người thường
  Widget _nhanNguoiGui(BuildContext context) {
    final kieu = TextStyle(
      fontSize: 12.5,
      color: context.mauChuPhu,
      fontWeight: FontWeight.w700,
    );
    if (message.laTuTroLy) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const StudioIcon(Icons.auto_awesome, size: 13, color: mauAiTim),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              message.senderName,
              style: kieu,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 5),
          const NhanNho(chu: 'AI', laAi: true),
        ],
      );
    }
    if (message.laTuOa) {
      final nv = message.meta?['nv_ten']?.toString();
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              message.senderName,
              style: kieu,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 3),
          const StudioIcon(Icons.verified, size: 13, color: mauTichXanh),
          if (message.theMeta == 'ai_oa') ...[
            const SizedBox(width: 5),
            const NhanNho(chu: 'Trả lời tự động', laAi: true),
          ],
          if (message.theMeta == 'nv_oa' && nv != null && nv.isNotEmpty) ...[
            const SizedBox(width: 5),
            NhanNho(chu: nv, mau: Colors.blueGrey),
          ],
        ],
      );
    }
    return Text(message.senderName, style: kieu);
  }

  Future<void> _moLinkNgoai(String? url) async {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Bong bóng câu trả lời của Trợ lý @Chat: viền gradient, nguồn tham khảo, nút sao chép bản soạn
  Widget _bongBongAi(
    BuildContext context,
    Color mauNen,
    Color mauChu,
    BorderRadius bo,
  ) {
    final nguon = message.nguonAi;
    final banSoan = message.meta?['ban_soan'] == true;
    final soLieu = message.meta?['so_lieu'] != null;
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.all(1.6),
      decoration: BoxDecoration(gradient: mauAiGradient, borderRadius: bo),
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
        decoration: BoxDecoration(color: mauNen, borderRadius: bo),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.noiDung ?? '',
              style: TextStyle(
                color: mauChu,
                fontSize: (message.coChu ?? 15).toDouble(),
                height: 1.45,
              ),
            ),
            if (soLieu) ...[
              const SizedBox(height: 8),
              const NhanNho(
                chu: 'Số liệu điều hành · chỉ người có quyền xem',
                mau: mauAiTim,
              ),
            ],
            if (nguon.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'NGUỒN',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .5,
                  color: mauChu.withValues(alpha: .55),
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: nguon.take(4).map((n) {
                  final phan = n.split(' – ');
                  final url = phan.length > 1
                      ? phan.sublist(1).join(' – ')
                      : null;
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: url != null ? () => _moLinkNgoai(url) : null,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 220),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: mauAiTim.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        phan.first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: mauChu),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            if (banSoan) ...[
              const SizedBox(height: 8),
              Builder(
                builder: (ctx) => InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: message.noiDung ?? ''),
                    );
                    if (ctx.mounted)
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Đã sao chép bản soạn')),
                      );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: mauAiTim.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StudioIcon(
                          Icons.copy_rounded,
                          size: 14,
                          color: mauAiTim,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Sao chép bản soạn',
                          style: TextStyle(
                            fontSize: 12,
                            color: mauAiTim,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Thẻ bài viết OA (ảnh, chuyên mục, tiêu đề, tóm tắt) – bấm để mở trình đọc
  Widget _theBaiOa(BuildContext context) {
    final m = message.meta ?? const <String, dynamic>{};
    final anh = m['anh']?.toString();
    final newsId = int.tryParse('${m['news_id'] ?? 0}') ?? 0;
    final toi = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: newsId > 0 ? () => onMoBaiOa?.call(newsId) : null,
      child: Container(
        width: 270,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: toi ? const Color(0xFF2C2C2E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (anh != null && anh.startsWith('http'))
              AspectRatio(
                aspectRatio: 16 / 9,
                child: CachedNetworkImage(
                  imageUrl: anh,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) =>
                      Container(color: context.mauNenO),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${m['chuyen_muc'] ?? 'Tin tức'}'.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Appearance.of(context).accent,
                      letterSpacing: .4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${m['tieu_de'] ?? ''}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      color: toi ? Colors.white : Colors.black87,
                    ),
                  ),
                  if ('${m['tom_tat'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${m['tom_tat']}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: toi ? Colors.white70 : Colors.black54,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    'Đọc bài viết →',
                    style: TextStyle(
                      fontSize: 12,
                      color: Appearance.of(context).accent,
                      fontWeight: FontWeight.w700,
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

  /// Thẻ Việc giao qua @Chat: nội dung, người nhận, hạn, trạng thái + nút cho người nhận / người giao
  Widget _theViec(BuildContext context, bool toi) {
    final m = message.meta ?? const <String, dynamic>{};
    final tt = '${m['trang_thai'] ?? 'moi'}';
    final viecId = int.tryParse('${m['viec_id'] ?? 0}') ?? 0;
    final han = DateTime.tryParse('${m['han'] ?? ''}'.replaceFirst(' ', 'T'));
    final quaHan = han != null && han.isBefore(DateTime.now()) && tt != 'xong';
    final duocSua =
        (userIdHienTai != null && '${m['nguoi_nhan_id']}' == userIdHienTai) ||
        (tenHienTai != null &&
            tenHienTai!.isNotEmpty &&
            '${m['nguoi_giao']}' == tenHienTai);
    final mauTt = tt == 'xong'
        ? const Color(0xFF10B981)
        : (tt == 'dang_lam' ? Colors.blue : Colors.grey);
    final tenTt = tt == 'xong'
        ? 'Hoàn thành'
        : (tt == 'dang_lam' ? 'Đang làm' : 'Mới');
    final mauChu = toi ? Colors.white : Colors.black87;
    return Container(
      width: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: toi ? const Color(0xFF2C2C2E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: mauAiTim.withValues(alpha: .25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: mauAiTim.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const StudioIcon(
                  Icons.checklist_rounded,
                  size: 19,
                  color: mauAiTim,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Việc được giao · ${m['nguoi_giao'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${m['noi_dung'] ?? ''}',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: tt == 'xong' ? Colors.grey : mauChu,
                        decoration: tt == 'xong'
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const StudioIcon(
                Icons.person_outline,
                size: 15,
                color: Colors.grey,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '${m['nguoi_nhan'] ?? 'Chưa rõ người nhận'}',
                  style: TextStyle(fontSize: 12.5, color: mauChu),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (han != null) ...[
            const SizedBox(height: 3),
            Row(
              children: [
                StudioIcon(
                  Icons.event,
                  size: 15,
                  color: quaHan
                      ? Theme.of(context).colorScheme.error
                      : Colors.grey,
                ),
                const SizedBox(width: 4),
                Text(
                  '${DateFormat('HH:mm · dd/MM/yyyy').format(han)}${quaHan ? ' · quá hạn' : ''}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: quaHan
                        ? Theme.of(context).colorScheme.error
                        : mauChu,
                    fontWeight: quaHan ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ],
          const Divider(height: 18),
          Row(
            children: [
              StudioIcon(
                tt == 'xong' ? Icons.check_circle : Icons.circle_outlined,
                size: 15,
                color: mauTt,
              ),
              const SizedBox(width: 4),
              Text(
                tenTt,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: mauTt,
                ),
              ),
              const Spacer(),
              if (duocSua && viecId > 0 && tt == 'moi')
                TextButton(
                  onPressed: () =>
                      onCapNhatViec?.call(message, viecId, 'dang_lam'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Bắt đầu'),
                ),
              if (duocSua && viecId > 0 && tt != 'xong')
                FilledButton.icon(
                  onPressed: () => onCapNhatViec?.call(message, viecId, 'xong'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const StudioIcon(Icons.check, size: 16),
                  label: const Text('Xong'),
                ),
              if (duocSua && viecId > 0 && tt == 'xong')
                TextButton(
                  onPressed: () =>
                      onCapNhatViec?.call(message, viecId, 'dang_lam'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Mở lại'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _khungNhacHen(Color mauNen, Color mauChu, BorderRadius bo) {
    final r = message.reminder!;
    final daQua = r.thoiGianNhac.isBefore(DateTime.now());
    return Container(
      width: 230,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: mauNen, borderRadius: bo),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              StudioIcon(Icons.notifications_active, size: 16, color: mauChu),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Nhắc hẹn',
                  style: TextStyle(
                    color: mauChu,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            r.tieuDe,
            style: TextStyle(
              color: mauChu,
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
            ),
          ),
          if (r.moTa != null && r.moTa!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              r.moTa!,
              style: TextStyle(
                color: mauChu.withValues(alpha: .85),
                fontSize: 12.5,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: mauChu.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StudioIcon(Icons.access_time, size: 12, color: mauChu),
                const SizedBox(width: 4),
                Text(
                  DateFormat('HH:mm dd/MM/yyyy').format(r.thoiGianNhac) +
                      (daQua ? ' (đã qua)' : ''),
                  style: TextStyle(color: mauChu, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _khungViTri(BuildContext context, BorderRadius bo) {
    return InkWell(
      borderRadius: bo,
      onTap: () => launchUrl(
        Uri.parse('https://maps.google.com/?q=${message.lat},${message.lng}'),
        mode: LaunchMode.externalApplication,
      ),
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: context.mauNenThe,
          borderRadius: bo,
          border: Border.all(color: context.mauVien),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 90,
              decoration: BoxDecoration(
                color: context.mauNenO,
                borderRadius: BorderRadius.vertical(top: bo.topLeft),
              ),
              child: Center(
                child: StudioIcon(
                  Icons.location_on,
                  color: Appearance.of(context).accent,
                  size: 36,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  StudioIcon(
                    Icons.map_outlined,
                    size: 14,
                    color: Appearance.of(context).accent,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Xem trên bản đồ',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Appearance.of(context).accent,
                        fontWeight: FontWeight.w600,
                      ),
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

  Future<void> _moFile(BuildContext context) async {
    try {
      final dir = await getTemporaryDirectory();
      // BẢO MẬT: tên file do NGƯỜI GỬI đặt - phải làm sạch (bỏ "../", ký tự
      // cấm) trước khi ghép đường dẫn, tránh tin nhắn có tên file độc hại
      // ghi đè dữ liệu riêng của app (phiên đăng nhập, cài đặt...).
      final path = '${dir.path}/${AnToan.tenFile(message.fileTenGoc)}';
      final res = await http
          .get(Uri.parse(message.fileUrl!))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
        throw Exception('Tải file lỗi ${res.statusCode}');
      }
      final file = File(path);
      await file.writeAsBytes(res.bodyBytes);
      await OpenFilex.open(path);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không mở được file, thử lại sau.')),
        );
      }
    }
  }

  String _dinhDangDungLuong(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Bong bóng tin nhắn thoại - StatefulWidget RIÊNG (khác MessageBubble chính)
/// vì mỗi tin thoại cần 1 AudioPlayer độc lập, tự quản lý trạng thái phát/dừng.
class _VoicePlayerBubble extends StatefulWidget {
  final String fileUrl;
  final int durationGiay;
  final Color mauNen;
  final Color mauChu;
  final BorderRadius bo;
  const _VoicePlayerBubble({
    required this.fileUrl,
    required this.durationGiay,
    required this.mauNen,
    required this.mauChu,
    required this.bo,
  });

  @override
  State<_VoicePlayerBubble> createState() => _VoicePlayerBubbleState();
}

class _VoicePlayerBubbleState extends State<_VoicePlayerBubble> {
  final _player = AudioPlayer();
  bool _dangPhat = false;
  Duration _viTriHienTai = Duration.zero;
  Duration _tongThoiLuong = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tongThoiLuong = Duration(seconds: widget.durationGiay);
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _dangPhat = state == PlayerState.playing);
    });
    _player.onPositionChanged.listen((pos) {
      if (mounted) setState(() => _viTriHienTai = pos);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted)
        setState(() {
          _dangPhat = false;
          _viTriHienTai = Duration.zero;
        });
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _batTat() async {
    if (_dangPhat) {
      await _player.pause();
    } else {
      await _player.play(UrlSource(widget.fileUrl));
    }
  }

  String _dinhDangGio(Duration d) {
    final phut = d.inMinutes;
    final giay = d.inSeconds % 60;
    return '$phut:${giay.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final tienDo = _tongThoiLuong.inMilliseconds == 0
        ? 0.0
        : _viTriHienTai.inMilliseconds / _tongThoiLuong.inMilliseconds;
    return Container(
      width: 210,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: widget.mauNen, borderRadius: widget.bo),
      child: Row(
        children: [
          InkWell(
            onTap: _batTat,
            child: StudioIcon(
              _dangPhat ? Icons.pause_circle_filled : Icons.play_circle_fill,
              color: widget.mauChu,
              size: 34,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: tienDo.clamp(0, 1),
                    minHeight: 4,
                    backgroundColor: widget.mauChu.withValues(alpha: .25),
                    color: widget.mauChu,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _dangPhat || _viTriHienTai.inSeconds > 0
                      ? _dinhDangGio(_viTriHienTai)
                      : _dinhDangGio(_tongThoiLuong),
                  style: TextStyle(
                    color: widget.mauChu.withValues(alpha: .85),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
