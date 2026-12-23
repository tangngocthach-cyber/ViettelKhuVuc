<?php
require_once __DIR__ . '/includes/functions.php';
require_once __DIR__ . '/includes/vkv-download.php';

[$doc, $file, $raw] = vkv_document_selection($pdo, true);
$kind = $file['kind'];
$localView = in_array($kind, ['pdf','excel','video','audio'], true);
$publicOffice = $doc['access_level'] === 'public' && in_array($kind, ['word','powerpoint'], true);
if ($raw) {
    // Every viewer byte request passes through the same ACL as the page.
    if (!$localView && !$publicOffice) vkv_file_error();
    vkv_send_file($file);
}
if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'GET' && ($localView || $publicOffice)) {
    track_document_action((int)$doc['id'], 'view', $file['id']);
}

$vfPreviewUrl = '/tai-lieu-xem.php?raw=' . $file['token'];
$vfDownloadUrl = '/tai-lieu-tai-xuong.php?id=' . (int)$doc['id']
    . ($file['id'] !== null ? '&file=' . $file['id'] : '');
$page_title = 'Xem trước · ' . $doc['title'];
require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('reader', (string)$doc['title'], 'fa-file');
?>
<link rel="stylesheet" href="/assets/css/vkv-files.css?v=20261223.1">
<section class="vf vf-view">
  <div class="vf-line">
    <a class="vf-btn" href="/e-tai-lieu.php"><i class="fa-solid fa-arrow-left" aria-hidden="true"></i> Về thư viện</a>
    <a class="vf-btn vf-primary" href="<?= h($vfDownloadUrl) ?>"><i class="fa-solid fa-download" aria-hidden="true"></i> Tải xuống</a>
  </div>
  <h2><?= h($file['name']) ?></h2>
  <p class="vf-meta">
    <span><?= h(strtoupper($file['ext'])) ?></span>
    <span><?= h(format_file_size($file['bytes'])) ?></span>
    <span><?= $doc['access_level'] === 'public' ? 'Công khai' : 'Nội bộ' ?></span>
  </p>
  <?php if ($kind === 'video'): ?>
    <video controls playsinline preload="metadata" src="<?= h($vfPreviewUrl) ?>" style="width:100%;max-height:72vh;border-radius:12px"></video>
    <p>Nếu thiết bị không phát được video, hãy tải về để xem.</p>
  <?php elseif ($kind === 'audio'): ?>
    <audio controls preload="metadata" src="<?= h($vfPreviewUrl) ?>" style="width:100%"></audio>
    <p>Nếu thiết bị không phát được âm thanh, hãy tải về để nghe.</p>
  <?php elseif ($localView || $publicOffice): ?>
    <?= render_document_preview($vfPreviewUrl, $kind, false) ?>
  <?php else: ?>
    <p>Vui lòng tải tệp về để mở bằng ứng dụng phù hợp trên thiết bị.</p>
  <?php endif; ?>
</section>
<?php
vkv_module_end();
require_once __DIR__ . '/includes/footer.php';
