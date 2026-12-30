import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:file_selector/file_selector.dart' show getSaveLocation;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_windows/webview_windows.dart';

import '../config.dart';
import '../services/auth_service.dart';
import '../utils/an_toan.dart';
import '../utils/workspace_web.dart';
import '../widgets/workspace_file.dart';
import '../widgets/utility_kit.dart';

class WebViewScreenWindows extends StatefulWidget {
  const WebViewScreenWindows({
    super.key,
    required this.url,
    required this.title,
  });
  final String url;
  final String title;

  @override
  State<WebViewScreenWindows> createState() => _WebViewScreenWindowsState();
}

class _WebViewScreenWindowsState extends State<WebViewScreenWindows> {
  static Future<void>? _environment;
  static final _login = Uri.parse(AppConfig.urlSessionLogin);
  static final _runtime = Uri.parse(
    'https://developer.microsoft.com/microsoft-edge/webview2/',
  );
  static const _deadline = Duration(seconds: 30);
  static const _maxSize = 256 * 1024 * 1024;
  static const _filePattern =
      r'\.(pdf|xlsx?|docx?|pptx?|zip|csv|apk|rar|txt|png|jpg|jpeg|webp)$';
  final _subscriptions = <StreamSubscription<dynamic>>[];
  WebviewController? _view;
  Timer? _watchdog;
  HttpClient? _transfer;
  int _generation = 0;
  bool _busy = true;
  bool _back = false;
  bool _next = false;
  bool _needsRuntime = false;
  bool _locating = false;
  bool _asking = false;
  String? _error;
  String? _document;
  Uri? _page;
  bool get _workspace => WorkspaceWeb.title(Uri.tryParse(widget.url)) != null;
  bool _leaving = false;
  final List<Uri> _workspaceHistory = [];

  Future<void> _guard(Future<void> Function() action) async {
    if (!_workspace) return _navigate(action);
    if (_leaving || !mounted) return;
    _leaving = true;
    try {
      final page = _page;
      if (await canLeaveQuiz(context, page) && mounted && page == _page) {
        await _navigate(action);
      }
    } finally {
      _leaving = false;
    }
  }

  void _close() {
    _guard(() async { Navigator.pop(context); });
  }

  static bool _trusted(Uri? url) =>
      url != null &&
      AnToan.laUrlHttpsCuaSite(url) &&
      url.port == 443 &&
      url.userInfo.isEmpty &&
      !url.path.startsWith('//');

  static bool _download(Uri url) =>
      RegExp(_filePattern, caseSensitive: false).hasMatch(url.path) ||
      url.path.endsWith('/download.php') ||
      url.path.endsWith('/tai-xuong.php');

