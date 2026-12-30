# Trung tâm Hướng dẫn Viettel Khu Vực

Nguồn nội dung là `catalog.json` và `installers.json`. Thay đổi phiên bản trong catalog khi cập nhật nội dung. Bộ cài được tham chiếu theo commit cố định. Bản beta và nền tảng còn thiếu được ghi rõ.

## Tạo tài liệu

Cài Python 3, reportlab 4.4.10 và phông DejaVu Sans. Chạy:

    python3 docs/guide-center/build.py --out staging/guide-center/web/huong-dan

Nếu phông nằm ở thư mục khác, truyền `--font-dir`. PDF, HTML, danh mục bộ cài và version.json được sinh cùng một phiên bản. Khi thay đổi nguồn, chạy lại và đưa kết quả vào gói web.

## Tích hợp

- Trang chủ Flutter trên nhánh này có lối vào Trung tâm Hướng dẫn và Trung tâm phần mềm. Hai lối mở trang web bằng cơ chế WebView hiện có.
- Sao chép nội dung thư mục staging/guide-center/web/huong-dan vào thư mục `huong-dan/` của website sau khi kiểm thử và sao lưu.
- Đặt tệp `web/admin/huong-dan.php` vào thư mục admin. Trong cấu hình menu Admin hiện hành, thêm liên kết Trung tâm Hướng dẫn trỏ đến `/admin/huong-dan.php`. Trang Admin Trung tâm phần mềm có liên kết tới Trung tâm Hướng dẫn. Menu điều hướng toàn hệ thống chưa được chỉnh sửa.
- Gói CI chứa web, tài liệu và bản báo cáo kiểm tra. Website chưa được triển khai tự động bởi workflow này. Khi triển khai bằng cơ chế cập nhật web hiện hành, chỉ đưa một gói vào latest.json sau khi xác minh gói và hoàn tất bản trước.
- Kiểm tra đường dẫn trên website sau khi triển khai, sau đó mới phát hành app. Không thay đổi cơ sở dữ liệu hoặc quyền truy cập.

## Kiểm tra và nghiệm thu

Workflow kiểm tra cấu trúc, tạo tài liệu và đối chiếu SHA-256 các bộ cài được lưu trong Git. Bản EXE Android Thạch từ GitHub Releases cần kiểm tra riêng. Chữ ký nhà phát hành và chức năng trên thiết bị thật cần xác minh độc lập.

### Windows, Android Thạch

1. Ghi phiên bản Windows, GPU, phiên bản bộ cài và SHA-256.
2. Khởi động một máy ảo thử nghiệm, chờ trạng thái sẵn sàng. Mở màn hình và kiểm tra hiển thị dọc, ngang.
3. Nếu đen, thử chế độ Mở tương thích, ghi thời điểm và nhật ký đã loại thông tin nhạy cảm. Kiểm tra trên ít nhất hai cấu hình GPU nếu có.

### Điện thoại, ảnh chấm tủ

1. Ghi mẫu máy, phiên bản Android và app. Dùng dữ liệu thử được phép.
2. Chụp hoặc chọn ảnh, xem trước, lưu đề xuất rồi mở lại ảnh.
3. Kiểm tra xoay màn hình, ảnh lớn và kết nối chập chờn. Đối chiếu đúng tủ và trạng thái.

### Máy in A5

1. Ghi mẫu máy in, trình điều khiển và loại kết nối.
2. Chọn A5 148 × 210 mm, in một trang thử ở tỷ lệ 100%.
3. Đo lề và kích thước, kiểm tra dấu tiếng Việt, hướng giấy và số trang.

### Chữ ký và bảo mật

1. Đối chiếu SHA-256 với nguồn độc lập của nhà phát hành.
2. Windows dùng Get-AuthenticodeSignature. macOS dùng codesign và spctl theo chính sách thiết bị. Android dùng apksigner verify --verbose --print-certs.
3. Ghi trạng thái chữ ký, chủ thể chứng thư, dấu thời gian và kết quả quét bảo mật. Bản ký thử chưa có xác thực nhà phát hành cần ghi rõ.
4. Không bỏ qua cảnh báo bảo vệ hệ điều hành. Không phát hành chính thức bộ chưa đạt tiêu chí ký của đơn vị.

Mẫu ghi nhận gồm thiết bị, hệ điều hành, phiên bản, SHA-256, người kiểm thử, thời điểm, kết quả, bằng chứng đã loại dữ liệu cá nhân và lỗi còn tồn.

### Kiểm tra trước khi triển khai web

Các tệp admin/phan-mem.php và phan-mem/index.php được sửa từ gói công khai 2026.12.28.4. Bản 2026.12.28.5 chỉ đổi ảnh theo latest.json. Trước khi cài, chạy:

    python3 docs/guide-center/verify_web_base.py /duong-dan/webroot

Nếu có CONFLICT, dừng và ghép hai liên kết vào phiên bản đang chạy. Sao lưu theo quy trình quản trị. Gói CI chưa tự cài lên hosting.
