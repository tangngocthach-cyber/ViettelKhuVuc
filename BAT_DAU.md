# Viettel Khu Vực · Bản thử 1.4.1+26

Mã nguồn dựa trên commit 6133fe77e8330866a0221fb8af40dcbe00403c17. Gói không có khóa ký, mật khẩu, tệp cấu hình Google hay bộ cài. Ưu tiên hướng dẫn này cho bản 1.4.1. README.md gốc chỉ làm tài liệu tham chiếu.

## Dùng một gói App duy nhất

Gói này đã gộp mã App 1.4.0+25 và thay đổi giao diện của 1.4.1+26. Có thể kiểm tra trực tiếp từ nhánh riêng mà không cần cài 1.4.0 trước. Chỉ cần đưa NỘI DUNG thư mục ViettelKhuVuc vào gốc dự án Flutter đã sao lưu trên nhánh thử, kể cả thư mục .github. So sánh các sửa đổi riêng trước khi hợp nhất. Không xóa hồ sơ ký hiện hành hay ghi đè bí mật triển khai. Không giải nén gói này vào thư mục httpdocs của Web.

- Từ màn đăng nhập, nhấn biểu tượng bảng màu ở góc trên. Khi đã vào App, mở Tài khoản → Giao diện ngay dưới hồ sơ.
- Chọn Lụa đỏ, Đại dương, Ngọc bích, Tinh vân hoặc Hoàng hôn. Mỗi mẫu gợi ý sẵn nét biểu tượng, nền ô và độ bo góc. Chọn mẫu trước rồi phối riêng. Có thể dùng sáng, tối hoặc theo hệ thống.
- Dùng ống hút màu để chọn theo thanh trượt hoặc nhập 6 ký tự HEX. Màu chữ và nút được điều chỉnh độ sáng để duy trì tương phản. Hiệu ứng ánh sáng lướt một lần, có thể tắt. App tôn trọng giới hạn chuyển động của thiết bị.
- Nhấn Áp dụng để lưu hoặc Hủy để bỏ bản xem thử. Nút góc phải khôi phục cấu hình mặc định trong bản xem thử. Nhấn Của tôi để gọi lại bộ phối riêng gần nhất trên cùng thiết bị. Chế độ sáng/tối và bật/tắt chuyển động là tùy chọn riêng. Không đồng bộ cấu hình lên máy chủ.
- Các nền đã đặt riêng cho từng cuộc trò chuyện được giữ. Trong Nền trò chuyện chọn Theo giao diện ứng dụng để khớp chủ đề chung.
- Kiểu biểu tượng áp dụng cho biểu tượng Flutter do App vẽ. Logo, biểu tượng cài trên màn hình chính của máy, thông báo hệ điều hành, giao diện trang Web nhúng và các ký hiệu trạng thái đặc biệt được giữ riêng.

## Máy phát triển

Dùng Flutter stable tương thích với 3.50.3 và Dart 3.14.3. Chạy `flutter pub get`, `flutter analyze --no-fatal-infos --no-fatal-warnings` và `flutter test --no-pub`. Kho lưu bộ khung Android, iOS, Windows tối giản. Làm theo các bước tạo khung trong workflow trước khi build gốc cho mỗi nền tảng.

- Windows x64 dùng PowerShell 7 từ thư mục gốc. Xem windows/README.md để tạo bộ khung, biên dịch, đóng gói và kiểm tra. Icon nằm ở windows/runner/resources/app_icon.ico.
- Android có workflow app-validation.yml cho nhánh upgrade-vkv-20261222. APK thử dùng hậu tố .qa, không đọc khóa ký sản xuất và không kiểm thử được thông báo đẩy thật. Không dùng bản thử cho người dùng chính thức. Bản thử vẫn trỏ về địa chỉ API cấu hình trong lib/config.dart, hãy dùng máy chủ và tài khoản kiểm thử riêng.
- iOS dùng codemagic.yaml, cần macOS, Xcode, quyền ký iOS và kiểm tra Face ID trên máy thật.
- Quy trình android-build.yml gốc tự phát hành khi đẩy main. Không đưa bản này lên main khi chưa hoàn tất nghiệm thu và xác minh chữ ký hiện hành.
- Khi kiểm tra App, ưu tiên dùng API Web mới trên bản sao. Không đổi token, đường dẫn và tài khoản thật. Phím Ctrl + 1 đến Ctrl + 4 chuyển tab. Ctrl + Enter gửi tin. Quét mã QR có ở Cộng đồng và đầu trang. Windows chọn ảnh thay cho camera.

## Phạm vi thử

Màn khởi động, đăng nhập, khóa App bằng phương thức của hệ điều hành, tài khoản, điều hướng, Cộng đồng, Tiện ích nhanh, Chat và khung WebView Windows. Thiết bị chỉ hiện phương thức mà hệ điều hành hỗ trợ. Tính năng mở khóa dựa trên phiên đăng nhập đã có, không tạo tài khoản từ khuôn mặt. Không đặt khóa phát hành trong thư mục đồng bộ công khai.
