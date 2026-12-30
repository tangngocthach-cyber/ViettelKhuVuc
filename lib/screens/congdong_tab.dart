import '../widgets/site_map_list.dart';
import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'ghi_chu_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import 'dart:io' show Platform;

import '../config.dart';
import '../services/workspace_access.dart';
import '../services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/access_status.dart';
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

/// Chỉ đưa chức năng được máy chủ xác nhận vào danh sách và tìm kiếm.
class CongDongTab extends StatefulWidget {
  const CongDongTab({super.key, this.hienBangTin = false, this.onRetryNews, this.openNews, this.refresh = 0, this.active = true});
  final bool hienBangTin;
  final VoidCallback? onRetryNews;
  final VoidCallback? openNews;
  final int refresh;
  final bool active;

  @override
  State<CongDongTab> createState() => _CongDongTabState();
}

class _CongDongTabState extends State<CongDongTab> {
  WorkspaceAccess? _access;
  bool allows(String key) => _access?.allows(key) == true;
  bool get _coQuyenHopCap => allows('hopCap');
  bool get _coQuyenChamTu => allows('chamTu');
  List<CongCuApp> _congCu = const [];
  bool _toolError = false;
  bool _toolLoading = true;
  int _epoch = 0;

  final _search = TextEditingController();

  // Chỉ lưu mã lối tắt. Mọi lần hiển thị đều đối chiếu danh mục hiện hành.
  String? _owner;
  SharedPreferences? _prefs;
  List<String> _pinned = [];
  List<String> _recent = [];

