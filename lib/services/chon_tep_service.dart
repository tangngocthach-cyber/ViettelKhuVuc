import 'dart:io';

import 'package:file_picker/file_picker.dart' as fp;
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// v1.3.5 – BỘ CHỌN ẢNH / TỆP DÙNG CHUNG CHO TOÀN APP.
///
/// Lỗi cũ: file_picker mở bằng ACTION_GET_CONTENT, trên máy Xiaomi/MIUI bị trình quản lý tệp của hãng "chiếm"
/// (màn "Chọn tập tin" duyệt thư mục theo tên, không có Gần đây, không sắp theo ngày, không tìm kiếm) -> khó tìm ảnh vừa chụp.
/// Cách mới (giống Chrome trên điện thoại):
///  - Ảnh/video: TRÌNH CHỌN ẢNH CỦA ANDROID (Photo Picker) – ảnh mới nhất lên đầu, có album, chọn nhiều.
///  - Tệp khác: TRÌNH CHỌN TỆP HỆ THỐNG (ACTION_OPEN_DOCUMENT) – có mục Gần đây, sắp xếp theo ngày/tên/dung lượng, ô tìm kiếm,
///    duyệt Tải xuống, Zalo, Drive… Không lọc theo kiểu MIME (máy hay gắn sai kiểu cho .xlsx/.json/.kml) mà kiểm đuôi tệp sau khi chọn.
///  - Lỗi plugin thì quay về file_picker cũ để không bao giờ "bấm không ra gì".
class ChonTepService {
  static bool _daBat = false;

  /// Gọi 1 lần khi mở app: mọi ImagePicker (ảnh đại diện, ảnh chat, ảnh nhóm, công cụ web) dùng Photo Picker của Android.
  static void batTrinhChonAnhMoi() {
    if (_daBat || kIsWeb) return;
    _daBat = true;
    try {
      final p = ImagePickerPlatform.instance;
      if (p is ImagePickerAndroid) p.useAndroidPhotoPicker = true;
    } catch (_) {}
  }

  static const _duoiAnh = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif', 'bmp', 'tif', 'tiff', 'avif'};
  static const _duoiVideo = {'mp4', 'mov', 'mkv', 'avi', 'webm', '3gp', 'm4v'};

  static String _duoi(String ten) {
    final i = ten.lastIndexOf('.');
    return i < 0 ? '' : ten.substring(i + 1).toLowerCase();
  }

  /// Ảnh từ thư viện (Photo Picker). Giữ ẢNH GỐC (không nén) trừ khi truyền chất lượng/kích thước.
  static Future<List<String>> chonAnh({bool nhieu = false, double? rongToiDa, int? chatLuong}) async {
    batTrinhChonAnhMoi();
    final p = ImagePicker();
    if (nhieu) {
      final ds = await p.pickMultiImage(maxWidth: rongToiDa, maxHeight: rongToiDa, imageQuality: chatLuong);
      return ds.map((e) => e.path).toList();
    }
    final a = await p.pickImage(source: ImageSource.gallery, maxWidth: rongToiDa, maxHeight: rongToiDa, imageQuality: chatLuong);
    return a == null ? [] : [a.path];
  }

  /// Video (và ảnh nếu cho phép) từ thư viện
  static Future<List<String>> chonVideo({bool nhieu = false, bool kemAnh = false}) async {
    batTrinhChonAnhMoi();
    final p = ImagePicker();
    if (kemAnh || nhieu) {
      List<XFile> ds;
      if (nhieu) {
        ds = await p.pickMultipleMedia();
      } else {
        final m = await p.pickMedia();
        ds = m == null ? <XFile>[] : <XFile>[m];
      }
      return ds.map((e) => e.path).where((x) => kemAnh || _duoiVideo.contains(_duoi(x))).toList();
    }
    final v = await p.pickVideo(source: ImageSource.gallery);
    return v == null ? [] : [v.path];
  }

