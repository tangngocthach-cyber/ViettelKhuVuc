/// Trạng thái trả về của một lần đọc. Chỉ [ok] mới cho dùng dữ liệu.
enum AccessStatus {
  ok(''),
  session('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.'),
  denied('Tài khoản chưa được cấp quyền. Vui lòng liên hệ quản trị viên.'),
  network('Kết nối gián đoạn. Kiểm tra mạng và thử lại.'),
  invalid('Máy chủ chưa trả được dữ liệu hợp lệ. Vui lòng thử lại.');

  const AccessStatus(this.message);
  final String message;

  static AccessStatus httpStatus(int code) => switch (code) {
    200 => ok,
    401 => session,
    403 => denied,
    408 || 504 => network,
    _ => invalid,
  };
}
