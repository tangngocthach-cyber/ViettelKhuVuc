<?php
require_once __DIR__ . '/includes/functions.php';
require_once __DIR__ . '/includes/vkv-download.php';

vkv_file_guard('module_excel_warehouse_enabled');
require_customer_login();
require_excel_warehouse_access();
$id = vkv_file_id($_GET['id'] ?? null);

// The vault serves only the latest active revision. A version supplied in
// the query never selects an older spreadsheet than the one on the card.
$stmt = $pdo->prepare('SELECT ef.title, v.file_path, v.version_number
    FROM excel_files ef INNER JOIN excel_file_versions v ON v.excel_file_id = ef.id
    WHERE ef.id = ? AND ef.status = 1
    ORDER BY v.version_number DESC, v.id DESC LIMIT 1');
$stmt->execute([$id]);
$latest = $stmt->fetch(PDO::FETCH_ASSOC);
if (!$latest) vkv_file_error();
$file = vkv_local_document((string)$latest['file_path']);
$file['name'] = (string)$latest['title'];
$file['token'] = 'kd-' . $id . '-v' . (int)$latest['version_number'];
vkv_send_file($file, static function () use ($id) {
    track_excel_download($id);
});
