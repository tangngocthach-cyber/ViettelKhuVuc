# Viettel Khu Vực 1.4.1+26 · Kiểm thử giao diện ngày 22/12/2026

Bản kiểm thử riêng dựa trên gói App 1.4.0+25. Xem BAT_DAU.md để tạo bản thử. Chưa đưa lên GitHub, máy chủ Web hay kho phát hành.

## Kết quả tại môi trường phát triển

| Phép thử | Kết quả |
| --- | --- |
| Flutter 3.50.3, Dart 3.14.3, Linux x64 | 42/42 kiểm thử tự động đạt, gồm 22 kiểm thử trước và 20 kiểm thử mới |
| Phân tích lib và test | 0 lỗi, 0 cảnh báo. Còn 81 thông tin deprecated_member_use về API Flutter cũ, gồm cả các import Material |
| Biên dịch tài nguyên và mã Dart | Tạo thành công Flutter debug bundle đích linux-x64. Đây chưa phải bản cài Android, Windows hay iOS |
| Màn hình Giao diện | Thử 320 × 568 với chữ 120%, 390 × 812, 740 × 330 và 1280 × 800. Thử chuyển qua 5 chủ đề, đổi sáng tối và quay lại không ghi bản nháp |
| Mở từ Tài khoản và Đăng nhập | Kiểm tra hiển thị tên chủ đề, kiểu biểu tượng và giữ nguyên dữ liệu nhập. Dữ liệu hồ sơ, xác thực thiết bị và tin nhắn trong ảnh là mẫu |
| Tùy chỉnh | Kiểm tra màu HEX sai và đúng, kiểu biểu tượng và nền ô, khôi phục mặc định, gọi lại bộ cá nhân, lưu và nạp lại. Kiểm tra cấu hình cũ, dữ liệu lỗi và độ tương phản |
| Kiểm tra hình | 23 khung màn hình Flutter tại nhiều kích thước và 1 lượt ghi hình 468 khung, 20 hình/giây. Không cộng vào tổng 42 kiểm thử |
| Đối chiếu mã nguồn | Giữ nguyên 98 đường dẫn App và 9 đường dẫn công cụ. Đối chiếu tĩnh, chưa gọi API thật. Toàn bộ lib/services, lib/config.dart, pubspec.lock và tệp icon Windows giữ nguyên |

## Cách kiểm tra lại

Sau khi chuẩn bị Flutter theo BAT_DAU.md, chạy các lệnh dưới đây từ thư mục dự án.

```sh
flutter pub get
dart analyze lib test
flutter test --no-pub
```

## Nghiệm thu trước khi phát hành

1. Trên bản thử, kiểm tra Tài khoản → Giao diện, chuyển từ sáng sang tối rồi xem lại ở Trang chủ, Cộng đồng và Chat. Thử Đăng nhập khi bàn phím đang mở và khi xoay ngang.
2. Thử một màu rất sáng, thay kiểu icon và nền, kéo độ bo góc, tắt hiệu ứng và bấm Áp dụng. Đóng App, mở lại, đổi sang một mẫu khác rồi trở về Của tôi. Chế độ sáng tối và hiệu ứng là cài đặt chung của thiết bị trong App.
3. Đặt riêng nền một cuộc chat, đổi chủ đề và kiểm tra nền riêng không mất. Thử chọn lại Theo giao diện ứng dụng.
4. Kiểm tra App với bàn phím và chuột trên Windows, màn hình DPI cao và độ phân giải thấp. Trên máy thật cần thử quét camera QR, sinh trắc học, vòng đời ứng dụng, WebView và thông báo. Bản Android QA có định danh riêng, không đọc dữ liệu của bản đang cài.
5. Trước khi nâng bản chính thức, thử cài đè trong môi trường nội bộ có cùng mã gói và chữ ký hợp lệ, kiểm tra đăng nhập, quyền và tùy chọn sáng/tối. Hãy giữ bản mã nguồn và bộ cài đã ký trước đó để đối chiếu. Không gỡ bản thật để thử theme.
