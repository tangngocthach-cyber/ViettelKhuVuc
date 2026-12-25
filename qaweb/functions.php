<?php
// Test-only dependencies. The self-contained server binds to loopback and is
// launched solely in a disposable directory by qaweb/test.sh.
if (PHP_SAPI !== 'cli-server' || getenv('VKV_LOCAL_QA') !== '1' || ($_SERVER['REMOTE_ADDR'] ?? '') !== '127.0.0.1') {
    http_response_code(404);
    exit;
}
date_default_timezone_set('Asia/Ho_Chi_Minh');
$qaRole = $_SERVER['HTTP_X_QA_ROLE'] ?? 'guest';
$_SESSION = match ($qaRole) {
    'staff' => ['customer_id'=>1],
    'old-app' => ['customer_id'=>1, 'platform'=>'app'],
    'restricted' => ['customer_id'=>2],
    'empty' => ['customer_id'=>3],
    default => [],
};
$pdo = new PDO('sqlite::memory:', null, null, [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
]);
$pdo->exec(file_get_contents(__DIR__ . '/fixtures.sql'));

function h($value) { return htmlspecialchars((string)$value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'); }
function get_setting($name, $fallback = '') { return $name === 'site_name' ? 'Khu vực thử nghiệm' : $fallback; }
function csrf_token() { return 'qa-only'; }
function redirect($url) { header('Location: ' . $url); exit; }
function is_module_enabled($name) { return ($_SERVER['HTTP_X_QA_DISABLED'] ?? '') !== $name; }
function is_customer_logged_in() { return isset($_SESSION['customer_id']); }
function require_customer_login() { if (!is_customer_logged_in()) redirect('/tai-khoan-dang-nhap.php'); }
function has_course_access() { return in_array($_SESSION['customer_id'] ?? 0, [1, 3], true); }
function has_elearning_access() { return has_course_access(); }
function has_document_library_access() { return has_course_access(); }
function has_excel_warehouse_access() { return has_course_access(); }
function require_excel_warehouse_access() { if (!has_excel_warehouse_access()) { http_response_code(403); exit; } }
function remove_vietnamese_accents($text) {
    return strtr(mb_strtolower($text), [
        'đ'=>'d', 'à'=>'a', 'á'=>'a', 'â'=>'a', 'ă'=>'a', 'ã'=>'a', 'ạ'=>'a', 'ả'=>'a', 'ấ'=>'a', 'ầ'=>'a',
        'ậ'=>'a', 'ắ'=>'a', 'ằ'=>'a', 'ặ'=>'a', 'ẳ'=>'a', 'ẫ'=>'a', 'ẩ'=>'a', 'ẵ'=>'a',
        'ẻ'=>'e', 'é'=>'e', 'ẹ'=>'e', 'è'=>'e', 'ẽ'=>'e', 'ê'=>'e', 'ệ'=>'e', 'ế'=>'e', 'ề'=>'e', 'ể'=>'e', 'ễ'=>'e',
        'ì'=>'i', 'ĩ'=>'i', 'ị'=>'i', 'í'=>'i', 'ỉ'=>'i', 'ò'=>'o', 'ó'=>'o', 'ô'=>'o', 'ơ'=>'o', 'ỏ'=>'o',
        'ọ'=>'o', 'õ'=>'o', 'ố'=>'o', 'ồ'=>'o', 'ộ'=>'o', 'ổ'=>'o', 'ỗ'=>'o', 'ờ'=>'o', 'ỡ'=>'o', 'ớ'=>'o',
        'ở'=>'o', 'ợ'=>'o', 'ủ'=>'u', 'ú'=>'u', 'ụ'=>'u', 'ù'=>'u', 'ũ'=>'u', 'ư'=>'u', 'ứ'=>'u', 'ừ'=>'u',
        'ử'=>'u', 'ữ'=>'u', 'ự'=>'u', 'ỳ'=>'y', 'ý'=>'y', 'ỹ'=>'y', 'ỵ'=>'y', 'ỷ'=>'y',
    ]);
}
function track_document_action($documentId, $action = 'download', $fileId = null) {
    header('X-QA-Action: '.$action.'-'.$documentId.'-'.($fileId ?? 'legacy'),false);
}
function track_excel_download($id) { header('X-QA-Action: sales-'.$id,false); }
function document_icon($type) { return 'fa-file-' . (in_array($type, ['pdf','excel','word','powerpoint']) ? $type : 'lines'); }
function format_file_size($bytes) { return number_format($bytes/1024, 1) . ' KB'; }
function render_document_preview($path, $type, $download = false) {
    return '<div data-qa-preview="'.h($path).'">Tài liệu mẫu · '.h(strtoupper($type)).'</div>';
}
