<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_courses_enabled')) redirect('/index.php');
require_customer_login();
require_once __DIR__ . '/includes/certificate-view.php';
$page_title = 'Chứng chỉ của tôi - ' . get_setting('site_name');
$stmt = $pdo->prepare("SELECT cert.certificate_code, cert.issued_at, cert.image_path, cert.final_score_percent,
    co.title AS course_title, co.han_su_dung_thang
    FROM certificates cert JOIN courses co ON co.id = cert.course_id
    WHERE cert.customer_id = ? ORDER BY cert.issued_at DESC, cert.id DESC");
$stmt->execute([$_SESSION['customer_id']]);
$certificates = $stmt->fetchAll();
$certStats = ['valid' => 0, 'expired' => 0, 'soon' => 0];
$certRows = [];
$threshold = strtotime('+30 days');
foreach ($certificates as $cert) {
    // Shared validation remains authoritative. The extra window is only a reminder.
    [$expired] = vh_cert_status($cert);
    $months = (int)($cert['han_su_dung_thang'] ?? 0);
    $deadline = $months > 0 ? strtotime("+$months months", strtotime($cert['issued_at'])) : null;
    $soon = !$expired && $deadline && $deadline <= $threshold;
    $state = $expired ? 'expired' : 'valid';
    $certStats[$state]++;
    if ($soon) $certStats['soon']++;
    $certRows[] = [$cert, $state, $deadline, $soon];
}
require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-learning.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('certificates', 'Chứng chỉ của tôi', 'fa-award');
?>
<link rel="stylesheet" href="/assets/css/vkv-learning.css?v=20261221">
<link rel="stylesheet" href="/assets/css/certificate.css?v=20261221">
<link rel="stylesheet" href="/assets/css/vkv-study.css?v=20261223">
<section class="vkv-learn vs-app" aria-label="Hồ sơ chứng chỉ">
  <?php if ($certRows): ?>
    <div class="vs-summary">
      <div><strong><?= $certStats['valid'] ?></strong>Còn hiệu lực</div>
      <div><strong><?= $certStats['soon'] ?></strong>Hết hạn trong 30 ngày</div>
      <div><strong><?= $certStats['expired'] ?></strong>Đã hết hạn</div>
    </div>
    <?php vkv_learning_filter('Tìm khóa học hoặc mã chứng chỉ', [
        'valid' => 'Còn hiệu lực', 'soon' => 'Sắp hết hạn', 'expired' => 'Đã hết hạn',
    ]); ?>
    <div class="vs-controls" hidden>
      <select data-vs-sort aria-label="Sắp xếp chứng chỉ">
        <option value="">Cấp gần nhất</option>
        <option value="asc">Sắp đến hạn trước</option>
        <option value="name">Tên khóa học A–Z</option>
      </select>
      <button type="button" class="vl-link" data-vs-compact aria-pressed="false">Thu gọn ảnh</button>
    </div>
    <div class="cc-zone vs-wallet">
      <div class="cc-grid" data-vs-list>
        <?php foreach ($certRows as [$cert, $state, $deadline, $soon]): ?>
          <div data-vl-item="<?= $state ?><?= $soon ? ' soon' : '' ?>"
               data-vs-rank="<?= $state === 'valid' && $deadline ? (int)$deadline : '999999999999' ?>">
            <?php vh_cert_card($cert); ?>
            <div class="vs-cert-extra">
              <?php if ($soon): ?><span class="vs-alert"><i aria-hidden="true" class="fa-regular fa-clock"></i> Hết hạn trong 30 ngày</span><?php endif; ?>
              <button type="button" hidden data-vs-copy="<?= h($cert['certificate_code']) ?>">Sao chép mã</button>
            </div>
          </div>
        <?php endforeach; ?>
      </div>
    </div>
  <?php else: ?>
    <div class="vs-empty">
      <i class="fa-solid fa-award" aria-hidden="true"></i>
      <h2>Chưa có chứng chỉ</h2>
      <p>Chứng chỉ sẽ xuất hiện ở đây sau khi bạn hoàn thành khóa học và đạt điều kiện cấp.</p>
      <?php if (has_course_access()): ?><a class="vl-action" href="/khoa-hoc.php">Xem khóa học</a><?php endif; ?>
    </div>
  <?php endif; ?>
  <a class="vl-link" href="/xac-thuc-chung-chi.php">Tra cứu chứng chỉ bằng mã <i class="fa-solid fa-arrow-right" aria-hidden="true"></i></a>
</section>
<script defer src="/assets/js/certificate.js?v=20261221"></script>
<script defer src="/assets/js/vkv-learning.js?v=20261221"></script>
<script defer src="/assets/js/vkv-study.js?v=20261223"></script>
<?php vkv_module_end(); require_once __DIR__ . '/includes/footer.php'; ?>
