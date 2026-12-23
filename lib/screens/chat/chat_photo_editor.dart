import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'dart:typed_data';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Trả lại ảnh gốc khi chọn gửi nguyên ảnh, hoặc tệp tạm mới sau khi chỉnh.
Future<File?> editChatPhoto(BuildContext context, File input) =>
    Navigator.of(context).push<File>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _PhotoEditor(input),
      ),
    );

const _palette = [
  Color(0xfffa1649),
  Color(0xffffcc33),
  Color(0xff29e0bf),
  Color(0xff4096ff),
  Colors.white,
  Colors.black,
];

enum _Tool { pen, caption, crop }

enum _Kind { line, text, rotate, cut }

class _Change {
  final _Kind kind;
  final Size before;
  final Color color;
  final List<Offset> points;
  final String text;
  final Rect? crop;
  const _Change(
    this.kind,
    this.before, {
    this.color = Colors.white,
    this.points = const [],
    this.text = '',
    this.crop,
  });
  Size get after => switch (kind) {
    _Kind.rotate => Size(before.height, before.width),
    _Kind.cut => crop!.size,
    _ => before,
  };
}

void _paintPhoto(Canvas canvas, ui.Image image, List<_Change> edits) {
  final layers = <_Change>[];
  for (final e in edits.reversed) {
    if (e.kind == _Kind.rotate || e.kind == _Kind.cut) {
      canvas.save();
      canvas.clipRect(Offset.zero & e.after);
      if (e.kind == _Kind.rotate) {
        canvas.translate(e.before.height, 0);
        canvas.rotate(math.pi / 2);
      } else {
        canvas.translate(-e.crop!.left, -e.crop!.top);
      }
    }
    layers.add(e);
  }
  canvas.drawImage(
    image,
    Offset.zero,
    Paint()..filterQuality = FilterQuality.medium,
  );
  for (final e in layers.reversed) {
    final edge = e.before.shortestSide;
    if (e.kind == _Kind.line) {
      final pen = Paint()
        ..color = e.color
        ..strokeWidth = math.max(2.0, edge * .012)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(e.points.first.dx, e.points.first.dy);
      for (final p in e.points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      if (e.points.length == 1) {
        canvas.drawCircle(
          e.points.first,
          pen.strokeWidth / 2,
          pen..style = PaintingStyle.fill,
        );
      } else {
        canvas.drawPath(path, pen);
      }
    } else if (e.kind == _Kind.text) {
      final margin = edge * .018;
      final tp = TextPainter(
        text: TextSpan(
          text: e.text,
          style: TextStyle(
            fontSize: edge * .06,
            fontWeight: FontWeight.w800,
            color: e.color,
            height: 1.18,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: e.before.width - 2 * margin);
      final x = (e.points.first.dx - tp.width / 2)
          .clamp(margin, math.max(margin, e.before.width - tp.width - margin))
          .toDouble();
      final y = (e.points.first.dy - tp.height / 2)
          .clamp(margin, math.max(margin, e.before.height - tp.height - margin))
          .toDouble();
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset(x, y) & tp.size).inflate(margin * .7),
          Radius.circular(margin * .6),
        ),
        Paint()
          ..color = e.color == Colors.black
              ? const Color(0xdeffffff)
              : const Color(0x9c000000),
      );
      tp.paint(canvas, Offset(x, y));
      tp.dispose();
    } else {
      canvas.restore();
    }
  }
}

class _Frame extends CustomPainter {
  final ui.Image image;
  final List<_Change> edits;
  final Rect? crop;
  final Size source;
  _Frame(this.image, this.edits, this.crop, this.source);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / source.width, size.height / source.height);
    _paintPhoto(canvas, image, edits);
    if (crop != null) {
      final p = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & source)
        ..addRect(crop!);
      canvas.drawPath(p, Paint()..color = Colors.black54);
      canvas.drawRect(
        crop!,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * source.width / size.width,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Frame oldDelegate) => true;
}

class _PhotoEditor extends StatefulWidget {
  final File input;
  const _PhotoEditor(this.input);
  @override
  State<_PhotoEditor> createState() => _PhotoEditorState();
}

