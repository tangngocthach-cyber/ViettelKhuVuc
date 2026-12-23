import '../../widgets/studio_icon.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../theme.dart';
import 'chat_detail_screen.dart';
import 'oa_bai_screen.dart';
import 'oa_interactions.dart';

/// OA VIETTEL VĨNH HƯNG – trang tài khoản chính thức giống OA Zalo / Tammi:
/// ảnh bìa, hồ sơ, nút Nhắn tin, bảng tin (dữ liệu tin tức website dựng lại bằng giao diện gốc của app,
/// KHÔNG nhúng trang web), lọc chuyên mục, tìm kiếm, cuộn vô hạn.
class OaFeedFrame extends StatelessWidget {
  final String title;
  final Widget child;
  const OaFeedFrame({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.laCheDoToi
        ? const Color(0xFF0F1115)
        : const Color(0xFFF4F5F7),
    appBar: AppBar(
      toolbarHeight: 52,
      backgroundColor: Appearance.of(context).primary,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    body: SafeArea(top: false, child: child),
  );
}

/// The banner sits below the navigation bar and keeps its original dimensions.
class OaCover extends StatelessWidget {
  final ImageProvider image;
  const OaCover({super.key, required this.image});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.mauNenThe,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: Image(
          image: image,
          width: double.infinity,
          fit: BoxFit.contain,
          semanticLabel: 'Ảnh bìa OA',
          frameBuilder: (_, child, frame, __) => frame == null
              ? const LinearProgressIndicator(minHeight: 2)
              : child,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    ),
  );
}

class OaScreen extends StatefulWidget {
  const OaScreen({super.key});

  @override
  State<OaScreen> createState() => _OaScreenState();
}

class _OaScreenState extends State<OaScreen> {
  OaThongTin? _oa;
  final List<OaBai> _bai = [];
  bool _dangTai = true;
  bool _dangTaiThem = false;
  bool _conNua = false;
  String? _loi;
  String _chuyenMuc = '';
  String _tuKhoa = '';
  final _cuon = ScrollController();
  final _timCtrl = TextEditingController();
  Timer? _hoanTim;
  final _interactions = OaInteractions();
  int _query = 0;

  @override
  void initState() {
    super.initState();
    _tai();
    _cuon.addListener(() {
      if (_cuon.hasClients &&
          _cuon.position.pixels > _cuon.position.maxScrollExtent - 600)
        _taiThem();
    });
  }

  @override
  void dispose() {
    _interactions.dispose();
    _cuon.dispose();
    _timCtrl.dispose();
    _hoanTim?.cancel();
    super.dispose();
  }

  Future<void> _tai() async {
    final query = ++_query;
    setState(() {
      _dangTaiThem = false;
      _conNua = false;
      _dangTai = _bai.isEmpty;
      _loi = null;
    });
    try {
      final kq = await ChatService.layOa(
        chuyenMuc: _chuyenMuc,
        tuKhoa: _tuKhoa,
        danhDau: _chuyenMuc.isEmpty && _tuKhoa.isEmpty,
      );
      if (!mounted || query != _query) return;
      unawaited(_interactions.load(kq.bai.map((b) => b.newsId)));
      setState(() {
        _oa = kq.oa;
        _bai
          ..clear()
          ..addAll(kq.bai);
        _conNua = kq.conNua;
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted || query != _query) return;
      setState(() {
        _dangTai = false;
        _loi = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _taiThem() async {
    if (_dangTaiThem || !_conNua || _bai.isEmpty) return;
    final query = _query;
    setState(() => _dangTaiThem = true);
    try {
      final kq = await ChatService.layOa(
        beforeId: _bai.last.messageId,
        chuyenMuc: _chuyenMuc,
        tuKhoa: _tuKhoa,
      );
      if (!mounted || query != _query) return;
      unawaited(_interactions.load(kq.bai.map((b) => b.newsId)));
      setState(() {
        _bai.addAll(kq.bai);
        _conNua = kq.conNua;
      });
    } catch (_) {
      // lỗi mạng tạm thời: lần cuộn sau thử lại
    } finally {
      if (mounted && query == _query) setState(() => _dangTaiThem = false);
    }
  }

  Future<void> _moNhanTin({String? cauMoDau}) async {
    final oa = _oa;
    int cid = oa?.oaHotroId ?? 0;
    if (cid == 0) {
      try {
        cid = await ChatService.moOaHotro();
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Không mở được hộp thư OA: $e')),
          );
        return;
      }
    }
    if (!mounted || cid == 0) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => ChatDetailScreen(
              conversation: ChatConversation(
                id: cid,
                ten: oa?.ten ?? 'Viettel Vĩnh Hưng',
                loai: 'oa_hotro',
                soTinChuaDoc: 0,
                soThanhVien: 2,
                anhDaiDien: null,
              ),
              vanBanMoDau: cauMoDau,
            ),
      ),
    );
    if (mounted) _tai();
  }

  void _moBai(OaBai b) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => OaBaiScreen(
              newsId: b.newsId,
              interactions: _interactions,
              oa: _oa,
              onHoiOa:
                  (tieuDe) =>
                      _moNhanTin(cauMoDau: 'Cho em hỏi về bài "$tieuDe": '),
            ),
      ),
    );
  }