  /// Tệp bất kỳ qua trình chọn tệp hệ thống. [duoi]: danh sách đuôi cho phép (không có dấu chấm); rỗng = mọi tệp.
  /// [mime]: kiểu chuẩn chắc chắn đúng (vd application/pdf, image/*) để lọc sẵn trong trình chọn; để trống = không lọc.
  /// Trả về [đường dẫn hợp lệ, số tệp bị loại vì sai đuôi].
  static Future<(List<String>, int)> chonTep({bool nhieu = false, Set<String> duoi = const {}, List<String> mime = const []}) async {
    List<String> ds;
    try {
      if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) throw UnsupportedError('dùng file_picker');   // Windows: hộp thoại tệp của Windows đã đủ tốt
      // Danh sách nhóm RỖNG = cho chọn mọi tệp (không lọc MIME – tránh làm mờ .xlsx/.json bị máy gắn sai kiểu)
      final nhom = mime.isEmpty
          ? const <fs.XTypeGroup>[]
          : [fs.XTypeGroup(label: 'Tệp', mimeTypes: mime, uniformTypeIdentifiers: _uti(mime))];
      if (nhieu) {
        ds = (await fs.openFiles(acceptedTypeGroups: nhom)).map((e) => e.path).toList();
      } else {
        final f = await fs.openFile(acceptedTypeGroups: nhom);
        ds = f == null ? [] : [f.path];
      }
    } catch (_) {
      // Dự phòng: trình chọn cũ
      final kq = await fp.FilePicker.platform.pickFiles(
        allowMultiple: nhieu,
        type: duoi.isEmpty ? fp.FileType.any : fp.FileType.custom,
        allowedExtensions: duoi.isEmpty ? null : duoi.toList(),
      );
      ds = kq == null ? [] : kq.files.where((f) => f.path != null).map((f) => f.path!).toList();
    }
    ds = ds.where((p) => p.isNotEmpty).toList();
    if (duoi.isEmpty) return (ds, 0);
    final hop = ds.where((p) => duoi.contains(_duoi(p))).toList();
    return (hop, ds.length - hop.length);
  }

  static List<String> _uti(List<String> mime) => {
        for (final m in mime) m.startsWith('image/') ? 'public.image' : (m.startsWith('video/') ? 'public.movie' : (m == 'application/pdf' ? 'com.adobe.pdf' : 'public.item'))
      }.toList();

  /// Đọc thuộc tính accept của ô <input type=file> -> (đuôi cho phép, mime chuẩn, có nhận ảnh, có nhận video, chỉ ảnh, chỉ video)
  static ({Set<String> duoi, List<String> mime, bool coAnh, bool coVideo, bool chiAnh, bool chiVideo}) docAccept(List<String> accept) {
    final ds = accept.expand((a) => a.split(',')).map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty).toList();
    final duoi = <String>{}, mime = <String>[];
    var anh = 0, video = 0, khac = 0;
    for (final t in ds) {
      if (t.startsWith('.')) {
        final d = t.substring(1);
        duoi.add(d);
        if (d == 'jpg') duoi.add('jpeg');
        if (_duoiAnh.contains(d)) {
          anh++;
        } else if (_duoiVideo.contains(d)) {
          video++;
        } else {
          khac++;
        }
      } else if (t.startsWith('image/')) {
        anh++;
        mime.add(t);
        if (t == 'image/*') {
          duoi.addAll(_duoiAnh);
        } else {
          duoi.add(t.substring(6) == 'jpeg' ? 'jpg' : t.substring(6));
          if (t == 'image/jpeg') duoi.add('jpeg');
        }
      } else if (t.startsWith('video/')) {
        video++;
        mime.add(t);
        if (t == 'video/*') {
          duoi.addAll(_duoiVideo);
        } else {
          duoi.add(t.substring(6));
        }
      } else {
        khac++;
        mime.add(t);
        final m = {'application/pdf': 'pdf', 'text/plain': 'txt', 'audio/*': ''}[t];
        if (m != null && m.isNotEmpty) duoi.add(m);
        if (t == 'audio/*') duoi.addAll({'mp3', 'm4a', 'aac', 'wav', 'ogg', 'amr', 'flac'});
        if (t.contains('openxmlformats') || t.contains('msword') || t.contains('ms-excel') || t.contains('ms-powerpoint')) {
          duoi.addAll({'docx', 'xlsx', 'pptx', 'doc', 'xls', 'ppt'});
        }
      }
    }
    final rong = ds.isEmpty;
    return (
      duoi: rong ? <String>{} : duoi,
      // Chỉ lọc sẵn bằng MIME khi TOÀN BỘ là kiểu chuẩn (ảnh/video/pdf); có đuôi lạ thì không lọc để khỏi làm mờ tệp đúng
      mime: (!rong && ds.every((t) => t.startsWith('image/') || t.startsWith('video/') || t == 'application/pdf')) ? mime : <String>[],
      coAnh: rong || anh > 0,
      coVideo: rong || video > 0,
      chiAnh: !rong && anh > 0 && video == 0 && khac == 0,
      chiVideo: !rong && video > 0 && anh == 0 && khac == 0,
    );
  }

  static bool tonTai(String p) {
    try {
      return File(p).existsSync();
    } catch (_) {
      return false;
    }
  }
}
