import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../widgets/utility_kit.dart';

class VeTayScreen extends StatefulWidget {
  const VeTayScreen({super.key, this.anhBanDauNenVe});
  final Uint8List? anhBanDauNenVe;

  @override
  State<VeTayScreen> createState() => _VeTayScreenState();
}

class _Stroke {
  _Stroke(this.color, this.width, Offset start) : path = Path()..moveTo(start.dx, start.dy), first = start;
  final Path path;
  final Offset first;
  final Color color;
  final double width;
  bool dot = true;

  void add(Offset point) {
    path.lineTo(point.dx, point.dy);
    dot = false;
  }
}

class _VeTayScreenState extends State<VeTayScreen> {
  final _lines = <_Stroke>[], _redo = <_Stroke>[];
  final _revision = ValueNotifier(0);
  int? _pointer;
  Color _ink = const Color(0xff162338);
  double _width = 3.5;
  ui.Image? _base;
  Size? _paper;
  bool _waiting = false, _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.anhBanDauNenVe != null) _load();
  }

  Future<void> _load() async {
    setState(() { _waiting = true; _failed = false; });
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(widget.anhBanDauNenVe!);
      final image = (await codec.getNextFrame()).image;
      if (!mounted) {
        image.dispose();
        return;
      }
      _base = image;
      _paper = Size(image.width / 2, image.height / 2);
    } catch (_) {
      _failed = true;
    } finally {
      codec?.dispose();
      if (mounted) setState(() => _waiting = false);
    }
  }

  @override
  void dispose() {
    _base?.dispose();
    _revision.dispose();
    super.dispose();
  }

  _PaperPainter get _painter => _PaperPainter(_base, _lines, _revision);

  Future<void> _finish() async {
    if (_waiting || _failed) return;
    if (_lines.isEmpty || _paper == null) {
      Navigator.pop(context);
      return;
    }
    setState(() => _waiting = true);
    ui.Image? image;
    ui.Picture? picture;
    try {
      final size = _paper!;
      final ratio = math.min(2.0, 3072 / size.longestSide);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(ratio);
      _painter.paint(canvas, size);
      picture = recorder.endRecording();
      image = await picture.toImage((size.width * ratio).ceil(), (size.height * ratio).ceil());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('PNG');
      if (mounted) Navigator.pop(context, bytes.buffer.asUint8List());
    } catch (_) {
      if (!mounted) return;
      setState(() => _waiting = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Chưa lưu được bản vẽ. Hãy thử lại.'),
      ));
    } finally {
      image?.dispose();
      picture?.dispose();
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) =>
        AlertDialog(scrollable: true, title: const Text('Làm trắng trang vẽ?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Giữ lại')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xóa nét')),
          ],
        ));
    if (!mounted || confirmed != true) return;
    setState(() {
      _lines.clear();
      _redo.clear();
      _base?.dispose();
      _base = null;
      _pointer = null;
      _revision.value++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: UtilityBar(title: 'Viết tay', actions: [
        IconButton(tooltip: 'Hoàn tác', icon: const Icon(Icons.undo_rounded),
            onPressed: _lines.isEmpty || _waiting ? null : () => setState(() {
              _pointer = null;
              _redo.add(_lines.removeLast());
              _revision.value++;
            })),
        IconButton(tooltip: 'Làm lại', icon: const Icon(Icons.redo_rounded),
            onPressed: _redo.isEmpty || _waiting ? null : () => setState(() {
              _lines.add(_redo.removeLast());
              _revision.value++;
            })),
        IconButton.filled(tooltip: 'Xong', icon: const Icon(Icons.check_rounded),
            onPressed: _waiting || _failed ? null : _finish),
      ]),
      body: SafeArea(top: false, child: Column(children: [
        Expanded(child: Padding(padding: const EdgeInsets.all(10), child: _waiting
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? Center(child: TextButton(onPressed: _load, child: const Text('Không mở được bản vẽ. Thử lại')))
                : LayoutBuilder(builder: (context, box) {
                    if (box.maxHeight < 1 || box.maxWidth < 1) return const SizedBox();
                    final paper = _paper ??= box.biggest;
                    return Center(child: FittedBox(fit: BoxFit.contain,
                      child: ClipRect(child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (event) {
                          if (_pointer != null) return;
                          _pointer = event.pointer;
                          setState(() {
                            _redo.clear();
                            _lines.add(_Stroke(_ink, _width, event.localPosition));
                            _revision.value++;
                          });
                        },
                        onPointerMove: (event) {
                          if (_pointer != event.pointer || _lines.isEmpty) return;
                          _lines.last.add(event.localPosition);
                          _revision.value++;
                        },
                        onPointerCancel: (e) { if (_pointer == e.pointer) _pointer = null; },
                        onPointerUp: (e) { if (_pointer == e.pointer) _pointer = null; },
                        child: RepaintBoundary(child: CustomPaint(
                          key: const Key('drawing-pad'), size: paper, painter: _painter,
                        )),
                      )),
                    ));
                  }))),
        Material(color: c.surface, child: SingleChildScrollView(
          scrollDirection: Axis.horizontal, child: Row(children: [
            for (final color in const [
              Color(0xff162338), Color(0xffcf1642), Color(0xff2169cf),
              Color(0xff087d68), Color(0xffed8826), Colors.white,
            ]) IconButton(
              tooltip: color == Colors.white ? 'Tẩy' : 'Màu bút',
              onPressed: () => setState(() => _ink = color),
              icon: Container(
                width: 28, height: 28,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color,
                  border: Border.all(color: c.outlineVariant)),
                child: Icon(color == Colors.white ? Icons.auto_fix_normal_rounded :
                    color == _ink ? Icons.check : null, size: 18,
                    color: color == Colors.white ? Colors.black : Colors.white),
              ),
            ),
            IconButton(tooltip: 'Xóa hết', onPressed: _waiting || _failed ? null : _clear,
                icon: const Icon(Icons.delete_outline_rounded)),
          ]),
        )),
        Row(children: [
          const SizedBox(width: 16),
          Icon(Icons.line_weight_rounded, color: c.onSurfaceVariant, size: 20),
          Expanded(child: Slider(min: 1, max: 18, value: _width, onChanged: (v) => setState(() => _width = v))),
          Text('${_width.toStringAsFixed(1)} px'), const SizedBox(width: 16),
        ]),
      ])),
    );
  }
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(this.base, this.lines, Listenable revision) : super(repaint: revision);
  final ui.Image? base;
  final List<_Stroke> lines;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(Colors.white, BlendMode.src);
    if (base != null) {
      canvas.drawImageRect(base!, Rect.fromLTWH(0, 0, base!.width.toDouble(), base!.height.toDouble()),
          Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
    }
    for (final stroke in lines) {
      final pen = Paint()..color = stroke.color..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
      if (stroke.dot) {
        canvas.drawCircle(stroke.first, stroke.width / 2, pen);
      } else {
        canvas.drawPath(stroke.path, pen..style = PaintingStyle.stroke);
      }
    }
  }

  @override
  bool shouldRepaint(_PaperPainter oldDelegate) => oldDelegate.base != base || oldDelegate.lines != lines;
}
