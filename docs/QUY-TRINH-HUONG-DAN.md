# Quy trình cập nhật tài liệu 1.0
- Giữ tài liệu theo thư mục ngày phát hành; tạo thư mục mới, không ghi đè phiên bản cũ. Cập nhật liên kết ổn định và manifest.
- Khi phần mềm tăng phiên bản, CI báo lỗi nếu chưa cập nhật điều kiện phiên bản. Không đơn thuần đổi số: rà các thao tác, chức năng và ảnh đúng phiên bản; kiểm thử với dữ liệu mẫu, ghi rõ nền tảng chưa thử.
- Tạo lại PDF từ HTML (khổ A4, in nền, giữ font tiếng Việt). Kiểm số trang, liên kết, nội dung, ảnh, khả năng đọc. Cập nhật SHA-256 trong manifest và docs/huong-dan-sha256.json; đồng bộ bản PDF đi kèm app.
- Chạy python3 scripts/kiem-tra-huong-dan.py. Workflow chỉ kiểm tra và lưu artifact, không cấp quyền, ký hay tự cài production. Quản trị viên kiểm tra bản web đang chạy, sao lưu thư mục tài liệu và đưa gói đã xác minh lên hosting. Giữ các phiên bản đã phát hành để quay lui.
- Không lưu mật khẩu, token, khóa ký, dữ liệu khách hàng, ảnh nội bộ chưa che. Không đổi CSDL, KPI hoặc phân quyền hệ thống.
- Đây là nhánh tích hợp độc lập: phải build và kiểm thử thật trước khi hợp nhất/phát hành.
