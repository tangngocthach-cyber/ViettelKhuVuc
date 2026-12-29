# Android Thạch

PC 2.0.5 · APK 2.0.4 · 29/12/2026

Quản lý máy ảo Android và không gian công việc

Bản thử nghiệm; Windows chưa xác nhận hết lỗi màn hình đen.

## Bài 1. Chọn đúng loại thiết bị

Phân biệt máy ảo trên máy tính và hồ sơ công việc trên điện thoại.

1. Trên máy tính, Android Thạch quản lý Android Emulator và ảnh hệ thống Google tải riêng.
2. Trên điện thoại Android 8 trở lên, APK tạo hồ sơ công việc; ứng dụng trong hồ sơ có dữ liệu tách biệt với hồ sơ cá nhân.
3. Chọn PC nếu cần chạy một hệ điều hành khách; chọn APK nếu cần không gian công việc trên cùng điện thoại.
4. Vào Trung tâm phần mềm, chọn đúng bộ cài và đọc phiên bản kèm mã SHA-256.

**Lưu ý:** APK không chứa hệ điều hành khách, không phải máy ảo độc lập hoàn toàn. Bộ cài máy tính cũng không chứa ROM.

**Thực hành:** Giải thích sự khác nhau giữa máy ảo và hồ sơ công việc.

## Bài 2. Cài đặt và chuẩn bị phần cứng

Chuẩn bị máy chạy Android Emulator ổn định trước khi tạo máy.

1. Windows x64: tải EXE, dừng tất cả máy đang chạy và chọn Thoát trước khi cập nhật. Cài cùng tài khoản Windows để giữ dữ liệu.
2. Ubuntu amd64: tải DEB đúng nền tảng; Linux khác dùng TAR.XZ, cần Python 3.10+ và Tk. macOS: ZIP đúng kiến trúc, xem điều kiện Python/Tk.
3. Dành tối thiểu khuyến nghị 8 GB RAM, 25 GB trống cho SDK và máy đầu tiên. Mỗi máy thêm tài nguyên riêng.
4. Mở Chẩn đoán; xác định đường dẫn SDK, ảnh hệ thống và tăng tốc. Nếu thiếu hãy cài phần còn thiếu theo hướng dẫn.
5. Trên Windows xem Task Manager → Performance → CPU → Virtualization; nếu đã bật, kiểm tra Windows Hypervisor Platform. Trên Linux kiểm tra KVM.

**Lưu ý:** Bộ cài chưa ký số thương mại. Xác minh nguồn và SHA-256; không vô hiệu hóa bảo mật hệ thống.

**Thực hành:** Ghi lại RAM, dung lượng trống, trạng thái tăng tốc trước khi tạo máy.

## Bài 3. Tạo máy đầu tiên

Tạo máy Android có cấu hình phù hợp, không cấp quá nhiều tài nguyên.

1. Chọn Tạo máy; đặt tên dễ phân biệt. Mở Kho thiết bị để chọn mẫu hoặc độ phân giải mong muốn.
2. Chọn phiên bản Android có ảnh hệ thống được hỗ trợ; hoàn thành tải SDK/ảnh nếu thiếu.
3. Chọn Cấu hình → Tối ưu. Nếu máy hạn chế tài nguyên, ưu tiên Siêu nhẹ.
4. Chọn lưu và khởi động khi trạng thái Sẵn sàng; đợi Android khởi động hoàn tất.
5. Chỉ mở một máy trước, kiểm tra giao diện và phản hồi, sau đó mới tăng tài nguyên nếu cần.

**Lưu ý:** Tên mẫu Xiaomi hay thiết bị khác chỉ là hồ sơ tham chiếu phần cứng.

**Thực hành:** Tạo máy thử đặt tên HOC-01, không đăng nhập tài khoản thật.

## Bài 4. Tiếng Việt, Xiaomi và ROM

Đặt ngôn ngữ ưu tiên, phân biệt cấu hình thiết bị với firmware thật.

1. Dừng máy, mở Cấu hình → Ngôn ngữ Android, chọn Tiếng Việt rồi lưu.
2. Nếu ảnh không nhận thông số, vào ROM gốc → Mở ngôn ngữ, chọn Add a language → Tiếng Việt → Việt Nam và đưa lên đầu.
3. Chọn ROM gốc → Tạo máy theo mẫu 17T nếu muốn kích thước tham chiếu Xiaomi 17T.
4. Đọc ROM qua USB chỉ truy vấn thông tin trên thiết bị đã cho phép gỡ lỗi; tắt gỡ lỗi sau khi dùng.
5. Chọn tệp ZIP OTA chỉ đọc metadata; so sánh đúng khu vực và mã build.