class _PhotoEditorState extends State<_PhotoEditor> {
  ui.Image? _image;
  final _history = <_Change>[], _redo = <_Change>[];
  final _stroke = <Offset>[];
  Rect? _crop;
  bool _busy = false, _failed = false;
  _Tool _tool = _Tool.pen;
  Color _ink = _palette.first;
  Size get _source => _history.isEmpty
      ? Size(_image!.width.toDouble(), _image!.height.toDouble())
      : _history.last.after;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bytes = await ui.ImmutableBuffer.fromUint8List(
        await widget.input.readAsBytes(),
      );
      final codec = await ui.instantiateImageCodecWithSize(
        bytes,
        getTargetSize: (w, h) {
          if (math.max(w, h) <= 2048) return ui.TargetImageSize();
          return w >= h
              ? ui.TargetImageSize(width: 2048)
              : ui.TargetImageSize(height: 2048);
        },
      );
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        setState(() => _image = frame.image);
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _change(_Change e) {
    setState(() {
      _history.add(e);
      _redo.clear();
      _crop = null;
      _stroke.clear();
    });
  }

  void _select(_Tool t) => setState(() {
    _tool = t;
    _crop = null;
    _stroke.clear();
  });
  void _applyCrop() {
    if (_crop == null || _crop!.shortestSide < 12) return;
    _change(_Change(_Kind.cut, _source, crop: _crop));
    _select(_Tool.pen);
  }

  Future<void> _addText(Offset at) async {
    String value = '';
    final s = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chữ trên ảnh'),
        content: TextField(
          autofocus: true,
          maxLength: 60,
          onChanged: (v) => value = v,
          onSubmitted: (v) => Navigator.pop(ctx, v),
          decoration: const InputDecoration(hintText: 'Nhập nội dung'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
    if (!mounted || s == null || s.trim().isEmpty) return;
    _change(
      _Change(_Kind.text, _source, points: [at], color: _ink, text: s.trim()),
    );
  }

  Future<void> _finish() async {
    if (_busy) return;
    if (_history.isEmpty) {
      Navigator.pop(context, widget.input);
      return;
    }
    setState(() => _busy = true);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _paintPhoto(canvas, _image!, _history);
      final picture = recorder.endRecording();
      final ui.Image rendered;
      try {
        rendered = await picture.toImage(
          _source.width.round(),
          _source.height.round(),
        );
      } finally {
        picture.dispose();
      }
      final ByteData? data;
      try {
        data = await rendered.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        rendered.dispose();
      }
      if (data == null || data.lengthInBytes > 20 * 1024 * 1024)
        throw const FormatException();
      final dir = await getTemporaryDirectory();
      final output = File(
        '${dir.path}/vkv_photo_${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await output.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      if (mounted) {
        Navigator.pop(context, output);
      } else {
        await output.delete();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa lưu được ảnh. Hãy thử lại hoặc hủy.'),
        ),
      );
    }
  }

