import '../widgets/studio_backdrop.dart';
import '../widgets/studio_icon.dart';
import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/chon_tep_service.dart';
import '../services/qr_service.dart';

class QrScannerScreen extends StatefulWidget {
  /// true: đọc được mã thì đóng màn và trả nội dung cho nơi gọi.
  final bool traKetQua;
  const QrScannerScreen({super.key, this.traKetQua = false});
  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _camera = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  bool _busy = false;
  String? _result;
  String? _error;

  void _accept(String value) {
    if (!mounted ||
        _result != null ||
        value.trim().isEmpty ||
        ModalRoute.of(context)?.isCurrent != true)
      return;
    if (widget.traKetQua) {
      _result = value;
      Navigator.pop(context, value);
      return;
    }
    setState(() {
      _result = value;
      _error = null;
    });
  }

  Future<void> _file() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final paths =
          _camera
              ? await ChonTepService.chonAnh(rongToiDa: 2200)
              : (await ChonTepService.chonTep(
                duoi: const {'png', 'jpg', 'jpeg', 'webp'},
                mime: const ['image/*'],
              )).$1;
      if (!mounted || paths.isEmpty) return;
      final result = await compute(readQrFile, paths.first);
      if (result == null) {
        _error = 'Chưa tìm thấy mã QR. Hãy chọn ảnh rõ, có đủ bốn góc của mã.';
      } else {
        _accept(result);
      }
    } on FormatException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể đọc ảnh. Hãy chọn lại ảnh JPG, PNG hoặc WebP.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Uri url) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Mở trong trình duyệt?'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    url.authority,
                    style: Theme.of(context).textTheme.titleMedium,
                    textDirection: TextDirection.ltr,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    url.scheme == 'http'
                        ? 'Kết nối HTTP không mã hóa. Chỉ tiếp tục khi bạn tin cậy trang này.'
                        : 'Kiểm tra tên miền trước khi tiếp tục.',
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    url.toString(),
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Mở trang'),
              ),
            ],
          ),
    );
    if (!mounted || confirm != true) return;
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted)
      setState(
        () =>
            _error = 'Máy không mở được liên kết. Bạn có thể sao chép địa chỉ.',
      );
  }

  @override
  Widget build(BuildContext context) {
    final raw = _result;
    final link = raw == null ? null : qrWebLink(raw);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: const Text('Quét mã QR'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (raw == null) ...[
                  Text(
                    _camera ? 'Đưa mã vào khung' : 'Đọc mã QR từ ảnh',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _camera
                        ? 'Giữ máy ổn định hoặc chọn ảnh có sẵn.'
                        : 'Chọn ảnh chụp màn hình hoặc tệp JPG, PNG, WebP trên máy.',
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: ColoredBox(
                      color: const Color(0xff14213b),
                      child: AspectRatio(
                        aspectRatio: _camera ? 1 : 1.55,
                        child:
                            _busy
                                ? const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                )
                                : _camera
                                ? _QrCamera(onValue: _accept)
                                : const Center(
                                  child: StudioIcon(
                                    Icons.qr_code_scanner_rounded,
                                    color: Colors.white,
                                    size: 100,
                                  ),
                                ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _busy ? null : _file,
                    icon: const StudioIcon(Icons.photo_library_outlined),
                    label: Text(_busy ? 'Đang đọc ảnh…' : 'Chọn ảnh có mã QR'),
                  ),
                ] else ...[
                  StudioIcon(
                    Icons.check_circle_rounded,
                    color: colors.primary,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    link == null
                        ? 'Nội dung mã QR'
                        : 'Liên kết đến ${link.authority}',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: SelectableText(raw),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (link != null)
                    FilledButton.icon(
                      onPressed: () => _open(link),
                      icon: const StudioIcon(Icons.open_in_new),
                      label: const Text('Kiểm tra và mở liên kết'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await Clipboard.setData(ClipboardData(text: raw));
                        if (mounted)
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Đã sao chép nội dung'),
                            ),
                          );
                      } catch (_) {
                        if (mounted)
                          setState(
                            () =>
                                _error =
                                    'Không thể sao chép tự động. Hãy chọn văn bản ở trên.',
                          );
                      }
                    },
                    icon: const StudioIcon(Icons.copy_rounded),
                    label: const Text('Sao chép'),
                  ),
                  TextButton.icon(
                    onPressed:
                        () => setState(() {
                          _result = null;
                          _error = null;
                        }),
                    icon: const StudioIcon(Icons.refresh_rounded),
                    label: const Text('Quét mã khác'),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(_error!, style: TextStyle(color: colors.error)),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    StudioIcon(
                      Icons.privacy_tip_outlined,
                      size: 19,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Mã được đọc trên thiết bị. Ứng dụng không lưu lịch sử quét.',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QrCamera extends StatefulWidget {
  const _QrCamera({required this.onValue});
  final ValueChanged<String> onValue;
  @override
  State<_QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<_QrCamera> with WidgetsBindingObserver {
  final _controller = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _failed = false;
  bool _visible = false;
  bool _active =
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? false;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    } else {
      _run(_controller.stop);
    }
  }

  Future<void> _pending = Future.value();
  void _run(Future<void> Function() action) {
    _pending = _pending.then((_) async {
      if (!mounted) return;
      try {
        await action();
      } catch (_) {
        if (mounted) setState(() => _failed = true);
      }
    });
  }

  void _start() => _run(() async {
    if (!_active || !_visible) return;
    if (_failed) setState(() => _failed = false);
    if (!_controller.value.isRunning) await _controller.start();
  });
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) {
      _start();
    } else {
      _run(_controller.stop);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(
      _pending.then((_) => _controller.dispose()).catchError((Object _) {}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          useAppLifecycleState: false,
          errorBuilder: (_, __) => const SizedBox.shrink(),
          onDetect: (capture) {
            if (!mounted || !_active || !_visible) return;
            for (final code in capture.barcodes) {
              final value = code.rawValue;
              if (code.format == BarcodeFormat.qrCode &&
                  value != null &&
                  value.trim().isNotEmpty) {
                widget.onValue(value);
                break;
              }
            }
          },
        ),
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, state, _) {
            if (_failed || state.error != null)
              return ColoredBox(
                color: const Color(0xff14213b),
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const StudioIcon(
                          Icons.no_photography_outlined,
                          color: Colors.white,
                          size: 32,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Camera chưa sẵn sàng. Hãy kiểm tra quyền camera hoặc chọn ảnh bên dưới.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white),
                        ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            TextButton(
                              onPressed: _start,
                              child: const Text(
                                'Thử lại',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                            TextButton(
                              onPressed: openAppSettings,
                              child: const Text(
                                'Cài đặt',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            if (!state.isRunning)
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            return Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: FractionallySizedBox(
                      widthFactor: .68,
                      heightFactor: .68,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white, width: 2.4),
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: IconButton.filled(
                    tooltip: 'Đổi camera',
                    onPressed: () => _run(() => _controller.switchCamera()),
                    icon: const StudioIcon(Icons.cameraswitch_rounded),
                  ),
                ),
                if (state.torchState != TorchState.unavailable)
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: IconButton.filled(
                      tooltip: 'Đèn flash',
                      onPressed: () => _run(_controller.toggleTorch),
                      icon: StudioIcon(
                        state.torchState == TorchState.on
                            ? Icons.flash_on
                            : Icons.flash_off,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
