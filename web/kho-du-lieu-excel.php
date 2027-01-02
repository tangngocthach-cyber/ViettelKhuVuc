<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_excel_warehouse_enabled')) redirect('/index.php');
require_customer_login();
require_excel_warehouse_access();
header('Cache-Control: private, no-store');
$page_title = 'Kho dữ liệu bán hàng - ' . get_setting('site_name');

$vmSignedIn = $vmPrivate = true;
$vmSales = true;
$vmPreviewMode = isset($_GET['preview']) || isset($_GET['raw']);
$vmPreview = false;
// Re-check the module, account, file status and latest version on every
// request, including the file read by the viewer. No raw upload URLs.
$vmLatest = 'v.id = (SELECT vv.id FROM excel_file_versions vv
    WHERE vv.excel_file_id = ef.id ORDER BY vv.version_number DESC, vv.id DESC LIMIT 1)';
if ($vmPreviewMode) {
    require_once __DIR__ . '/includes/vkv-download.php';
    vkv_file_guard('module_excel_warehouse_enabled');
    $vmRaw = isset($_GET['raw']);
    $vmVersionId = vkv_file_id($_GET['raw'] ?? $_GET['preview']);
    $vmRead = $pdo->prepare("SELECT ef.id, ef.title, v.file_type, v.version_number, v.file_path
        FROM excel_files ef JOIN excel_file_versions v ON $vmLatest
        WHERE ef.status = 1 AND v.id = ? AND v.file_type IN ('pdf', 'excel')");
    $vmRead->execute([$vmVersionId]);
    $vmPreview = $vmRead->fetch(PDO::FETCH_ASSOC);
    if ($vmPreview) {
        $vmFile = vkv_local_document((string)$vmPreview['file_path']);
        if ($vmFile['kind'] !== $vmPreview['file_type']) vkv_file_error();
        if ($vmRaw) {
            $vmFile['name'] = (string)$vmPreview['title'];
            $vmFile['token'] = 'kd-' . (int)$vmPreview['id'] . '-v' . (int)$vmPreview['version_number'];
            vkv_send_file($vmFile);
        }
    } elseif ($vmRaw) {
        vkv_file_error();
    } else {
        http_response_code(404);
    }
} else {
    $vmList = $pdo->prepare("SELECT ef.*, v.id AS version_id, v.file_type, v.file_size,
        v.version_number, v.note AS version_note, v.created_at AS version_date,
        mine.total AS my_count, mine.last_at AS last_download
        FROM excel_files ef
        LEFT JOIN excel_file_versions v ON $vmLatest
        LEFT JOIN (
            SELECT excel_file_id, COUNT(*) AS total, MAX(created_at) AS last_at
            FROM excel_file_downloads WHERE customer_id = ? GROUP BY excel_file_id
        ) mine ON mine.excel_file_id = ef.id
        WHERE ef.status = 1 ORDER BY ef.updated_at DESC, ef.id DESC");
    $vmList->execute([(int)$_SESSION['customer_id']]);
    $vmRows = $vmList->fetchAll(PDO::FETCH_ASSOC);
    foreach ($vmRows as &$vmRow) {
        $vmRow['category_name'] = trim((string)($vmRow['data_type'] ?? ''));
        $vmKind = $vmRow['file_type'] ?: 'excel';
        $vmRow['attachments'] = empty($vmRow['version_id']) ? [] : [[
            'name' => '', 'type' => $vmKind, 'size' => (int)$vmRow['file_size'],
            'view' => in_array($vmKind, ['excel','pdf'], true)
                ? '/kho-du-lieu-excel.php?preview=' . (int)$vmRow['version_id'] : '',
            'get' => '/excel-tai-xuong.php?id=' . (int)$vmRow['id'],
        ]];
    }
    unset($vmRow);
}

require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('sales', 'Kho dữ liệu bán hàng', 'fa-file-excel');
?>
<link rel="stylesheet" href="/assets/css/vkv-files.css?v=20261223.1">
<script defer src="/assets/js/vkv-files.js?v=20261223.1"></script>
<?php if (!$vmPreviewMode): ?>
  <?php require __DIR__ . '/includes/vkv-file-list.php'; ?>
<?php else: ?>
  <section class="vf vf-view">
    <div class="vf-line">
      <a class="vf-btn" href="/kho-du-lieu-excel.php"><i class="fa-solid fa-arrow-left"></i> Về kho dữ liệu</a>
      <?php if ($vmPreview): ?>
        <a class="vf-btn vf-primary" href="/excel-tai-xuong.php?id=<?= (int)$vmPreview['id'] ?>"><i class="fa-solid fa-download"></i> Tải bản mới nhất</a>
      <?php endif; ?>
    </div>
    <?php if (!$vmPreview): ?>
      <h2>Bản xem trước không còn khả dụng</h2>
      <p>Hãy quay lại kho để kiểm tra phiên bản mới nhất.</p>
    <?php else: ?>
      <h2><?= h($vmPreview['title']) ?> · v<?= (int)$vmPreview['version_number'] ?></h2>
      <?php $vmUrl = '/kho-du-lieu-excel.php?raw=' . (int)$vmVersionId; ?>
      <?php if ($vmPreview['file_type'] === 'pdf'): ?>
        <?= render_document_preview($vmUrl, 'pdf', false) ?>
      <?php elseif ($vmFile['bytes'] > 12 * 1024 * 1024): ?>
        <p>Tệp trên 12 MB. Hãy tải về để mở đầy đủ trên thiết bị.</p>
      <?php else: ?>
        <script defer src="/assets/vendor/cong-cu/xlsx/xlsx.full.min.js"></script>
        <div data-vf-book="<?= h($vmUrl) ?>">
          <div class="vf-controls" hidden>
            <select aria-label="Trang tính"></select>
            <input type="search" aria-label="Lọc dòng xem trước" placeholder="Tìm trong các dòng đang xem">
          </div>
          <p role="status">Đang mở bảng tính…</p>
          <div class="vf-gridwrap" tabindex="0" aria-label="Nội dung bảng tính"><table></table></div>
          <noscript>Hãy bật JavaScript hoặc tải tệp để xem trên máy.</noscript>
        </div>
      <?php endif; ?>
    <?php endif; ?>
  </section>
<?php endif; ?>
<?php
vkv_module_end();
require_once __DIR__ . '/includes/footer.php';
