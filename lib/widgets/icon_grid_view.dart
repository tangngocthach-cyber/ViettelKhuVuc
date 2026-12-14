import 'package:flutter/material.dart';
import '../screens/webview_screen.dart';
import '../theme.dart';

class GridModuleItem {
  final IconData icon;
  final String label;
  final String? url;
  final VoidCallback? onTap; // Nếu có, dùng hành động này THAY VÌ mở URL qua WebView (VD: mở camera quét QR)
  final List<Color>? mau; // v3.1: màu gradient riêng của ô (không truyền thì tự chọn theo tên, ổn định giữa các lần mở)
  final String? nhan; // v3.1: nhãn nhỏ góc ô (VD "AI", "Mới")
  const GridModuleItem({required this.icon, required this.label, this.url, this.onTap, this.mau, this.nhan}) : assert(url != null || onTap != null, 'Phải có url hoặc onTap');
}

/// v3.1: bảng màu gradient hiện đại cho ô icon – mỗi mục 1 màu cố định theo tên (không đổi giữa các lần mở app)
class BangMauIcon {
  static const List<List<Color>> ds = [
    [Color(0xFFFF4D6D), Color(0xFFD6002A)], // đỏ Viettel
    [Color(0xFF4F8CFF), Color(0xFF1D4ED8)], // xanh dương
    [Color(0xFF22C3A6), Color(0xFF0F8F7A)], // ngọc
    [Color(0xFFA78BFA), Color(0xFF6D28D9)], // tím
    [Color(0xFFFFB547), Color(0xFFF07B12)], // cam
    [Color(0xFF38BDF8), Color(0xFF0369A1)], // xanh trời
    [Color(0xFFF472B6), Color(0xFFBE185D)], // hồng
    [Color(0xFF4ADE80), Color(0xFF15803D)], // xanh lá
    [Color(0xFF94A3B8), Color(0xFF475569)], // xám thép
  ];
  static List<Color> theoTen(String ten) {
    var h = 0;
    for (final c in ten.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return ds[h % ds.length];
  }
}

/// Lưới icon dùng CHUNG cho tab Trang chủ và tab Cộng đồng - bấm vào icon nào
/// sẽ mở đúng trang thật tương ứng trên website qua WebView.
class IconGridView extends StatelessWidget {
  final List<GridModuleItem> items;
  final bool cuonRieng; // true = tự cuộn độc lập (dùng khi là body duy nhất của trang);
  // false = KHÔNG tự cuộn, để trang cha (ListView/SingleChildScrollView) cuộn thay -
  // BẮT BUỘC dùng false khi đặt nhiều IconGridView trong 1 trang cuộn, nếu không sẽ
  // bị lỗi "Vertical viewport was given unbounded height" khiến màn hình trắng trơn
  // (lỗi thật đã gặp trước đây ở tab Trang chủ).
  const IconGridView({super.key, required this.items, this.cuonRieng = true});

  @override
  Widget build(BuildContext context) {
    // SỬA LỖI HIỂN THỊ: trước đây dùng tỉ lệ cố định (childAspectRatio .78)
    // - trên máy chiều ngang hẹp hoặc khi người dùng phóng to cỡ chữ hệ
    // thống, nhãn 2 dòng bị TRÀN (vạch vàng-đen "overflowed"). Nay tính
    // chiều cao ô theo đúng cỡ chữ thực tế: ô icon 66 + khoảng cách 8 +
    // 2 dòng chữ (13 x 1.25) + dư 6.
    final coChu = MediaQuery.textScalerOf(context).scale(13);
    final chieuCaoO = 74 + 9 + coChu * 1.25 * 2 + 6;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      shrinkWrap: !cuonRieng,
      physics: cuonRieng ? null : const NeverScrollableScrollPhysics(),
      // responsive: điện thoại 3-4 cột, máy tính bảng (>600dp) 6 cột - không vỡ layout
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 122, // v3.1: ô icon to hơn (74px)
        mainAxisSpacing: 16,
        crossAxisSpacing: 10,
        mainAxisExtent: chieuCaoO,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => _TheModule(item: items[i]),
    );
  }
}

