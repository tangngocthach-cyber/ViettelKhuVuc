import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../appearance.dart';
import '../../models/chat_background.dart';
import '../../theme.dart';
import 'chat_wallpaper.dart';

/// Màn chọn nền chat - xem trước nền (gradient màu tươi sáng), lưu lựa chọn
/// RIÊNG cho từng cuộc trò chuyện (SharedPreferences, chỉ trên máy - không
/// đồng bộ lên server, đúng tính chất "tùy chỉnh cá nhân").
class ChonNenChatScreen extends StatefulWidget {
  final int conversationId;
  const ChonNenChatScreen({super.key, required this.conversationId});

  @override
  State<ChonNenChatScreen> createState() => _ChonNenChatScreenState();
}

class _ChonNenChatScreenState extends State<ChonNenChatScreen> {
  String? _idDangChon;
  bool _dangTai = true;

  String get _khoaLuu => 'nen_chat_${widget.conversationId}';

  @override
  void initState() {
    super.initState();
    _taiLuaChonDaLuu();
  }

  bool _dangLuu = false;

  Future<void> _taiLuaChonDaLuu() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final id = prefs.getString(_khoaLuu);
      setState(() {
        _idDangChon = id == null ? null : ChatBackground.tuId(id).id;
        _dangTai = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _dangTai = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa đọc được hình nền đã lưu.')),
      );
    }
  }

  Future<void> _apDung() async {
    setState(() => _dangLuu = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final id = _idDangChon;
      final saved =
          id == null
              ? await prefs.remove(_khoaLuu)
              : await prefs.setString(_khoaLuu, id);
      if (!saved) throw StateError('save');
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _dangLuu = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Chưa lưu được hình nền.')));
    }
  }

  Widget _tin(String text, bool minh) => Align(
    alignment: minh ? Alignment.bottomRight : Alignment.topLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: minh ? Appearance.of(context).primary : context.mauNenThe,
        borderRadius: BorderRadius.circular(Appearance.of(context).radius),
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: minh ? Colors.white : context.mauChuChinh),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final chosen = ChatBackground.tuId(
      _idDangChon ?? Appearance.of(context).wallpaperId,
    );
    final busy = _dangTai || _dangLuu;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),
        title: const Text('Nền trò chuyện'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ChatWallpaper(background: chosen),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                _tin('Chào bạn, mình vừa đổi nền!', false),
                                const SizedBox(height: 20),
                                _tin(chosen.ten, true),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SwitchListTile(
                    title: const Text('Theo giao diện ứng dụng'),
                    subtitle: Text(
                      _idDangChon == null
                          ? 'Nền tự đổi khi bạn thay giao diện.'
                          : 'Giữ nền riêng cho cuộc trò chuyện này.',
                    ),
                    value: _idDangChon == null,
                    onChanged:
                        busy
                            ? null
                            : (enabled) => setState(
                              () => _idDangChon = enabled ? null : chosen.id,
                            ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 188,
                          mainAxisExtent: 140,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    delegate: SliverChildBuilderDelegate((_, i) {
                      final bg = ChatBackground.tatCa[i];
                      final selected = chosen.id == bg.id;
                      return Semantics(
                        button: true,
                        selected: selected,
                        child: InkWell(
                          onTap:
                              busy
                                  ? null
                                  : () => setState(() {
                                    _idDangChon = bg.id;
                                  }),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                width: 2,
                                color:
                                    selected
                                        ? Appearance.of(context).accent
                                        : context.mauVien,
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: ChatWallpaper(background: bg),
                                  ),
                                  if (selected)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: context.mauNenThe,
                                          shape: BoxShape.circle,
                                        ),
                                        child: StudioIcon(
                                          Icons.check_circle_rounded,
                                          color: Appearance.of(context).accent,
                                        ),
                                      ),
                                    ),
                                  Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: double.infinity,
                                      color: context.mauNenThe.withValues(
                                        alpha: .88,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        bg.ten,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }, childCount: ChatBackground.tatCa.length),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            icon: const StudioIcon(Icons.done_rounded),
            label: const Text(
              'Áp dụng cho cuộc trò chuyện này',
              textAlign: TextAlign.center,
            ),
            onPressed: busy ? null : _apDung,
          ),
        ),
      ),
    );
  }
}