  Widget _stage() => LayoutBuilder(
    builder: (context, bounds) {
      final size = applyBoxFit(
        BoxFit.contain,
        _source,
        bounds.biggest,
      ).destination;
      if (size.isEmpty) return const SizedBox.shrink();
      Offset at(Offset local) => Offset(
        (local.dx * _source.width / size.width)
            .clamp(0.0, _source.width)
            .toDouble(),
        (local.dy * _source.height / size.height)
            .clamp(0.0, _source.height)
            .toDouble(),
      );
      return Center(
        child: GestureDetector(
          key: const ValueKey('photo-surface'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final p = at(d.localPosition);
            if (_tool == _Tool.caption) {
              _addText(p);
            } else if (_tool == _Tool.pen) {
              _change(_Change(_Kind.line, _source, points: [p], color: _ink));
            }
          },
          onPanStart: _tool == _Tool.caption
              ? null
              : (d) => setState(() {
                  _stroke
                    ..clear()
                    ..add(at(d.localPosition));
                  _crop = null;
                }),
          dragStartBehavior: DragStartBehavior.down,
          onPanUpdate: (d) {
            if (_stroke.isEmpty) return;
            final p = at(d.localPosition);
            setState(() {
              if (_tool == _Tool.crop) {
                _crop = Rect.fromPoints(_stroke.first, p);
              } else {
                _stroke.add(p);
              }
            });
          },
          onPanCancel: () => setState(() {
            _stroke.clear();
            _crop = null;
          }),
          onPanEnd: (_) {
            if (_stroke.isEmpty) return;
            if (_tool == _Tool.pen) {
              _change(
                _Change(
                  _Kind.line,
                  _source,
                  points: List.of(_stroke),
                  color: _ink,
                ),
              );
            } else {
              setState(() => _stroke.clear());
            }
          },
          child: CustomPaint(
            size: size,
            painter: _Frame(
              _image!,
              [
                ..._history,
                if (_stroke.isNotEmpty && _tool == _Tool.pen)
                  _Change(_Kind.line, _source, points: _stroke, color: _ink),
              ],
              _crop,
              _source,
            ),
          ),
        ),
      );
    },
  );
  Widget _button(
    IconData icon,
    String label,
    VoidCallback? onTap, {
    bool selected = false,
  }) => IconButton(
    tooltip: label,
    icon: Icon(icon),
    onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: selected ? const Color(0xffdb0035) : null,
      foregroundColor: Colors.white,
      disabledForegroundColor: Colors.white30,
    ),
  );
  @override
  Widget build(BuildContext context) {
    final ok = _image != null && !_busy;
    final pending = _crop != null;
    final canApply = pending && _crop!.shortestSide >= 12;
    final compact = MediaQuery.sizeOf(context).height < 480;
    return Scaffold(
      backgroundColor: const Color(0xff0c1221),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: _busy,
          child: Column(
            children: [
              Row(
                children: [
                  _button(Icons.close, 'Hủy', () => Navigator.pop(context)),
                  const Expanded(
                    child: Text(
                      'Sửa ảnh',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _button(
                    Icons.undo,
                    'Hoàn tác',
                    pending
                        ? () => _select(_Tool.crop)
                        : _history.isEmpty
                        ? null
                        : () =>
                              setState(() => _redo.add(_history.removeLast())),
                  ),
                  _button(
                    Icons.redo,
                    'Làm lại',
                    pending || _redo.isEmpty
                        ? null
                        : () =>
                              setState(() => _history.add(_redo.removeLast())),
                  ),
                  FilledButton(
                    onPressed: ok && !pending ? _finish : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xffd90034),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text('Gửi'),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
              Expanded(
                child: _busy
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : _failed
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Không thể xem trước định dạng này.',
                              style: TextStyle(color: Colors.white),
                            ),
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(context, widget.input),
                              child: const Text(
                                'Gửi ảnh gốc',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      )
                    : _image == null
                    ? const Center(child: CircularProgressIndicator())
                    : _stage(),
              ),
              if (ok) ...[
                if (!compact || _tool != _Tool.pen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                    child: Text(
                      _tool == _Tool.pen
                          ? 'Vẽ trực tiếp lên ảnh'
                          : _tool == _Tool.caption
                          ? 'Chạm vào vị trí muốn đặt chữ'
                          : pending && !canApply
                          ? 'Hãy chọn vùng lớn hơn'
                          : 'Kéo trên ảnh để chọn vùng cần giữ',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ),
                if (_tool == _Tool.crop)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => _select(_Tool.pen),
                        child: const Text(
                          'Hủy cắt',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      FilledButton(
                        onPressed: canApply ? _applyCrop : null,
                        child: const Text('Áp dụng'),
                      ),
                    ],
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final c in _palette)
                          IconButton(
                            onPressed: () => setState(() => _ink = c),
                            tooltip: [
                              'Đỏ',
                              'Vàng',
                              'Ngọc',
                              'Xanh',
                              'Trắng',
                              'Đen',
                            ][_palette.indexOf(c)],
                            icon: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white70,
                                  width: 1.5,
                                ),
                              ),
                              child: _ink == c
                                  ? Icon(
                                      Icons.check,
                                      color: c.computeLuminance() > .45
                                          ? Colors.black
                                          : Colors.white,
                                      size: 16,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _button(
                      Icons.edit_rounded,
                      'Vẽ',
                      () => _select(_Tool.pen),
                      selected: _tool == _Tool.pen,
                    ),
                    _button(
                      Icons.title,
                      'Thêm chữ',
                      () => _select(_Tool.caption),
                      selected: _tool == _Tool.caption,
                    ),
                    _button(
                      Icons.crop,
                      'Cắt ảnh',
                      () => _select(_Tool.crop),
                      selected: _tool == _Tool.crop,
                    ),
                    _button(
                      Icons.rotate_right,
                      'Xoay phải',
                      pending
                          ? null
                          : () => _change(_Change(_Kind.rotate, _source)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
