import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'ghi_chu_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import 'dart:io' show Platform;

import '../config.dart';
import '../services/auth_service.dart';
import '../widgets/icon_grid_view.dart';
import 'calculator_screen.dart';
import 'qr_scanner_screen.dart';
import '../appearance.dart';
import '../theme.dart';
import 'so_ghi_chu_screen.dart';
import 'lich_screen.dart';
import 'cham_tu_danh_sach_screen.dart';
import 'bill_cuoc_native_screen.dart';
import 'toa_do_khach_hang_screen.dart';
import 'dong_ho_bam_gio_screen.dart';
import 'den_pin_screen.dart';
import 'la_ban_screen.dart';
import '../services/cong_cu_app_service.dart';
import 'webview_screen.dart';
import 'khao_sat_danh_sach_screen.dart';

/// Tab Cộng đồng - ĐẦY ĐỦ công cụ nội bộ như menu thật trên website (không chỉ
/// 4 mục Diễn đàn/Tìm kiếm/Quay số/Bốc thăm như bản đầu). Quyền xem từng trang
/// do chính PHP kiểm tra như trên web (dùng chung phiên đăng nhập thật qua
/// app-session-login.php) - ai chưa được cấp quyền module nào thì trang đó sẽ
/// tự báo như trên web, không cần app tự giới hạn thêm.
///
/// Bảng tin dùng quyền riêng từ máy chủ. Các mục hạ tầng sau cũng là
/// NGOẠI LỆ - đây là dữ liệu vị trí hạ tầng, cần ẨN HẲN icon (không chỉ chặn
/// sau khi bấm vào) cho tới khi được Admin cấp quyền riêng
/// (hop_cap_gpon_access / cham_tu_access) - nên cần StatefulWidget để tự
/// kiểm tra quyền qua AuthService trước khi vẽ icon.
///
/// "Bản đồ số khách hàng" và "Thu thập tọa độ" KHÔNG cần app tự kiểm tra
/// quyền riêng - trang web/API phía sau (require_ban_do_khach_hang_access())
/// đã tự chặn đúng người chưa được cấp quyền rồi, giống cách các mục khác
/// trong app (Dashboard KPI, Bill cước...) đều để web/API tự lo, KHÔNG kiểm
/// tra quyền phía app - luôn hiện icon, bấm vào mới biết có được vào hay
/// không.
class CongDongTab extends StatefulWidget {
  const CongDongTab({super.key, this.hienBangTin = false});
  final bool hienBangTin;

  @override
  State<CongDongTab> createState() => _CongDongTabState();
}

class _CongDongTabState extends State<CongDongTab> {
  bool _coQuyenHopCap = false; // Mặc định ẨN - an toàn hơn là lỡ hiện nhầm
  bool _coQuyenChamTu =
      false; // Mặc định ẨN - phải được Admin cấp riêng mới chấm tủ được
  List<CongCuApp> _congCu =
      CongCuAppService.macDinh; // v3.1: công cụ xử lý File thành app độc lập

