# Giao diện bổ sung cho viettelkhuvuc.com (chưa phát hành)

Gồm: trang Đăng nhập, trang Tài khoản (điện thoại, máy tính bảng, máy tính) và lớp chủ quyền
Hoàng Sa – Trường Sa cho các trang có bản đồ Leaflet.

## Cách bật
1. Sao lưu, rồi chép thư mục `assets/` vào thư mục gốc website (chỉ là tệp mới, không ghi đè tệp nào).
2. Thêm đúng một dòng vào `includes/header.php`, ngay trước `</head>`:

       <script defer src="/assets/js/vkv-them.js?v=1"></script>

Tắt: xóa dòng đó.

## Lưu ý
- Không dùng `includes/header.php` trong các gói `web-capnhat` cũ để ghi đè: máy chủ đang chạy bản khác.
- Theo quy trình phối hợp: anh duyệt, ChatGPT đóng gói và phát hành.