  Future<void> _loadShortcuts() async {
    try {
      final user = await AuthService.getCurrentUser();
      final id = int.tryParse(user['id'] ?? '') ?? 0;
      if (id <= 0) return;
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _owner = 'modules_$id';
        _prefs = prefs;
        _pinned = prefs.getStringList('${_owner}_pins') ?? [];
        _recent = prefs.getStringList('${_owner}_recent') ?? [];
      });
    } catch (_) {
      // Không ảnh hưởng khả năng dùng menu khi bộ nhớ chưa sẵn sàng.
    }
  }

  Future<void> _remember(GridModuleItem module, {bool pin = false}) async {
    final owner = _owner;
    final prefs = _prefs;
    if (owner == null || prefs == null) return;
    final key = module.shortcutKey;
    final list = pin ? _pinned : _recent;
    final remove = pin && list.contains(key);
    final next = [if (!remove) key, ...list.where((value) => value != key)]
        .take(pin ? 12 : 6).toList();
    setState(() {
      if (pin) {
        _pinned = next;
        if (next.isEmpty && _section == 'Đã ghim') _section = null;
      } else {
        _recent = next;
      }
    });
    if (pin) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(
          remove ? 'Đã bỏ ghim ${module.label}' : 'Đã ghim ${module.label}',
        )));
    }
    try {
      await prefs.setStringList('${owner}_${pin ? 'pins' : 'recent'}', next);
    } catch (_) {
      // Lối tắt vẫn dùng được cho phiên hiện tại.
    }
  }

  bool _showSiteMap = false;
  bool _mapAccessFresh = false;
  bool _mapToolsFresh = false;
  bool _expandMap = true;
  int _mapRevision = 0;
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
    _loadShortcuts();
    _refresh();
  }

  @override
  void didUpdateWidget(CongDongTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh || oldWidget.active != widget.active) {
      _refresh();
    }
  }

  void _refresh() {
    final epoch = ++_epoch;
    _mapAccessFresh = false;
    _mapToolsFresh = false;
    if (_showSiteMap && mounted) setState(() {});
    if (!widget.active) {
      _access = null;
      return;
    }
    _kiemTraQuyen(epoch);
    _taiCongCu(epoch);
  }

  Future<void> _taiCongCu(int epoch) async {
    final moi = await CongCuAppService.dongBo();
    final tools = moi ?? await CongCuAppService.docDaLuu();
    if (!mounted || epoch != _epoch) return;
    setState(() {
      _congCu = tools ?? const [];
      _toolError = moi == null;
      _mapToolsFresh = moi != null;
      _toolLoading = false;
    });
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

  Future<void> _kiemTraQuyen(int epoch) async {
    final result = await WorkspaceAccess.load();
    if (!mounted || epoch != _epoch) return;
    setState(() { _access = result; _mapAccessFresh = result.status == AccessStatus.ok; });
  }

  @override
  Widget build(BuildContext context) {
    final congViec = [
      if (const ['kpi', 'result', 'tasks', 'billing', 'billingReport',
          'checklist', 'bill', 'survey', 'crm', 'chamTu', 'customerMap',
          'hopCap', 'warehouse', 'assistant', 'tools'].any(allows))
        const GridModuleItem(
          icon: Icons.task_alt_rounded,
          label: 'Việc của tôi',
          url: '${AppConfig.baseUrl}/viec-cua-toi.php?app=1',
        ),
      if (widget.hienBangTin)
        GridModuleItem(
          onTap: widget.openNews,
          icon: Icons.newspaper_rounded,
          label: 'Bảng tin điều hành',
          url: AppConfig.urlBangTin,
          mau: [Color(0xFFEE0033), Color(0xFFB6002C)],
        ),
      if (allows('kpi'))
        const GridModuleItem(
          icon: Icons.dashboard_outlined,
          label: 'Dashboard KPI',
          url: AppConfig.urlDashboardKPI,
        ),
      if (allows('result'))
        const GridModuleItem(
          icon: Icons.assignment_turned_in_outlined,
          label: 'Nhập kết quả giao việc',
          url: AppConfig.urlNhapKetQua,
        ),
      if (allows('tasks'))
        const GridModuleItem(
          icon: Icons.fact_check_outlined,
          label: 'Giao việc - Xem tổng hợp',
          url: AppConfig.urlGiaoViecTongHop,
        ),
      if (allows('billing'))
        const GridModuleItem(
          icon: Icons.receipt_long_outlined,
          label: 'Kết quả Thu cước',
          url: AppConfig.urlThuCuocDashboard,
        ),
      if (allows('billingReport'))
        const GridModuleItem(
          icon: Icons.summarize_outlined,
          label: 'Báo cáo công tác thu cước',
          url: AppConfig.urlBaoCaoThuCuoc,
        ),
      if (allows('checklist'))
        const GridModuleItem(
          icon: Icons.checklist_rtl,
          label: 'Checklist việc hằng ngày',
          url: AppConfig.urlChecklistHangNgay,
        ),
      if (allows('bill'))
        GridModuleItem(
          icon: Icons.receipt_outlined,
          label: 'Bill cước & Thông báo nợ',
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BillCuocNativeScreen()),
              ),
        ),
      if (allows('survey'))
        GridModuleItem(
          icon: Icons.quiz_outlined,
          label: 'Khảo sát lý do khách hàng',
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const KhaoSatDanhSachScreen()),
              ),
        ),
      if (allows('tools'))
        const GridModuleItem(
          icon: Icons.link,
          label: 'Tiện ích nội bộ',
          url: AppConfig.urlTienIchNoiBo,
        ),
      if (allows('warehouse'))
        const GridModuleItem(
          icon: Icons.table_chart_outlined,
          label: 'Kho Dữ liệu bán hàng',
          url: AppConfig.urlKhoDuLieuExcel,
        ),
      if (allows('assistant'))
        const GridModuleItem(
          icon: Icons.smart_toy_outlined,
          label: 'Trợ lý KPI (AI)',
          url: AppConfig.urlTroLyKPI,
        ),
      if (allows('crm'))
        const GridModuleItem(
          icon: Icons.contact_page_outlined,
          label: 'CRM của tôi',
          url: '${AppConfig.baseUrl}/crm-cua-toi.php',
        ),
      GridModuleItem(
        icon: Icons.people_alt_outlined,
        label: 'Ghi chú khách hàng trên máy',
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
    final thiDua = [
      if (allows('lottery'))
        GridModuleItem(
          icon: Icons.casino_outlined,
          label: 'Quay số · Đăng nhập riêng',
          url: AppConfig.urlQuanLyQuaySo,
          mau: [Color(0xFFFFCB45), Color(0xFFF7B52C)],
        ),
      if (allows('game'))
        GridModuleItem(
          icon: Icons.sports_esports_outlined,
          label: 'Game · Đăng nhập riêng',
          url: AppConfig.urlQuanLyGame,
          mau: [Color(0xFFA48BF5), Color(0xFF8569E8)],
        ),
    ];
    final hocTap = [
      if (allows('courses'))
        const GridModuleItem(
          icon: Icons.school_outlined,
          label: 'E-Learning',
          url: AppConfig.urlKhoaHoc,
        ),
      if (allows('history'))
        const GridModuleItem(
          icon: Icons.history,
          label: 'Lịch sử học tập',
          url: AppConfig.urlLichSuHocTap,
        ),
      if (allows('certificates'))
        const GridModuleItem(
          icon: Icons.workspace_premium_outlined,
          label: 'Chứng chỉ của tôi',
          url: AppConfig.urlChungChiCuaToi,
        ),
      if (allows('library'))
        const GridModuleItem(
          icon: Icons.folder_shared_outlined,
          label: 'Thư viện tài liệu',
          url: AppConfig.urlThuVienTaiLieu,
        ),
    ];
    // Respect a server-side shutdown of the tools list, including the cached empty state.
    final ungDungCongCu = [
      if (_congCu.any((a) => a.ma == 'trung-tam-phan-mem'))
        const GridModuleItem(
          moduleId: 'tool:trung-tam-phan-mem',
          icon: Icons.widgets_outlined,
          label: 'Trung tâm phần mềm',
          mau: [Color(0xFFDE0C37), Color(0xFFA30024)],
          nhan: 'Mới',
          url: AppConfig.urlTrungTamPhanMem,
        ),
      for (final a in _congCu.where((a) => a.ma != 'android-thach' && a.ma != 'trung-tam-phan-mem' &&
          a.ten.trim().toLowerCase() != 'android thạch'))
        GridModuleItem(
          moduleId: 'tool:${a.ma}',
          icon: a.icon,
          label: a.ten,
          mau: a.mau,
          nhan: a.nhan,
          onTap: () => _moCongCu(a),
        ),
    ];
    final tienIch = [
      const GridModuleItem(
        icon: Icons.menu_book_outlined,
        label: 'Trung tâm Hướng dẫn',
        url: AppConfig.urlTrungTamHuongDan,
      ),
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
        // KPI" với tên "Ghi chú khách hàng trên máy"). Dữ liệu 2 bên tách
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
        if (allows('customerMap')) ...[banDoKhachHang, thuThapToaDo],
        ...cabinetTools,
      ],
      'Ứng dụng công cụ': ungDungCongCu,
      'Thi đua & Quà tặng': thiDua,
    };
    final visibleGroups = !_showSiteMap ? groups : <String, List<GridModuleItem>>{
      for (final entry in groups.entries)
        if (entry.key == 'Tiện ích nhanh' || (entry.key == 'Ứng dụng công cụ' ? _mapToolsFresh && _mapAccessFresh : _mapAccessFresh))
          entry.key: entry.value,
    };
    final index = <String, GridModuleItem>{
      for (final list in visibleGroups.values)
        for (final item in list) item.shortcutKey: item,
    };
    final shortcuts = {
      'Đã ghim': [for (final key in _pinned) if (index.containsKey(key)) index[key]!],
      'Gần đây': [for (final key in _recent) if (index.containsKey(key)) index[key]!],
    };
    final found = <String, List<GridModuleItem>>{};
    if (_section != null && shortcuts.containsKey(_section)) {
      final hits = shortcuts[_section]!;
      if (hits.isNotEmpty) found[_section!] = hits;
    }
    for (final g in visibleGroups.entries) {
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
            tooltip: _showSiteMap ? 'Hiển thị dạng lưới' : 'Sơ đồ ứng dụng',
            icon: Icon(_showSiteMap ? Icons.grid_view_rounded : Icons.account_tree_outlined),
            onPressed: () => setState(() { _showSiteMap = !_showSiteMap; _section = null; }),
          ),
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
                      hintText: _owner == null ? 'Tìm nhanh công cụ' : 'Tìm công cụ · Giữ để ghim',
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
                      for (final group in <String?>[
                        null,
                        for (final item in shortcuts.entries)
                          if (item.value.isNotEmpty || item.key == _section) item.key,
                        ...visibleGroups.keys,
                      ])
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
                if (_showSiteMap)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Wrap(spacing: 8, runSpacing: 4, children: [
                      TextButton.icon(
                        icon: const Icon(Icons.account_tree_outlined),
                        label: Text('${found.values.fold<int>(0, (n, items) => n + items.length)} chức năng'),
                        onPressed: _clear,
                      ),
                      TextButton(onPressed: () => setState(() { _expandMap = true; _mapRevision++; }), child: const Text('Mở tất cả')),
                      TextButton(onPressed: () => setState(() { _expandMap = false; _mapRevision++; }), child: const Text('Thu gọn')),
                      TextButton.icon(icon: const Icon(Icons.menu_book_outlined), label: const Text('Hướng dẫn'), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WebViewScreen(url: '${AppConfig.baseUrl}/huong-dan/so-do-trang/index.html?app=1', title: 'Hướng dẫn sơ đồ trang')))),
                    ]),
                  ),
                Expanded(
                  child: ListView(
                    key: ValueKey((_filter, _section)),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (widget.onRetryNews != null &&
                          (_filter.isEmpty || 'bangtin'.contains(_filter)) &&
                          (_section == null || _section == 'Công việc & KPI'))
                        ListTile(
                          title: const Text('Bảng tin · Chưa xác minh quyền'),
                          trailing: const Icon(Icons.refresh_rounded),
                          onTap: widget.onRetryNews,
                        ),
                      if (_filter.isEmpty && _access != null &&
                          _access!.status != AccessStatus.ok)
                        ListTile(
                          title: const Text('Quyền công việc'),
                          subtitle: Text(_access!.status.message),
                          trailing: const Icon(Icons.refresh_rounded),
                          onTap: _refresh,
                        ),
                      if (found.isEmpty && _section != 'Ứng dụng công cụ')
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
                        if (_showSiteMap)
                          SiteMapSection(
                            key: ValueKey((group.key, _mapRevision, _filter)),
                            title: group.key,
                            items: group.value,
                            open: _filter.isNotEmpty || _expandMap,
                            onOpen: (item) => _remember(item),
                            onPin: _owner == null ? null : (item) => _remember(item, pin: true),
                          )
                        else ...[
                          TieuDeNhom(group.key, moTa: group.value.length.toString()),
                          IconGridView(items: group.value, cuonRieng: false,
                            onOpen: (item) => _remember(item),
                            onPin: _owner == null ? null : (item) => _remember(item, pin: true),
                          ),
                        ],
                      ],
                      if (_filter.isEmpty && !_toolLoading &&
                          (_section == null || _section == 'Ứng dụng công cụ') &&
                          (_toolError || _congCu.isEmpty))
                        ListTile(
                          title: const Text('Ứng dụng công cụ'),
                          subtitle: Text(_toolError
                              ? _congCu.isEmpty
                                  ? 'Chưa tải được danh mục. Chạm để thử lại.'
                                  : 'Chưa thể cập nhật. Đang dùng danh mục đã lưu.'
                              : 'Hiện không có công cụ nào được bật.'),
                          trailing: const Icon(Icons.refresh_rounded),
                          onTap: _refresh,
                        ),
                      if (_toolLoading && _section == 'Ứng dụng công cụ')
                        const LinearProgressIndicator(),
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
