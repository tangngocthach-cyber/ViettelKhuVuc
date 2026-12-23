import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../appearance.dart';
import '../models/ghi_chu_tu_do.dart';
import '../services/chon_tep_service.dart';
import '../services/ghi_chu_tu_do_service.dart';
import '../widgets/utility_kit.dart';
import 'ghi_chu_tu_do_editor.dart';
export 'ghi_chu_tu_do_editor.dart' show GhiChuTuDoChiTietScreen;

class SoGhiChuScreen extends StatefulWidget {
  const SoGhiChuScreen({super.key, this.loadNotes});
  final Future<List<GhiChuTuDo>> Function()? loadNotes;

  @override
  State<SoGhiChuScreen> createState() => _SoGhiChuScreenState();
}

enum _Filter { all, pinned, dated, audio, drawing, trash }

class _SoGhiChuScreenState extends State<SoGhiChuScreen> {
  final _search = TextEditingController();
  List<GhiChuTuDo> _notes = [];
  final _index = <int, String>{};
  _Filter _filter = _Filter.all;
  bool _loading = true, _failed = false, _busy = false;
  DateTime? _backup;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final notes = await (widget.loadNotes ?? GhiChuTuDoService.layDanhSach)();
      final backup = await GhiChuTuDoService.layLanSaoLuuCuoi();
      if (!mounted) return;
      _index.clear();
      for (final n in notes) {
        _index[n.id] = GhiChuTuDo.boDau('${n.tieuDe}\n${n.noiDung}');
      }
      setState(() {
        _notes = notes;
        _loading = _failed = false;
        _backup = backup;
      });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _failed = true; });
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await job();
      if (mounted) await _load();
    } on FormatException {
      _message('Tệp không hợp lệ hoặc thiếu đính kèm. Sổ hiện tại được giữ nguyên.');
    } catch (_) {
      _message('Không hoàn tất được. Kiểm tra tệp và dung lượng trống rồi thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open({GhiChuTuDo? note, NoteStart start = NoteStart.text}) async {
    if (_busy || _loading || _failed) return;
    FocusScope.of(context).unfocus();
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => GhiChuTuDoChiTietScreen(ghiChu: note, start: start),
    ));
    if (!mounted) return;
    if (changed == true && note == null) _reset();
    await _load();
  }

  void _reset() {
    setState(() {
      _search.clear();
      _filter = _Filter.all;
    });
  }

  Future<bool> _confirm(String title, String body, String label) async {
    return await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(label)),
        ],
      ),
    ) == true;
  }

  void _action(GhiChuTuDo note, String action) => _run(() async {
    if (action == 'pin') {
      await GhiChuTuDoService.luu(note.trangThai(ghim: !note.ghim));
    } else if (action == 'erase') {
      if (await _confirm('Xóa vĩnh viễn?', 'Ghi chú và các tệp đính kèm sẽ bị xóa khỏi máy. Thao tác này không thể hoàn tác.', 'Xóa hẳn')) {
        await GhiChuTuDoService.xoa(note.id);
      }
    } else if (action == 'trash' || action == 'restore') {
      await GhiChuTuDoService.luu(note.trangThai(daXoa: action == 'trash'));
      _message(action == 'trash' ? 'Đã chuyển vào Thùng rác.' : 'Đã khôi phục ghi chú.');
    }
  });

  void _export() => _run(() async {
    if (!await _confirm('Sao lưu sổ ghi chú', 'Tệp JSON chứa nội dung, bản vẽ và ghi âm ngoài Thùng rác. Hãy lưu tệp ở nơi riêng tư.', 'Tạo tệp') || !mounted) return;
    final file = await GhiChuTuDoService.xuatBackup();
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox;
    final result = await Share.shareXFiles([XFile(file.path)],
      sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      text: 'Sao lưu Sổ ghi chú • Viettel Khu Vực',
    );
    if (result.status == ShareResultStatus.success) {
      await GhiChuTuDoService.danhDauSaoLuu();
    }
  });

  void _import() => _run(() async {
    final (paths, skipped) = await ChonTepService.chonTep(duoi: const {'json'});
    if (paths.isEmpty) {
      if (skipped > 0) _message('Hãy chọn bản sao lưu có đuôi .json.');
      return;
    }
    if (!mounted || !await _confirm('Nhập bản sao lưu?', 'Thêm ghi chú còn thiếu. Nếu trùng mã, chỉ giữ phiên bản chỉnh sửa gần nhất.', 'Khôi phục')) return;
    final count = await GhiChuTuDoService.khoiPhucTuFile(File(paths.first));
    if (mounted) _reset();
    _message(count == 0 ? 'Sổ đã có các phiên bản này hoặc mới hơn.' : 'Đã khôi phục $count ghi chú.');
  });

  bool _matches(GhiChuTuDo note) => switch (_filter) {
    _Filter.trash => note.daXoa,
    _Filter.all => !note.daXoa,
    _Filter.audio => !note.daXoa && note.coGhiAm,
    _Filter.drawing => !note.daXoa && note.coVeTay,
    _Filter.pinned => !note.daXoa && note.ghim,
    _Filter.dated => !note.daXoa && note.ngayLich != null,
  };

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final query = GhiChuTuDo.boDau(_search.text);
    final active = _notes.where((n) => !n.daXoa).length;
    final results = _notes.where((n) => _matches(n) &&
        (query.isEmpty || _index[n.id]!.contains(query))).toList();
    final remind = active > 0 && (_backup == null || DateTime.now().difference(_backup!).inDays >= 14);
    final empty = active == 0 && _filter == _Filter.all && query.isEmpty;
    return Scaffold(
      appBar: UtilityBar(title: 'Sổ ghi chú', actions: [
        PopupMenuButton<String>(
          tooltip: 'Quản lý sổ',
          enabled: !_busy && !_failed && !_loading,
          onSelected: (key) {
            if (key == 'export') _export();
            if (key == 'import') _import();
            if (key == 'trash') setState(() { _search.clear(); _filter = _Filter.trash; });
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'export', enabled: active > 0, child: const Text('Sao lưu')),
            const PopupMenuItem(value: 'import', child: Text('Khôi phục từ tệp')),
            const PopupMenuItem(value: 'trash', child: Text('Thùng rác')),
          ],
        ),
      ]),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: _failed
                ? SingleChildScrollView(child: UtilityPanel(child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Không đọc được sổ. Dữ liệu cũ được giữ nguyên để tránh ghi đè.'),
                      TextButton(onPressed: _load, child: const Text('Thử lại')),
                    ],
                  )))
                : _loading ? const Center(child: CircularProgressIndicator())
                : Stack(children: [
                  ListView.builder(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                    itemCount: 1 + (results.isEmpty ? 1 : results.length),
                    itemBuilder: (context, i) {
                      if (i == 0) return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_filter != _Filter.trash) _quickActions(),
                          if (_notes.isNotEmpty || !empty) ...[
                            const SizedBox(height: 16),
                            TextField(
                              controller: _search,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search_rounded),
                                hintText: 'Tìm cả khi gõ không dấu',
                                suffixIcon: _search.text.isEmpty ? null : IconButton(
                                  tooltip: 'Xóa từ khóa', icon: const Icon(Icons.close),
                                  onPressed: () => setState(_search.clear),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
                              children: [
                                for (final (f, label) in [
                                  (_Filter.all, 'Tất cả · $active'),
                                  (_Filter.pinned, 'Đã ghim'),
                                  (_Filter.dated, 'Theo lịch'),
                                  (_Filter.audio, 'Ghi âm'),
                                  (_Filter.drawing, 'Bản vẽ'),
                                  (_Filter.trash, 'Thùng rác'),
                                ])
                                  Padding(padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      selected: _filter == f,
                                      showCheckmark: false,
                                      selectedColor: c.primary,
                                      labelStyle: TextStyle(color: _filter == f ? c.onPrimary : c.onSurface),
                                      side: BorderSide.none,
                                      label: Text(label),
                                      onSelected: (_) => setState(() => _filter = f),
                                    ),
                                  ),
                              ],
                            )),
                          ],
                          if (_filter == _Filter.trash)
                            TextButton.icon(onPressed: _reset, icon: const Icon(Icons.arrow_back), label: const Text('Quay lại sổ')),
                          if (remind && _filter == _Filter.all && query.isEmpty)
                            TextButton.icon(
                              onPressed: _export, icon: const Icon(Icons.backup_outlined, size: 19),
                              label: const Text('Ghi chú chỉ lưu trên máy. Sao lưu ngay'),
                            ),
                          const SizedBox(height: 12),
                        ],
                      );
                      if (results.isNotEmpty) return _card(results[i - 1]);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Column(children: [
                          if (empty) ...[
                            SizedBox(
                              width: 144, height: 108,
                              child: Stack(alignment: Alignment.center, children: [
                                Transform.rotate(angle: -.23, child: Container(
                                  width: 84, height: 90, decoration: BoxDecoration(
                                    color: c.primary.withValues(alpha: .14), borderRadius: BorderRadius.circular(16),
                                  ),
                                )),
                                Transform.rotate(angle: .11, child: UtilityPanel(
                                  padding: const EdgeInsets.all(14),
                                  child: Icon(Icons.subject_rounded, size: 62, color: c.primary),
                                )),
                                Positioned(right: 4, bottom: 4, child: CircleAvatar(
                                  backgroundColor: c.primary, foregroundColor: c.onPrimary,
                                  child: const Icon(Icons.edit_rounded),
                                )),
                              ]),
                            ),
                            const SizedBox(height: 20),
                          ],
                          Text(empty ? 'Ghi lại ý tưởng đầu tiên' : _filter == _Filter.trash && query.isEmpty
                              ? 'Thùng rác trống' : 'Không có ghi chú phù hợp',
                              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Text(empty ? 'Ghi chú được lưu riêng trên thiết bị.' : 'Thử đổi bộ lọc hoặc từ khóa.',
                              textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)),
                          const SizedBox(height: 12),
                          TextButton.icon(onPressed: empty ? _import : _reset,
                            icon: Icon(empty ? Icons.restore : Icons.refresh),
                            label: Text(empty ? 'Nhập bản sao lưu' : 'Xem tất cả')),
                        ]),
                      );
                    },
                  ),
                  if (_busy) const LinearProgressIndicator(),
                ]),
          ),
        ),
      ),
      floatingActionButton: _failed || _loading || _busy || empty || _filter == _Filter.trash
          ? null : FloatingActionButton(
              tooltip: 'Ghi chú mới', onPressed: () => _open(), child: const Icon(Icons.add_rounded)),
    );
  }

  Widget _quickActions() {
    final a = Appearance.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: a.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(a.radius + 3),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(left: 10),
            child: Text('Tạo nhanh', style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w800))),
          const SizedBox(height: 7),
          Row(children: [
            for (final (mode, title, icon) in [
              (NoteStart.text, 'Văn bản', Icons.edit_note_rounded),
              (NoteStart.drawing, 'Viết tay', Icons.gesture_rounded),
              (NoteStart.audio, 'Ghi âm', Icons.mic_none_rounded),
            ]) Expanded(child: TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8)),
              onPressed: () => _open(start: mode),
              child: Column(children: [
                CircleAvatar(radius: 22, backgroundColor: Colors.white.withValues(alpha: .18),
                  child: Icon(icon, color: Colors.white, size: 26)),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
              ]),
            )),
          ]),
        ]),
      ),
    );
  }

  Widget _card(GhiChuTuDo note) {
    final c = Theme.of(context).colorScheme;
    final day = note.ngayLich;
    final body = note.noiDung.trim().split('\n').skip(note.tieuDe.trim().isEmpty ? 1 : 0).join(' ').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: UtilityPanel(
        padding: EdgeInsets.zero,
        color: note.ghim ? Color.alphaBlend(c.primary.withValues(alpha: .045), c.surface) : c.surface,
        child: InkWell(
          onTap: note.daXoa ? null : () => _open(note: note),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 6, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (note.ghim) Padding(padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.push_pin_rounded, color: c.primary, size: 18)),
                Expanded(child: Text(note.tieuDeHienThi, maxLines: 2,
                    overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium)),
                PopupMenuButton<String>(
                  tooltip: 'Tùy chọn ghi chú',
                  onSelected: (action) => _action(note, action),
                  itemBuilder: (_) => note.daXoa ? const [
                    PopupMenuItem(value: 'restore', child: Text('Khôi phục')),
                    PopupMenuItem(value: 'erase', child: Text('Xóa vĩnh viễn')),
                  ] : [
                    PopupMenuItem(value: 'pin', child: Text(note.ghim ? 'Bỏ ghim' : 'Ghim lên đầu')),
                    const PopupMenuItem(value: 'trash', child: Text('Chuyển vào Thùng rác')),
                  ],
                ),
              ]),
              if (body.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12, right: 12),
                  child: Text(body, maxLines: 3, overflow: TextOverflow.ellipsis)),
              Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(DateFormat('dd/MM/yyyy · HH:mm').format(note.ngayCapNhat),
                    style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                if (day != null) Text('Lịch ${day.split('-').reversed.join('/')}',
                    style: TextStyle(color: c.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                if (note.coGhiAm) Icon(Icons.mic_rounded, color: c.primary, size: 17),
                if (note.coVeTay) Icon(Icons.draw_outlined, color: c.primary, size: 17),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
