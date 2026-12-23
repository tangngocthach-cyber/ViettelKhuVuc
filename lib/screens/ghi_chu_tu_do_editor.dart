import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import '../models/ghi_chu_tu_do.dart';
import '../services/ghi_chu_tu_do_service.dart';
import '../widgets/utility_kit.dart';
import 've_tay_screen.dart';

enum NoteStart { text, drawing, audio }

class GhiChuTuDoChiTietScreen extends StatefulWidget {
  const GhiChuTuDoChiTietScreen({super.key, this.ghiChu, this.day, this.start = NoteStart.text});
  final GhiChuTuDo? ghiChu;
  final DateTime? day;
  final NoteStart start;

  @override
  State<GhiChuTuDoChiTietScreen> createState() => _EditorState();
}

class _EditorState extends State<GhiChuTuDoChiTietScreen> with WidgetsBindingObserver {
  late final _title = TextEditingController(text: widget.ghiChu?.tieuDe);
  late final _body = TextEditingController(text: widget.ghiChu?.noiDung);
  late final _created = widget.ghiChu?.ngayTao ?? DateTime.now();
  late final _id = widget.ghiChu?.id ?? _created.microsecondsSinceEpoch;
  late String? _day = widget.ghiChu?.ngayLich ??
      (widget.day == null ? null : GhiChuTuDo.ngay(widget.day!));
  late String? _drawing = widget.ghiChu?.duongDanVeTay;
  late String? _audio = widget.ghiChu?.duongDanGhiAm;
  late int? _duration = widget.ghiChu?.giayGhiAm;
  late bool _pin = widget.ghiChu?.ghim ?? false;
  AudioRecorder? _mic;
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerState;
  Timer? _debounce, _tick;
  final _elapsed = Stopwatch();
  bool _recording = false, _playing = false, _busy = false, _closing = false;
  bool _failure = false, _background = false;
  int _revision = 0, _saved = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (widget.start != NoteStart.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _handle(widget.start == NoteStart.drawing ? _draw : _record);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _background = state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    if (_background) {
      if (_recording) _handle(_stop);
      if (_playing) _handle(() async => _player!.pause());
      _save();
    }
  }

  Future<void> _release() async {
    try { await _playerState?.cancel(); } catch (_) {}
    try { await _player?.dispose(); } catch (_) {}
    try { await _mic?.dispose(); } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _tick?.cancel();
    _title.dispose();
    _body.dispose();
    _release();
    super.dispose();
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _changed() {
    if (_closing) return;
    setState(() => _revision++);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _save);
  }

  GhiChuTuDo _snapshot() => GhiChuTuDo(
    id: _id, tieuDe: _title.text.trim(), noiDung: _body.text,
    ngayTao: _created, ngayCapNhat: DateTime.now(), ghim: _pin, ngayLich: _day,
    duongDanVeTay: _drawing, duongDanGhiAm: _audio, giayGhiAm: _duration,
  );

  Future<bool> _save() async {
    _debounce?.cancel();
    if (_revision == _saved) return true;
    final n = _snapshot();
    if (n.rong) return true;
    final rev = _revision;
    try {
      await GhiChuTuDoService.luu(n);
      if (mounted) setState(() { _saved = rev; _failure = false; });
      return true;
    } catch (_) {
      if (mounted) setState(() => _failure = true);
      return false;
    }
  }

