<?php
// Human-readable navigation. SEO sitemap.php remains unchanged.
require_once __DIR__.'/includes/functions.php';
if (!function_exists('vkv_web_link_enabled') || !vkv_web_link_enabled('/so-do-trang.php')) {
    http_response_code(404); exit;
}
header('Cache-Control: private, no-store, max-age=0');
header('X-Robots-Tag: noindex, nofollow');
$page_title='Sơ đồ trang | Viettel Khu Vực';
require_once __DIR__.'/includes/header.php';
?>
<link rel="stylesheet" href="/assets/css/vkv-sitemap.css?v=1.0">
<main id="vkv-sitemap" class="sm-main" aria-labelledby="sm-title">
 <div class="sm-hero"><p class="sm-brand">VIETTEL KHU VỰC</p><h1 id="sm-title">Sơ đồ trang</h1><p>Tìm nhanh trang và chức năng đang có trong trình đơn của bạn.</p><a class="sm-guide" href="/huong-dan/so-do-trang/index.html">Hướng dẫn sử dụng</a></div>
 <div class="sm-toolbar"><label for="sm-search">Tìm chức năng</label><input id="sm-search" type="search" placeholder="Ví dụ: sản phẩm, liên hệ…" autocomplete="off"><div class="sm-actions"><button id="sm-expand" type="button">Mở tất cả</button><button id="sm-collapse" type="button">Thu gọn</button><button id="sm-clear" type="button">Xóa tìm kiếm</button></div></div>
 <p id="sm-status" role="status" aria-live="polite">Đang đọc danh mục…</p>
 <div id="sm-groups" class="sm-groups"></div>
 <noscript><p>Bật JavaScript để xem sơ đồ từ menu hiện hành. Bạn vẫn có thể sử dụng menu website.</p></noscript>
</main>
<script defer src="/assets/js/vkv-sitemap.js?v=1.0"></script>
<?php require_once __DIR__.'/includes/footer.php'; ?>
