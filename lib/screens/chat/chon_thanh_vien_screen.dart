import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import '../../appearance.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import 'chat_workspace.dart';
import 'chat_timeline.dart';
import '../../widgets/anh_dai_dien.dart';

/// Màn chọn nhiều thành viên từ danh sách nhân viên - dùng chung cho "Tạo
/// nhóm mới" và "Thêm thành viên vào nhóm đã có". Trả về danh sách ID đã
/// chọn qua Navigator.pop, hoặc null nếu người dùng hủy.
class ChonThanhVienScreen extends StatefulWidget {
  final Set<int>
  idDaCo; // những ID đã ở trong nhóm rồi - ẨN khỏi danh sách chọn
  final String tieuDe;
  const ChonThanhVienScreen({
    super.key,
    this.idDaCo = const {},
    this.tieuDe = 'Chọn thành viên',
  });

  @override
  State<ChonThanhVienScreen> createState() => _ChonThanhVienScreenState();
}

class _ChonThanhVienScreenState extends State<ChonThanhVienScreen> {
  List<ChatLienHe> _tatCa = [];
  bool _dangTai = true;
  final Set<int> _daChon = {};
  final _oTimKiemCtrl = TextEditingController();
  String _tuKhoa = '';
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _taiDanhSach();
  }

  @override
  void dispose() {
    _oTimKiemCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiDanhSach() async {
    setState(() { _dangTai = true; _failed = false; });
    try {
      final ds = await ChatService.layDanhSachLienHe(baoLoi: true);
      if (!mounted) return;
      final seen = {...widget.idDaCo};
      setState(() {
        _tatCa = ds.where((e) => e.id > 0 && seen.add(e.id)).toList();
        _daChon.retainAll(_tatCa.map((e) => e.id));
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _dangTai = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _tatCa.where((e) => _tuKhoa.isEmpty ||
      chatSearchKey('${e.name} ${e.email}').contains(_tuKhoa)).toList();
    final selected = _tatCa.where((e) => _daChon.contains(e.id)).toList();
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        title: Text(
          _daChon.isEmpty
              ? widget.tieuDe
              : '${widget.tieuDe} (${_daChon.length})',
        ),
        actions: [
          TextButton(
            onPressed:
                _daChon.isEmpty
                    ? null
                    : () => Navigator.pop(
                      context,
                      _tatCa.where((lh) => _daChon.contains(lh.id)).toList(),
                    ),
            child: Text(
              'Xong',
              style: TextStyle(
                color: _daChon.isEmpty ? Colors.white38 : Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: ChatSearchBox(controller: _oTimKiemCtrl, hint: 'Tìm tên hoặc email',
              onChanged: (v) => setState(() => _tuKhoa = chatSearchKey(v))),
          ),
          if (selected.isNotEmpty && MediaQuery.viewInsetsOf(context).bottom == 0)
            SizedBox(height: 54, child: ListView.separated(
              scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: selected.length, separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => InputChip(
                label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(selected[i].name, overflow: TextOverflow.ellipsis)),
                onDeleted: () => setState(() => _daChon.remove(selected[i].id))))),
          Expanded(
            child:
                _dangTai
                    ? const Center(child: CircularProgressIndicator())
                    : _failed
                    ? Center(child: TextButton.icon(icon: const Icon(Icons.refresh), onPressed: _taiDanhSach,
                        label: const Text('Không tải được danh bạ. Thử lại')))
                    : results.isEmpty
                    ? Center(
                      child: Text(
                        _tuKhoa.isEmpty ? 'Không còn liên hệ để thêm.' : 'Không có kết quả phù hợp.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    )
                    : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final lh = results[i];
                        final dangChon = _daChon.contains(lh.id);
                        return CheckboxListTile(
                          value: dangChon,
                          onChanged:
                              (_) => setState(
                                () =>
                                    dangChon
                                        ? _daChon.remove(lh.id)
                                        : _daChon.add(lh.id),
                              ),
                          title: Text(lh.name,maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            lh.email, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          secondary: AnhDaiDien(
                            ten: lh.name,
                            url: lh.avatarUrl,
                            banKinh: 20,
                          ),
                          activeColor: Appearance.of(context).primary,
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