  // The same WebView2 environment serves all tabs. Program Files is read-only.
  static Future<void> _prepareEnvironment() async {
    final support = await getApplicationSupportDirectory();
    final folder = await Directory(
      '${support.path}\\WebView2',
    ).create(recursive: true);
    await WebviewController.initializeEnvironment(userDataPath: folder.path);
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _release() {
    _watchdog?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _view?.dispose().catchError((Object _) {});
    _view = null;
    _page = null;
    _document = null;
    _workspaceHistory.clear();
  }

  @override
  void dispose() {
    _generation++;
    _transfer?.close(force: true);
    _release();
    super.dispose();
  }

  void _fail(String message) {
    if (!mounted) return;
    _watchdog?.cancel();
    _document = null;
    setState(() {
      _error = message;
      _busy = false;
    });
  }

  void _wait() {
    _watchdog?.cancel();
    _watchdog = Timer(_deadline, () {
      _generation++;
      _release();
      _fail(
        'Trang chưa phản hồi sau 30 giây. Hãy kiểm tra kết nối rồi thử lại.',
      );
    });
  }

  Future<void> _start() async {
    final generation = ++_generation;
    _release();
    setState(() {
      _busy = true;
      _back = _next = _needsRuntime = false;
      _error = null;
    });
    final destination = Uri.tryParse(widget.url);
    if (destination == null || !_trusted(destination)) {
      _fail('Đường dẫn này nằm ngoài hệ thống Viettel Khu Vực.');
      return;
    }
    _wait();
    try {
      final version = await WebviewController.getWebViewVersion();
      if (generation != _generation) return;
      if (version == null || version.isEmpty) {
        _needsRuntime = true;
        _fail(
          'Cài Microsoft Edge WebView2 Runtime để xem nội dung này. Sau khi cài, chọn Thử lại.',
        );
        return;
      }
      final ready = _environment ??= _prepareEnvironment();
      try {
        await ready;
      } catch (_) {
        if (identical(_environment, ready)) _environment = null;
        rethrow;
      }
      if (generation != _generation) return;
      final view = WebviewController();
      await view.initialize();
      if (generation != _generation) {
        await view.dispose();
        return;
      }
      _view = view;
      await view.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
      await view.setBackgroundColor(Colors.white);
      final ticket = await AuthService.getWebTicket();
      if (generation != _generation) return;
      // Do not inherit a different user's session when a new ticket is unavailable.
      if (_workspace && (ticket == null || ticket.trim().isEmpty)) {
        if (WorkspaceWeb.cabinet(destination)) {
          _fail('Không lấy được vé đăng nhập chấm tủ. Kiểm tra mạng hoặc đăng nhập lại.');
          return;
        }
        final token = await AuthService.getToken();
        if (generation != _generation) return;
        if (token != null && token.isNotEmpty) {
          _fail('Chưa xác nhận được phiên đăng nhập. Kiểm tra kết nối hoặc đăng nhập lại.');
          return;
        }
      }
      if (ticket == null) await view.clearCookies();
      await view.clearCache();
      if (generation != _generation) return;
      _subscriptions.addAll([
        view.historyChanged.listen((history) {
          if (_view != view) return;
          setState(() {
            _back = history.canGoBack;
            _next = history.canGoForward;
          });
        }),
        view.url.listen((raw) {
          if (_view != view || raw == 'about:blank') return;
          final url = Uri.tryParse(raw);
          if (!_trusted(url)) {
            _document = null;
            view.stop().catchError((Object _) {});
            _fail('Đã dừng chuyển đến trang ngoài hệ thống.');
            return;
          }
          if (_workspace && url != null && url.path != _login.path &&
              !url.queryParameters.containsKey('ticket')) {
            final n = _workspaceHistory.length;
            if (n >= 2 && _workspaceHistory[n - 2] == url) {
              _workspaceHistory.removeLast();
            } else if (n == 0 || _workspaceHistory.last != url) {
              _workspaceHistory.add(url);
            }
            setState(() => _page = url);
          } else {
            _page = url;
          }
        }),
        view.onLoadError.listen((status) {
          if (_view == view &&
              status != WebErrorStatus.WebErrorStatusOperationCanceled) {
            _fail(
              'Không thể kết nối với trang này. Hãy kiểm tra mạng rồi thử lại.',
            );
          }
        }),
        view.loadingState.listen((state) {
          if (_view != view || _error != null) return;
          if (state == LoadingState.loading) {
            _document = null;
            _wait();
            setState(() => _busy = true);
          } else if (state == LoadingState.navigationCompleted) {
            _watchdog?.cancel();
            setState(() => _busy = false);
            _bridge(view);
          }
        }),
        view.webMessage.listen((message) {
          if (_view == view) _message(message);
        }, onError: (Object _) {}),
      ]);
      setState(() {});
      await view.loadUrl(_withTicket(destination, ticket).toString());
    } catch (_) {
      if (generation == _generation) {
        _fail(
          'Không thể mở trang. Kiểm tra kết nối và Microsoft Edge WebView2 Runtime.',
        );
      }
    }
  }

  static Uri _withTicket(Uri target, String? ticket) {
    if (ticket == null ||
        target.origin != _login.origin ||
        target.path == _login.path) {
      return target;
    }
    return _login.replace(
      queryParameters: {
        'ticket': ticket,
        'redirect':
            target.path.isEmpty
                ? '/${target.hasQuery ? "?${target.query}" : ""}'
                : target.toString().substring(target.origin.length),
      },
    );
  }

  // Each completed document receives a fresh capability. No native location
  // callbacks are exposed to embedded frames or pages outside our origin.
  Future<void> _bridge(WebviewController view) async {
    final page = _page;
    if (page == null || !_trusted(page)) return;
    final random = Random.secure();
    final key = base64UrlEncode(List.generate(24, (_) => random.nextInt(256)));
    _document = key;
    try {
      if (_workspace && WorkspaceWeb.title(page) != null) {
        await view.executeScript(WorkspaceWeb.links(Theme.of(context).brightness == Brightness.dark));
      } else if (!_workspace) {
        final navigation = WorkspaceWeb.homeNavigation(
          page, Theme.of(context).brightness == Brightness.dark,
        );
        if (navigation != null) {
          try { await view.executeScript(navigation); } catch (_) {}
        }
      }
      await view.executeScript('''
        (() => {
          if (window.top !== window || location.origin !== ${jsonEncode(page.origin)}
              || !window.chrome?.webview) return;
          const key = ${jsonEncode(key)};
          window.__vkvPage = key;
          const send = (channel, data) =>
            window.chrome.webview.postMessage({key, channel, data});
          for (const channel of ['FlutterViTri', 'FlutterChonViTriCamTu']) {
            window[channel] = {postMessage: data => send(channel, data)};
          }
          if (window.__vkvClick) document.removeEventListener('click', window.__vkvClick, true);
          window.__vkvClick = event => {
            const link = event.target.closest?.('a[href]');
            if (!link || !event.isTrusted || event.defaultPrevented) return;
            const url = new URL(link.href, location.href);
            if (url.protocol !== 'https:') return;
            const file = new RegExp(${jsonEncode(_workspace ? WorkspaceWeb.filePattern : _filePattern)}, 'i').test(url.pathname)
              || url.pathname.endsWith('/download.php') || url.pathname.endsWith('/tai-xuong.php');
            if (url.origin !== location.origin || file || url.pathname === '/phan-mem/tai.php') {
              event.preventDefault();
              send('link', url.href);
            } else if (link.target === '_blank') {
              link.target = '_self';
            }
          };
          document.addEventListener('click', window.__vkvClick, true);
        })();
      ''');
    } catch (_) {
      // A document can be replaced by another navigation during injection.
    }
  }

  void _message(dynamic raw) {
    if (!_trusted(_page) ||
        _document == null ||
        _error != null ||
        ModalRoute.of(context)?.isCurrent != true)
      return;
    try {
      final msg = raw is String ? jsonDecode(raw) : raw;
      if (msg is! Map || msg['key'] != _document) return;
      final data = msg['data'];
      switch (msg['channel']) {
        case 'FlutterViTri':
          _locate(_document!);
          break;
        case 'FlutterChonViTriCamTu':
          final point = data is String ? jsonDecode(data) : data;
          if (point is! Map) return;
          if (point['thanh_cong'] == true) {
            Navigator.pop(context, true);
            return;
          }
          final lat = double.tryParse('${point['lat']}');
          final lng = double.tryParse('${point['lng']}');
          if (lat != null &&
              lng != null &&
              lat.abs() <= 90 &&
              lng.abs() <= 180) {
            Navigator.pop(context, {'lat': lat, 'lng': lng});
          }
          break;
        case 'link':
          if (data is! String) return;
          final url = Uri.tryParse(data);
          if (url == null ||
              url.scheme != 'https' ||
              url.host.isEmpty ||
              url.userInfo.isNotEmpty ||
              url.queryParameters.containsKey('ticket'))
            return;
          if (url.path == '/phan-mem/tai.php') {
            if (WorkspaceWeb.installer(url)) _askExternal(url);
          } else if (_workspace && WorkspaceWeb.download(url)) {
            _saveWorkspace(url);
          } else if (_trusted(url) && url.origin == _login.origin && _download(url)) {
            _save(url);
          } else {
            _askExternal(url);
          }
          break;
      }
    } catch (_) {
      // Ignore messages that do not match our two map channels or file links.
    }
  }

  Future<void> _locate(String key) async {
    if (_locating) return;
    _locating = true;
    var reply =
        "window.loiViTriTuApp?.('Kiểm tra quyền vị trí trong Cài đặt Windows.')";
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.denied &&
          permission != LocationPermission.deniedForever &&
          await Geolocator.isLocationServiceEnabled()) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
        reply = 'window.nhanViTriTuApp?.(${pos.latitude}, ${pos.longitude})';
      }
    } catch (_) {
      reply = "window.loiViTriTuApp?.('Không lấy được vị trí trên máy này.')";
    } finally {
      _locating = false;
    }
    if (!mounted || key != _document || !_trusted(_page)) return;
    try {
      await _view?.executeScript('''
        if (window.top === window && window.__vkvPage === ${jsonEncode(key)}
            && location.origin === ${jsonEncode(_page!.origin)}) { $reply; }
      ''');
    } catch (_) {
      // The user has navigated away.
    }
  }

  Future<void> _askExternal(Uri url) async {
    if (_asking) return;
    _asking = true;
    try {
      final yes = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Mở trình duyệt ngoài?'),
              content: Text('Trang đích thuộc ${url.authority}.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Mở'),
                ),
              ],
            ),
      );
      if (yes == true && mounted) await _launch(url);
    } finally {
      _asking = false;
    }
  }

  Future<void> _launch(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    _notify('Không mở được trình duyệt mặc định.');
  }

  void _notify(String message) {
    if (mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
  }

  // Keep one-use credentials and session cookies on the original HTTPS host.
  Future<HttpClientResponse> _request(HttpClient client, Uri target) async {
    final ticket = await AuthService.getWebTicket();
    var url = _withTicket(target, ticket);
    final cookies = <String, Cookie>{};
    for (var i = 0; i < 6; i++) {
      if (!_trusted(url) || url.origin != _login.origin)
        throw const FormatException();
      final request = await client.getUrl(url).timeout(_deadline);
      request.followRedirects = false;
      request.cookies.addAll(cookies.values);
      final response = await request.close().timeout(_deadline);
      if (response.statusCode == 200) return response;
      final next = response.headers.value(HttpHeaders.locationHeader);
      if (!response.isRedirect || next == null) throw const FormatException();
      for (final cookie in response.cookies) {
        cookies[cookie.name] = cookie;
      }
      await response.drain<void>().timeout(_deadline);
      url = url.resolve(next);
    }
    throw const FormatException();
  }

  String _suggestName(HttpClientResponse response, Uri url) {
    final header = response.headers.value(HttpHeaders.contentDisposition) ?? '';
    final encoded = RegExp(
      r"filename\*=UTF-8''([^;]+)",
      caseSensitive: false,
    ).firstMatch(header);
    final simple = RegExp(
      r'filename="?([^";]+)"?',
      caseSensitive: false,
    ).firstMatch(header);
    final raw =
        encoded != null
            ? Uri.decodeComponent(encoded[1]!)
            : simple?[1] ??
                (url.pathSegments.isNotEmpty
                    ? url.pathSegments.last
                    : 'tai-lieu');
    var name = AnToan.tenFile(
      raw,
    ).replaceAll(RegExp(r'[\u202a-\u202e\u2066-\u2069]'), '');
    if (RegExp(
      r'^(com[1-9]|lpt[1-9]|con|aux|nul|prn)\.',
      caseSensitive: false,
    ).hasMatch(name)) {
      name = 'vkv-$name';
    }
    if (!RegExp(_filePattern, caseSensitive: false).hasMatch(name)) {
      name =
          response.headers.contentType?.mimeType == 'application/pdf'
              ? 'tai-lieu.pdf'
              : 'tai-lieu.bin';
    }
    return name;
  }

  Future<void> _saveWorkspace(Uri url) async {
    if (!mounted || _transfer != null) return;
    final client = HttpClient()..connectionTimeout = _deadline;
    setState(() => _transfer = client);
    try {
      await openWorkspaceFile(context, client, url);
    } finally {
      if (mounted) setState(() => _transfer = null);
    }
  }

  Future<void> _save(Uri url) async {
    if (_transfer != null) return;
    final client = HttpClient()..connectionTimeout = _deadline;
    setState(() => _transfer = client);
    Directory? temp;
    try {
      final response = await _request(client, url);
      if (response.headers.contentType?.mimeType == 'text/html') {
        _notify('Máy chủ trả về trang web. Kiểm tra quyền truy cập tài liệu.');
        return;
      }
      if (response.contentLength > _maxSize) throw const _TooLarge();
      temp = await Directory.systemTemp.createTemp('vkv_');
      final file = File('${temp.path}\\download.part');
      var received = 0;
      final sink = file.openWrite();
      try {
        await sink.addStream(
          response.timeout(_deadline).map((bytes) {
            received += bytes.length;
            if (received > _maxSize) throw const _TooLarge();
            return bytes;
          }),
        );
      } finally {
        await sink.close();
      }
      if (!mounted || received == 0) throw const FormatException();
      final save = await getSaveLocation(
        suggestedName: _suggestName(response, url),
      );
      if (save == null || !mounted) return;
      await file.copy(save.path);
      _notify('Đã lưu tài liệu.');
    } on _TooLarge {
      _notify('Tài liệu vượt giới hạn 256 MB của ứng dụng.');
    } catch (_) {
      _notify('Không tải được tài liệu. Kiểm tra mạng và quyền lưu tệp.');
    } finally {
      client.close(force: true);
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
      if (mounted) setState(() => _transfer = null);
    }
  }

  Future<void> _navigate(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      _fail('Không tải được trang. Vui lòng thử lại.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    final ready = view != null && _error == null && _transfer == null;
    final screen = Scaffold(
      appBar: _workspace ? UtilityBar(
        leading: CloseButton(onPressed: _close),
        title: WorkspaceWeb.title(_page) ?? widget.title,
        actions: [
          IconButton(
            tooltip: 'Trang trước',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: ready && _back && _workspaceHistory.length > 1 && !_busy ? () => _guard(view.goBack) : null,
          ),
          IconButton(
            tooltip: 'Trang sau',
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: ready && _next && !_busy ? () => _guard(view.goForward) : null,
          ),
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: ready && !_busy ? () => _guard(view.reload) : null,
          ),
        ],
      ) : AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        leading: const CloseButton(),
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Trang trước',
            icon: const StudioIcon(Icons.arrow_back_rounded),
            onPressed: ready && _back ? () => _navigate(view.goBack) : null,
          ),
          IconButton(
            tooltip: 'Trang sau',
            icon: const StudioIcon(Icons.arrow_forward_rounded),
            onPressed: ready && _next ? () => _navigate(view.goForward) : null,
          ),
          IconButton(
            tooltip: 'Tải lại',
            icon: const StudioIcon(Icons.refresh_rounded),
            onPressed: ready && !_busy ? () => _navigate(view.reload) : null,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (view != null && _error == null)
            KeyedSubtree(key: ObjectKey(view), child: Webview(view)),
          if (_busy)
            const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(minHeight: 3),
            ),
          if (_transfer != null)
            const ColoredBox(
              color: Colors.black38,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Đang tải tài liệu…'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_error != null)
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StudioIcon(
                        _needsRuntime
                            ? Icons.desktop_windows
                            : Icons.cloud_off_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 48,
                      ),
                      const SizedBox(height: 18),
                      Text(_error!),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          if (_needsRuntime)
                            OutlinedButton(
                              onPressed: () => _launch(_runtime),
                              child: const Text('Trang tải của Microsoft'),
                            ),
                          FilledButton.icon(
                            onPressed: _workspace ? () => _guard(_start) : _start,
                            icon: const StudioIcon(Icons.refresh_rounded),
                            label: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (!_workspace) return screen;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: screen,
    );
  }
}

class _TooLarge implements Exception {
  const _TooLarge();
}
