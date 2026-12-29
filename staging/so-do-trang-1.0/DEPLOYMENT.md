# Sơ đồ trang — triển khai 29/12/2026

Đã cài 8 tệp web từ thư mục web/ của nhánh này trên hosting, đối chiếu SHA-256 và lint PHP 8.3.38. Hai mục điều hướng được nối trực tiếp vào header đang chạy, sau khi sao lưu. Không ghi đè toàn bộ header hay thay CSDL.

Khi phát hành gói web tiếp theo, giữ đoạn sau ở trong #mainNavLinks, ngay trước nhóm tiện ích (anchor hiện tại: `<?php if ($showSearchBox || $vkmAccount || $vkmHotline): ?>`). Đối chiếu phiên bản mới, kiểm tra không trùng, sao lưu, lint và smoke test trước khi áp dụng. Không bật module khi chức năng kiểm quyền không tồn tại.

```php
<?php if (is_file(__DIR__."/../phan-mem/index.php") && function_exists("vkv_web_link_enabled") && vkv_web_link_enabled("/phan-mem/") && vkv_web_link_enabled("/phan-mem/index.php")): ?>
        <li class="nav-item"><a class="nav-link" href="/phan-mem/">Trung tâm phần mềm</a></li>
<?php endif; ?>
<?php if (is_file(__DIR__."/../so-do-trang.php") && function_exists("vkv_web_link_enabled") && vkv_web_link_enabled("/so-do-trang.php")): ?>
        <li class="nav-item"><a class="nav-link" href="/so-do-trang.php">Sơ đồ trang</a></li>
<?php endif; ?>
```

Kiểm thử live: 21 liên kết, tìm camera, tìm phần mềm, xóa, thu gọn; chế độ app ẩn header/footer; hướng dẫn HTML với 3 ảnh tải được, PDF trả HTTP 200, content-type application/pdf, 543119 byte. Chưa kiểm hết người dùng có quyền, thiết bị thật hoặc đồng bộ cơ chế web-capnhat. Không đưa tài liệu Admin riêng lên kho này.