  Future<void> _close() async {
    if (_busy || _closing) return;
    if (_recording) {
      await _handle(_stop);
      if (!mounted || _recording) return;
    }
    if (_snapshot().rong && (widget.ghiChu != null || _saved > 0) && _revision != _saved) {
      final leave = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Ghi chú đang trống'),
        content: const Text('Thoát sẽ giữ lại bản đã lưu gần nhất. Để xóa, chọn Chuyển vào Thùng rác trong sổ.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Viết tiếp')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Thoát')),
        ],
      ));
      if (leave != true || !mounted) return;
    }
    setState(() => _closing = true);
    final success = await _save();
    if (!mounted) return;
    if (success) {
      Navigator.pop(context, _saved > 0);
    } else {
      setState(() => _closing = false);
      final leave = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Chưa lưu được'),
        content: const Text('Kiểm tra bộ nhớ rồi thử lại. Thoát bây giờ sẽ mất phần chưa lưu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Bỏ thay đổi chưa lưu')),
          TextButton(onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: [_title.text, _body.text].join('\n')));
              if (ctx.mounted) Navigator.pop(ctx);
              _message('Đã sao chép văn bản.');
            } catch (_) {
              if (ctx.mounted) Navigator.pop(ctx);
              _message('Không sao chép được.');
            }
          }, child: const Text('Sao chép chữ')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Quay lại')),
        ],
      ));
      if (mounted && leave == true) Navigator.pop(context, _saved > 0);
    }
  }

  Future<void> _handle(Future<void> Function() job) async {
    if (_busy || _closing || !mounted) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (_) {
      _message('Không dùng được tính năng này. Kiểm tra quyền truy cập và tệp trên máy.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _draw() async {
    Uint8List? bytes;
    if (_drawing != null) bytes = await File(_drawing!).readAsBytes();
    if (!mounted) return;
    final image = await Navigator.push<Uint8List>(context, MaterialPageRoute(
      builder: (_) => VeTayScreen(anhBanDauNenVe: bytes),
    ));
    if (image == null || !mounted) return;
    final path = await GhiChuTuDoService.duongDanTepMoi('png');
    await File(path).writeAsBytes(image, flush: true);
    if (!mounted) return;
    _drawing = path;
    _changed();
    await _save();
  }

  Future<void> _record() async {
    await _player?.stop();
    if (!mounted) return;
    final mic = _mic ??= AudioRecorder();
    if (!await mic.hasPermission()) {
      _message('Hãy cấp quyền micro để ghi âm.');
      return;
    }
    final path = await GhiChuTuDoService.duongDanTepMoi('m4a');
    if (!mounted || _background) return;
    await mic.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
    if (!mounted || _background) {
      await mic.cancel();
      return;
    }
    _elapsed..reset()..start();
    setState(() => _recording = true);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
      if (_elapsed.elapsed.inSeconds >= 600) _handle(_stop);
    });
  }

  Future<void> _stop({bool cancel = false}) async {
    _tick?.cancel();
    _elapsed.stop();
    try {
      if (cancel) {
        await _mic!.cancel();
        return;
      }
      final path = await _mic!.stop();
      if (path == null || await File(path).length() == 0) {
        _message('Không nhận được âm thanh. Thử ghi lại.');
        return;
      }
      if (!mounted) return;
      _audio = path;
      _duration = _elapsed.elapsed.inSeconds.clamp(1, 600).toInt();
      _changed();
      await _save();
    } catch (_) {
      try { await _mic?.dispose(); } catch (_) {}
      _mic = null;
      rethrow;
    } finally {
      if (mounted) setState(() => _recording = false);
    }
  }

  Future<void> _play() async {
    final player = _player ??= AudioPlayer();
    _playerState ??= player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playing = s == PlayerState.playing);
    }, onError: (Object _) => _message('Không phát được bản ghi.'));
    if (_playing) {
      await player.pause();
    } else if (player.state == PlayerState.paused) {
      await player.resume();
    } else {
      await player.play(DeviceFileSource(_audio!));
    }
  }

  Future<void> _pickDay() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_day ?? '') ?? DateTime.now(),
      firstDate: DateTime(1900), lastDate: DateTime(2100, 12, 31),
      helpText: 'Gắn vào lịch', cancelText: 'Hủy', confirmText: 'Chọn',
    );
    if (!mounted || date == null) return;
    _day = GhiChuTuDo.ngay(date);
    _changed();
  }

  String _time(int seconds) => '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final disabled = _closing || _busy || _recording;
    final day = _day?.split('-').reversed.join('/');
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) { if (!didPop) _close(); },
      child: Scaffold(
        appBar: UtilityBar(
          title: widget.ghiChu == null ? 'Ghi chú mới' : 'Sửa ghi chú',
          leading: IconButton(tooltip: 'Quay lại', icon: const Icon(Icons.arrow_back_rounded), onPressed: _close),
          actions: [
            IconButton(tooltip: _pin ? 'Bỏ ghim' : 'Ghim',
                icon: Icon(_pin ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    color: _pin ? c.primary : null),
                onPressed: _closing ? null : () { _pin = !_pin; _changed(); }),
            IconButton.filled(tooltip: 'Lưu và đóng', icon: const Icon(Icons.check_rounded),
                onPressed: _closing || _busy ? null : _close),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(children: [
              if (_busy || _closing) const LinearProgressIndicator(minHeight: 2),
              Expanded(child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                children: [
                  Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(_failure ? 'Chưa lưu được' : _revision != _saved
                        ? (_snapshot().rong ? 'Chưa có nội dung' : 'Đang lưu…')
                        : _saved > 0 || widget.ghiChu != null ? 'Đã lưu trên máy' : 'Tự lưu trên máy',
                        style: TextStyle(color: _failure ? c.error : c.onSurfaceVariant)),
                    if (_failure) TextButton(onPressed: _save, child: const Text('Thử lại')),
                    if (day != null) InputChip(
                      label: Text(day), avatar: const Icon(Icons.today_outlined, size: 18),
                      onPressed: disabled ? null : () => _handle(_pickDay),
                      onDeleted: disabled ? null : () { _day = null; _changed(); },
                    ),
                  ]),
                  const SizedBox(height: 10),
                  UtilityPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextField(
                      controller: _title, onChanged: (_) => _changed(),
                      readOnly: _closing,
                      textInputAction: TextInputAction.next,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 23),
                      decoration: const InputDecoration.collapsed(hintText: 'Tiêu đề'),
                    ),
                    const Divider(height: 28),
                    TextField(
                      controller: _body, onChanged: (_) => _changed(), minLines: 7, maxLines: null,
                      readOnly: _closing,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(fontSize: 16, height: 1.55),
                      decoration: const InputDecoration.collapsed(hintText: 'Viết ghi chú…'),
                    ),
                    if (_audio != null) Row(children: [
                      IconButton(
                        tooltip: _playing ? 'Tạm dừng' : 'Nghe bản ghi',
                        icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle, color: c.primary),
                        onPressed: disabled ? null : () => _handle(_play),
                      ),
                      Expanded(child: Text('Ghi âm  ${_time(_duration ?? 0)}')),
                      IconButton(
                        tooltip: 'Gỡ bản ghi', icon: const Icon(Icons.close),
                        onPressed: disabled ? null : () => _handle(() async {
                          await _player?.stop();
                          if (!mounted) return;
                          _audio = null;
                          _duration = null;
                          _changed();
                        }),
                      ),
                    ]),
                    if (_drawing != null) Stack(children: [
                      InkWell(
                        onTap: disabled ? null : () => _handle(_draw),
                        child: Image.file(File(_drawing!), width: double.infinity,
                          height: 216, fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Text('Không đọc được bản vẽ.')),
                      ),
                      Positioned(top: 0, right: 0, child: IconButton.filledTonal(
                        tooltip: 'Gỡ bản vẽ', icon: const Icon(Icons.close),
                        onPressed: disabled ? null : () { _drawing = null; _changed(); },
                      )),
                    ]),
                  ])),
                ],
              )),
              Material(
                color: c.surface,
                child: SizedBox(width: double.infinity, height: 60, child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _recording ? [
                    IconButton(tooltip: 'Hủy bản ghi', icon: const Icon(Icons.close),
                        onPressed: () => _handle(() => _stop(cancel: true))),
                    Flexible(child: FittedBox(child: Text('●  ${_time(_elapsed.elapsed.inSeconds)}',
                        style: TextStyle(color: c.error, fontWeight: FontWeight.bold, fontSize: 18)))),
                    IconButton.filled(tooltip: 'Dừng ghi âm', icon: const Icon(Icons.stop_rounded),
                        onPressed: () => _handle(_stop)),
                  ] : [
                    IconButton(tooltip: 'Viết tay', icon: const Icon(Icons.gesture_rounded),
                        onPressed: disabled ? null : () => _handle(_draw)),
                    IconButton(tooltip: 'Ghi âm', icon: const Icon(Icons.mic_none_rounded),
                        onPressed: disabled ? null : () => _handle(() async {
                          if (_audio != null) {
                            final ok = await showDialog<bool>(context: context,
                              builder: (ctx) => AlertDialog(scrollable: true,
                                title: const Text('Thay bản ghi âm?'),
                                content: const Text('Bản cũ được giữ đến khi ghi âm mới thành công.'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ghi lại')),
                                ],
                              ));
                            if (!mounted || ok != true) return;
                          }
                          await _record();
                        })),
                    IconButton(tooltip: 'Gắn vào lịch', icon: const Icon(Icons.edit_calendar_outlined),
                        onPressed: disabled ? null : () => _handle(_pickDay)),
                    IconButton(tooltip: 'Ẩn bàn phím', icon: const Icon(Icons.keyboard_hide_outlined),
                        onPressed: () => FocusScope.of(context).unfocus()),
                  ],
                )),
              ),
            ]),
          )),
        ),
      ),
    );
  }
}
