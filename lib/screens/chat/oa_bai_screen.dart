import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import 'oa_screen.dart';
import 'oa_interactions.dart';
import 'dart:async';

/// TRÌNH ĐỌC BÀI OA – dựng bài viết từ DANH SÁCH KHỐI máy chủ trả về (tiêu đề, đoạn có đậm/nghiêng/liên kết,
/// ảnh giữ đúng tỉ lệ, danh sách, trích dẫn, bảng, video, kẻ ngang). Không nhúng trang web, không chạy HTML.
class OaBaiScreen extends StatefulWidget {
  final int newsId;
  final OaThongTin? oa;
  final void Function(String tieuDe)? onHoiOa;
  final OaInteractions? interactions;
  const OaBaiScreen({
    super.key,
    required this.newsId,
    this.oa,
    this.onHoiOa,
    this.interactions,
  });

  @override
  State<OaBaiScreen> createState() => _OaBaiScreenState();
}

class _OaBaiScreenState extends State<OaBaiScreen> {
  late final OaInteractions _interactions;
  OaBaiChiTiet? _bai;
  String? _loi;
  final List<TapGestureRecognizer> _boNhan = [];

  @override
  void initState() {
    super.initState();
    _interactions = widget.interactions ?? OaInteractions();
    _tai();
  }