/// 1 ô module dạng thẻ nổi nhẹ, có hiệu ứng "lún xuống" mượt khi chạm - thay
/// cho icon trần trên nền trong suốt trước đây (nguyên nhân chính khiến giao
/// diện bị chê "sơ sài"). Dùng StatefulWidget CHỈ để xử lý animation nhấn -
/// KHÔNG thêm state nghiệp vụ nào, giữ widget nhẹ, không ảnh hưởng hiệu năng
/// cuộn danh sách dài.
class _TheModule extends StatefulWidget {
  final GridModuleItem item;
  const _TheModule({required this.item});

  @override
  State<_TheModule> createState() => _TheModuleState();
}

class _TheModuleState extends State<_TheModule> {
  bool _dangNhan = false;
  DateTime? _lanBamTruoc;

  void _moTrang(BuildContext context) {
    // Chống bấm đúp: chạm nhanh 2 lần trước đây mở CHỒNG 2 màn hình giống
    // nhau (phải bấm Quay lại 2 lần). Bỏ qua lần chạm cách lần trước < 0,8s.
    final bayGio = DateTime.now();
    if (_lanBamTruoc != null && bayGio.difference(_lanBamTruoc!) < const Duration(milliseconds: 800)) return;
    _lanBamTruoc = bayGio;
    widget.item.onTap?.call();
    if (widget.item.onTap == null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => WebViewScreen(url: widget.item.url!, title: widget.item.label)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final toiDangSang = Theme.of(context).brightness == Brightness.light;
    return Semantics(
      button: true,
      label: widget.item.label,
      excludeSemantics: true,
      child: GestureDetector(
      onTapDown: (_) => setState(() => _dangNhan = true),
      onTapCancel: () => setState(() => _dangNhan = false),
      onTapUp: (_) => setState(() => _dangNhan = false),
      onTap: () => _moTrang(context),
      child: AnimatedScale(
        scale: _dangNhan ? .93 : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // v3.1: ô icon hiện đại – gradient màu riêng, icon trắng đậm 34px, bóng màu mềm, viền sáng mảnh
            Builder(builder: (context) {
              final mau = widget.item.mau ?? BangMauIcon.theoTen(widget.item.label);
              return Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: mau),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: toiDangSang ? .55 : .12), width: 1.2),
                    boxShadow: [
                      BoxShadow(color: mau.last.withValues(alpha: toiDangSang ? (_dangNhan ? .18 : .32) : .25), blurRadius: _dangNhan ? 6 : 14, offset: Offset(0, _dangNhan ? 2 : 7)),
                    ],
                  ),
                  child: Stack(children: [
                    // vệt sáng chéo phía trên tạo chiều sâu kiểu "glass"
                    Positioned(
                      top: 0, left: 0, right: 0,
                      child: Container(
                        height: 34,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .28), Colors.white.withValues(alpha: 0)]),
                        ),
                      ),
                    ),
                    Center(child: Icon(widget.item.icon, color: Colors.white, size: 34, shadows: [Shadow(color: Colors.black.withValues(alpha: .18), blurRadius: 4, offset: const Offset(0, 1.5))])),
                  ]),
                ),
                if (widget.item.nhan != null)
                  Positioned(
                    top: -5, right: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .15), blurRadius: 4)]),
                      child: Text(widget.item.nhan!, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: mau.last)),
                    ),
                  ),
              ]);
            }),
            const SizedBox(height: 9),
            Text(
              widget.item.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.25),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Tiêu đề nhóm module (vạch đỏ + tên nhóm) dùng CHUNG cho Trang chủ và
/// Cộng đồng. SỬA LỖI HIỂN THỊ: bản cũ để chữ màu đen cứng (Colors.black87)
/// - ở chế độ Tối chữ đen trên nền đen, KHÔNG nhìn thấy tên nhóm.
class TieuDeNhom extends StatelessWidget {
  final String ten;
  final String? moTa;
  const TieuDeNhom(this.ten, {super.key, this.moTa});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Row(children: [
        Container(width: 4, height: 18, decoration: BoxDecoration(color: AppTheme.viettelRed, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            ten,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: context.mauChuChinh, letterSpacing: -.2),
          ),
        ),
        if (moTa != null) Text(moTa!, style: TextStyle(fontSize: 12, color: context.mauChuPhu)),
      ]),
    );
  }
}
