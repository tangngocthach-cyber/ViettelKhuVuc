<?php
/** File access shared by document previews, downloads and the sales vault. */
function vkv_file_error(int $code = 404): void {
    http_response_code($code);
    header('Cache-Control: private, no-store');
    header('Content-Type: text/plain; charset=UTF-8');
    header('X-Content-Type-Options: nosniff');
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'HEAD') {
        echo $code === 416 ? 'Khoảng dữ liệu không hợp lệ.' : 'Tệp không khả dụng hoặc bạn chưa được cấp quyền.';
    }
    exit;
}

function vkv_file_guard(string $module): void {
    header('Cache-Control: private, no-store, no-transform');
    if (!is_module_enabled($module)) vkv_file_error();
    if (!in_array($_SERVER['REQUEST_METHOD'] ?? 'GET', ['GET', 'HEAD'], true)) {
        header('Allow: GET, HEAD');
        vkv_file_error(405);
    }
}

function vkv_file_id($value): int {
    if (!is_string($value) && !is_int($value)) vkv_file_error();
    if (!preg_match('/^[1-9][0-9]{0,9}$/D', (string)$value)) vkv_file_error();
    $id = filter_var($value, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
    if ($id === false) vkv_file_error();
    return $id;
}

/** Resolve a database path, never a filesystem path supplied by the request. */
function vkv_local_document(string $stored): array {
    static $formats = [
        'pdf'=>['pdf','application/pdf'],
        'xls'=>['excel','application/vnd.ms-excel'],
        'xlsx'=>['excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'],
        'csv'=>['excel','text/csv'],
        'doc'=>['word','application/msword'],
        'docx'=>['word','application/vnd.openxmlformats-officedocument.wordprocessingml.document'],
        'ppt'=>['powerpoint','application/vnd.ms-powerpoint'],
        'pptx'=>['powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation'],
        'mp4'=>['video','video/mp4'], 'webm'=>['video','video/webm'],
        'mov'=>['video','video/quicktime'], 'mkv'=>['video','video/x-matroska'],
        'avi'=>['video','video/x-msvideo'], 'mp3'=>['audio','audio/mpeg'],
        'm4a'=>['audio','audio/mp4'], 'wav'=>['audio','audio/wav'],
        'zip'=>['zip','application/zip'], 'rar'=>['zip','application/vnd.rar'],
    ];
    $root = realpath(dirname(__DIR__) . '/assets/documents');
    if (!$root || $stored === '' || strpos($stored, chr(0)) !== false) vkv_file_error();
    $path = realpath(dirname(__DIR__) . '/' . ltrim($stored, '/'));
    if (!$path || strpos($path, $root . DIRECTORY_SEPARATOR) !== 0
        || !is_file($path) || !is_readable($path)) vkv_file_error();
    $ext = strtolower(pathinfo($path, PATHINFO_EXTENSION));
    if (!isset($formats[$ext])) vkv_file_error();
    $size = @filesize($path);
    if (!$size) vkv_file_error();
    return [
        'path'=>$path, 'bytes'=>$size, 'ext'=>$ext,
        'kind'=>$formats[$ext][0], 'mime'=>$formats[$ext][1],
    ];
}

/** A legacy URL without file= selects the first child, or the original file
 * only if the document has no children. A bad explicit ID never falls back. */
function vkv_document_selection(PDO $pdo, bool $reader = false): array {
    vkv_file_guard('module_documents_enabled');
    $raw = array_key_exists('raw', $_GET);
    if ($raw && !$reader) vkv_file_error();
    $fileId = null;
    if ($raw && !array_key_exists('id', $_GET)) {
        // One query parameter keeps the URL valid in the legacy JS queue
        // as well as HTML attributes. No access is inferred from this token.
        if (array_key_exists('file', $_GET) || !is_string($_GET['raw'])
            || !preg_match('/^([1-9][0-9]{0,9})(?:-([1-9][0-9]{0,9}))?$/D', $_GET['raw'], $parts)) {
            vkv_file_error();
        }
        $id = vkv_file_id($parts[1]);
        if (isset($parts[2])) $fileId = vkv_file_id($parts[2]);
    } else {
        if ($raw && $_GET['raw'] !== '1') vkv_file_error();
        $id = vkv_file_id($_GET['id'] ?? null);
        if (array_key_exists('file', $_GET)) $fileId = vkv_file_id($_GET['file']);
    }

    $query = $pdo->prepare('SELECT id, title, access_level, file_path, file_type FROM documents
        WHERE id = ? AND status = 1');
    $query->execute([$id]);
    $doc = $query->fetch(PDO::FETCH_ASSOC);
    if (!$doc) vkv_file_error();
    if ($doc['access_level'] !== 'public' &&
        ($doc['access_level'] !== 'elearning_only' || !is_customer_logged_in() || !has_document_library_access())) {
        vkv_file_error();
    }

    $params = [$id];
    $childSql = 'SELECT id, ten_hien_thi, file_path, file_type FROM document_files WHERE document_id = ?';
    if ($fileId !== null) {
        $childSql .= ' AND id = ?';
        $params[] = $fileId;
    }
    $child = $pdo->prepare($childSql . ' ORDER BY thu_tu ASC, id ASC LIMIT 1');
    $child->execute($params);
    $item = $child->fetch(PDO::FETCH_ASSOC);
    if (!$item && $fileId !== null) vkv_file_error();
    $file = vkv_local_document((string)($item ? $item['file_path'] : $doc['file_path']));
    $file['id'] = $item ? (int)$item['id'] : null;
    $file['name'] = trim((string)($item['ten_hien_thi'] ?? '')) ?: (string)$doc['title'];
    $file['token'] = $id . ($item ? '-' . $file['id'] : '');
    return [$doc, $file, $raw];
}

/** A short ASCII fallback plus RFC 5987 UTF-8 for the app and browsers.
 * Derive the extension from the actual file, not its display title. */
function vkv_file_disposition(array $file, bool $download): string {
    $token = preg_replace('/[^0-9a-z-]/i', '', $file['token']);
    $name = preg_replace('/\.' . preg_quote($file['ext'], '/') . '$/iD', '', $file['name']);
    $name = trim(preg_replace('/[^\p{L}\p{N}\p{M}_-]+/u', ' ', $name) ?? '');
    $name = preg_match('/^.{1,52}/us', $name, $match) ? trim($match[0]) : 'Tai-lieu';
    $suffix = '-' . $token . '.' . $file['ext'];
    return ($download ? 'attachment' : 'inline') . '; filename="tai-lieu' . $suffix
        . '"; filename*=UTF-8\'\'' . rawurlencode($name . $suffix);
}

/** Parse one byte range for the media player and the PDF viewer. */
function vkv_file_slice(int $size): array {
    $range = trim((string)($_SERVER['HTTP_RANGE'] ?? ''));
    if ($range === '' || isset($_SERVER['HTTP_IF_RANGE'])) return [0, $size - 1, false];
    if (preg_match('/^bytes=([0-9]*)-([0-9]*)$/iD', $range, $part)) {
        if ($part[1] === '') {
            $start = max(0, $size - (int)$part[2]);
            $end = $size - 1;
        } else {
            $start = (int)$part[1];
            $end = $part[2] === '' ? $size - 1 : min($size - 1, (int)$part[2]);
        }
        if ($start < $size && $start <= $end) return [$start, $end, true];
    }
    header('Content-Range: bytes */' . $size);
    vkv_file_error(416);
    return [];
}

/** Called after authorization. Log only real GET starts. Resumed transfers,
 * HEAD, byte requests from previews and rejected reads do not inflate counts. */
function vkv_send_file(array $file, ?callable $onDownload = null): void {
    $download = $onDownload !== null;
    $handle = @fopen($file['path'], 'rb');
    if (!$handle) vkv_file_error();
    $stat = fstat($handle);
    if (!$stat || $stat['size'] <= 0) vkv_file_error();
    $size = (int)$stat['size'];
    [$start, $end, $partial] = vkv_file_slice($size);
    if ($start && fseek($handle, $start) !== 0) vkv_file_error();
    $remaining = $end - $start + 1;
    $head = ($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'HEAD';
    if (!$head && $download && $start === 0) $onDownload();
    if (session_status() === PHP_SESSION_ACTIVE) session_write_close();

    if ($partial) {
        http_response_code(206);
        header("Content-Range: bytes $start-$end/$size");
    }
    header('Cache-Control: private, no-store, no-transform');
    header('Accept-Ranges: bytes');
    header('X-Content-Type-Options: nosniff');
    header('Cross-Origin-Resource-Policy: same-origin');
    header('Content-Type: ' . ($download ? 'application/octet-stream' : $file['mime']));
    header('Content-Disposition: ' . vkv_file_disposition($file, $download));
    header('Content-Length: ' . $remaining);
    if (!$head) {
        while ($remaining > 0 && !feof($handle) && !connection_aborted()) {
            $chunk = fread($handle, min($remaining, 65536));
            if ($chunk === false || $chunk === '') break;
            echo $chunk;
            $remaining -= strlen($chunk);
        }
    }
    fclose($handle);
    exit;
}