  @override
  void dispose() {
    if (widget.interactions == null) _interactions.dispose();
    for (final r in _boNhan) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _tai() async {
    setState(() => _loi = null);
    try {
      final b = await ChatService.layOaBai(widget.newsId);
      if (!mounted) return;
      setState(() => _bai = b);
      unawaited(_interactions.load([widget.newsId]));
    } catch (e) {
      if (mounted)
        setState(() => _loi = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  /// Chỉ mở liên kết http/https, bằng trình duyệt ngoài
  Future<void> _moLink(String? href) async {
    final uri = Uri.tryParse(href ?? '');
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _chiaSe() async {
    final url = _bai?.url;
    if (url == null) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã sao chép liên kết bài viết')),
      );
  }

  void _xemAnh(String src) {
    showDialog(
      context: context,
      builder:
          (_) => Dialog.fullscreen(
            backgroundColor: Colors.black,
            child: Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: Center(
                      child: CachedNetworkImage(
                        imageUrl: src,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: SafeArea(
                    child: IconButton(
                      icon: const StudioIcon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _bai;
    return Scaffold(
      backgroundColor: context.mauNenThe,
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        titleSpacing: 0,
        title: Row(
          children: [
            OaLogo(oa: widget.oa, kichThuoc: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.oa?.ten ?? 'Viettel Vĩnh Hưng',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (b?.ngay != null)
                    Text(
                      dinhDangNgayOa(b!.ngay!),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (b?.url != null)
            IconButton(
              icon: const StudioIcon(Icons.link),
              tooltip: 'Sao chép liên kết',
              onPressed: _chiaSe,
            ),
        ],
      ),
      bottomNavigationBar: b == null || widget.newsId <= 0
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: OaActions(store: _interactions, id: widget.newsId),
              ),
            ),
      body:
          _loi != null
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const StudioIcon(
                        Icons.article_outlined,
                        size: 48,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _loi!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.mauChuPhu),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: _tai,
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              )
              : b == null
              ? Center(
                child: CircularProgressIndicator(
                  color: Appearance.of(context).accent,
                ),
              )
              : ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (b.anh != null)
                    GestureDetector(
                      onTap: () => _xemAnh(b.anh!),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: CachedNetworkImage(
                          imageUrl: b.anh!,
                          fit: BoxFit.cover,
                          errorWidget:
                              (_, __, ___) => Container(color: context.mauNenO),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (b.chuyenMuc.isNotEmpty)
                          TheChuyenMuc(chu: b.chuyenMuc),
                        const SizedBox(height: 10),
                        Text(
                          b.tieuDe,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            height: 1.28,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const StudioIcon(
                              Icons.schedule,
                              size: 15,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${b.phutDoc} phút đọc',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const StudioIcon(
                              Icons.visibility_outlined,
                              size: 15,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${b.luotXem} lượt xem',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        if (b.tomTat.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.only(left: 12),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: Appearance.of(context).accent,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Text(
                              b.tomTat,
                              style: TextStyle(
                                fontSize: 16.5,
                                height: 1.55,
                                fontWeight: FontWeight.w500,
                                color: context.mauChuChinh,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        ...b.khoi.map(_khoi),
                        const SizedBox(height: 18),
                        const Divider(),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (widget.onHoiOa != null)
                              ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  widget.onHoiOa!(b.tieuDe);
                                },
                                icon: const StudioIcon(
                                  Icons.chat_bubble_rounded,
                                  size: 18,
                                ),
                                label: const Text('Hỏi OA về bài này'),
                              ),
                            if (b.url != null)
                              OutlinedButton.icon(
                                onPressed: () => _moLink(b.url),
                                icon: const StudioIcon(
                                  Icons.open_in_new,
                                  size: 18,
                                ),
                                label: const Text('Xem trên website'),
                              ),
                          ],
                        ),
                        if (b.lienQuan.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          const Text(
                            'Bài viết liên quan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...b.lienQuan.map((x) => _lienQuan(x)),
                        ],
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ],
              ),
    );
  }

  Widget _lienQuan(OaBaiLienQuan x) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap:
          () => Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder:
                  (_) => OaBaiScreen(
                    newsId: x.id,
                    interactions: widget.interactions,
                    oa: widget.oa,
                    onHoiOa: widget.onHoiOa,
                  ),
            ),
          ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 96,
                height: 60,
                child:
                    x.anh != null
                        ? CachedNetworkImage(
                          imageUrl: x.anh!,
                          fit: BoxFit.cover,
                          errorWidget:
                              (_, __, ___) => Container(color: context.mauNenO),
                        )
                        : Container(
                          color: context.mauNenO,
                          child: const StudioIcon(
                            Icons.newspaper,
                            color: Colors.grey,
                          ),
                        ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    x.tieuDe,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      height: 1.3,
                    ),
                  ),
                  if (x.ngay != null)
                    Text(
                      dinhDangNgayOa(x.ngay!),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey,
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

  // ------------------------------------------------------------------ dựng khối
  TextStyle get _coBan =>
      TextStyle(fontSize: 16, height: 1.7, color: context.mauChuChinh);

  // ignore: unused_element_parameter
  List<InlineSpan> _runs(dynamic runs, {TextStyle? goc}) {
    if (runs is! List) return const [];
    final out = <InlineSpan>[];
    for (final r in runs) {
      if (r is! Map) continue;
      final href = r['href']?.toString();
      final coLink =
          href != null &&
          (href.startsWith('https://') || href.startsWith('http://'));
      TapGestureRecognizer? nhan;
      if (coLink) {
        nhan = TapGestureRecognizer()..onTap = () => _moLink(href);
        _boNhan.add(nhan);
      }
      out.add(
        TextSpan(
          text: '${r['text'] ?? ''}',
          recognizer: nhan,
          style: TextStyle(
            fontWeight: r['b'] == true ? FontWeight.w700 : null,
            fontStyle: r['i'] == true ? FontStyle.italic : null,
            decoration:
                (r['u'] == true || coLink) ? TextDecoration.underline : null,
            color: coLink ? Appearance.of(context).accent : null,
          ),
        ),
      );
    }
    return out;
  }

  Widget _khoi(Map<String, dynamic> k) {
    switch ('${k['t']}') {
      case 'h':
        final cap = (k['cap'] is num) ? (k['cap'] as num).toInt() : 2;
        final co = cap <= 2 ? 20.0 : (cap == 3 ? 18.0 : 16.5);
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Text(
            '${k['text'] ?? ''}',
            style: TextStyle(
              fontSize: co,
              fontWeight: FontWeight.w800,
              height: 1.35,
              color: context.mauChuChinh,
            ),
          ),
        );
      case 'p':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text.rich(TextSpan(style: _coBan, children: _runs(k['runs']))),
        );
      case 'img':
        final src = '${k['src'] ?? ''}';
        if (!src.startsWith('http')) return const SizedBox.shrink();
        final w = (k['w'] is num) ? (k['w'] as num).toDouble() : 0.0;
        final h = (k['h'] is num) ? (k['h'] as num).toDouble() : 0.0;
        final alt = '${k['alt'] ?? ''}';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              GestureDetector(
                onTap: () => _xemAnh(src),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: (w > 0 && h > 0) ? w / h : 16 / 9,
                    child: CachedNetworkImage(
                      imageUrl: src,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: context.mauNenO),
                      errorWidget:
                          (_, __, ___) => Container(
                            color: context.mauNenO,
                            child: const StudioIcon(
                              Icons.broken_image,
                              color: Colors.grey,
                            ),
                          ),
                    ),
                  ),
                ),
              ),
              if (alt.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    alt,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: Colors.grey),
                  ),
                ),
            ],
          ),
        );
      case 'list':
        final items = (k['items'] is List) ? k['items'] as List : const [];
        final coSo = k['so'] == true;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          coSo ? '${i + 1}.' : '•',
                          style: _coBan.copyWith(
                            fontWeight: FontWeight.w700,
                            color: Appearance.of(context).accent,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text.rich(
                          TextSpan(style: _coBan, children: _runs(items[i])),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      case 'quote':
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: context.mauNenO,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(12),
            ),
            border: Border(
              left: BorderSide(color: Appearance.of(context).accent, width: 4),
            ),
          ),
          child: Text.rich(
            TextSpan(
              style: _coBan.copyWith(fontStyle: FontStyle.italic),
              children: _runs(k['runs']),
            ),
          ),
        );
      case 'table':
        final rows =
            (k['rows'] is List)
                ? (k['rows'] as List).whereType<List>().toList()
                : <List>[];
        if (rows.isEmpty) return const SizedBox.shrink();
        var soCot = 0;
        for (final r in rows) {
          if (r.length > soCot) soCot = r.length;
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(
                color: context.mauVien,
                borderRadius: BorderRadius.circular(10),
              ),
              children: [
                for (var ri = 0; ri < rows.length; ri++)
                  TableRow(
                    decoration:
                        ri == 0 ? BoxDecoration(color: context.mauNenO) : null,
                    children: [
                      for (var ci = 0; ci < soCot; ci++)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 240),
                            child: Text(
                              ci < rows[ri].length ? '${rows[ri][ci]}' : '',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight:
                                    ri == 0
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                color: context.mauChuChinh,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      case 'video':
        final url = '${k['url'] ?? ''}';
        final thumb = '${k['thumb'] ?? ''}';
        if (!url.startsWith('http')) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: GestureDetector(
            onTap: () => _moLink(url),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (thumb.startsWith('http'))
                      CachedNetworkImage(
                        imageUrl: thumb,
                        fit: BoxFit.cover,
                        errorWidget:
                            (_, __, ___) => Container(color: Colors.black),
                      )
                    else
                      Container(color: Colors.black),
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Appearance.of(
                            context,
                          ).primary.withValues(alpha: .92),
                          shape: BoxShape.circle,
                        ),
                        child: const StudioIcon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 40,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      case 'hr':
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Divider(),
        );
    }
    return const SizedBox.shrink();
  }
}
