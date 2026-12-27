import '../widgets/windows_workspace.dart';
import '../icon_collection.dart';
import '../widgets/ask_mascot.dart';
import '../widgets/studio_icon.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io' show Platform;
import '../services/access_status.dart';
import '../services/version_service.dart';
import '../services/workspace_access.dart';
import 'update_dialog.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'trangchu_tab.dart';
import 'congdong_tab.dart';
import 'chat/chat_list_screen.dart';
import 'account_tab.dart';
import 'biometric_lock_screen.dart';
import 'webview_screen.dart';
import '../config.dart';
import '../services/auth_service.dart';
import '../services/bang_tin_service.dart';
import '../services/chat_service.dart';
import '../services/fcm_service.dart';
import '../services/connectivity_service.dart';
import '../appearance.dart';
import '../theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tabHienTai = 0;
  bool? _windowsRail;

  Future<void> _loadWindowsRail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted && _windowsRail == null) setState(() {
        _windowsRail = prefs.getBool('windows_nav_expanded');
      });
    } catch (_) {}
  }

  Future<void> _saveWindowsRail(bool value) async {
    setState(() => _windowsRail = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('windows_nav_expanded', value);
    } catch (_) {}
  }
  final _opened = <int>{0};

  void _select(int index) {
    if (index == _tabHienTai ||
        _dangKhoa ||
        ModalRoute.of(context)?.isCurrent != true)
      return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tabHienTai = index;
      _opened.add(index);
    });
    if (index == 2) _capNhatSoTinChuaDoc();
    if (index < 2) _kiemTraBangTin();
  }

  int _tongTinChuaDoc = 0;
  Timer? _timerChuaDoc;

  // TỰ KHÓA LẠI khi để app ở nền quá lâu (chỉ áp dụng nếu đã bật vân tay):
  // trước đây chỉ khóa lúc MỞ APP LẦN ĐẦU - để máy ở bàn, người khác mở lại
  // app từ đa nhiệm là vào thẳng dữ liệu nội bộ, Chat.
  static const _thoiGianTuKhoa = Duration(minutes: 3);
  DateTime? _vaoNenLuc;
  bool _dangKhoa = false;

  // Dùng IndexedStack để giữ trạng thái từng tab khi chuyển qua lại (VD Chat
  // không bị load lại danh sách hội thoại mỗi lần chuyển tab)
  List<Widget> get _tabs => [
    TrangChuTab(
      catalog: _catalog,
      onRetryCatalog: _kiemTraBangTin,
      hienBangTin: _hienBangTin,
      onRetryNews: _newsError ? _kiemTraBangTin : null,
      openNews: _moBangTin,
    ),
    CongDongTab(
      hienBangTin: _hienBangTin,
      onRetryNews: _newsError ? _kiemTraBangTin : null,
      openNews: _moBangTin,
      refresh: _refreshMenu,
      active: _vaoNenLuc == null && _tabHienTai == 1,
    ),
    const ChatListScreen(),
    const TaiKhoanTab(),
  ];

  WorkspaceAccess? _catalog;
  bool _hienBangTin = false;
  bool _newsError = false;
  bool _openingNews = false;
  int _refreshMenu = 0;
  DateTime _lastVersionCheck = DateTime.now();
  int _luotKiemTra = 0;
  Timer? _timerBangTin;

  void _theoDoiBangTin() {
    _timerBangTin?.cancel();
    _kiemTraBangTin();
    _timerBangTin = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_tabHienTai < 2 && !_dangKhoa && ModalRoute.of(context)?.isCurrent == true) {
        _kiemTraBangTin();
      }
    });
  }

  Future<void> _kiemTraBangTin() async {
    if (_openingNews) return;
    final luot = ++_luotKiemTra;
    if (_tabHienTai == 1) setState(() => _refreshMenu++);
    if (_tabHienTai == 0) {
      WorkspaceAccess.load().then((catalog) {
        if (mounted && luot == _luotKiemTra) {
          setState(() => _catalog = catalog);
        }
      });
    }
    final status = await BangTinService.check();
    if (mounted && luot == _luotKiemTra) _updateNews(status);
  }

  void _updateNews(AccessStatus status) {
    setState(() {
      _hienBangTin = status == AccessStatus.ok;
      _newsError = status == AccessStatus.network || status == AccessStatus.invalid;
    });
  }

  Future<void> _moBangTin() async {
    if (_openingNews || _dangKhoa || !_hienBangTin) return;
    _openingNews = true;
    final luot = ++_luotKiemTra;
    final status = await BangTinService.check();
    _openingNews = false;
    if (!mounted || _dangKhoa || luot != _luotKiemTra ||
        ModalRoute.of(context)?.isCurrent != true) return;
    _updateNews(status);
    if (status != AccessStatus.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status.message)),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const WebViewScreen(
        url: AppConfig.urlBangTin, title: 'Bảng tin điều hành',
      ),
    ));
    if (mounted && _vaoNenLuc == null) _kiemTraBangTin();
  }

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) _loadWindowsRail();
    WidgetsBinding.instance.addObserver(this);
    FcmService.datSanSangMoThongBao(
      true,
    ); // đã qua màn khóa - được mở Chat từ thông báo
    _capNhatSoTinChuaDoc();
    _batDemChuaDoc();
    _theoDoiBangTin();
  }

  /// Kiểm tra số tin chưa đọc định kỳ - để hiện chấm đỏ trên icon "Chat nội
  /// bộ" kể cả khi đang KHÔNG ở tab Chat (VD đang xem Trang chủ/Cộng đồng).
  void _batDemChuaDoc() {
    _timerChuaDoc?.cancel();
    _timerChuaDoc = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _capNhatSoTinChuaDoc(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // TIẾT KIỆM PIN & DỮ LIỆU: trước đây vẫn gọi máy chủ mỗi 10 giây kể cả
      // khi app đang ở nền/tắt màn hình. Nay dừng hẳn, mở lại mới chạy tiếp.
      _vaoNenLuc ??= DateTime.now();
      _timerChuaDoc?.cancel();
      _timerChuaDoc = null;
      _timerBangTin?.cancel();
      ++_luotKiemTra;
      FcmService.datSanSangMoThongBao(false);
      setState(() => _hienBangTin = false);
    } else if (state == AppLifecycleState.resumed) {
      final luc = _vaoNenLuc;
      _vaoNenLuc = null;
      _capNhatSoTinChuaDoc();
      _batDemChuaDoc();
      _theoDoiBangTin();
      if (luc != null && !_dangKhoa) _sauKhiTroLai(luc);
    }
  }

  Future<void> _sauKhiTroLai(DateTime luc) async {
    if (DateTime.now().difference(luc) >= _thoiGianTuKhoa) {
      await _khoaLaiNeuCan();
    }
    if (!mounted || _dangKhoa || _vaoNenLuc != null) return;
    FcmService.datSanSangMoThongBao(true);
    final now = DateTime.now();
    if (!Platform.isAndroid || ModalRoute.of(context)?.isCurrent != true ||
        now.difference(_lastVersionCheck) <
            const Duration(hours: AppConfig.backgroundSyncHours)) return;
    _lastVersionCheck = now;
    final info = await VersionService.checkForUpdate();
    if (info == null || !mounted || _dangKhoa || _vaoNenLuc != null ||
        ModalRoute.of(context)?.isCurrent != true) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: !info.forceUpdate,
      builder: (_) => UpdateDialog(info: info),
    );
  }

  Future<void> _khoaLaiNeuCan() async {
    if (_dangKhoa || !mounted) return;
    if (!await AuthService.isBiometricEnabled()) return;
    if (!mounted || _dangKhoa) return;
    _dangKhoa = true;
    FcmService.datSanSangMoThongBao(false);
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const BiometricLockScreen(moKhoaTaiCho: true),
      ),
    );
    _dangKhoa = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FcmService.datSanSangMoThongBao(false);
    _timerChuaDoc?.cancel();
    _timerBangTin?.cancel();
    super.dispose();
  }

  Future<void> _capNhatSoTinChuaDoc() async {
    try {
      final ds = await ChatService.getConversations();
      final tong = ds.fold<int>(0, (a, c) => a + c.soTinChuaDoc);
      if (mounted && tong != _tongTinChuaDoc)
        setState(() => _tongTinChuaDoc = tong);
    } catch (e) {
      // Lỗi mạng tạm thời - bỏ qua, thử lại ở lần định kỳ kế tiếp
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final desktop = isWindowsWorkspace(context);
    final desktopExpanded = MediaQuery.sizeOf(context).width >= 850 &&
        (_windowsRail ?? true);
    final wide =
        MediaQuery.sizeOf(context).width >= 840 &&
        MediaQuery.sizeOf(context).height >= 400;
    final scheme = Theme.of(context).colorScheme;
    final a = Appearance.of(context);
    final accent = a.accent;
    return CallbackShortcuts(
      bindings: {
        for (final pair in [
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3,
          LogicalKeyboardKey.digit4,
        ].asMap().entries)
          SingleActivator(pair.value, control: true): () => _select(pair.key),
      },
      child: Focus(
        autofocus: true,
        canRequestFocus: true,
        child: Scaffold(
          body: Row(
            children: [
              if (desktop)
                WindowsSidebar(
                  selected: _tabHienTai, unread: _tongTinChuaDoc,
                  expanded: desktopExpanded, onSelect: _select,
                  onToggle: () {
                    if (MediaQuery.sizeOf(context).width >= 850) {
                      _saveWindowsRail(!desktopExpanded);
                    }
                  },
                )
              else if (wide) ...[
                NavigationRail(
                  groupAlignment: -.72,
                  selectedIndex: _tabHienTai,
                  onDestinationSelected: _select,
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: context.mauNenThe,
                  selectedIconTheme: const IconThemeData(color: Colors.white),
                  indicatorColor: a.primary,
                  indicatorShape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(a.radius * .8),
                  ),
                  selectedLabelTextStyle: TextStyle(
                    fontFamily: "Roboto",
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                  leading: Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/images/logo-vinhhung.png',
                        width: 42,
                        height: 42,
                      ),
                    ),
                  ),
                  destinations: [
                    const NavigationRailDestination(
                      icon: _NavIcon(Icons.home_outlined),
                      selectedIcon: StudioIcon(Icons.home_rounded),
                      label: Text('Trang chủ'),
                    ),
                    const NavigationRailDestination(
                      icon: _NavIcon(Icons.grid_view_outlined),
                      selectedIcon: StudioIcon(Icons.grid_view_rounded),
                      label: Text('Cộng đồng'),
                    ),
                    NavigationRailDestination(
                      icon: _iconChatCoBadge(Icons.forum_outlined),
                      selectedIcon: _iconChatCoBadge(Icons.forum_rounded),
                      label: const Text('Chat'),
                    ),
                    const NavigationRailDestination(
                      icon: _NavIcon(Icons.person_outline_rounded),
                      selectedIcon: StudioIcon(Icons.person_rounded),
                      label: Text('Tài khoản'),
                    ),
                  ],
                ),
                VerticalDivider(width: 1, color: context.mauVien),
              ],
              Expanded(
                child: AnimatedBuilder(
                  animation: connectivityService,
                  builder: (context, _) {
                    final ngoaiTuyen = !connectivityService.dangOnline;
                    return Column(
                      children: [
                        if (ngoaiTuyen)
                          Container(
                            width: double.infinity,
                            color: Colors.orange.shade800,
                            padding: EdgeInsets.fromLTRB(
                              12,
                              MediaQuery.paddingOf(context).top + 6,
                              12,
                              7,
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                StudioIcon(
                                  Icons.cloud_off_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Đang ngoại tuyến. Một số chức năng cần kết nối mạng.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          key: const ValueKey('noi-dung-cac-tab'),
                          child: MediaQuery.removePadding(
                            context: context,
                            removeTop: ngoaiTuyen,
                            child: IndexedStack(
                              index: _tabHienTai,
                              children: [
                                for (int i = 0; i < tabs.length; i++)
                                  TickerMode(
                                    enabled: i == _tabHienTai,
                                    child: ExcludeFocus(
                                      excluding: i != _tabHienTai,
                                      child: _opened.contains(i)
                                          ? tabs[i]
                                          : const SizedBox.shrink(),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          // Nút nổi Trợ lý AI - bấm vào đâu, lúc nào cũng gọi được, không cần
          // chui vào tận tab Cộng đồng mới thấy. Ẩn ở tab Chat nội bộ (index 2)
          // vì nút nổi dễ che mất khung soạn tin nhắn ở đó. Cũng ẩn nếu người
          // dùng đã tự TẮT trong Tài khoản > Cài đặt (đỡ che tầm nhìn khi không cần).
          floatingActionButton: AnimatedBuilder(
            animation: hoiDapBubbleController,
            builder: (context, _) {
              if (_tabHienTai == 2 ||
                  MediaQuery.viewInsetsOf(context).bottom > 0 ||
                  !hoiDapBubbleController.hienThi)
                return const SizedBox.shrink();
              if (desktop) {
                return FloatingActionButton.small(
                  tooltip: 'Hỏi đáp tự động',
                  onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const WebViewScreen(url: AppConfig.urlHoiDap,
                      title: 'Hỏi đáp tự động'),
                  )),
                  child: const Icon(Icons.support_agent_rounded),
                );
              }
              return AskMascot(
                animate: a.motion,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const WebViewScreen(
                      url: AppConfig.urlHoiDap,
                      title: 'Hỏi đáp tự động',
                    ),
                  ),
                ),
              );
            },
          ),
          // v3.1: thanh điều hướng Material 3 – icon to, nền "viên thuốc" nổi bật ở mục đang chọn
          bottomNavigationBar: desktop || wide
              ? null
              : NavigationBarTheme(
                  data: NavigationBarThemeData(
                    height: 68,
                    backgroundColor: context.mauNenThe,
                    surfaceTintColor: Colors.transparent,
                    indicatorColor: a.primary,
                    indicatorShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(a.radius * .8),
                    ),
                    iconTheme: WidgetStateProperty.resolveWith(
                      (s) => IconThemeData(
                        size: 27,
                        color: s.contains(WidgetState.selected)
                            ? Colors.white
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    labelTextStyle: WidgetStateProperty.resolveWith(
                      (s) => TextStyle(
                        fontFamily: "Roboto",
                        fontSize: MediaQuery.sizeOf(context).width < 355
                            ? 10.5
                            : 12,
                        fontWeight: s.contains(WidgetState.selected)
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: s.contains(WidgetState.selected)
                            ? accent
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  child: NavigationBar(
                    selectedIndex: _tabHienTai,
                    elevation: 8,
                    shadowColor: Colors.black26,
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysShow,
                    onDestinationSelected: _select,
                    destinations: [
                      const NavigationDestination(
                        icon: _NavIcon(Icons.home_outlined),
                        selectedIcon: StudioIcon(Icons.home_rounded),
                        label: 'Trang chủ',
                      ),
                      const NavigationDestination(
                        icon: _NavIcon(Icons.grid_view_outlined),
                        selectedIcon: StudioIcon(Icons.grid_view_rounded),
                        label: 'Cộng đồng',
                      ),
                      NavigationDestination(
                        icon: _iconChatCoBadge(Icons.forum_outlined),
                        selectedIcon: _iconChatCoBadge(Icons.forum_rounded),
                        label: 'Chat',
                      ),
                      const NavigationDestination(
                        icon: _NavIcon(Icons.person_outline_rounded),
                        selectedIcon: StudioIcon(Icons.person_rounded),
                        label: 'Tài khoản',
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _iconChatCoBadge(IconData icon) {
    final child = icon == Icons.forum_outlined
        ? _NavIcon(icon)
        : StudioIcon(icon);
    if (_tongTinChuaDoc <= 0) return child;
    return Badge(
      label: Text(_tongTinChuaDoc > 99 ? '99+' : '$_tongTinChuaDoc'),
      backgroundColor: Theme.of(context).colorScheme.error,
      textColor: Theme.of(context).colorScheme.onError,
      child: child,
    );
  }
}

class _NavIcon extends StatelessWidget {
  const _NavIcon(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return StudioIcon(
      icon,
      color: a.collection == IconCollection.classic
          ? null
          : a.collection.ink(icon, a.dark),
    );
  }
}
