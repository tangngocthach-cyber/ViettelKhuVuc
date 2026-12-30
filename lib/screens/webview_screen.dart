import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, DeviceOrientation, SystemChrome, SystemUiMode;
import '../services/voice_question.dart';
import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:image_picker/image_picker.dart';
import '../services/chon_tep_service.dart';
import 'package:share_plus/share_plus.dart';
import '../config.dart';
import '../services/auth_service.dart';
import '../appearance.dart';
import '../theme.dart';
import '../utils/chu_quyen_web.dart';
import '../utils/an_toan.dart';
import '../utils/workspace_web.dart';
import '../widgets/workspace_file.dart';
import '../widgets/utility_kit.dart';
import 'webview_screen_windows.dart';

/// Màn hình dùng CHUNG cho MỌI module lấy dữ liệu từ website thật (Sản phẩm,
/// Tin tức, Chính sách, Diễn đàn, Tìm kiếm, Quay số, Bốc thăm...) - đúng yêu
/// cầu: KHÔNG dựng lại giao diện riêng, mở thẳng trang thật qua WebView.
///
/// QUAN TRỌNG: TỰ ĐỘNG xin 1 "vé" đăng nhập tạm rồi đi qua trang
/// app-session-login.php TRƯỚC khi vào URL đích - để có phiên đăng nhập web
/// thật giống hệt như đăng nhập tay (Diễn đàn, các trang cần đăng nhập mới
/// dùng được, không cần đăng nhập lại lần 2 trong app).
///
/// HỖ TRỢ ĐA NỀN TẢNG: đây CHỈ LÀ LỚP "ĐIỀU HƯỚNG" chọn đúng implementation
/// theo hệ điều hành - `webview_flutter` (dùng cho Android) KHÔNG hỗ trợ
/// Windows, nên trên Windows phải dùng hẳn 1 lớp RIÊNG
/// (WebViewScreenWindows, xem file webview_screen_windows.dart) với API
/// hoàn toàn khác (webview_windows, dùng lõi Edge WebView2). Các trang học
/// tập và tài liệu dùng chung WorkspaceWeb để giữ vai trò truy cập của PHP.
class WebViewScreen extends StatelessWidget {
  final String url;
  final String title;
  const WebViewScreen({super.key, required this.url, required this.title});

