<?php
require_once __DIR__ . '/includes/functions.php';
require_once __DIR__ . '/includes/certificate-view.php';
$code = is_string($_GET['code'] ?? null) ? trim($_GET['code']) : '';
$cert = null;
if ($code !== '' && strlen($code)<=120) {
    $stmt = $pdo->prepare("SELECT cert.certificate_code, cert.issued_at, cert.image_path, cert.final_score_percent,
        c.name AS customer_name, co.title AS course_title, co.han_su_dung_thang
        FROM certificates cert JOIN customers c ON c.id = cert.customer_id JOIN courses co ON co.id = cert.course_id
        WHERE cert.certificate_code = ? LIMIT 1");
    $stmt->execute([$code]);
    $cert = $stmt->fetch();
}
header('Cache-Control: private, no-store');
header('X-Robots-Tag: noindex, nofollow');
header('Referrer-Policy: no-referrer');
$page_title = 'Xác thực chứng chỉ - ' . get_setting('site_name');
require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('certificates','Xác thực chứng chỉ','fa-award');
?>
<link rel="stylesheet" href="/assets/css/certificate.css?v=20261221">
<section class="container cc-zone cc-verification">
  
  <form method="get" class="cc-tools" action="/xac-thuc-chung-chi.php">
    <label for="cc-code">Mã chứng chỉ</label>
    <input type="text" id="cc-code" name="code" value="<?= h(mb_substr($code,0,120)) ?>" maxlength="120" placeholder="CERT-VH-XXXXXXXX" required autocomplete="off" spellcheck="false">
    <button class="cc-main">Kiểm tra</button>
  </form>
  <?php if ($cert): ?>
    <?php vh_cert_card($cert, true); ?>
  <?php elseif ($code!==''): ?>
    <div class="cc-body" role="alert"><strong>Không tìm thấy chứng chỉ.</strong> Kiểm tra lại mã hoặc liên hệ đơn vị cấp để xác nhận tình trạng thu hồi.</div>
  <?php else: ?>
    <p>Nhập mã trên chứng chỉ hoặc quét mã QR để xem học viên, khóa học và thời hạn.</p>
  <?php endif; ?>
</section>
<script defer src="/assets/js/certificate.js?v=20261221"></script>
<?php vkv_module_end(); require_once __DIR__ . '/includes/footer.php'; ?>
