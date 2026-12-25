<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_documents_enabled')) redirect('/index.php');

$page_title = 'Thư viện tài liệu - ' . get_setting('site_name');
$vmSignedIn = is_customer_logged_in();
$vmPrivate = $vmSignedIn && has_document_library_access();
$vmCustomer = $vmSignedIn ? (int)($_SESSION['customer_id'] ?? 0) : 0;
header('Cache-Control: private, no-store');

// Build the search index only from accessible documents. Category names,
// attachment names and personal history must obey the same restriction.
$vmAccess = $vmPrivate ? "d.access_level IN ('elearning_only','public')" : "d.access_level = 'public'";
$vmDocs = $pdo->prepare("
    SELECT d.*, c.name AS category_name, mine.total AS my_count, mine.last_at AS last_download
    FROM documents d
    LEFT JOIN document_categories c ON c.id = d.category_id
    LEFT JOIN (
        SELECT document_id, COUNT(*) AS total, MAX(created_at) AS last_at
        FROM document_downloads WHERE customer_id = ? AND action = 'download'
        GROUP BY document_id
    ) mine ON mine.document_id = d.id
    WHERE d.status = 1 AND $vmAccess
    ORDER BY d.created_at DESC, d.id DESC");
$vmDocs->execute([$vmCustomer]);
$vmRows = $vmDocs->fetchAll(PDO::FETCH_ASSOC);
$vmChildren = [];
foreach (array_chunk(array_column($vmRows, 'id'), 500) as $vmIds) {
    $vmMarks = implode(',', array_fill(0, count($vmIds), '?'));
    $vmAttachments = $pdo->prepare("SELECT f.id, f.document_id, f.ten_hien_thi, f.file_path, f.file_size, f.file_type
        FROM document_files f JOIN documents d ON d.id = f.document_id
        WHERE d.status = 1 AND $vmAccess AND f.document_id IN ($vmMarks)
        ORDER BY f.thu_tu ASC, f.id ASC");
    $vmAttachments->execute($vmIds);
    while ($vmChild = $vmAttachments->fetch(PDO::FETCH_ASSOC)) {
        $vmChildren[(int)$vmChild['document_id']][] = $vmChild;
    }
}
foreach ($vmRows as &$vmDoc) {
    $vmId = (int)$vmDoc['id'];
    $vmFiles = $vmChildren[$vmId] ?? [];
    if (!$vmFiles && !empty($vmDoc['file_path'])) {
        $vmFiles[] = [
            'id' => 0, 'file_path' => $vmDoc['file_path'],
            'file_type' => $vmDoc['file_type'], 'file_size' => $vmDoc['file_size'],
        ];
    }
    $vmDoc['attachments'] = [];
    foreach ($vmFiles as $vmFile) {
        $vmFileId = (int)$vmFile['id'];
        $vmQuery = '?id=' . $vmId . ($vmFileId ? '&file=' . $vmFileId : '');
        $vmType = (string)($vmFile['file_type'] ?: 'other');
        // Never send a private Office document to a public viewer.
        $vmCanView = in_array($vmType, ['excel', 'pdf', 'video', 'audio'], true)
            || ($vmDoc['access_level'] === 'public' && in_array($vmType, ['word','powerpoint'], true));
        $vmDoc['attachments'][] = [
            'name' => trim((string)($vmFile['ten_hien_thi'] ?? '')) ?: basename((string)$vmFile['file_path']),
            'type' => $vmType, 'size' => (int)$vmFile['file_size'],
            'view' => $vmCanView ? '/tai-lieu-xem.php' . $vmQuery : '',
            'get' => '/tai-lieu-tai-xuong.php' . $vmQuery,
        ];
    }
}
unset($vmDoc, $vmChildren);

require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('library', 'Thư viện tài liệu', 'fa-folder-open');
?>
<link rel="stylesheet" href="/assets/css/vkv-files.css?v=20261223.1">
<script defer src="/assets/js/vkv-files.js?v=20261223.1"></script>
<?php
$vmSales = false;
require __DIR__ . '/includes/vkv-file-list.php';
vkv_module_end();
require_once __DIR__ . '/includes/footer.php';