  // Trang tài liệu giữ hướng người dùng đang chọn. Trả lại mặc định của
  // thiết bị khi thoát, kể cả khi người dùng mở app từ màn hình ngang.
  static Future<void> setStageChrome(String? mode) async {
    if (mode != null && mode != 'landscape' && mode != 'full') return;
    await Future.wait<void>([
      SystemChrome.setPreferredOrientations(
        mode == 'landscape'
            ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
            : const <DeviceOrientation>[],
      ),
      SystemChrome.setEnabledSystemUIMode(
        mode == null ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final page = WorkspaceWeb.embedded(url, Theme.of(context).brightness == Brightness.dark);
    if (!kIsWeb && Platform.isWindows) {
      return WebViewScreenWindows(url: page, title: title);
    }
    return _WebViewScreenMobile(url: page, title: title);
  }
}

class _WebViewScreenMobile extends StatefulWidget {
  final String url;
  final String title;
  const _WebViewScreenMobile({required this.url, required this.title});

  @override
  State<_WebViewScreenMobile> createState() => _WebViewScreenMobileState();
}

class _WebViewScreenMobileState extends State<_WebViewScreenMobile> {
  late final WebViewController _controller;
  Uri? _stagePage;
  int _stageVersion = 0;

  void _setStage(Uri? page, {bool disposing = false}) {
    if (!mounted || page == _stagePage) return;
    if (disposing) {
      _stagePage = null;
    } else {
      setState(() => _stagePage = page);
    }
    // Thiết bị có thể từ chối xoay hoặc ẩn thanh hệ thống. Vẫn giữ
    // chế độ chiếu trong WebView và cho phép thoát bằng nút Quay lại.
    unawaited(WebViewScreen.setStageChrome(WorkspaceWeb.stageMode(page))
        .catchError((Object _) {}));
  }

  void _leaveStage({bool disposing = false, bool tellPage = false}) {
    _stageVersion++;
    final page = _stagePage;
    if (page == null) return;
    _setStage(null, disposing: disposing);
    if (tellPage && _trangCuaSite) {
      final script = WorkspaceWeb.leaveStage(page);
      if (script != null) {
        unawaited(_controller.runJavaScript(script).catchError((Object _) {}));
      }
    }
  }

  Future<void> _stageMessage(String command) async {
    const commands = {'landscape', 'full', 'exit'};
    if (!mounted || !Platform.isAndroid || !_trangCuaSite ||
        !commands.contains(command)) return;
    final version = ++_stageVersion;
    if (command == 'exit' && _stagePage == null) return;
    try {
      final page = Uri.tryParse(await _controller.currentUrl() ?? '')?.removeFragment();
      final check = WorkspaceWeb.stageCheck(page, command);
      if (check == null || !mounted || version != _stageVersion) return;
      final ok = await _controller.runJavaScriptReturningResult(check);
      if (!mounted || version != _stageVersion || !_trangCuaSite ||
          (ok != true && ok != 'true')) return;
      if (command == 'exit') {
        _leaveStage();
      } else if (!_dangTai && !_loiMang && !_dangTaiFile &&
          ModalRoute.of(context)?.isCurrent == true) {
        _setStage(page);
      }
    } catch (_) {
      if (mounted && version == _stageVersion) _leaveStage();
    }
  }

  bool get _workspace => WorkspaceWeb.title(Uri.tryParse(widget.url)) != null;
  bool get _cabinet => WorkspaceWeb.cabinet(Uri.tryParse(widget.url));
  Uri? _workspacePage;
  HttpClient? _workspaceClient;
  Timer? _pageDeadline;
  int _generation = 0;
  String? _reason;
  bool _leaving = false;

  void _pageFailure(String reason) {
    if (!mounted) return;
    _leaveStage();
    _pageDeadline?.cancel();
    _dungWatchdog();
    setState(() {
      _reason = reason;
      _dangTai = false;
      _loiMang = true;
    });
  }

  void _waitForPage() {
    _pageDeadline?.cancel();
    _pageDeadline = Timer(Duration(seconds: _cabinet ? 90 : 35), () {
      if (!_dangTai || !mounted) return;
      _generation++;
      _pageFailure('Trang chưa phản hồi. Kiểm tra kết nối rồi thử lại.');
    });
  }

  Future<void> _workspaceFile(Uri url) async {
    if (!mounted || _dangTaiFile) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    setState(() {
      _workspaceClient = client;
      _dangTaiFile = true;
    });
    try {
      await openWorkspaceFile(context, client, url);
    } finally {
      if (mounted) {
        setState(() {
          _workspaceClient = null;
          _dangTaiFile = false;
        });
      }
    }
  }

  Future<void> _leaveWorkspace(Future<void> Function() action) async {
    if (_leaving || !mounted) return;
    _leaving = true;
    try {
      final page = _workspacePage;
      if (await canLeaveQuiz(context, page) && mounted && page == _workspacePage) {
        await action();
      }
    } catch (_) {
      _pageFailure('Không tải lại được nội dung. Hãy kiểm tra kết nối.');
    } finally {
      _leaving = false;
    }
  }
  bool _dangTai = true;
  bool _loiMang = false;
  bool _dangTaiFile =
      false; // đang tải file tài liệu về máy - hiện overlay loading riêng
  bool _trangDaTaiXongLanNao = false; // reset mỗi khi bắt đầu tải trang mới
  Timer?
  _watchdogTimer; // "bắt mạch" trang định kỳ - phát hiện trang bị treo trắng để tự tải lại
  int _watchdogLoiLienTiep = 0;

  // Bộ công cụ xử lý File (trang web chạy xử lý nặng ngay trong WebView):
  // - _webDangXuLy: trang báo đang xử lý ảnh/video/PDF -> TẠM DỪNG "bắt mạch",
  //   tránh hiểu nhầm là trang treo rồi tự tải lại làm mất kết quả.
  // - _fileDangNhan: file kết quả trang gửi sang từng phần (base64) qua kênh
  //   FlutterLuuFile - WebView không tự tải được file tạo trong trình duyệt (blob).
  bool _webDangXuLy = false;
  final Map<String, _FileNhanTuWeb> _fileDangNhan = {};
  Future<void> _hangDoiNhanFile = Future.value();

  // BẢO MẬT: các kênh JS -> app (lấy GPS, lưu file, đóng màn trả tọa độ)
  // trước đây nhận lệnh từ BẤT KỲ trang nào đang mở trong WebView. Nay chỉ
  // nhận khi trang chính đang ở đúng domain hệ thống qua https.
  bool _trangCuaSite = false;
  bool _hoiDapReady = false;
  bool get _isHoiDap => Platform.isAndroid && widget.url == AppConfig.urlHoiDap;

  Future<void> _readQuestion() async {
    if (!_isHoiDap || !_hoiDapReady || _dangTai || _loiMang) return;
    final text = await VoiceQuestion.listen(context);
    if (text == null || !mounted || ModalRoute.of(context)?.isCurrent == false) return;
    try {
      final url = await _controller.currentUrl();
      if (!mounted || !_hoiDapReady || !VoiceQuestion.isSupportPage(url)) return;
      final result = await _controller.runJavaScriptReturningResult(VoiceQuestion.fill(text));
      if (result == true || result == 'true') return;
    } catch (_) {
      // Chưa có ô nhập từ trang web. Giữ văn bản trong hộp thoại để sao chép.
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Câu hỏi chưa được gửi'),
        content: SingleChildScrollView(
          child: SelectableText('Mở lại ô Hỏi đáp để dán nội dung sau.\n\n$text'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Sao chép'),
          ),
        ],
      ),
    );
  }
  int _tienDoTai = 0; // 0-100, hiển thị thanh tiến trình mảnh trên cùng
  // Lịch sử trang THẬT đã đi qua (bỏ trang đăng nhập bằng vé) - để nút Quay
  // lại của Android lùi về trang web trước, thay vì thoát hẳn màn hình.
  final List<String> _lichSuTrang = [];

  void _capNhatTrangCuaSite(String? url) {
    final page = Uri.tryParse(url ?? '');
    _trangCuaSite = AnToan.laUrlHttpsCuaSite(page);
    if (_stagePage != null && _stagePage != page?.removeFragment()) _leaveStage();
  }

  @override
  void initState() {
    super.initState();
    // v1.3.1: cho trang của hệ thống dùng CAMERA/MICRO (AI Scan quét bằng camera, ghi âm…) -
    // mặc định WebView Android từ chối getUserMedia (NotAllowedError) nên trước đây bấm "Quét bằng camera" lại mở hộp chọn file.
    _controller =
        WebViewController(onPermissionRequest: _xuLyQuyenTrang)
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageStarted: (url) {
                _leaveStage();
                _hoiDapReady = false;
                _capNhatTrangCuaSite(url);
                _dungWatchdog(); // tạm ngưng "bắt mạch" trong lúc đang chuyển trang, tránh báo nhầm
                if (!mounted) return;
                if (_workspace) {
                  _waitForPage();
                  final page = Uri.tryParse(url);
                  if (WorkspaceWeb.title(page) != null) _workspacePage = page;
                }
                setState(() {
                  _dangTai = true;
                  _loiMang = false;
                  _trangDaTaiXongLanNao = false;
                  _tienDoTai = 0;
                });
              },
              onProgress: (p) {
                if (mounted && p != _tienDoTai) setState(() => _tienDoTai = p);
              },
              onUrlChange: (change) => _capNhatTrangCuaSite(change.url),
              onPageFinished: (url) {
                _hoiDapReady = _isHoiDap && VoiceQuestion.isSupportPage(url);
                if (mounted && _hoiDapReady) {
                  _controller.runJavaScript(VoiceQuestion.exposeMic()).catchError((Object _) {});
                }
                _capNhatTrangCuaSite(url);
                if (!mounted) return;
                if (_trangCuaSite) {
                  _controller.runJavaScript(ChuQuyenWeb.script).catchError((Object _) {});
                }
                if (_workspace) {
                  _pageDeadline?.cancel();
                  final page = Uri.tryParse(url);
                  _workspacePage = WorkspaceWeb.title(page) != null ? page : null;
                  if (_workspacePage != null) {
                    _controller.runJavaScript(WorkspaceWeb.links(
                      Theme.of(context).brightness == Brightness.dark,
                    )).catchError((Object _) {});
                  }
                } else {
                  final script = WorkspaceWeb.homeNavigation(
                    Uri.tryParse(url), Theme.of(context).brightness == Brightness.dark,
                  );
                  if (script != null) {
                    _controller.runJavaScript(script).catchError((Object _) {});
                  }
                }
                if (!url.contains('app-session-login') &&
                    (!_workspace || !url.contains('ticket=')) &&
                    (_lichSuTrang.isEmpty || _lichSuTrang.last != url)) {
                  _lichSuTrang.add(url);
                }
                if (!mounted) return;
                setState(() {
                  _dangTai = false;
                  _trangDaTaiXongLanNao = true;
                });
                _batDauWatchdog();
              },
              onWebResourceError: (error) {
                // SỬA LỖI THẬT ĐÃ GẶP: trước đây chỉ kiểm tra "trang đã từng tải
                // xong lần nào chưa" - nhưng ngay sau khi tự tải lại (watchdog),
                // trong khoảng thời gian ĐANG tải lại (trước khi tải xong lần
                // MỚI này), NẾU có bất kỳ 1 tài nguyên phụ nào lỗi (1 file script,
                // 1 lệnh gọi API bên trong trang, 1 ô ảnh bản đồ...) thì cờ "đã
                // tải xong" vẫn đang là false -> bị hiểu NHẦM thành "toàn trang
                // mất mạng", che mất nội dung trang CHÍNH dù nó có thể vẫn đang
                // tải bình thường. Dùng thêm isForMainFrame - CHỈ coi là lỗi toàn
                // trang khi lỗi xảy ra đúng cho bản thân trang chính, không phải
                // 1 tài nguyên phụ bên trong.
                final loiToanTrang = error.isForMainFrame ?? true;
                if (loiToanTrang && !_trangDaTaiXongLanNao && mounted) {
                  if (_workspace) {
                    _pageFailure('Kiểm tra Internet hoặc đăng nhập lại rồi thử lại.');
                    return;
                  }
                  setState(() {
                    _dangTai = false;
                    _loiMang = true;
                  });
                }
              },
              onNavigationRequest: (request) async {
                final uri = Uri.tryParse(request.url);
                final host = uri?.host ?? '';
                final path = (uri?.path ?? '').toLowerCase();
                final scheme = (uri?.scheme ?? '').toLowerCase();

                // SỬA LỖI: link gọi điện / nhắn tin / email / Zalo / Google Maps
                // (tel:, sms:, mailto:, zalo:, intent:...) trước đây bị WebView cố
                // mở như trang web -> báo lỗi "ERR_UNKNOWN_URL_SCHEME", bấm không
                // gọi được. Nay chuyển cho ứng dụng tương ứng trên máy xử lý.
                if (uri != null &&
                    scheme.isNotEmpty &&
                    scheme != 'http' &&
                    scheme != 'https') {
                  const choPhepTrongWebView = [
                    'about',
                    'data',
                    'blob',
                    'javascript',
                  ];
                  if (choPhepTrongWebView.contains(scheme))
                    return NavigationDecision.navigate;
                  var daMo = false;
                  try {
                    daMo = await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );
                  } catch (e) {
                    daMo = false;
                  }
                  if (!daMo && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Máy chưa có ứng dụng mở được liên kết này.',
                        ),
                      ),
                    );
                  }
                  return NavigationDecision.prevent;
                }

