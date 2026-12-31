import '../../widgets/studio_backdrop.dart';
import '../../widgets/studio_icon.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../appearance.dart';
import '../../config.dart';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';

/// Màn "Ảnh, File, Link" của 1 cuộc trò chuyện - kiểu Zalo. Ảnh/File lấy từ
/// API riêng (toàn bộ, không giới hạn theo những gì đã tải trong màn Chat).
/// Link được lọc từ các tin có đường dẫn do cùng API trả về.
class ChatMediaScreen extends StatefulWidget {
  final int conversationId;
  final List<ChatMessage>
  tinNhanVanBanHienCo; // truyền từ màn Chat để quét link ngay, không cần tải lại
  const ChatMediaScreen({
    super.key,
    required this.conversationId,
    this.tinNhanVanBanHienCo = const [],
  });

  @override
  State<ChatMediaScreen> createState() => _ChatMediaScreenState();
}

class _ChatMediaScreenState extends State<ChatMediaScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<ChatMessage> _dsAnhFile = [];
  bool _dangTai = true;
  bool _loiTai = false;

  // Link trong tin nhắn: có http/www, hoặc tên miền phổ biến. Không bắt nhầm
  // số phiên bản, số tiền (VD "1.4.19").
  static final _regexLink = RegExp(
    r'(https?://[^\s]+|www\.[^\s]+|(?<![@\w.-])[a-z0-9-]+(\.[a-z0-9-]+)*\.(com|vn|net|org|me|io|gov|edu)(?![\w-])(/[^\s]*)?)',
    caseSensitive: false,
  );

  /// Máy chủ trả đường dẫn đầy đủ hoặc tương đối, cả hai đều dùng được.
  static String _url(String? duongDan) => duongDan == null || duongDan.isEmpty
      ? ''
      : Uri.parse(AppConfig.baseUrl).resolve(duongDan).toString();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _taiDuLieu();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _taiDuLieu() async {
    setState(() {
      _dangTai = true;
      _loiTai = false;
    });
    try {
      final kq = await ChatService.layMediaFiles(widget.conversationId);
      if (!mounted) return;
      _quetLinkTuDanhSachTinNhan([...kq.link, ...widget.tinNhanVanBanHienCo]);
      setState(() {
        _dsAnhFile = kq.tep;
        _dangTai = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loiTai = true;
        _dangTai = false;
      });
    }
  }

  List<ChatMessage> get _dsAnh =>
      _dsAnhFile.where((m) => m.loai == 'image').toList();
  List<ChatMessage> get _dsFile =>
      _dsAnhFile.where((m) => m.loai == 'file').toList();

  List<Map<String, String>> _dsLinkTuTinNhan = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const StudioBackdrop(
          compact: true,
          child: SizedBox.expand(),
        ),

        title: const Text('Ảnh, File, Link'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          tabs: [
            Tab(text: 'Ảnh (${_dsAnh.length})'),
            Tab(text: 'File (${_dsFile.length})'),
            const Tab(text: 'Link'),
          ],
        ),
      ),
      body:
          _dangTai
              ? Center(
                child: CircularProgressIndicator(
                  color: Appearance.of(context).accent,
                ),
              )
              : _loiTai
              ? Center(
                child: TextButton.icon(
                  onPressed: _taiDuLieu,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Chưa tải được. Thử lại'),
                ),
              )
              : TabBarView(
                controller: _tabController,
                children: [_tabAnh(), _tabFile(), _tabLink()],
              ),
    );
  }

  Widget _tabAnh() {
    if (_dsAnh.isEmpty) return _trangThaiRong('Chưa có ảnh nào được gửi.');
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: _dsAnh.length,
      itemBuilder: (context, i) {
        final tin = _dsAnh[i];
        return GestureDetector(
          onTap: () => _xemAnhToanManHinh(tin),
          child: Image.network(
            _url(tin.fileUrl),
            fit: BoxFit.cover,
            errorBuilder:
                (_, __, ___) => Container(
                  color: Colors.grey.shade200,
                  child: const StudioIcon(
                    Icons.broken_image,
                    color: Colors.grey,
                  ),
                ),
          ),
        );
      },
    );
  }

  void _xemAnhToanManHinh(ChatMessage tin) {
    showDialog(
      context: context,
      builder:
          (_) => Dialog(
            backgroundColor: Colors.black,
            insetPadding: EdgeInsets.zero,
            child: Stack(
              children: [
                InteractiveViewer(
                  child: Center(
                    child: Image.network(_url(tin.fileUrl)),
                  ),
                ),
                Positioned(
                  top: 30,
                  right: 10,
                  child: IconButton(
                    icon: const StudioIcon(
                      Icons.close,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  Widget _tabFile() {
    if (_dsFile.isEmpty) return _trangThaiRong('Chưa có file nào được gửi.');
    return ListView.separated(
      itemCount: _dsFile.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final tin = _dsFile[i];
        return ListTile(
          leading: const CircleAvatar(
            backgroundColor: Colors.blueGrey,
            child: StudioIcon(Icons.description, color: Colors.white),
          ),
          title: Text(
            tin.fileTenGoc ?? 'File đính kèm',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${tin.senderName} · ${DateFormat('dd/MM/yyyy HH:mm').format(tin.createdAt)}',
            style: const TextStyle(fontSize: 12),
          ),
          trailing: StudioIcon(
            Icons.download,
            color: Appearance.of(context).accent,
          ),
          onTap: () async {
            if (tin.fileUrl == null) return;
            final uri = Uri.parse(_url(tin.fileUrl));
            try {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (e) {
              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Không mở được file.')),
                );
            }
          },
        );
      },
    );
  }

  Widget _tabLink() {
    if (_dsLinkTuTinNhan.isEmpty) {
      return _trangThaiRong(
        'Chưa có link nào được gửi.',
      );
    }
    return ListView.separated(
      itemCount: _dsLinkTuTinNhan.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final link = _dsLinkTuTinNhan[i];
        return ListTile(
          leading: const CircleAvatar(
            backgroundColor: Colors.indigo,
            child: StudioIcon(Icons.link, color: Colors.white),
          ),
          title: Text(
            link['url'] ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            link['nguoiGui'] ?? '',
            style: const TextStyle(fontSize: 12),
          ),
          onTap: () async {
            var urlChuoi = link['url'] ?? '';
            if (!urlChuoi.startsWith('http')) urlChuoi = 'https://$urlChuoi';
            try {
              await launchUrl(
                Uri.parse(urlChuoi),
                mode: LaunchMode.externalApplication,
              );
            } catch (e) {
              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Không mở được link.')),
                );
            }
          },
        );
      },
    );
  }

  Widget _trangThaiRong(String chu) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StudioIcon(
              Icons.inbox_outlined,
              size: 56,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              chu,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  /// Lọc link từ tin máy chủ trả về, gộp với tin đang có trong màn Chat.
  void _quetLinkTuDanhSachTinNhan(List<ChatMessage> dsTinNhanVanBan) {
    final ketQua = <Map<String, String>>[];
    final daXet = <int>{};
    for (final tin in dsTinNhanVanBan) {
      if (tin.noiDung == null || tin.daThuHoi || !daXet.add(tin.id)) continue;
      if (tin.loai != 'text') continue;
      final khop = _regexLink.allMatches(tin.noiDung!);
      for (final m in khop) {
        ketQua.add({
          'url': m.group(0) ?? '',
          'nguoiGui':
              '${tin.senderName} · ${DateFormat('dd/MM/yyyy').format(tin.createdAt)}',
        });
      }
    }
    _dsLinkTuTinNhan = ketQua;
  }
}