**Lưu ý:** HyperOS 3.0.3 không được tích hợp thành ROM chạy trong Android Emulator x86; không nạp OTA vào máy ảo, không hứa có ROM gốc.

**Thực hành:** Kiểm tra ngôn ngữ trong Cài đặt Android và ghi phiên bản thật, không chỉ tên mẫu.

## Bài 5. Mở màn hình và cài APK

Sử dụng toàn màn hình, xoay ngang và chuyển APK từ PC.

1. Chọn máy Sẵn sàng → Toàn màn hình hoặc Ngang toàn màn hình. F11 chuyển chế độ.
2. Alt trái + R yêu cầu xoay; Alt trái + mũi tên trái/phải xoay hình hiển thị. Alt trái + Q đóng cửa sổ nhưng giữ máy chạy.
3. Chọn Cài APK hoặc kéo tệp APK đến thẻ/dòng máy. Đọc tên máy nhận rồi Xác nhận cài.
4. Khi dùng cửa sổ scrcpy, kéo APK trực tiếp có thể cài ngay; kiểm tra đúng máy trước khi thả.
5. Nếu ứng dụng không cài được, xem lỗi kiến trúc CPU, chữ ký, phiên bản Android hoặc dung lượng.

**Lưu ý:** Chỉ dùng APK tin cậy. Kéo trực tiếp vào cửa sổ điều khiển có thể bỏ qua hộp xác nhận của trình quản lý.

**Thực hành:** Cài APK mẫu do mình sở hữu, mở và kiểm tra xoay dọc/ngang.

## Bài 6. Chẩn đoán màn hình đen

Khôi phục cửa sổ và xác định lỗi tăng tốc, đồ họa hoặc máy khách chưa boot.

1. Dừng mở thêm máy. Mở Chẩn đoán và đọc kết quả trình giả lập.
2. Nếu máy khởi động được nhưng không có hình, chọn Sửa màn hình đen hoặc Mở tương thích.
3. Nếu vẫn treo, chọn Mở an toàn để không dùng trạng thái lưu nhanh và thử đồ họa phần mềm.
4. Kiểm tra tăng tốc trước khi thử CPU. CPU-only rất chậm, có thể không khởi động được.
5. Không xóa dữ liệu máy. Ghi thông báo lỗi, phiên bản, trạng thái SDK, GPU/tăng tốc và gửi người hỗ trợ.

**Lưu ý:** Bản 2.0.5 chưa được xác nhận hết lỗi Windows trên máy thật. Không coi cửa sổ quản lý mở được là Android đã chạy.

**Thực hành:** Lập báo cáo có ảnh Chẩn đoán, ảnh lỗi và thao tác tái hiện.

## Bài 7. APK trên điện thoại

Tạo và quản lý không gian làm việc riêng một cách an toàn.

1. Tải APK 2.0.4 từ nguồn được duyệt, so SHA-256; chưa có bản ký chính thức.
2. Mở Android Thạch → Tạo hồ sơ công việc, đọc hộp xác nhận của Android và đồng ý nếu phù hợp.
3. Chọn Gửi APK sang hồ sơ, cấp quyền cài APK trong hồ sơ khi cần, kiểm tra ứng dụng xuất hiện trong hồ sơ công việc.
4. Sau khi cài xong, dùng Khóa cài APK trong hồ sơ. Nếu cần USB, chỉ ghép nối với máy tin cậy.
5. Kiểm tra bản sao dữ liệu trước khi xóa hồ sơ. Xóa hồ sơ có thể làm mất ứng dụng và dữ liệu trong đó.

**Lưu ý:** Đã thử hồ sơ trên Android 8 x86 giả lập; chưa xác nhận trên điện thoại thật.

**Thực hành:** Tạo hồ sơ thử và cài APK mẫu không chứa dữ liệu thật.

## Bài 8. Sao lưu và cập nhật

Giữ an toàn dữ liệu và kiểm tra phiên bản trước khi nâng cấp.

1. Dừng máy ảo, mở menu dấu ba chấm → Sao lưu nếu phù hợp.
2. Lưu .vdbak tại nơi chỉ người được phép truy cập; định dạng này không mã hóa.
3. Ghi bản PC và APK riêng, kiểm tra gói cài mới và ghi chú thay đổi.
4. Cập nhật PC khi không còn máy đang chạy. Với APK kiểm tra tương thích khóa ký; nếu khác, có thể phải gỡ bản cũ và mất dữ liệu.
5. Quay lại chẩn đoán, thử máy mẫu rồi mới dùng dữ liệu công việc.

**Lưu ý:** Không gửi bản sao lưu, token hay nhật ký chứa dữ liệu cá nhân cho người không có quyền.

**Thực hành:** Thực hành sao lưu máy thử và kiểm tra tệp tồn tại.
