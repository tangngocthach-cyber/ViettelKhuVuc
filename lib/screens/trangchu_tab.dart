import '../widgets/site_map_list.dart';
import '../widgets/studio_icon.dart';
import 'qr_scanner_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../config.dart';
import '../services/auth_service.dart';
import '../services/workspace_access.dart';
import '../services/access_status.dart';
import '../appearance.dart';
import '../widgets/studio_backdrop.dart';
import 'webview_screen.dart';
import '../widgets/icon_grid_view.dart';

/// Mã và tên danh mục lấy từ website. Luôn tạo URL trong app.
class TrangChuTab extends StatelessWidget {
  const TrangChuTab({super.key, this.hienBangTin = false, this.openNews,
    this.onRetryNews, this.catalog, this.onRetryCatalog});
  final WorkspaceAccess? catalog;
  final VoidCallback? onRetryCatalog;
  final bool hienBangTin;
  final VoidCallback? openNews;
  final VoidCallback? onRetryNews;

  static IconData _productIcon(String label) {
    final name = label.toLowerCase();
    if (name.contains('combo')) return Icons.router_outlined;
    if (name.contains('camera')) return Icons.videocam_outlined;
    if (name.contains('internet') || name.contains('cáp quang')) return Icons.wifi_outlined;
    if (name.contains('trả trước')) return Icons.sim_card_outlined;
    if (name.contains('di động')) return Icons.smartphone_outlined;
    if (name.contains('5g')) return Icons.network_cell_outlined;
    if (name.contains('doanh nghiệp')) return Icons.business_center_outlined;
    return Icons.devices_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final products = <GridModuleItem>[
      for (final entry in (catalog?.categories ?? const <int, String>{}).entries)
        GridModuleItem(
          icon: _productIcon(entry.value),
          label: entry.value,
          url: '${AppConfig.baseUrl}/san-pham.php?cat=${entry.key}',
        ),
      if (catalog?.allows('numbers') == true)
        const GridModuleItem(
          icon: Icons.confirmation_number_outlined,
          label: 'Số thuê bao đẹp',
          url: AppConfig.urlSoDep,
        ),
    ];
    final thongTinChung = [
      const GridModuleItem(
        icon: Icons.menu_book_outlined,
        label: 'Trung tâm Hướng dẫn',
        url: AppConfig.urlTrungTamHuongDan,
      ),
      const GridModuleItem(
        icon: Icons.widgets_outlined,
        label: 'Trung tâm phần mềm',
        url: AppConfig.urlTrungTamPhanMem,
      ),
      const GridModuleItem(
        icon: Icons.article_outlined,
        label: 'Tin tức',
        url: AppConfig.urlTinTuc,
      ),
      const GridModuleItem(
        icon: Icons.policy_outlined,
        label: 'Chính sách',
        url: AppConfig.urlChinhSach,
      ),
      const GridModuleItem(
        icon: Icons.phone_outlined,
        label: 'Liên hệ',
        url: AppConfig.urlLienHe,
      ),
    ];
    final congDong = [
      const GridModuleItem(
        icon: Icons.forum_outlined,
        label: 'Diễn đàn thảo luận',
        url: AppConfig.urlDienDan,
      ),
      const GridModuleItem(
        icon: Icons.search,
        label: 'Tìm kiếm',
        url: AppConfig.urlTimKiem,
      ),
      const GridModuleItem(
        icon: Icons.casino_outlined,
        label: 'Quay số trúng thưởng',
        url: AppConfig.urlQuaySo,
      ),
      const GridModuleItem(
        icon: Icons.card_giftcard_outlined,
        label: 'Bốc thăm trúng thưởng',
        url: AppConfig.urlBocTham,
      ),
      const GridModuleItem(
        icon: Icons.sports_esports_outlined,
        label: 'Game nhận quà',
        url: AppConfig.urlGame,
      ),
    ];

    const muaSam = <GridModuleItem>[
                    GridModuleItem(
                      icon: Icons.shopping_cart_outlined,
                      label: 'Giỏ hàng',
                      url: '${AppConfig.baseUrl}/gio-hang.php',
                    ),
                    GridModuleItem(
                      icon: Icons.shopping_bag_outlined,
                      label: 'Đơn hàng & yêu thích',
                      url: '${AppConfig.baseUrl}/tai-khoan.php',
                    ),
                      ];

    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const _DauTrangChu(),
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: ExpansionTile(
                      leading: const Icon(Icons.account_tree_outlined),
                      title: const Text('Sơ đồ trang chủ'),
                      subtitle: const Text('Xem chức năng theo nhóm'),
                      children: [
                        SiteMapSection(title: 'Sản phẩm & Dịch vụ', items: products),
                        SiteMapSection(title: 'Thông tin chung', items: thongTinChung),
                        SiteMapSection(title: 'Mua sắm', items: muaSam),
                        SiteMapSection(title: 'Cộng đồng & Ưu đãi', items: congDong),
                        ListTile(
                          leading: const Icon(Icons.menu_book_outlined),
                          title: const Text('Hướng dẫn sơ đồ trang'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => const WebViewScreen(
                              url: '${AppConfig.baseUrl}/huong-dan/so-do-trang/index.html?app=1',
                              title: 'Hướng dẫn sơ đồ trang',
                            ),
                          )),
                        ),
                        const ListTile(
                          leading: Icon(Icons.info_outline),
                          title: Text('Cộng đồng, Chat và Tài khoản nằm ở thanh điều hướng chính.'),
                        ),
                      ],
                    ),
                  ),
                  if (hienBangTin)
                    LoiVaoBangTin(openNews: openNews)
                  else if (onRetryNews != null)
                    ListTile(
                      leading: const Icon(Icons.newspaper_rounded),
                      title: const Text('Bảng tin điều hành'),
                      subtitle: const Text('Chưa xác minh quyền. Chạm để kiểm tra lại.'),
                      trailing: const Icon(Icons.refresh_rounded),
                      onTap: onRetryNews,
                    ),
                  if (products.isNotEmpty) ...[
                    const TieuDeNhom('Sản phẩm & Dịch vụ'),
                    IconGridView(homeLayout: true, items: products, cuonRieng: false),
                  ],
                  if (catalog == null && onRetryCatalog != null)
                    const LinearProgressIndicator()
                  else if (catalog != null && catalog!.categories == null)
                    ListTile(
                      title: const Text('Chưa tải được danh mục sản phẩm'),
                      subtitle: Text(catalog!.status == AccessStatus.ok
                        ? 'Chạm để thử lại.' : catalog!.status.message),
                      trailing: const Icon(Icons.refresh_rounded),
                      onTap: onRetryCatalog,
                    ),
                  const TieuDeNhom('Mua sắm'),
                  const IconGridView(homeLayout: true, cuonRieng: false, items: muaSam),
                  const TieuDeNhom('Cộng đồng & Ưu đãi'),
                  IconGridView(homeLayout: true, items: congDong, cuonRieng: false),
                  const TieuDeNhom('Thông tin chung'),
                  IconGridView(homeLayout: true, items: thongTinChung, cuonRieng: false),
                  const SizedBox(
                    height: 88,
                  ), // chừa chỗ cho nút nổi "Hỏi đáp", không che ô cuối
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LoiVaoBangTin extends StatelessWidget {
  const LoiVaoBangTin({super.key, this.openNews});
  final VoidCallback? openNews;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Material(
        color: const Color(0xFFCB002C),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openNews ?? () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const WebViewScreen(
                url: AppConfig.urlBangTin,
                title: 'Bảng tin điều hành',
              ),
            ),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(Icons.newspaper_rounded, color: Colors.white, size: 26),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Bảng tin điều hành',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Đầu trang chủ: nền đỏ thương hiệu, logo, lời chào theo buổi + tên người
/// dùng, ô tìm kiếm nhanh - thay cho thanh tiêu đề trơn trước đây.
class _DauTrangChu extends StatefulWidget {
  const _DauTrangChu();

  @override
  State<_DauTrangChu> createState() => _DauTrangChuState();
}

class _DauTrangChuState extends State<_DauTrangChu> {
  String _ten = '';

  @override
  void initState() {
    super.initState();
    _taiTen();
  }

  Future<void> _taiTen() async {
    try {
      final user = await AuthService.getCurrentUser();
      await AuthService.getAvatarUrl();
      if (mounted) setState(() => _ten = (user['name'] ?? '').trim());
    } catch (e) {
      // Không đọc được tên - chỉ hiện lời chào chung
    }
  }

  String _loiChao() {
    final gio = DateTime.now().hour;
    if (gio < 11) return 'Chào buổi sáng';
    if (gio < 14) return 'Chào buổi trưa';
    if (gio < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  @override
  Widget build(BuildContext context) {
    final dinh = MediaQuery.paddingOf(context).top;
    final a = Appearance.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(a.radius)),
      child: StudioBackdrop(
        compact: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, dinh + 14, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Image.asset(
                      'assets/images/logo-vinhhung.png',
                      semanticLabel: 'Viettel Khu Vực',
                      frameBuilder: (context, child, frame, sync) =>
                          sync || frame != null ? child : StudioIcon(Icons.cell_tower_rounded, color: a.primary),
                      errorBuilder: (context, error, trace) =>
                          StudioIcon(Icons.cell_tower_rounded, color: a.primary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _ten.isEmpty ? _loiChao() : '${_loiChao()},',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          _ten.isEmpty ? 'Viettel Khu Vực' : _ten,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // v3.1: ảnh đại diện (đồng bộ Website) góc phải đầu trang
                  IconButton(
                    tooltip: 'Quét mã QR',
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const QrScannerScreen(),
                          ),
                        ),
                    icon: const StudioIcon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  ValueListenableBuilder<String?>(
                    valueListenable: AuthService.avatarUrl,
                    builder:
                        (context, url, _) => Container(
                          width: 44,
                          height: 44,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: .9),
                          ),
                          child: ClipOval(
                            child:
                                url != null
                                    ? CachedNetworkImage(
                                      imageUrl: url,
                                      fit: BoxFit.cover,
                                      errorWidget:
                                          (_, __, ___) => StudioIcon(
                                            Icons.person_rounded,
                                            color: a.primary,
                                          ),
                                    )
                                    : Container(
                                      color: Color.lerp(
                                        Colors.white,
                                        a.primary,
                                        .09,
                                      ),
                                      alignment: Alignment.center,
                                      child: _ten.isEmpty
                                          ? StudioIcon(Icons.person_rounded,
                                              color: a.primary, semanticLabel: 'Tài khoản')
                                          : Text(
                                              _ten.split(RegExp(r'\s+')).last.characters.first.toUpperCase(),
                                              style: TextStyle(
                                                color: a.primary,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 18,
                                              ),
                                            ),
                                    ),
                          ),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(a.radius * .7),
                child: InkWell(
                  borderRadius: BorderRadius.circular(a.radius * .7),
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => const WebViewScreen(
                                url: AppConfig.urlTimKiem,
                                title: 'Tìm kiếm',
                              ),
                        ),
                      ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        StudioIcon(Icons.search, color: a.primary, size: 22),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Tìm gói cước, sản phẩm, tin tức…',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.black54,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