                // SỬA LỖI: khung nhúng bên trong trang (video YouTube, bản đồ
                // Google...) trước đây cũng bị coi là "link ra ngoài" -> tự bật
                // trình duyệt ngoài ngay khi vừa mở trang. Chỉ xử lý trang chính.
                if (!request.isMainFrame) return NavigationDecision.navigate;

                if (_trangCuaSite && uri != null && WorkspaceWeb.installer(uri)) {
                  try {
                    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                      throw const FormatException();
                    }
                  } catch (_) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Không thể mở trình duyệt để tải bộ cài.')),
                      );
                    }
                  }
                  return NavigationDecision.prevent;
                }
                if (_workspace && uri != null) {
                  if (!WorkspaceWeb.own(uri)) {
                    if (uri.scheme == 'https' && uri.host.isNotEmpty &&
                        uri.userInfo.isEmpty && !uri.queryParameters.containsKey('ticket')) {
                      try {
                        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
                        if (!ok) throw const FormatException();
                      } catch (_) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Không thể mở liên kết bên ngoài.')),
                          );
                        }
                      }
                    }
                    return NavigationDecision.prevent;
                  }
                  if (WorkspaceWeb.download(uri)) {
                    if (_trangCuaSite) _workspaceFile(uri);
                    return NavigationDecision.prevent;
                  }
                  return NavigationDecision.navigate;
                }

                // Link ra domain KHÁC (VD notebooklm.google.com) -> Google chặn nhúng,
                // mở bằng trình duyệt ngoài máy thay vì cố tải trong WebView.
                // LƯU Ý BẢO MẬT: PHẢI so khớp domain CHÍNH XÁC (hoặc đúng subdomain có
                // dấu chấm ở trước) - dùng endsWith('viettelkhuvuc.com') trước đây là
                // SAI vì domain giả như "xviettelkhuvuc.com" (không có dấu chấm) cũng
                // khớp điều kiện đó, cho phép trang lạ chạy JavaScript không giới hạn
                // trong WebView và lợi dụng luồng "vé" đăng nhập tạm.
                final laDomainCuaSite =
                    host.isEmpty || AnToan.laHostCuaSite(host);

                // Link TẢI FILE (dù cùng domain) -> WebView của Flutter KHÔNG tự tải
                // file được (không có "Download Manager" như trình duyệt thường), nên
                // phải tự tải trong app rồi mở bằng OpenFilex.
                //
                // LỖI THẬT ĐÃ GẶP (lần 2): trước đây CHỈ nhận diện đúng tên file
                // "tai-lieu-tai-xuong.php" - nhưng hệ thống có NHIỀU trang tải file
                // khác theo cùng quy ước đặt tên (VD "excel-tai-xuong.php" ở Kho Dữ
                // liệu bán hàng) mà KHÔNG khớp điều kiện cũ, khiến các trang đó rơi
                // vào nhánh "mở như trang web thường" - WebView cố hiển thị file
                // Excel/PDF như 1 trang HTML, KHÔNG PHẢN HỒI GÌ (không lỗi, không
                // tải - im lặng thất bại, đúng hiện tượng đã gặp).
                //
                // SỬA DỨT ĐIỂM: nhận diện theo QUY ƯỚC CHUNG "...tai-xuong.php"
                // (mọi trang tải file trong hệ thống này đều đặt tên theo mẫu này)
                // - áp dụng cho MỌI trang hiện có VÀ tương lai cùng quy ước, không
                // cần liệt kê từng tên cụ thể nữa.
                const duoiFileTai = [
                  '.pdf',
                  '.xlsx',
                  '.xls',
                  '.doc',
                  '.docx',
                  '.ppt',
                  '.pptx',
                  '.zip',
                  '.csv',
                  '.apk',
                  '.rar',
                  '.txt',
                ];
                final laLinkTaiFile =
                    path.contains('tai-xuong.php') ||
                    path.contains('download.php') ||
                    duoiFileTai.any((duoi) => path.endsWith(duoi));

                if (laLinkTaiFile) {
                  _moLinkTaiFileCoDangNhap(uri);
                  return NavigationDecision.prevent;
                }

                if (!laDomainCuaSite) {
                  if (uri != null) {
                    try {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (e) {
                      // Không mở được trình duyệt ngoài - bỏ qua
                    }
                  }
                  return NavigationDecision.prevent;
                }
                return NavigationDecision.navigate;
              },
            ),
          )
          // Kênh giao tiếp JS -> Flutter: trang Bản đồ Hộp cáp gọi qua kênh này
          // để NHỜ FLUTTER lấy vị trí bằng thư viện native (geolocator), thay vì
          // dùng navigator.geolocation của chính WebView - đã xác nhận thực tế
          // KHÔNG đáng tin cậy trên WebView (dù app đã được cấp đủ quyền Vị trí ở
          // Cài đặt máy, WebView vẫn báo "chưa cho phép" trong khi mở CÙNG trang
          // bằng trình duyệt thường lại chạy đúng - đây là hạn chế riêng của
          // WebView, không phải thiếu quyền hay sai code trang web).
          ..addJavaScriptChannel(
            'FlutterViTri',
            onMessageReceived: (_) {
              if (_trangCuaSite) _layViTriChoWeb();
            },
          )
          // Kênh riêng cho trang "Chọn vị trí Chấm tủ trên bản đồ" - khi người
          // dùng chạm bản đồ chọn xong vị trí và bấm Xác nhận, trang web gọi qua
          // kênh này gửi tọa độ về, Flutter nhận và ĐÓNG màn WebView luôn, trả
          // kết quả về cho màn Chấm tủ phía trên (không cần thêm màn hình riêng).
          ..addJavaScriptChannel(
            'FlutterChonViTriCamTu',
            onMessageReceived: (msg) {
              if (_trangCuaSite && (!_cabinet ||
                  _workspacePage?.path == '/chon-vi-tri-cham-tu.php')) {
                _xacNhanViTriChamTu(msg.message);
              }
            },
          )
          // Bộ công cụ xử lý File: nhận file kết quả (gửi từng phần) và tín hiệu "đang xử lý"
          ..addJavaScriptChannel(
            'FlutterLuuFile',
            onMessageReceived: (msg) {
              if (_trangCuaSite) _nhanManhFile(msg.message);
            },
          )
          ..addJavaScriptChannel(
            'FlutterDangXuLy',
            onMessageReceived:
                (msg) => _webDangXuLy = _trangCuaSite && msg.message == '1',
          )
          ..addJavaScriptChannel(
            'FlutterTrinhChieu',
            onMessageReceived: (msg) => unawaited(_stageMessage(msg.message)),
          );

    // Bật navigator.geolocation cho WebView - dùng làm PHƯƠNG ÁN DỰ PHÒNG nếu
    // trang được mở ngoài app (trình duyệt thường), không phải đường chính.
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setGeolocationEnabled(true);
      platform.setMediaPlaybackRequiresUserGesture(
        false,
      ); // video xem trước camera tự chạy
      // Cho phép ô <input type="file"> trên web hoạt động trong app (mặc định
      // WebView Android KHÔNG mở được hộp chọn file nếu app không xử lý).
      platform.setOnShowFileSelector(_chonFileChoWeb);
    }

    _taiTrangCoDangNhap();
  }

  /// Lấy vị trí bằng thư viện geolocator NATIVE (giống hệt cách tính năng
  /// chia sẻ vị trí trong Chat đang dùng, đã kiểm chứng chạy tốt trên máy
  /// thật) rồi gửi kết quả VÀO LẠI trang web qua JavaScript.
  Future<void> _layViTriChoWeb() async {
    final requestedPage = _workspacePage;
    if (_cabinet && !WorkspaceWeb.cabinet(requestedPage)) return;
    try {
      var quyen = await Geolocator.checkPermission();
      if (quyen == LocationPermission.denied) {
        quyen = await Geolocator.requestPermission();
      }
      if (quyen == LocationPermission.denied ||
          quyen == LocationPermission.deniedForever) {
        _controller.runJavaScript(
          "window.loiViTriTuApp && window.loiViTriTuApp('Bạn chưa cấp quyền Vị trí cho app.');",
        );
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        _controller.runJavaScript(
          "window.loiViTriTuApp && window.loiViTriTuApp('Vui lòng bật định vị (GPS) trên máy.');",
        );
        return;
      }
      final viTri = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted || !_trangCuaSite) return;
      if (_cabinet) {
        final active = Uri.tryParse(await _controller.currentUrl() ?? '');
        if (!mounted || !WorkspaceWeb.cabinet(active) ||
            requestedPage?.path != active?.path) return;
      }
      _controller.runJavaScript(
        'window.nhanViTriTuApp && window.nhanViTriTuApp(${viTri.latitude}, ${viTri.longitude});',
      );
    } catch (e) {
      _controller.runJavaScript(
        "window.loiViTriTuApp && window.loiViTriTuApp('Không lấy được vị trí, kiểm tra lại GPS.');",
      );
    }
  }

  /// Nhận tín hiệu từ 2 trang khác nhau qua CHUNG 1 kênh:
  /// - Trang "Chọn vị trí đơn giản" (dùng khi Sửa) gửi {lat, lng} - đóng màn
  ///   và trả tọa độ về cho form Flutter tự điền vào.
  /// - Trang "Chấm tủ đầy đủ trên bản đồ" (dùng khi Tạo mới) gửi {thanh_cong:
  ///   true} SAU KHI đã tự lưu xong toàn bộ (loại tủ, ảnh, ghi chú) - đóng
  ///   màn và báo cho màn danh sách biết để tự tải lại, không cần trả tọa độ
  ///   gì nữa vì đã lưu xong hết rồi.
  void _xacNhanViTriChamTu(String jsonChuoi) {
    try {
      final data = jsonDecode(jsonChuoi);
      if (data is! Map) return;
      if (data['thanh_cong'] == true) {
        if (mounted) Navigator.pop(context, true);
        return;
      }
      final lat = double.tryParse('${data['lat']}');
      final lng = double.tryParse('${data['lng']}');
      if (!_cabinet && lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180 && mounted) {
        Navigator.pop(context, {'lat': lat, 'lng': lng});
      }
    } catch (e) {
      // Dữ liệu gửi về không hợp lệ - bỏ qua, người dùng có thể thử lại
    }
  }

  /// Tải file tài liệu (Tài liệu, Kho Dữ liệu bán hàng...) TRỰC TIẾP TRONG
  /// APP - không còn mở bằng trình duyệt ngoài máy (Chrome) như trước.
  ///
  /// LỖI THẬT ĐÃ GẶP với cách làm cũ (mở trình duyệt ngoài): Chrome có bộ
  /// nhớ đệm/cookie RIÊNG, độc lập với WebView - mỗi lần tải, app xin 1 vé
  /// đăng nhập MỚI, nhưng nếu Chrome đã lưu cookie/trang từ LẦN TRƯỚC (dù đã
  /// hết hạn), nó có thể ưu tiên dùng lại cache cũ thay vì xử lý vé mới,
  /// khiến tải LẶP LẠI bị lỗi mỗi khi thoát vào lại - không ổn định.
  ///
  /// CÁCH SỬA TRIỆT ĐỂ: dùng HttpClient RIÊNG cho MỖI LẦN tải (tạo mới và
  /// hủy ngay sau khi xong) - tự động giữ cookie xuyên suốt CHUỖI CHUYỂN
  /// HƯỚNG (vé -> phiên đăng nhập được thiết lập -> file thật) trong CÙNG 1
  /// lần gọi, không còn phụ thuộc bộ nhớ đệm của bất kỳ trình duyệt nào.
  Future<void> _moLinkTaiFileCoDangNhap(Uri? uriGoc) async {
    if (uriGoc == null || _dangTaiFile) return;
    setState(() => _dangTaiFile = true);
    HttpClient? client;
    try {
      final ticket = await AuthService.getWebTicket();
      if (ticket == null) {
        throw Exception('Không lấy được vé đăng nhập tạm - kiểm tra lại mạng.');
      }
      final duongDanCanTai =
          uriGoc.path + (uriGoc.query.isNotEmpty ? '?${uriGoc.query}' : '');
      final urlQuaVe = Uri.parse(
        '${AppConfig.urlSessionLogin}?ticket=$ticket&redirect=${Uri.encodeComponent(duongDanCanTai)}',
      );

      client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 20);
      final request = await client.getUrl(urlQuaVe);
      final response = await request.close();

      if (response.statusCode != 200) {
        throw Exception(
          'Máy chủ trả về lỗi ${response.statusCode}, không tải được file.',
        );
      }

      // Đọc toàn bộ nội dung file vào bộ nhớ - đủ dùng cho tài liệu/Excel
      // thông thường (không phải video/file cực lớn).
      final bytesBuilder = BytesBuilder();
      await for (final phanDoan in response) {
        bytesBuilder.add(phanDoan);
      }
      final duLieuFile = bytesBuilder.toBytes();
      if (duLieuFile.isEmpty) {
        throw Exception(
          'File tải về rỗng, có thể đã hết hạn hoặc không tồn tại.',
        );
      }

      // Lấy TÊN FILE thật từ header Content-Disposition server trả về (nếu
      // có) - QUAN TRỌNG để giữ đúng phần đuôi file (.xlsx/.pdf/...), nhờ đó
      // OpenFilex mới biết mở bằng đúng ứng dụng tương ứng.
      // BẢO MẬT: làm sạch tên file (bỏ "../", ký tự cấm) trước khi ghép
      // đường dẫn - tránh ghi đè ra ngoài thư mục tạm.
      final String tenFile = AnToan.tenFile(
        _layTenFileTuHeader(response.headers.value('content-disposition')) ??
            _layTenFileTuUrl(uriGoc),
        macDinh: 'tai-lieu.pdf',
      );

      final thuMucTam = await getTemporaryDirectory();
      final duongDanLuu = '${thuMucTam.path}/$tenFile';
      final fileDaLuu = File(duongDanLuu);
      await fileDaLuu.writeAsBytes(duLieuFile);

      if (!mounted) return;
      setState(() => _dangTaiFile = false);
      final ketQuaMo = await OpenFilex.open(duongDanLuu);
      if (ketQuaMo.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã tải xong nhưng không mở được file: ${ketQuaMo.message}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _dangTaiFile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không tải được file, kiểm tra lại mạng và thử lại.'),
          ),
        );
      }
    } finally {
      client?.close(force: true);
    }
  }

  /// Đọc tên file từ header Content-Disposition dạng: attachment;
  /// filename="ten-file.xlsx" hoặc filename*=UTF-8''ten-file.xlsx
  String? _layTenFileTuHeader(String? header) {
    if (header == null) return null;
    final khopUtf8 = RegExp(r"filename\*=UTF-8''([^;]+)").firstMatch(header);
    if (khopUtf8 != null) {
      try {
        return Uri.decodeComponent(khopUtf8.group(1)!.trim());
      } catch (e) {
        // giải mã lỗi thì thử cách khác bên dưới
      }
    }
    final khopThuong = RegExp(r'filename="?([^";]+)"?').firstMatch(header);
    return khopThuong?.group(1)?.trim();
  }

  /// Dự phòng khi không có tên file trong header - lấy từ đoạn cuối URL,
  /// đảm bảo LUÔN có phần đuôi file hợp lệ để OpenFilex mở đúng ứng dụng.
  String _layTenFileTuUrl(Uri uri) {
    final phanCuoi =
        uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'tai-lieu';
    final coDuoiFile = RegExp(r'\.[a-zA-Z0-9]{2,5}$').hasMatch(phanCuoi);
    return coDuoiFile ? phanCuoi : '$phanCuoi.pdf';
  }

  // ==========================================================================
  // BỘ CÔNG CỤ XỬ LÝ FILE - chọn file cho web, nhận file kết quả từ web
  // ==========================================================================

  /// Trang web xin quyền camera/micro: chỉ cấp cho trang HTTPS của hệ thống, sau khi máy đã cho phép app dùng camera/micro.
  Future<void> _xuLyQuyenTrang(WebViewPermissionRequest yeuCau) async {
    if (!_trangCuaSite) {
      await yeuCau.deny();
      return;
    }
    var duoc = true;
    if (yeuCau.types.contains(WebViewPermissionResourceType.camera)) {
      duoc = (await Permission.camera.request()).isGranted && duoc;
    }
    if (yeuCau.types.contains(WebViewPermissionResourceType.microphone)) {
      duoc = (await Permission.microphone.request()).isGranted && duoc;
    }
    if (duoc) {
      await yeuCau.grant();
    } else {
      await yeuCau.deny();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Chưa cho phép dùng camera. Vào Cài đặt › Ứng dụng › Viettel Khu Vực › Quyền để bật Camera.',
            ),
            action: SnackBarAction(
              label: 'Mở cài đặt',
              onPressed: openAppSettings,
            ),
          ),
        );
      }
    }
  }

  /// Mở hộp chọn file của máy khi trang web bấm vào ô chọn file.
  /// v1.3.5: giống Chrome – ảnh/video lấy từ TRÌNH CHỌN ẢNH của Android (mới nhất lên đầu, có album),
  /// tệp khác lấy từ TRÌNH CHỌN TỆP HỆ THỐNG (Gần đây, sắp xếp, tìm kiếm) thay cho màn duyệt thư mục của MIUI.
  /// Ô có capture (chụp ảnh/quay video) thì mở THẲNG camera.
  Future<List<String>> _chonFileChoWeb(FileSelectorParams params) async {
    try {
      final a = ChonTepService.docAccept(params.acceptTypes);
      final nhieu = params.mode == FileSelectorMode.openMultiple;
      if (params.isCaptureEnabled && (a.chiAnh || a.chiVideo)) {
        final p = await _chupCamera(a.chiVideo);
        return p == null ? [] : [Uri.file(p).toString()];
      }
      final luaChon = <(String, IconData, String, String)>[
        if (a.coAnh)
          (
            'anh',
            Icons.photo_library_rounded,
            nhieu ? 'Thư viện ảnh (chọn nhiều)' : 'Thư viện ảnh',
            'Ảnh mới nhất lên đầu · theo album',
          ),
        if (a.coVideo)
          (
            'video',
            Icons.video_library_rounded,
            'Thư viện video',
            'Video mới nhất lên đầu',
          ),
        if (a.coAnh)
          (
            'chup',
            Icons.photo_camera_rounded,
            'Chụp ảnh bằng camera',
            'Chụp xong dùng ngay',
          ),
        (
          'tep',
          Icons.folder_open_rounded,
          'Tệp trên máy',
          a.duoi.isEmpty || a.duoi.length > 8
              ? 'Gần đây · Tải xuống · Zalo · Drive – sắp xếp, tìm kiếm'
              : 'Chỉ nhận: ${a.duoi.map((e) => '.$e').join(', ')}',
        ),
      ];
      String? nguon = luaChon.length == 1 ? 'tep' : null;
      if (nguon == null) {
        if (!mounted) return [];
        nguon = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder:
              (ctx) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final l in luaChon)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              Theme.of(ctx).colorScheme.primaryContainer,
                          child: StudioIcon(
                            l.$2,
                            color: Theme.of(ctx).colorScheme.primary,
                          ),
                        ),
                        title: Text(
                          l.$3,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(l.$4),
                        onTap: () => Navigator.pop(ctx, l.$1),
                      ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
        );
      }
      List<String> ds = [];
      switch (nguon) {
        case 'anh':
          ds = await ChonTepService.chonAnh(nhieu: nhieu);
        case 'video':
          ds = await ChonTepService.chonVideo(nhieu: nhieu);
        case 'chup':
          final p = await _chupCamera(false);
          ds = p == null ? [] : [p];
        case 'tep':
          final (hop, bo) = await ChonTepService.chonTep(
            nhieu: nhieu,
            duoi: a.duoi,
            mime: a.mime,
          );
          ds = hop;
          if (bo > 0 && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Đã bỏ qua $bo tệp không đúng loại (cần ${a.duoi.take(8).map((e) => '.$e').join(', ')}).',
                ),
              ),
            );
          }
        default:
          return [];
      }
      if (!nhieu && ds.length > 1) ds = [ds.first];
      return ds.map((p) => Uri.file(p).toString()).toList();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không mở được trình chọn file.')),
        );
      }
      return [];
    }
  }

  /// Chụp ảnh / quay video bằng camera (tự xin quyền)
  Future<String?> _chupCamera(bool video) async {
    if (!(await Permission.camera.request()).isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa cho phép dùng camera. Vào Cài đặt › Ứng dụng › Viettel Khu Vực › Quyền để bật Camera.',
            ),
          ),
        );
      }
      return null;
    }
    final chup =
        video
            ? await ImagePicker().pickVideo(source: ImageSource.camera)
            : await ImagePicker().pickImage(
              source: ImageSource.camera,
              imageQuality: 92,
              maxWidth: 3000,
              maxHeight: 3000,
            );
    return chup?.path;
  }

  /// Nhận 1 phần file (JSON {id, ten, mime, i, n, data(base64)}) - xếp hàng tuần tự
  /// để các phần luôn được ghi đúng thứ tự.
  void _nhanManhFile(String chuoi) {
    _hangDoiNhanFile = _hangDoiNhanFile
        .then((_) => _ghiManhFile(chuoi))
        .catchError((Object e) {
          for (final f in _fileDangNhan.values) {
            f.sink.close();
          }
          _fileDangNhan.clear();
          if (mounted) {
            setState(() => _dangTaiFile = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Lưu file kết quả bị lỗi, vui lòng thử lại.'),
              ),
            );
          }
        });
  }

  Future<void> _ghiManhFile(String chuoi) async {
    final d = jsonDecode(chuoi) as Map<String, dynamic>;
    final id = '${d['id']}';
    final i = (d['i'] as num).toInt();
    final n = (d['n'] as num).toInt();
    var f = _fileDangNhan[id];
    if (f == null) {
      if (i != 0) return;
      final thuMuc = Directory(
        '${(await getTemporaryDirectory()).path}/cong-cu-file',
      );
      await thuMuc.create(recursive: true);
      final ten = _tenFileAnToan('${d['ten']}');
      final duongDan = '${thuMuc.path}/$ten';
      f = _FileNhanTuWeb(
        ten: ten,
        mime: '${d['mime']}',
        tong: n,
        duongDan: duongDan,
        sink: File(duongDan).openWrite(),
      );
      _fileDangNhan[id] = f;
      if (mounted) setState(() => _dangTaiFile = true);
    }
    f.sink.add(base64Decode('${d['data']}'));
    f.daNhan++;
    if (f.daNhan >= f.tong) {
      await f.sink.flush();
      await f.sink.close();
      _fileDangNhan.remove(id);
      if (mounted) setState(() => _dangTaiFile = false);
      await _hoiMoHoacChiaSe(f);
    }
  }

  String _tenFileAnToan(String ten) => AnToan.tenFile(ten, macDinh: 'ket-qua');

  Future<void> _hoiMoHoacChiaSe(_FileNhanTuWeb f) async {
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const StudioIcon(
                    Icons.check_circle,
                    color: Colors.green,
                  ),
                  title: Text(
                    f.ten,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: const Text('Đã tạo xong file'),
                ),
                ListTile(
                  leading: const StudioIcon(Icons.open_in_new),
                  title: const Text('Mở file'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final kq = await OpenFilex.open(f.duongDan);
                    if (kq.type != ResultType.done && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Không có ứng dụng mở được file này: ${kq.message}',
                          ),
                        ),
                      );
                    }
                  },
                ),
                ListTile(
                  leading: const StudioIcon(Icons.share),
                  title: const Text(
                    'Lưu vào máy / Chia sẻ (Zalo, Drive, Files...)',
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await Share.shareXFiles([
                      XFile(f.duongDan, mimeType: f.mime, name: f.ten),
                    ]);
                  },
                ),
              ],
            ),
          ),
    );
  }

  // ==========================================================================
  // "BẮT MẠCH" TRANG - PHÁT HIỆN TRANG BỊ TREO TRẮNG ĐỂ TỰ TẢI LẠI
  // ==========================================================================
  // LỖI THẬT ĐÃ GẶP: bản đồ Vệ tinh (ảnh chụp Esri) tải RẤT NẶNG so với bản
  // đồ thường - trên điện thoại RAM thấp/trung bình, việc này có thể khiến
  // TIẾN TRÌNH HIỂN THỊ (render process) của WebView trên Android bị hệ điều
  // hành TỰ NGẮT vì hết bộ nhớ. Khi đó toàn trang biến thành MÀN TRẮNG ĐỨNG
  // YÊN - không phải lỗi mạng (onWebResourceError KHÔNG bắt được trường hợp
  // này, vì đây là tiến trình con của hệ điều hành bị ngắt, không phải 1 yêu
  // cầu mạng bị lỗi). Gói webview_flutter hiện TẠI THỜI ĐIỂM NÀY CHƯA hỗ trợ
  // sự kiện chính thức "tiến trình đã chết" trên Android (chưa có API
  // onRenderProcessGone như bên Android WebView gốc), nên phải tự dò bằng
  // cách chạy 1 đoạn JavaScript siêu nhẹ định kỳ và chờ phản hồi - nếu trang
  // còn sống, JS luôn trả lời trong tích tắc; nếu tiến trình đã chết, lệnh
  // này sẽ treo vô thời hạn (bắt bằng .timeout).
  void _batDauWatchdog() {
    _dungWatchdog();
    _watchdogLoiLienTiep = 0;
    _watchdogTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _kiemTraTrangConSong(),
    );
  }

  void _dungWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
  }

  Future<void> _kiemTraTrangConSong() async {
    if (_workspace && WorkspaceWeb.quiz(_workspacePage)) return;
    if (!mounted || _dangTai || _loiMang || _dangTaiFile || _webDangXuLy)
      return;
    try {
      // Dùng ngay lần kiểm tra sẵn có để trả lại giao diện nếu trang mất
      // quyền hoặc đã đóng chế độ chiếu mà không gửi được thông báo thoát.
      final version = _stageVersion;
      final stage = WorkspaceWeb.stageCheck(_stagePage, 'exit');
      final result = await _controller
          .runJavaScriptReturningResult(stage ?? '1+1')
          .timeout(const Duration(seconds: 5));
      if (mounted && stage != null && version == _stageVersion &&
          (result == true || result == 'true')) {
        _leaveStage();
      }
      _watchdogLoiLienTiep = 0;
    } catch (e) {
      _watchdogLoiLienTiep++;
      // Chờ đủ 2 lần liên tiếp không phản hồi (khoảng 12 giây) mới kết luận
      // treo thật - tránh tải lại nhầm chỉ vì 1 lần chậm thoáng qua.
      if (_watchdogLoiLienTiep >= 2 && mounted) {
        if (_workspace && (_dangTai || WorkspaceWeb.quiz(_workspacePage))) return;
        _watchdogLoiLienTiep = 0;
        _dungWatchdog();
        // GHI CHÚ: từng thử ép Flutter hủy/dựng lại hẳn bề mặt hiển thị
        // WebView (đổi key) mỗi lần phát hiện treo, với kỳ vọng dọn sạch
        // trạng thái dở dang. ĐÃ GỠ BỎ LẠI: sau khi thêm, tình trạng lỗi
        // hiển thị lan sang CẢ MÀN HÌNH KHỞI ĐỘNG THUẦN FLUTTER (không
        // liên quan WebView) - dấu hiệu việc hủy/dựng lại lặp lại nhiều
        // lần đang làm RÒ RỈ tài nguyên đồ họa thay vì dọn sạch nó. Quay
        // lại cách đơn giản, an toàn hơn: chỉ tải lại nội dung trên CÙNG
        // 1 bề mặt hiển thị, không hủy/dựng lại.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Trang bị treo, đang tự tải lại...')),
        );
        _taiTrangCoDangNhap();
      }
    }
  }

  @override
  void dispose() {
    _leaveStage(disposing: true);
    _generation++;
    _pageDeadline?.cancel();
    _workspaceClient?.close(force: true);
    _dungWatchdog();
    super.dispose();
  }

  Future<void> _taiTrangCoDangNhap() async {
    _leaveStage();
    if (_workspace) {
      final generation = ++_generation;
      _dungWatchdog();
      setState(() {
        _dangTai = true;
        _loiMang = false;
        _reason = null;
        _tienDoTai = 0;
      });
      _waitForPage();
      try {
        final target = Uri.parse(widget.url);
        final ticket = await AuthService.getWebTicket();
        if (!mounted || generation != _generation) return;
        final guest = ticket == null || ticket.trim().isEmpty;
        if (guest && _cabinet) {
          _pageFailure('Không lấy được vé đăng nhập chấm tủ. Kiểm tra mạng hoặc đăng nhập lại.');
          return;
        }
        if (guest) {
          final token = await AuthService.getToken();
          if (!mounted || generation != _generation) return;
          if (token != null && token.isNotEmpty) {
            _pageFailure('Chưa xác nhận được phiên đăng nhập. Kiểm tra kết nối hoặc đăng nhập lại.');
            return;
          }
          // Only public content for a signed-out visitor. Never reuse an old session.
          await WebViewCookieManager().clearCookies();
        }
        await _controller.clearCache();
        if (!mounted || generation != _generation) return;
        _lichSuTrang.clear();
        await _controller.loadRequest(guest ? target : WorkspaceWeb.login(target, ticket));
      } catch (_) {
        if (generation == _generation) {
          _pageFailure('Không tải được nội dung. Kiểm tra mạng rồi thử lại.');
        }
      }
      return;
    }
    // Trang Bản đồ Hộp cáp GPON và Bản đồ số khách hàng đều cần quyền định vị
    // - CHỦ ĐỘNG xin bằng hộp thoại hệ thống chuẩn TRƯỚC khi vào trang. Chỉ
    // khai báo quyền trong AndroidManifest.xml là CHƯA ĐỦ - từ Android 6.0
    // trở lên bắt buộc phải xin cấp quyền lúc app đang chạy mới thật sự có
    // quyền, nếu không WebView sẽ luôn báo "chưa cho phép truy cập vị trí" dù
    // người dùng có bật định vị ngoài Cài đặt máy đi nữa (lỗi thật đã gặp).
    if (widget.url.contains('ban-do-hop-cap') ||
        widget.url.contains('ban-do-khach-hang')) {
      final ketQua = await Permission.location.request();
      // QUAN TRỌNG: nếu người dùng đã bấm "Từ chối" ở LẦN THỬ TRƯỚC (trước khi
      // có tính năng xin quyền này), Android tự chuyển sang "từ chối VĨNH
      // VIỄN" - gọi request() lần nữa sẽ KHÔNG hiện hộp thoại nào cả, chỉ âm
      // thầm trả về denied/permanentlyDenied. Lúc này CHỈ CÓ CÁCH duy nhất là
      // dẫn thẳng người dùng vào đúng màn Cài đặt quyền của app để tự bật tay.
      if (ketQua.isPermanentlyDenied && mounted) {
        await showDialog(
          context: context,
          builder:
              (_) => AlertDialog(
                title: const Text('Cần quyền Vị trí'),
                content: const Text(
                  'App đã từng bị từ chối quyền Vị trí ở lần trước, nên Android sẽ '
                  'không tự hỏi lại nữa. Bấm "Mở Cài đặt" bên dưới, chọn mục '
                  '"Quyền" (Permissions) → "Vị trí" (Location) → chọn "Cho phép".',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Để sau'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      openAppSettings();
                    },
                    child: const Text('Mở Cài đặt'),
                  ),
                ],
              ),
        );
      }
    }

    // QUAN TRỌNG - lý do có lỗi thật đã gặp: mỗi lần mở màn này, server tạo
    // PHIÊN ĐĂNG NHẬP MỚI HOÀN TOÀN (app-session-login.php gọi
    // session_regenerate_id() - đổi cả session lẫn CSRF token). Nếu WebView
    // dùng lại HTML đã cache từ lần mở TRƯỚC (mang CSRF token của phiên CŨ),
    // token đó sẽ LỆCH với phiên MỚI trên server -> mọi form/API cần CSRF
    // (như khung "Hỏi đáp tự động") bị từ chối ÂM THẦM, trông như "không hoạt
    // động" dù không có lỗi hiển thị rõ ràng. Xóa cache TRƯỚC khi tải đảm bảo
    // luôn lấy HTML mới nhất, khớp đúng phiên mới nhất.
    await _controller.clearCache();
    _lichSuTrang.clear();

    final ticket = await AuthService.getWebTicket();
    if (ticket != null) {
      final urlQuaVe =
          '${AppConfig.urlSessionLogin}?ticket=$ticket&redirect=${Uri.encodeComponent(Uri.parse(widget.url).path + (Uri.parse(widget.url).query.isNotEmpty ? "?${Uri.parse(widget.url).query}" : ""))}';
      _controller.loadRequest(Uri.parse(urlQuaVe));
    } else {
      // Không xin được vé (VD mất mạng) - vẫn mở trang thường, chỉ là chưa có phiên đăng nhập web
      _controller.loadRequest(Uri.parse(widget.url));
    }
  }

  /// Nút Quay lại (phím cứng Android / mũi tên trên thanh tiêu đề): lùi về
  /// trang web trước nếu đã đi sâu vào trong, hết lịch sử mới thoát màn.
  /// TRƯỚC ĐÂY: bấm Quay lại 1 lần là thoát hẳn khỏi module, mất trang đang
  /// xem dở (VD đang đọc chi tiết 1 tin tức -> văng ra Trang chủ app).
  Future<void> _xuLyQuayLai() async {
    if (_stagePage != null) {
      _leaveStage(tellPage: true);
      return;
    }
    if (_workspace) {
      await _leaveWorkspace(_goBack);
    } else {
      await _goBack();
    }
  }

  Future<void> _goBack() async {
    if (_lichSuTrang.length > 1) {
      try {
        if (await _controller.canGoBack()) {
          _lichSuTrang.removeLast();
          await _controller.goBack();
          return;
        }
      } catch (e) {
        // Lỗi WebView - thoát màn như bình thường
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _xuLyQuayLai();
      },
      child: Scaffold(
        appBar: _stagePage != null ? null : _workspace
            ? UtilityBar(
                leading: BackButton(onPressed: _xuLyQuayLai),
                title: WorkspaceWeb.title(_workspacePage) ?? widget.title,
                actions: [
                  IconButton(
                    tooltip: 'Tải lại',
                    onPressed: _dangTai || _dangTaiFile ? null : () =>
                        _leaveWorkspace(_loiMang ? _taiTrangCoDangNhap : _controller.reload),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  if (_lichSuTrang.length > 1)
                    IconButton(
                      tooltip: 'Đóng',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => _leaveWorkspace(() async { Navigator.pop(context); }),
                    ),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: _dangTai && !_loiMang
                      ? LinearProgressIndicator(minHeight: 3, value: _tienDoTai > 0 ? _tienDoTai / 100 : null)
                      : const SizedBox(height: 3),
                ),
              )
            : AppBar(
          flexibleSpace: const StudioBackdrop(
            compact: true,
            child: SizedBox.expand(),
          ),

          title: Text(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (_hoiDapReady && !_dangTai && !_loiMang)
              IconButton(
                tooltip: 'Đọc câu hỏi bằng tiếng Việt',
                icon: const Icon(Icons.mic_rounded),
                onPressed: _readQuestion,
              ),
            IconButton(
              tooltip: 'Tải lại',
              icon: const StudioIcon(Icons.refresh),
              onPressed: () => _controller.reload(),
            ),
            if (_lichSuTrang.length > 1)
              IconButton(
                tooltip: 'Đóng',
                icon: const StudioIcon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2.5),
            child: SizedBox(
              height: 2.5,
              child:
                  (_dangTai && !_loiMang)
                      ? LinearProgressIndicator(
                        value: _tienDoTai > 5 ? _tienDoTai / 100 : null,
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      )
                      : const SizedBox.shrink(),
            ),
          ),
        ),
        body: SafeArea(
          child: Stack(
            children: [
              if (!_loiMang) WebViewWidget(controller: _controller),
              // Vòng xoay giữa màn CHỈ hiện lúc tải lần đầu (trang còn trắng);
              // các lần chuyển trang sau chỉ dùng thanh mảnh trên cùng, không
              // che nội dung đang đọc.
              if (_dangTai && !_loiMang && _lichSuTrang.isEmpty)
                Center(
                  child: CircularProgressIndicator(
                    color: Appearance.of(context).accent,
                  ),
                ),
              if (_dangTaiFile)
                Container(
                  color: Colors.black45,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              color: Appearance.of(context).accent,
                            ),
                            const SizedBox(height: 14),
                            const Text('Đang tải file...'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_loiMang)
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: Appearance.of(
                              context,
                            ).accent.withValues(alpha: .1),
                            shape: BoxShape.circle,
                          ),
                          child: StudioIcon(
                            Icons.wifi_off_rounded,
                            size: 42,
                            color: Appearance.of(context).accent,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Không tải được trang',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: context.mauChuChinh,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _reason ?? 'Kiểm tra lại kết nối Internet (Wi-Fi hoặc 4G/5G) rồi thử lại.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.mauChuPhu,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: 200,
                          child: ElevatedButton.icon(
                            onPressed: _workspace
                                ? () => _leaveWorkspace(_taiTrangCoDangNhap)
                                : _taiTrangCoDangNhap,
                            icon: const StudioIcon(Icons.refresh),
                            label: const Text('Thử lại'),
                          ),
                        ),
                      ],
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

/// File đang nhận dần từ trang web (Bộ công cụ xử lý File)
class _FileNhanTuWeb {
  final String ten;
  final String mime;
  final int tong;
  final String duongDan;
  final IOSink sink;
  int daNhan = 0;
  _FileNhanTuWeb({
    required this.ten,
    required this.mime,
    required this.tong,
    required this.duongDan,
    required this.sink,
  });
}
