import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../models/cham_tu.dart';
import '../services/auth_service.dart';
import '../services/cham_tu_service.dart';
import 'cabinet_photo.dart';

/// Số ảnh tối đa của một tủ (máy chủ cũng chặn đúng số này).
const soAnhToiDa = 10;

void _bao(BuildContext context, String chu) {
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(chu)));
}

/// Chụp 1 ảnh hoặc chọn nhiều ảnh; nén ngay trên máy (cạnh dài 1600 px).
Future<List<File>> chonAnhTu(BuildContext context) async {
  final nguon = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!Platform.isWindows)
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Chọn nhiều ảnh từ thư viện'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (nguon == null || !context.mounted) return const [];
  try {
    final picker = ImagePicker();
    if (nguon == ImageSource.camera) {
      final anh = await picker.pickImage(
        source: nguon,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      return anh == null ? const [] : [File(anh.path)];
    }
    final ds = await picker.pickMultiImage(
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
    );
    return [for (final a in ds) File(a.path)];
  } catch (e) {
    if (context.mounted) _bao(context, 'Không lấy được ảnh: $e');
    return const [];
  }
}

/// Một ảnh của tủ. Ảnh riêng tư tải qua máy chủ kèm phiên đăng nhập.
class AnhTuView extends StatefulWidget {
  const AnhTuView({
    super.key,
    required this.deXuatId,
    required this.anh,
    required this.width,
    required this.height,
    this.full = false,
  });

  final int deXuatId;
  final AnhTu anh;
  final double width;
  final double height;
  final bool full;

  @override
  State<AnhTuView> createState() => _AnhTuViewState();
}

class _AnhTuViewState extends State<AnhTuView> {
  Future<String?>? _token;

  Widget _loi() => SizedBox(
    width: widget.width,
    height: widget.height,
    child: ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    ),
  );

  Widget _cho() => SizedBox(
    width: widget.width,
    height: widget.height,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  );

  Widget _mang(String url, {Map<String, String>? headers}) => Image.network(
    url,
    headers: headers,
    width: widget.width,
    height: widget.height,
    fit: widget.full ? BoxFit.contain : BoxFit.cover,
    cacheWidth: widget.full ? 1600 : 400,
    errorBuilder: (_, __, ___) => _loi(),
    loadingBuilder: (_, con, tienDo) => tienDo == null ? con : _cho(),
  );

  @override
  Widget build(BuildContext context) {
    final anh = widget.anh;
    if (!anh.rieng) {
      final nguon = CabinetPhotoSource.parse(anh.url);
      final xemThang = nguon.kind == CabinetPhotoKind.image
          ? nguon.uri
          : nguon.previewUri;
      if (widget.full && xemThang != null) return _mang('$xemThang');
      return CabinetPhoto(
        raw: anh.url,
        width: widget.width,
        height: widget.height,
        full: widget.full,
      );
    }
    return FutureBuilder<String?>(
      future: _token ??= AuthService.getToken(),
      builder: (_, s) {
        if (s.connectionState != ConnectionState.done) return _cho();
        final token = s.data;
        if (token == null) return _loi();
        final url = Uri.parse(AppConfig.apiChamTuAnh).replace(
          queryParameters: {
            'de_xuat_id': '${widget.deXuatId}',
            'ma': anh.ma,
          },
        );
        return _mang('$url', headers: {'Authorization': 'Bearer $token'});
      },
    );
  }
}

/// Lưới ảnh của một tủ: xem nhiều ảnh cùng lúc, thêm và xoá.
class AlbumTu extends StatefulWidget {
  const AlbumTu({
    super.key,
    required this.deXuatId,
    required this.ds,
    required this.duocSua,
    this.onDaDoi,
  });

  final int deXuatId;
  final List<AnhTu> ds;
  final bool duocSua;
  final void Function(List<AnhTu> ds)? onDaDoi;

  @override
  State<AlbumTu> createState() => _AlbumTuState();
}

class _AlbumTuState extends State<AlbumTu> {
  late List<AnhTu> _ds = widget.ds;
  String? _dangLam; // chữ tiến độ khi đang tải lên hoặc xoá

  void _nhan(List<AnhTu> ds) {
    if (!mounted) return;
    setState(() => _ds = ds);
    widget.onDaDoi?.call(ds);
  }

  Future<void> _them() async {
    if (_dangLam != null) return;
    var tep = await chonAnhTu(context);
    if (tep.isEmpty || !mounted) return;
    final conCho = soAnhToiDa - _ds.length;
    if (tep.length > conCho) {
      _bao(context, 'Mỗi tủ tối đa $soAnhToiDa ảnh, chỉ tải $conCho ảnh đầu.');
      tep = tep.take(conCho).toList();
    }
    for (var i = 0; i < tep.length; i++) {
      if (!mounted) return;
      setState(() => _dangLam = 'Đang tải ảnh ${i + 1}/${tep.length}…');
      final kq = await ChamTuService.themAnh(widget.deXuatId, tep[i]);
      if (!mounted) return;
      if (kq.ds == null) {
        _bao(context, kq.loi ?? 'Chưa tải được ảnh.');
        break;
      }
      _nhan(kq.ds!);
    }
    if (mounted) setState(() => _dangLam = null);
  }

