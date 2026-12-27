# Viettel Khu Vực trên Windows

## Cài và nâng cấp

Giải nén artifact `Viettelkhuvuc-Setup-Windows`. So sánh SHA-256 của `Viettelkhuvuc-Setup.exe` với tệp `.sha256` cùng thư mục trước khi chạy. Thoát ứng dụng cũ và cài vào đúng thư mục trước đó. Bộ cài dùng lại AppId, thư mục và tên chương trình `vinhhung_app.exe`. Không cần xóa dữ liệu tài khoản.

Mục tiêu là Windows 10 từ bản 1809 và Windows 11 có hỗ trợ ứng dụng x64. Các màn hình web cần [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/). Khi thiếu Runtime, bấm nút dẫn đến Microsoft, cài Runtime và quay lại bấm **Thử lại**. Chất lượng định vị phụ thuộc phần cứng và quyền vị trí của Windows.

## Biên dịch bằng PowerShell 7 tại thư mục chứa pubspec.yaml

Cần Flutter stable, Visual Studio có Desktop development with C++, Windows SDK và Inno Setup 6. Trên máy phát triển, hãy bật Developer Mode cho liên kết plugin nếu Flutter yêu cầu.

```powershell
flutter config --enable-windows-desktop
./windows/prepare.ps1
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test --no-pub
flutter build windows --release --no-pub
./windows/package.ps1
```

Script tạo phần khung Windows trong thư mục tạm và chỉ bổ sung file còn thiếu. Giữ các file tùy biến khi cập nhật Flutter. Bộ cài và mã SHA-256 nằm trong `installer_output`. Quy trình Actions chỉ tạo artifact, không ký số hoặc phát hành tự động.

## Nghiệm thu trên thiết bị

1. Cài mới, sau đó cài đè lên bản trước. Kiểm tra chỉ có một mục gỡ cài đặt. Kiểm tra tên ứng dụng, biểu tượng trên thanh tác vụ, Desktop và Start.
2. Kiểm tra tỷ lệ hiển thị 100%, 125%, 150% và 200%, hai màn hình, thu nhỏ cửa sổ và phóng to trở lại. Thử gõ tiếng Việt và gửi ảnh trong Chat.
3. Đăng nhập, mở Learning, chuyển tiếp, quay lại, tải lại, kiểm tra phiên. Tắt mạng rồi thử lại. Chuyển tài khoản và xác nhận nội dung đúng tài khoản mới.
4. Mở bản đồ, thử quyền vị trí ở cả hai trạng thái. Xác nhận tọa độ thủ công trước khi ghi nhận ngoài thực địa.
5. Tải tài liệu có dấu, hủy hộp thoại lưu, thử mất mạng khi đang tải. Tệp được xử lý qua nút tải trên trang có giới hạn 256 MiB. Nội dung được tạo trực tiếp dưới dạng blob trong trang có thể dùng cơ chế tải riêng của WebView2.
6. Kiểm tra đăng nhập Windows Hello khi khả dụng. Không coi kết quả trên máy phát triển là bằng chứng đã chạy trên thiết bị khách.


## Bản desktop 1.4.12 (37)

- Giao diện Windows riêng: thanh điều hướng thu gọn lưu trên máy, Ctrl+1–4,
  thư viện thẻ ngang có hover/ghim, tìm kiếm danh mục, bảng truy cập nhanh,
  lọc nhóm công cụ, hồ sơ hai cột và hộp thư có bộ lọc.
- Bộ cài tiếng Việt, hiển thị màn hình chào và hình nhận diện riêng; giữ nguyên AppId.
  Lối tắt mới trỏ tới icon độc lập theo phiên bản. Nếu thanh tác vụ còn hiện
  icon đã ghim từ bản cũ, bỏ ghim riêng ứng dụng rồi ghim lại từ Start.
- Bản dịch Inno Setup lấy từ
  https://github.com/jrsoftware/issrc/blob/main/Files/Languages/Unofficial/Vietnamese.isl
  (giữ ghi nhận tác giả trong tệp); các thông báo chào/hoàn tất được tùy biến.
- Kiểm thử riêng nhánh Windows trước khi cân nhắc hợp nhất main vì main có quy trình
  phát hành Android tự động. Không có thay đổi dữ liệu máy chủ hay quyền truy cập.
- Kiểm tra trên máy Windows thật: cài đè, xem icon Desktop/Start/Taskbar,
  chụp từng bước wizard, kiểm tra DPI, thử tab và tính năng hiện có.