  final _search = TextEditingController();
  String _filter = '';
  String? _section;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _fold(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[àáảãạâầấẩẫậăằắẳẵặ]'), 'a')
      .replaceAll(RegExp('[èéẻẽẹêềếểễệ]'), 'e')
      .replaceAll(RegExp('[ìíỉĩị]'), 'i')
      .replaceAll(RegExp('[òóỏõọôồốổỗộơờớởỡợ]'), 'o')
      .replaceAll(RegExp('[ùúủũụưừứửữự]'), 'u')
      .replaceAll(RegExp('[ỳýỷỹỵ]'), 'y')
      .replaceAll('đ', 'd')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  void _clear() {
    _search.clear();
    setState(() {
      _filter = '';
      _section = null;
    });
  }

  void _qr() {
    FocusScope.of(context).unfocus();
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const QrScannerScreen()));
  }

  @override
  void initState() {
    super.initState();
    _kiemTraQuyen();
    _taiCongCu();
  }

  Future<void> _taiCongCu() async {
    final daLuu = await CongCuAppService.docDaLuu();
    if (mounted) setState(() => _congCu = daLuu);
    final moi = await CongCuAppService.dongBo();
    if (moi != null && mounted) setState(() => _congCu = moi);
  }

  void _moCongCu(CongCuApp a) {
    final toi = Theme.of(context).brightness == Brightness.dark;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WebViewScreen(url: a.urlMo(toi), title: a.ten),
      ),
    );
  }

  Future<void> _kiemTraQuyen() async {
    final coHopCap = await AuthService.hasHopCapAccess();
    // Có quyền dùng CƠ BẢN hoặc là Admin của module đều được thấy mục này -
    // Admin không cần được cấp thêm quyền dùng riêng (đã có quyền cao hơn).
    final coChamTu =
        await AuthService.hasChamTuAccess() ||
        await AuthService.isChamTuAdmin();
    if (mounted) {
      setState(() {
        _coQuyenHopCap = coHopCap;
        _coQuyenChamTu = coChamTu;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final congViec = [
      if (widget.hienBangTin)
        const GridModuleItem(
          icon: Icons.newspaper_rounded,
          label: 'Bảng tin điều hành',
          url: AppConfig.urlBangTin,
          mau: [Color(0xFFEE0033), Color(0xFFB6002C)],
        ),
      const GridModuleItem(
        icon: Icons.dashboard_outlined,
        label: 'Dashboard KPI',
        url: AppConfig.urlDashboardKPI,
      ),
      const GridModuleItem(
        icon: Icons.assignment_turned_in_outlined,
        label: 'Nhập kết quả giao việc',
        url: AppConfig.urlNhapKetQua,
      ),
      const GridModuleItem(
        icon: Icons.fact_check_outlined,
        label: 'Giao việc - Xem tổng hợp',
        url: AppConfig.urlGiaoViecTongHop,
      ),
      const GridModuleItem(
        icon: Icons.receipt_long_outlined,
        label: 'Kết quả Thu cước',
        url: AppConfig.urlThuCuocDashboard,
      ),
      const GridModuleItem(
        icon: Icons.summarize_outlined,
        label: 'Báo cáo công tác thu cước',
        url: AppConfig.urlBaoCaoThuCuoc,
      ),
      const GridModuleItem(
        icon: Icons.checklist_rtl,
        label: 'Checklist việc hằng ngày',
        url: AppConfig.urlChecklistHangNgay,
      ),
      GridModuleItem(
        icon: Icons.receipt_outlined,
        label: 'Bill cước & Thông báo nợ',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BillCuocNativeScreen()),
            ),
      ),
      GridModuleItem(
        icon: Icons.quiz_outlined,
        label: 'Khảo sát lý do khách hàng',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KhaoSatDanhSachScreen()),
            ),
      ),
      const GridModuleItem(
        icon: Icons.link,
        label: 'Tiện ích nội bộ',
        url: AppConfig.urlTienIchNoiBo,
      ),
      const GridModuleItem(
        icon: Icons.table_chart_outlined,
        label: 'Kho Dữ liệu bán hàng',
        url: AppConfig.urlKhoDuLieuExcel,
      ),
      const GridModuleItem(
        icon: Icons.smart_toy_outlined,
        label: 'Trợ lý KPI (AI)',
        url: AppConfig.urlTroLyKPI,
      ),
      // Trước đây gọi là "Sổ ghi chú" (nằm ở mục Tiện ích) - đổi tên và
      // chuyển sang đây theo yêu cầu, TÍNH NĂNG GIỮ NGUYÊN (vẫn đúng
      // GhiChuScreen cũ - có nhắc hẹn/loại/mức ưu tiên, phù hợp làm việc
      // hơn là 1 sổ ghi chú đơn thuần).
      GridModuleItem(
        icon: Icons.people_alt_outlined,
        label: 'Quản lý dữ liệu khách hàng',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GhiChuScreen()),
            ),
      ),
    ];

    // ĐẶT TÊN RIÊNG TỪNG ITEM (không gom vào 1 mảng rồi lấy theo index nữa)
    // - ĐÂY LÀ CHỖ ĐÃ GÂY LỖI TRƯỚC ĐÓ: code cũ lấy theo haTangMang[0]/[1]
    // cố định vị trí, nên khi thêm mục mới vào GIỮA mảng, mọi thứ bị lệch
    // hết vị trí. Đặt tên riêng từng cái để không bao giờ lặp lại lỗi này
    // nữa dù có thêm/bớt mục sau này.
    final banDoHopCap = const GridModuleItem(
      icon: Icons.map_outlined,
      label: 'Bản đồ Hộp cáp GPON',
      url: AppConfig.urlBanDoHopCap,
    );
    final banDoKhachHang = const GridModuleItem(
      icon: Icons.location_on_outlined,
      label: 'Bản đồ số khách hàng',
      url: AppConfig.urlBanDoKhachHang,
    );
    final thuThapToaDo = GridModuleItem(
      icon: Icons.gps_fixed,
      label: 'Thu thập tọa độ',
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ToaDoKhachHangScreen()),
          ),
    );
    final cabinetTools = chamTuItems(
      canUse: _coQuyenChamTu,
      openList: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ChamTuDanhSachScreen()),
      ),
    );

    // v1.3.4: quản lý Vòng quay trúng thưởng & Game thi đua Tammi ngay trong app
    const thiDua = [
      GridModuleItem(
        icon: Icons.casino_outlined,
        label: 'Quản lý Quay số',
        url: AppConfig.urlQuanLyQuaySo,
        mau: [Color(0xFFFFCB45), Color(0xFFF7B52C)],
      ),
      GridModuleItem(
        icon: Icons.sports_esports_outlined,
        label: 'Quản lý Game Tammi',
        url: AppConfig.urlQuanLyGame,
        mau: [Color(0xFFA48BF5), Color(0xFF8569E8)],
      ),
    ];
    final hocTap = [
      const GridModuleItem(
        icon: Icons.school_outlined,
        label: 'E-Learning',
        url: AppConfig.urlKhoaHoc,
      ),
      const GridModuleItem(
        icon: Icons.history,
        label: 'Lịch sử học tập',
        url: AppConfig.urlLichSuHocTap,
      ),
      const GridModuleItem(
        icon: Icons.workspace_premium_outlined,
        label: 'Chứng chỉ của tôi',
        url: AppConfig.urlChungChiCuaToi,
      ),
      const GridModuleItem(
        icon: Icons.folder_shared_outlined,
        label: 'Thư viện tài liệu',
        url: AppConfig.urlThuVienTaiLieu,
      ),
    ];
    final ungDungCongCu = [
      for (final a in _congCu)
        GridModuleItem(
          icon: a.icon,
          label: a.ten,
          mau: a.mau,
          nhan: a.nhan,
          onTap: () => _moCongCu(a),
        ),
    ];
    final tienIch = [
      GridModuleItem(
        icon: Icons.qr_code_scanner_rounded,
        label: 'Quét mã QR',
        mau: Appearance.of(context).colors,
        onTap: _qr,
      ),
      GridModuleItem(
        icon: Icons.calculate_outlined,
        label: 'Máy tính',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CalculatorScreen()),
            ),
      ),
      GridModuleItem(
        icon: Icons.note_alt_outlined,
        label: 'Sổ ghi chú',
        // Đổi sang màn Sổ ghi chú KIỂU MỚI (như iOS Notes - chữ + viết tay +
        // ghi âm), thay cho GhiChuScreen cũ (đã chuyển sang mục "Công việc &
        // KPI" với tên "Quản lý dữ liệu khách hàng"). Dữ liệu 2 bên tách
        // biệt hoàn toàn, không lẫn vào nhau.
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SoGhiChuScreen()),
            ),
      ),
      GridModuleItem(
        icon: Icons.calendar_month_outlined,
        label: 'Lịch Âm - Dương',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LichScreen()),
            ),
      ),
      GridModuleItem(
        icon: Icons.timer_outlined,
        label: 'Bấm giờ',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DongHoBamGioScreen()),
            ),
      ),
      // Đèn pin & La bàn dùng phần cứng CHỈ CÓ trên điện thoại (đèn flash,
      // cảm biến từ tính/gia tốc) - PC Windows KHÔNG CÓ các cảm biến này,
      // ẩn 2 mục này khi chạy trên Windows thay vì hiện ra rồi báo lỗi khi bấm vào.
      if (!kIsWeb && !Platform.isWindows) ...[
        GridModuleItem(
          icon: Icons.flashlight_on,
          label: 'Đèn pin',
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DenPinScreen()),
              ),
        ),
        GridModuleItem(
          icon: Icons.explore_outlined,
          label: 'La bàn',
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LaBanScreen()),
              ),
        ),
      ],
    ];

    final groups = <String, List<GridModuleItem>>{
      'Tiện ích nhanh': tienIch,
      'Công việc & KPI': congViec,
      'Học tập & Tài liệu': hocTap,
      'Hạ tầng mạng': [
        if (_coQuyenHopCap) banDoHopCap,
        banDoKhachHang,
        thuThapToaDo,
        ...cabinetTools,
      ],
      'Ứng dụng công cụ': ungDungCongCu,
      'Thi đua & Quà tặng': thiDua,
    };
    final found = <String, List<GridModuleItem>>{};
    for (final g in groups.entries) {
      if (_section != null && _section != g.key) continue;
      final hits =
          g.value
              .where(
                (item) =>
                    _filter.isEmpty ||
                    _fold(item.label).contains(_filter) ||
                    _fold(g.key).contains(_filter),
              )
              .toList();
      if (hits.isNotEmpty) found[g.key] = hits;
    }
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        title: const Text('Cộng đồng'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Mở máy quét QR',
            icon: const StudioIcon(Icons.qr_code_scanner_rounded),
            onPressed: _qr,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: TextField(
                    controller: _search,
                    onChanged:
                        (value) => setState(() {
                          _filter = _fold(value);
                          _section = null;
                        }),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Tìm nhanh công cụ',
                      prefixIcon: const StudioIcon(Icons.search_rounded),
                      suffixIcon:
                          _search.text.isEmpty
                              ? null
                              : IconButton(
                                onPressed: _clear,
                                tooltip: 'Xóa tìm kiếm',
                                icon: const StudioIcon(Icons.close_rounded),
                              ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final group in <String?>[null, ...groups.keys])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: _section == group,
                            showCheckmark: false,
                            selectedColor: Appearance.of(context).primary,
                            backgroundColor: context.mauNenThe,
                            side: BorderSide(color: context.mauVien),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                Appearance.of(context).radius,
                              ),
                            ),
                            labelStyle: TextStyle(
                              fontFamily: "Roboto",
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  _section == group
                                      ? Colors.white
                                      : colors.onSurface,
                            ),
                            label: Text(group ?? 'Tất cả'),
                            onSelected: (enabled) {
                              FocusScope.of(context).unfocus();
                              _search.clear();
                              setState(() {
                                _filter = '';
                                _section = enabled ? group : null;
                              });
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    key: ValueKey((_filter, _section)),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (found.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              StudioIcon(
                                Icons.search_off_rounded,
                                color: colors.onSurfaceVariant,
                                size: 42,
                              ),
                              const SizedBox(height: 8),
                              const Text('Không tìm thấy tiện ích phù hợp.'),
                              TextButton(
                                onPressed: _clear,
                                child: const Text('Xem tất cả'),
                              ),
                            ],
                          ),
                        ),
                      for (final group in found.entries) ...[
                        TieuDeNhom(
                          group.key,
                          moTa: group.value.length.toString(),
                        ),
                        IconGridView(items: group.value, cuonRieng: false),
                      ],
                      const SizedBox(height: 98),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// Không đưa mục bị ẩn vào cả kết quả tìm kiếm. Máy chủ kiểm tra lại
/// phiên, quyền người dùng và quyền trên từng đề xuất trước khi lưu.
@visibleForTesting
List<GridModuleItem> chamTuItems({
  required bool canUse,
  required VoidCallback openList,
}) {
  if (!canUse) return const [];
  return [
    const GridModuleItem(
      icon: Icons.map_rounded,
      label: 'Bản đồ chấm tủ',
      url: AppConfig.urlBanDoChamTu,
      mau: [Color(0xFF008B87), Color(0xFF006A75)],
    ),
    const GridModuleItem(
      icon: Icons.add_location_alt_rounded,
      label: 'Chấm tủ mới',
      url: AppConfig.urlChonViTriChamTu,
      mau: [Color(0xFFEE0033), Color(0xFFB6002C)],
    ),
    GridModuleItem(
      icon: Icons.fact_check_outlined,
      label: 'Danh sách chấm tủ',
      onTap: openList,
    ),
  ];
}