  Future<bool> _xoa(AnhTu anh, BuildContext ngu) async {
    if (_dangLam != null || anh.ma.isEmpty) return false;
    final ok = await showDialog<bool>(
      context: ngu,
      builder: (hop) => AlertDialog(
        title: const Text('Xoá ảnh này?'),
        content: const Text('Ảnh sẽ được gỡ khỏi tủ.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(hop, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(hop, true),
            child: const Text('Xoá', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    setState(() => _dangLam = 'Đang xoá ảnh…');
    final kq = await ChamTuService.xoaAnh(widget.deXuatId, anh.ma);
    if (!mounted) return false;
    setState(() => _dangLam = null);
    if (kq.ds == null) {
      _bao(context, kq.loi ?? 'Chưa xoá được ảnh.');
      return false;
    }
    _nhan(kq.ds!);
    return true;
  }

  void _xem(int viTri) => xemAnhTu(
    context,
    deXuatId: widget.deXuatId,
    ds: _ds,
    viTri: viTri,
    onXoa: widget.duocSua ? _xoa : null,
  );

  @override
  Widget build(BuildContext context) {
    final mau = Theme.of(context).colorScheme;
    final themDuoc = widget.duocSua && _ds.length < soAnhToiDa;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_ds.isEmpty && !widget.duocSua)
          Text('Chưa có ảnh.', style: TextStyle(color: mau.onSurfaceVariant)),
        LayoutBuilder(
          builder: (_, khung) {
            final canh = (khung.maxWidth - 16) / 3;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _ds.length; i++)
                  ClipRRect(
                    key: ValueKey('anh-tu-${_ds[i].ma}-$i'),
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: canh,
                      height: canh,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            onTap: () => _xem(i),
                            child: AnhTuView(
                              deXuatId: widget.deXuatId,
                              anh: _ds[i],
                              width: canh,
                              height: canh,
                            ),
                          ),
                          if (widget.duocSua && _ds[i].ma.isNotEmpty)
                            Positioned(
                              top: 2,
                              right: 2,
                              child: IconButton.filled(
                                tooltip: 'Xoá ảnh',
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black54,
                                  foregroundColor: Colors.white,
                                ),
                                iconSize: 18,
                                onPressed: () => _xoa(_ds[i], context),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (themDuoc)
                  SizedBox(
                    width: canh,
                    height: canh,
                    child: Material(
                      color: mau.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        key: const ValueKey('them-anh-tu'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: _dangLam == null ? _them : null,
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined),
                            SizedBox(height: 4),
                            Text('Thêm ảnh', style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (_dangLam != null) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
          const SizedBox(height: 4),
          Text(_dangLam!, style: const TextStyle(fontSize: 12)),
        ],
      ],
    );
  }
}

/// Xem ảnh toàn màn hình, vuốt qua lại; chụm để phóng to.
Future<void> xemAnhTu(
  BuildContext context, {
  required int deXuatId,
  required List<AnhTu> ds,
  int viTri = 0,
  Future<bool> Function(AnhTu anh, BuildContext context)? onXoa,
}) {
  if (ds.isEmpty) return Future.value();
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _XemAnhTu(
        deXuatId: deXuatId,
        ds: ds,
        viTri: viTri.clamp(0, ds.length - 1),
        onXoa: onXoa,
      ),
    ),
  );
}

class _XemAnhTu extends StatefulWidget {
  const _XemAnhTu({
    required this.deXuatId,
    required this.ds,
    required this.viTri,
    this.onXoa,
  });

  final int deXuatId;
  final List<AnhTu> ds;
  final int viTri;
  final Future<bool> Function(AnhTu anh, BuildContext context)? onXoa;

  @override
  State<_XemAnhTu> createState() => _XemAnhTuState();
}

class _XemAnhTuState extends State<_XemAnhTu> {
  late final _trang = PageController(initialPage: widget.viTri);
  final _phong = TransformationController();
  late int _i = widget.viTri;
  bool _daPhong = false;

  @override
  void dispose() {
    _trang.dispose();
    _phong.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final anh = widget.ds[_i];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Ảnh ${_i + 1}/${widget.ds.length}'),
        actions: [
          if (widget.onXoa != null && anh.ma.isNotEmpty)
            IconButton(
              tooltip: 'Xoá ảnh',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                if (await widget.onXoa!(anh, context) && context.mounted) {
                  Navigator.pop(context);
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, khung) => PageView.builder(
            controller: _trang,
            physics: _daPhong
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            itemCount: widget.ds.length,
            onPageChanged: (i) => setState(() {
              _i = i;
              _phong.value = Matrix4.identity();
            }),
            itemBuilder: (_, i) => InteractiveViewer(
              transformationController: i == _i ? _phong : null,
              panEnabled: _daPhong,
              maxScale: 4,
              onInteractionEnd: (_) {
                final phong = _phong.value.getMaxScaleOnAxis() > 1.01;
                if (phong != _daPhong) setState(() => _daPhong = phong);
              },
              child: Center(
                child: AnhTuView(
                  deXuatId: widget.deXuatId,
                  anh: widget.ds[i],
                  width: khung.maxWidth,
                  height: khung.maxHeight,
                  full: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
