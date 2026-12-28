# Tải Android Thạch

**Máy tính 2.0.5 · Điện thoại 2.0.4**  
Bản thử nghiệm tiếng Việt. [Chọn hệ điều hành trên Viettel Khu Vực](https://viettelkhuvuc.com/tai-android-thach.php).

| Thiết bị | Bộ cài | Cách mở |
|---|---|---|
| Windows x64 | [Tải EXE](https://github.com/tangngocthach-cyber/ViettelKhuVuc/releases/download/android-thach-2.0.5-windows/AndroidThach-2.0.5-Windows-x64.exe) | Dừng máy ảo và thoát bản cũ. Chạy EXE bằng tài khoản đang dùng. |
| Linux x64 | [Tải TAR.XZ](AndroidThach-2.0.5-Linux-x64.tar.xz?raw=1) | Cần Python 3.10+ và Tk. Giải nén TAR.XZ rồi chạy `./run.sh`. |
| Ubuntu amd64 | [Tải DEB](AndroidThach-2.0.5-Ubuntu-amd64.deb?raw=1) | Mở DEB trong trình cài ứng dụng Ubuntu. |
| Mac chip Apple Silicon | [Tải ZIP](AndroidThach-2.0.5-macOS-AppleSilicon.zip?raw=1) | Giải nén ZIP, kéo ứng dụng vào Applications. Cần Python 3.10+ và Tk. |
| Mac chip Intel | [Tải ZIP](AndroidThach-2.0.5-macOS-Intel.zip?raw=1) | Giải nén ZIP, kéo ứng dụng vào Applications. Cần Python 3.10+ và Tk. |
| Android 8 trở lên | [Tải APK](AndroidThach-2.0.4.apk?raw=1) | Mở APK đã tải, kiểm tra tên rồi xác nhận cài đặt. |

## Mở máy ảo

1. Vào **Chẩn đoán**. Cài Android SDK ở lần đầu. Ưu tiên tăng tốc ảo hóa. Máy chỉ chạy CPU có thể cần vài phút để khởi động.
2. Chờ **Sẵn sàng**, bấm **Ngang toàn màn hình**. Dùng **F11** để thu phóng. Nếu hình bị đen, quay lại trình quản lý, chọn dấu ba chấm rồi **Mở tương thích**.
3. Kéo một APK vào dòng máy hoặc chọn **Cài APK**. Kiểm tra tên máy nhận trước khi xác nhận.

Từ 2.0.5, Linux dùng chế độ hiển thị tương thích khi chạy bằng CPU hoặc mở an toàn. Trình xem điện thoại qua USB đã có sẵn trong bộ cài.

Các mẫu Xiaomi dùng ảnh Android Emulator. Bộ cài không bao gồm ROM HyperOS. APK dùng chữ ký thử nghiệm, hỗ trợ hồ sơ công việc hoặc kết nối với máy tính. Chế độ chạy hệ điều hành riêng trên điện thoại cần Termux, QEMU và ISO phù hợp.

Windows và macOS chưa có chứng thư xác thực nhà phát hành. Giữ nguyên thiết lập bảo vệ của hệ điều hành nếu máy chặn cài đặt.

[Đối chiếu SHA-256](SHA256SUMS) · Android Thạch theo GNU GPL v3. Có thể yêu cầu bộ mã tương ứng qua mục Issues của kho này.
