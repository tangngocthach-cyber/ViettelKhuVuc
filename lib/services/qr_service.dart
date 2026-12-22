import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// Chỉ gợi ý mở địa chỉ web rõ ràng. Dữ liệu QR khác luôn ở dạng văn bản.
Uri? qrWebLink(String raw) {
  final value = raw.trim();
  if (value.length > 4096 ||
      !RegExp(r'^https?://', caseSensitive: false).hasMatch(value) ||
      RegExp(
        r'[\s\x00-\x1f\x7f\\\u200b-\u200f\u202a-\u202e\u2066-\u2069]',
      ).hasMatch(value)) {
    return null;
  }
  try {
    final authority =
        value.substring(value.indexOf('://') + 3).split(RegExp(r'[/#?]')).first;
    if (authority.isEmpty || authority.contains('@') || authority.contains('%'))
      return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.userInfo.isNotEmpty ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        uri.port < 1 ||
        uri.port > 65535 ||
        !RegExp(r'^[a-zA-Z0-9.\-]+$').hasMatch(uri.host))
      return null;
    return uri;
  } on FormatException {
    return null;
  }
}

// Chạy trong isolate, giới hạn cả kích thước tệp và điểm ảnh trước khi giải mã.
String? readQrFile(String path) {
  final file = File(path);
  if (file.lengthSync() > 12582912)
    throw const FormatException('Ảnh vượt 12 MB.');
  return readQrBytes(file.readAsBytesSync());
}

String? readQrBytes(Uint8List bytes) {
  final decoder = img.findDecoderForData(bytes);
  if (decoder is! img.PngDecoder &&
      decoder is! img.JpegDecoder &&
      decoder is! img.WebPDecoder) {
    throw const FormatException('Hãy chọn ảnh JPG, PNG hoặc WebP.');
  }
  final info = decoder!.startDecode(bytes);
  if (info == null || info.width < 1 || info.height < 1) return null;
  if (info.width * info.height > 14000000 ||
      info.width > 8192 ||
      info.height > 8192) {
    throw const FormatException('Ảnh quá lớn. Hãy cắt riêng phần mã QR.');
  }
  var frame = decoder.decodeFrame(0);
  if (frame == null) return null;
  if (frame.width > 1800 || frame.height > 1800) {
    frame =
        frame.width >= frame.height
            ? img.copyResize(frame, width: 1800)
            : img.copyResize(frame, height: 1800);
  }
  final pixels = frame
      .convert(numChannels: 4, format: img.Format.uint8)
      .getBytes(order: img.ChannelOrder.rgba);
  final source = RGBLuminanceSource(
    frame.width,
    frame.height,
    pixels.buffer.asInt32List(pixels.offsetInBytes, frame.width * frame.height),
  );
  for (final input in [source, source.invert()]) {
    try {
      final result =
          QRCodeReader().decode(BinaryBitmap(HybridBinarizer(input))).text;
      if (result.trim().isNotEmpty) return result;
    } catch (_) {
      // Thử lại với mã sáng trên nền tối.
    }
  }
  return null;
}