  Future<void> _tammi() async {
    final so = (_oa?.hotline ?? '').replaceAll(RegExp(r'[^\d+]'), '');
    if (so.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: so));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hãy tìm số $so trong Tammi.')),
        );
      }
      return;
    }
    if (!mounted) return;
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse('https://tammi.vn/chat'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      // The phone number remains available even without a browser.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(opened
          ? 'Đã sao chép $so. Dán vào ô tìm kiếm của Tammi.'
          : 'Đã sao chép $so. Hãy mở Tammi và dán số vào ô tìm kiếm.')),
    );
  }

  Future<void> _goi() async {
    final so = (_oa?.hotline ?? '').replaceAll(RegExp(r'[^\d+]'), '');
    if (so.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: so));
  }

  @override
  Widget build(BuildContext context) {
    final oa = _oa;
    final cover = oa?.bia?.trim() ?? '';
    return OaFeedFrame(
      title: oa?.ten ?? 'OA Viettel Vĩnh Hưng',
      child: RefreshIndicator(
        color: Appearance.of(context).accent,
        onRefresh: _tai,
        child: CustomScrollView(
          controller: _cuon,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (_dangTai)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(
                    color: Appearance.of(context).accent,
                  ),
                ),
              )
            else if (_loi != null && oa == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const StudioIcon(
                          Icons.wifi_off,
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
                ),
              )
            else ...[
              if (cover.isNotEmpty)
                SliverToBoxAdapter(
                  child: OaCover(image: CachedNetworkImageProvider(cover)),
                ),
              SliverToBoxAdapter(child: _hoSo(oa)),
              SliverToBoxAdapter(child: _thanhLoc(oa)),
              if (_bai.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 50),
                    child: Column(
                      children: [
                        StudioIcon(
                          Icons.newspaper,
                          size: 46,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _tuKhoa.isNotEmpty || _chuyenMuc.isNotEmpty
                              ? 'Không có bài viết phù hợp'
                              : 'OA chưa có bài viết',
                          style: TextStyle(color: context.mauChuPhu),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _theBai(
                        _bai[i],
                        noiBat: i == 0 && _tuKhoa.isEmpty && _chuyenMuc.isEmpty,
                      ),
                      childCount: _bai.length,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 40, top: 6),
                  child: Center(
                    child:
                        _dangTaiThem
                            ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Appearance.of(context).accent,
                              ),
                            )
                            : Text(
                              _bai.isEmpty
                                  ? ''
                                  : (_conNua
                                      ? 'Kéo xuống để xem thêm'
                                      : 'Đã hiển thị tất cả bài viết'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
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

  Widget _hoSo(OaThongTin? oa) {
    if (oa == null) return const SizedBox.shrink();
    return Container(
      color: context.mauNenThe,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              OaLogo(oa: oa, kichThuoc: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            oa.ten,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const StudioIcon(
                          Icons.verified,
                          color: Color(0xFF1D9BF0),
                          size: 19,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tài khoản chính thức · Viettel Khu vực Vĩnh Hưng',
                      style: TextStyle(fontSize: 12, color: context.mauChuPhu),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${oa.soBai} bài viết · ${oa.soQuanTam} người quan tâm',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.mauChuPhu,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (oa.moTa.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              oa.moTa,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: context.mauChuChinh,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _moNhanTin(),
                  icon: const StudioIcon(Icons.chat_bubble_rounded, size: 18),
                  label: Text(
                    oa.chuaDocHotro > 0
                        ? 'Nhắn tin (${oa.chuaDocHotro})'
                        : 'Nhắn tin',
                  ),
                ),
              ),
              if (oa.hotline.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _goi,
                    icon: const StudioIcon(Icons.call, size: 18),
                    label: Text(oa.hotline, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ],
          ),
          if (oa.hotline.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _tammi,
                icon: const StudioIcon(Icons.forum_outlined, size: 18),
                label: const Text('Sao chép số và mở Tammi'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _thanhLoc(OaThongTin? oa) {
    final ds = ['', ...(oa?.chuyenMuc ?? const <String>[])];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        children: [
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ds.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final cm = ds[i];
                final chon = cm == _chuyenMuc;
                return ChoiceChip(
                  label: Text(cm.isEmpty ? 'Tất cả' : cm),
                  selected: chon,
                  labelStyle: TextStyle(
                    color: chon ? Colors.white : context.mauChuChinh,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  selectedColor: Appearance.of(context).primary,
                  showCheckmark: false,
                  onSelected: (_) {
                    setState(() => _chuyenMuc = cm);
                    _tai();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _timCtrl,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Tìm bài viết',
              prefixIcon: const StudioIcon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: context.mauNenThe,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (v) {
              _hoanTim?.cancel();
              _hoanTim = Timer(const Duration(milliseconds: 450), () {
                _tuKhoa = v.trim();
                _tai();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _theBai(OaBai b, {bool noiBat = false}) {
    final anh = Container(
      color: context.mauNenO,
      child:
          b.anh != null
              ? CachedNetworkImage(
                imageUrl: b.anh!,
                fit: BoxFit.cover,
                errorWidget:
                    (_, __, ___) => const Center(
                      child: StudioIcon(
                        Icons.newspaper,
                        color: Colors.grey,
                        size: 34,
                      ),
                    ),
              )
              : const Center(
                child: StudioIcon(
                  Icons.newspaper,
                  color: Colors.grey,
                  size: 34,
                ),
              ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.mauNenThe,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: InkWell(
          onTap: () => _moBai(b),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(aspectRatio: noiBat ? 16 / 9 : 2 / 1, child: anh),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (b.chuyenMuc.isNotEmpty) TheChuyenMuc(chu: b.chuyenMuc),
                    if (b.chuyenMuc.isNotEmpty) const SizedBox(height: 6),
                    Text(
                      b.tieuDe,
                      maxLines: noiBat ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: noiBat ? 17.5 : 15.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    if (b.tomTat.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        b.tomTat,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.mauChuPhu,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (_oa != null)
                          OaLogo(oa: _oa!, kichThuoc: 18, hienTich: false),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _oa?.ten ?? '',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (b.ngay != null)
                          Text(
                            ' · ${dinhDangNgayOa(b.ngay!)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (b.newsId > 0) ...[
                const Divider(height: 1, indent: 12, endIndent: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: OaActions(store: _interactions, id: b.newsId),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ngày đăng ngắn gọn: "vừa xong", "14:20", "Hôm qua", "12/12"
String dinhDangNgayOa(DateTime d) {
  final n = DateTime.now();
  final giay = n.difference(d).inSeconds;
  if (giay < 60) return 'vừa xong';
  if (giay < 3600) return '${giay ~/ 60} phút trước';
  if (d.year == n.year && d.month == n.month && d.day == n.day)
    return DateFormat('HH:mm').format(d);
  final hq = n.subtract(const Duration(days: 1));
  if (d.year == hq.year && d.month == hq.month && d.day == hq.day)
    return 'Hôm qua';
  return d.year == n.year
      ? DateFormat('dd/MM').format(d)
      : DateFormat('dd/MM/yyyy').format(d);
}

/// Logo OA tròn (ảnh logo hoặc chữ "VH" trên nền đỏ) kèm tích xanh tài khoản chính thức
class OaLogo extends StatelessWidget {
  final OaThongTin? oa;
  final double kichThuoc;
  final bool hienTich;
  const OaLogo({
    super.key,
    required this.oa,
    this.kichThuoc = 44,
    this.hienTich = true,
  });

  @override
  Widget build(BuildContext context) {
    final logo = oa?.logo;
    return SizedBox(
      width: kichThuoc,
      height: kichThuoc,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: kichThuoc,
            height: kichThuoc,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFFEE0033), Color(0xFFFF6A3D)],
              ),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child:
                logo != null
                    ? CachedNetworkImage(
                      imageUrl: logo,
                      width: kichThuoc,
                      height: kichThuoc,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => _chu(),
                    )
                    : _chu(),
          ),
          if (hienTich)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                decoration: BoxDecoration(
                  color: context.mauNenThe,
                  shape: BoxShape.circle,
                ),
                child: StudioIcon(
                  Icons.verified,
                  color: const Color(0xFF1D9BF0),
                  size: kichThuoc * .32,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chu() => Image.asset(
    'assets/images/logo-vinhhung.png',
    width: kichThuoc,
    height: kichThuoc,
    fit: BoxFit.cover,
  );
}

/// Nhãn chuyên mục nhỏ màu đỏ (TAMMI, KHUYẾN MÃI…)
class TheChuyenMuc extends StatelessWidget {
  final String chu;
  const TheChuyenMuc({super.key, required this.chu});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: Appearance.of(context).accent.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      chu.toUpperCase(),
      style: TextStyle(
        color: Appearance.of(context).accent,
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: .4,
      ),
    ),
  );
}
