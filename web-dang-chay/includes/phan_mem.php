<?php
/**
 * Trung tâm phần mềm: phần dùng chung.
 * Dữ liệu nằm trong tệp ở phan-mem/du-lieu, KHÔNG dùng cơ sở dữ liệu. Bộ cài nằm trên GitHub Releases, hoặc trong phan-mem/tep khi cần đặt ngay trên web.
 * Mỗi tệp dữ liệu mở đầu bằng một dòng PHP dừng ngay, nên mở thẳng từ trình duyệt cũng không đọc được.
 */
if (!defined('PM_DIR')) define('PM_DIR', dirname(__DIR__) . '/phan-mem/du-lieu');
if (!defined('PM_API')) define('PM_API', dirname(__DIR__) . '/phan-mem/api');
const PM_CHAN = "<?php http_response_code(404); exit; ?>\n";
const PM_HE = [
    'windows' => ['Windows', 'fa-brands fa-windows'], 'darwin' => ['macOS', 'fa-brands fa-apple'], 'linux' => ['Linux', 'fa-brands fa-linux'],
    'android' => ['Android', 'fa-brands fa-android'], 'may-chu' => ['Máy chủ', 'fa-solid fa-server'],
];
const PM_LOAI = [
    'setup' => 'Bộ cài EXE', 'msi' => 'Bộ cài MSI', 'portable' => 'Chạy ngay, không cần cài', 'deb' => 'DEB cho Ubuntu, Debian', 'rpm' => 'RPM cho Fedora, openSUSE',
    'appimage' => 'AppImage, chạy ngay', 'tar' => 'TAR.GZ', 'dmg' => 'DMG', 'pkg' => 'PKG', 'app' => 'Ứng dụng ZIP', 'apk' => 'APK',
];
const PM_CHIP = ['amd64' => '64-bit Intel, AMD', 'arm64' => 'ARM64', 'universal' => 'Mọi máy'];
/** Thứ tự ưu tiên khi chọn bản tải chính cho từng hệ điều hành. */
const PM_UU_TIEN = ['windows' => ['setup', 'msi', 'portable'], 'darwin' => ['dmg', 'pkg', 'app'], 'linux' => ['deb', 'appimage', 'rpm', 'tar'], 'android' => ['apk'], 'may-chu' => ['tar']];
const PM_KENH = ['on-dinh' => 'Ổn định', 'thu-nghiem' => 'Thử nghiệm'];
/** Ai xem và tải được từng phần mềm. */
const PM_XEM = ['moi-nguoi' => 'Mọi người', 'dang-nhap' => 'Người đã đăng nhập web', 'an' => 'Đang ẩn, chỉ quản trị viên'];
/** Kho GitHub chứa bộ cài của từng phần mềm. Khách chỉ tải được khi kho này công khai. Đổi ở đây nếu bộ cài nằm ở kho khác. */
const PM_CHU_KHO = 'tangngocthach-cyber';
const PM_KHO = ['thachlink' => 'ThachLinkPro', 'thachmedia' => 'ThachMediaPro', 'androidthach' => 'AndroidThach'];
/** Chỉ nhận liên kết tải từ các nơi này. Thêm nơi mới khi đã được duyệt. */
const PM_NOI_TAI = [
    'github.com' => '~^/tangngocthach-cyber/[A-Za-z0-9._-]+/releases/download/~',
    'raw.githubusercontent.com' => '~^/tangngocthach-cyber/[A-Za-z0-9._-]+/[0-9a-f]{40}/~', // chỉ nhận liên kết gắn cứng một commit, nội dung không đổi được
    'viettelkhuvuc.com' => '~^/~',
];

/** Ngày giờ Việt Nam, không phụ thuộc múi giờ đặt ở hosting. */
function pm_ngay(string $dang, ?int $luc = null): string { return (new DateTimeImmutable('@' . ($luc ?? time())))->setTimezone(new DateTimeZone('Asia/Ho_Chi_Minh'))->format($dang); }
function pm_tep(string $ten): string { return PM_DIR . '/' . $ten . '.php'; }

/** Đọc một tệp dữ liệu. Tệp hỏng thì dùng bản sao lưu gần nhất. */
function pm_doc(string $ten, array $mac_dinh = []): array {
    foreach ([pm_tep($ten), pm_tep($ten . '.cu')] as $p) {
        $s = is_file($p) ? @file_get_contents($p) : false;
        if ($s === false || strncmp($s, PM_CHAN, strlen(PM_CHAN)) !== 0) continue;
        $d = json_decode(substr($s, strlen(PM_CHAN)), true);
        if (is_array($d)) return $d;
    }
    return $mac_dinh;
}

/** Sửa một tệp dữ liệu có khóa, để hai người bấm cùng lúc không ghi đè nhau. $sua nhận dữ liệu cũ, trả dữ liệu mới hoặc null để thôi. */
function pm_sua(string $ten, callable $sua, bool $giu_ban_cu = true) {
    if (!is_dir(PM_DIR) && !@mkdir(PM_DIR, 0755, true) && !is_dir(PM_DIR)) throw new RuntimeException('Không tạo được thư mục dữ liệu phan-mem/du-lieu.');
    $k = @fopen(PM_DIR . '/khoa-' . $ten . '.lock', 'c');
    if (!$k || !flock($k, LOCK_EX)) throw new RuntimeException('Không ghi được vào phan-mem/du-lieu. Kiểm tra quyền ghi của thư mục.');
    try {
        $moi = $sua(pm_doc($ten));
        if ($moi === null) return null;
        $s = PM_CHAN . json_encode($moi, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR);
        $p = pm_tep($ten); $tam = $p . '.' . bin2hex(random_bytes(4)) . '.tmp';
        if (@file_put_contents($tam, $s) !== strlen($s)) { @unlink($tam); throw new RuntimeException('Ghi dữ liệu chưa trọn vẹn, có thể hosting đã đầy.'); }
        if ($giu_ban_cu && is_file($p)) @copy($p, pm_tep($ten . '.cu'));
        if (!@rename($tam, $p)) { @unlink($tam); throw new RuntimeException('Không thay được tệp dữ liệu.'); }
        if (function_exists('opcache_invalidate')) @opcache_invalidate($p, true);
        return $moi;
    } finally { flock($k, LOCK_UN); fclose($k); }
}

/** So hai phiên bản theo SemVer: 1.0.0-beta.2 < 1.0.0-beta.10 < 1.0.0. */
function pm_so(string $a, string $b): int {
    $tach = static function (string $v): array { $v = explode('+', $v)[0]; $i = strpos($v, '-'); return [array_map('intval', explode('.', $i === false ? $v : substr($v, 0, $i))), $i === false ? [] : explode('.', substr($v, $i + 1))]; };
    [$x, $p] = $tach($a); [$y, $q] = $tach($b);
    for ($i = 0; $i < 3; $i++) { $c = ($x[$i] ?? 0) <=> ($y[$i] ?? 0); if ($c) return $c; }
    if (!$p || !$q) return (int)!$p - (int)!$q; // bản chính thức cao hơn bản thử nghiệm cùng số
    for ($i = 0, $n = max(count($p), count($q)); $i < $n; $i++) {
        if (!isset($p[$i])) return -1;
        if (!isset($q[$i])) return 1;
        $so1 = ctype_digit($p[$i]); $so2 = ctype_digit($q[$i]);
        $c = $so1 && $so2 ? (int)$p[$i] <=> (int)$q[$i] : ($so1 !== $so2 ? ($so1 ? -1 : 1) : strcmp($p[$i], $q[$i]) <=> 0);
        if ($c) return $c;
    }
    return 0;
}
function pm_phien_ban_dung(string $v): bool { return strlen($v) <= 40 && preg_match('/^\d{1,4}\.\d{1,4}\.\d{1,6}(-[0-9A-Za-z]+(\.[0-9A-Za-z]+)*)?$/', $v) === 1; }

function pm_noi_tai_dung(string $url): bool {
    if (strlen($url) > 500 || preg_match('~[\x00-\x20\x7f\\\\"<>]~', $url)) return false;
    $u = parse_url($url);
    if (!$u || ($u['scheme'] ?? '') !== 'https' || isset($u['user']) || isset($u['port']) || isset($u['query']) || isset($u['fragment'])) return false;
    $mau = PM_NOI_TAI[strtolower($u['host'] ?? '')] ?? null;
    return $mau !== null && strpos($u['path'] ?? '', '..') === false && preg_match($mau, $u['path'] ?? '') === 1;
}

/** Kiểm tra danh mục do bộ đóng gói tạo ra (danh-muc.json). Trả bản phát hành sạch, hoặc báo rõ chỗ sai. */
function pm_kiem_danh_muc($d, string $app): array {
    if (!is_array($d) || !is_array($d['releases'] ?? null) || !$d['releases']) throw new DomainException('Tệp này không phải danh-muc.json của bộ đóng gói.');
    if (($d['app'] ?? '') !== $app) throw new DomainException('Danh mục này thuộc phần mềm khác (' . mb_substr((string)($d['app'] ?? 'không rõ'), 0, 30) . ').');
    $ra = [];
    foreach (array_slice($d['releases'], 0, 50) as $r) {
        $v = (string)($r['version'] ?? '');
        if (!pm_phien_ban_dung($v)) throw new DomainException('Số phiên bản không đúng dạng 1.2.3 hoặc 1.2.3-beta.1.');
        $files = [];
        foreach (is_array($r['files'] ?? null) ? $r['files'] : [] as $f) {
            $ten = (string)($f['name'] ?? '');
            if (!preg_match('/^[A-Za-z0-9][A-Za-z0-9._~+-]{2,150}$/', $ten)) throw new DomainException("Bản $v có tên tệp lạ.");
            if (!isset(PM_HE[$f['os'] ?? '']) || !isset(PM_LOAI[$f['kind'] ?? '']) || !isset(PM_CHIP[$f['arch'] ?? ''])) throw new DomainException("Tệp $ten: hệ điều hành, loại hoặc chip không nhận ra.");
            if (!preg_match('/^[0-9a-f]{64}$/', (string)($f['sha256'] ?? ''))) throw new DomainException("Tệp $ten thiếu mã SHA-256.");
            if (!is_int($f['size'] ?? null) || $f['size'] < 1000 || $f['size'] > 4 * 1024 ** 3) throw new DomainException("Tệp $ten có dung lượng không hợp lệ.");
            if (!pm_noi_tai_dung((string)($f['url'] ?? ''))) throw new DomainException("Tệp $ten: liên kết tải không thuộc nơi đã duyệt (GitHub Releases của tangngocthach-cyber hoặc viettelkhuvuc.com).");
            if (rawurldecode(basename(parse_url($f['url'], PHP_URL_PATH))) !== $ten) throw new DomainException("Tệp $ten: tên trong liên kết tải không khớp.");
            $files[] = ['os' => $f['os'], 'arch' => $f['arch'], 'kind' => $f['kind'], 'name' => $ten, 'url' => $f['url'], 'size' => $f['size'], 'sha256' => $f['sha256']];
        }
        if (!$files) throw new DomainException("Bản $v không có tệp nào.");
        $notes = [];
        foreach (array_slice(is_array($r['notes'] ?? null) ? $r['notes'] : [], 0, 30) as $n) if (is_string($n) && trim($n) !== '') $notes[] = mb_substr(trim($n), 0, 400);
        $kenh = isset(PM_KENH[$r['channel'] ?? '']) ? $r['channel'] : (strpos($v, '-') === false ? 'on-dinh' : 'thu-nghiem');
        $ngay = preg_match('~^\d{2}/\d{2}/\d{4}$~', (string)($r['date'] ?? '')) ? $r['date'] : pm_ngay('d/m/Y');
        $ra[] = ['version' => $v, 'channel' => $kenh, 'date' => $ngay, 'notes' => $notes, 'files' => $files];
    }
    return $ra;
}

function pm_noi_dung_goc(): array { static $d = null; return $d ??= require __DIR__ . '/phan_mem_noi_dung.php'; }
/** Nội dung đang dùng: bản gốc ở phan_mem_noi_dung.php, cộng phần đã sửa và phần mềm thêm ở trang Admin. */
function pm_noi_dung(): array {
    $goc = pm_noi_dung_goc(); $ra = $goc;
    foreach (pm_doc('danh-muc')['phan_mem'] ?? [] as $id => $s) {
        if (isset($goc[$id])) $ra[$id] = $s + $goc[$id];
        elseif (!empty($s['them'])) $ra[$id] = $s + ['cau' => '', 'mo_ta' => '', 'he' => ['windows'], 'diem' => [], 'luu_y' => [], 'giay_phep' => '', 'anh' => []];
    }
    return $ra;
}
/** Người đang xem có thấy phần mềm này không. Quản trị viên luôn xem trước được. */
function pm_duoc_xem(array $a): bool {
    if (pm_quan_tri_vien()) return true;
    if (!pm_web_xem('pm')) return false;
    $x = $a['xem'] ?? 'moi-nguoi';
    return pm_cong_khai() && ($x === 'moi-nguoi' || ($x === 'dang-nhap' && function_exists('is_customer_logged_in') && is_customer_logged_in()));
}
/** Đường dẫn trang riêng. Phần mềm thêm ở trang Admin không có thư mục riêng nên mở qua ?pm= */
function pm_duong(string $app): string { return is_file(dirname(__DIR__) . "/phan-mem/$app/index.php") ? "/phan-mem/$app/" : "/phan-mem/index.php?pm=$app"; }
function pm_kho(string $app, array $a): string { return $a['kho'] ?? PM_KHO[$app] ?? ''; }

/** Các dòng đang hiện ở mục Làm được gì và Nên biết, để đưa vào ô sửa. */
function pm_dong_diem(array $a, ?array $r): array { $l = []; foreach ($a['diem'] as $m) if (pm_hop($m[3] ?? null, $r)) $l[] = $m[1] . ': ' . $m[2]; return $l; }
function pm_dong_luu_y(array $a, ?array $r): array { $l = []; foreach ($a['luu_y'] as $c) if (!is_array($c) || pm_hop($c[1], $r)) $l[] = is_array($c) ? $c[0] : $c; return $l; }

/** Đọc biểu mẫu thêm hoặc sửa phần mềm. Chỉ trả các mục khác bản gốc, để mục không sửa vẫn theo bản gốc khi web được cập nhật. */
function pm_doc_bieu_mau(array $post, string $id, array $cu, bool $them): array {
    $lay = static function (string $k, int $n) use ($post): string { $s = is_string($post[$k] ?? null) ? $post[$k] : ''; $s = preg_replace('/[^\P{C}\n]/u', '', str_replace(["\r\n", "\t"], ["\n", ' '], $s)); return mb_substr(trim((string)$s), 0, $n); };
    $goc = pm_noi_dung_goc()[$id] ?? null; $r = pm_hien_hanh($id); $m = [];
    foreach (['ten' => 60, 'cau' => 120, 'mo_ta' => 400, 'giay_phep' => 300] as $k => $n) $m[$k] = preg_replace('/\s+/u', ' ', $lay($k, $n));
    if (mb_strlen($m['ten']) < 2) throw new DomainException('Tên phần mềm cần ít nhất 2 ký tự.');
    if ($m['cau'] === '') throw new DomainException('Cần một câu giới thiệu.');
    $he = array_values(array_intersect(['windows', 'darwin', 'linux', 'android'], is_array($post['he'] ?? null) ? array_filter($post['he'], 'is_string') : []));
    if (!$he) throw new DomainException('Chọn ít nhất một hệ điều hành.');
    $m['he'] = $he;
    $m['kho'] = $lay('kho', 100); if ($m['kho'] !== '' && !preg_match('/^[A-Za-z0-9._-]{1,100}$/', $m['kho'])) throw new DomainException('Tên kho GitHub chỉ gồm chữ, số, dấu chấm và gạch. Ví dụ: ThachLinkPro.');
    $bieu = []; foreach ($cu['diem'] ?? [] as $x) $bieu[$x[1]] = $x[0];
    $diem = []; foreach (array_slice(array_values(array_filter(array_map('trim', explode("\n", $lay('diem', 6000))))), 0, 12) as $dong) { [$t, $c] = array_pad(array_map('trim', explode(':', $dong, 2)), 2, ''); $diem[] = [$bieu[$t] ?? 'circle-check', mb_substr($t, 0, 80), mb_substr($c, 0, 300)]; }
    $luu = []; foreach (array_slice(array_values(array_filter(array_map('trim', explode("\n", $lay('luu_y', 4000))))), 0, 12) as $dong) $luu[] = mb_substr($dong, 0, 300);
    $m['diem'] = $diem; $m['luu_y'] = $luu;
    if ($them) return $m;
    // giữ nguyên thì không lưu, kể cả các câu chỉ hiện theo phiên bản
    if (array_map(static function ($x) { return $x[1] . ': ' . $x[2]; }, $diem) === pm_dong_diem($cu, $r)) { if ($goc === null || $cu['diem'] !== $goc['diem']) $m['diem'] = $cu['diem']; else unset($m['diem']); }
    if ($luu === pm_dong_luu_y($cu, $r)) { if ($goc === null || $cu['luu_y'] !== $goc['luu_y']) $m['luu_y'] = $cu['luu_y']; else unset($m['luu_y']); }
    if ($goc !== null) foreach (['ten', 'cau', 'mo_ta', 'giay_phep', 'he'] as $k) if ($m[$k] === $goc[$k]) unset($m[$k]);
    if ($m['kho'] === '' || $m['kho'] === (PM_KHO[$id] ?? '')) unset($m['kho']);
    return $m;
}

/** Nhận một ảnh tải lên rồi vẽ lại bằng GD. Vẽ lại để chỉ giữ điểm ảnh, bỏ mọi thứ khác nằm trong tệp. */
function pm_luu_anh(array $f, string $ten, int $toi_da, bool $vuong = false): string {
    if (!function_exists('imagecreatefromstring')) throw new DomainException('Hosting chưa bật thư viện ảnh GD.');
    if (($f['error'] ?? 4) !== UPLOAD_ERR_OK || !is_uploaded_file((string)($f['tmp_name'] ?? ''))) throw new DomainException('Ảnh chưa tải lên trọn vẹn. Chọn ảnh dưới 5 MB.');
    $i = $f['size'] <= 5 * 1048576 ? @getimagesize($f['tmp_name']) : false;
    if (!$i || !in_array($i[2], [IMAGETYPE_PNG, IMAGETYPE_JPEG, IMAGETYPE_WEBP], true) || $i[0] < 1 || $i[1] < 1 || $i[0] * $i[1] > 12000000) throw new DomainException('Ảnh phải là PNG, JPG hoặc WebP, dưới 5 MB và dưới 12 triệu điểm ảnh.');
    if ($vuong && ($i[0] !== $i[1] || $i[0] < 96)) throw new DomainException('Biểu tượng phải là ảnh vuông, mỗi cạnh từ 96 điểm ảnh.');
    $g = @imagecreatefromstring((string)file_get_contents($f['tmp_name'])); if (!$g) throw new DomainException('Ảnh bị hỏng, không đọc được.');
    $tl = min(1, $toi_da / max($i[0], $i[1])); $w = max(1, (int)round($i[0] * $tl)); $h = max(1, (int)round($i[1] * $tl));
    $m = imagecreatetruecolor($w, $h); imagealphablending($m, false); imagesavealpha($m, true); imagecopyresampled($m, $g, 0, 0, 0, 0, $w, $h, $i[0], $i[1]);
    if (substr($ten, -5) === '.webp' && !function_exists('imagewebp')) $ten = substr($ten, 0, -5) . '.png';
    $p = dirname(__DIR__) . '/phan-mem/anh/' . $ten; $tam = $p . '.tmp';
    $ok = substr($ten, -4) === '.png' ? @imagepng($m, $tam, 9) : @imagewebp($m, $tam, 86);
    if (!$ok || !@rename($tam, $p)) { @unlink($tam); throw new RuntimeException('Không ghi được phan-mem/anh. Kiểm tra quyền ghi của thư mục.'); }
    return $ten;
}
function pm_cong_khai(): bool { return !empty(pm_doc('danh-muc')['cong_khai']); }

/** Các bản của một phần mềm, mới nhất trước. Mặc định chỉ lấy bản đang phát hành. */
function pm_ban(string $app, bool $tat_ca = false): array {
    $l = pm_doc('danh-muc')['ban'][$app] ?? [];
    if (!$tat_ca) $l = array_filter($l, static function ($r) { return ($r['trang_thai'] ?? '') === 'phat-hanh'; });
    // Tệp bổ sung cho đúng bản beta.2 đang phát hành. Không sửa lịch sử hay dữ liệu lưu.
    if (!$tat_ca && ($app === 'thachlink' || $app === 'thachmedia')) {
        $vkvExtra = [
            'thachlink' => [
                ['os' => 'linux', 'arch' => 'arm64', 'kind' => 'tar', 'name' => 'ThachLinkPro-1.0.0-beta.2-Linux-arm64.tar.gz', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/ThachLinkPro-1.0.0-beta.2-Linux-arm64.tar.gz', 'size' => 8020075, 'sha256' => '6e6a4066d62162cd5e83fe860f98c5ed002fa9df12c83110b87da9b00271e052'],
                ['os' => 'linux', 'arch' => 'amd64', 'kind' => 'tar', 'name' => 'ThachLinkPro-1.0.0-beta.2-Linux-x64.tar.gz', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/ThachLinkPro-1.0.0-beta.2-Linux-x64.tar.gz', 'size' => 8634522, 'sha256' => '4dd3eed395e5b7b73c55e7091beb6304b6fa2198d2e2a7a168f061cab58ac8bb'],
                ['os' => 'linux', 'arch' => 'amd64', 'kind' => 'deb', 'name' => 'thachlink-pro_1.0.0~beta.2_amd64.deb', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/thachlink-pro_1.0.0~beta.2_amd64.deb', 'size' => 7541948, 'sha256' => '0df8773de53f2d251d24bd2bb1d4b6aa08f49a9f9fda5ecce25024c0a17f0514'],
                ['os' => 'linux', 'arch' => 'arm64', 'kind' => 'deb', 'name' => 'thachlink-pro_1.0.0~beta.2_arm64.deb', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/thachlink-pro_1.0.0~beta.2_arm64.deb', 'size' => 6447900, 'sha256' => 'b8e2ef031af994ac8910f3030ff8703586badc2312551f51538970921bd30be3'],
            ],
            'thachmedia' => [
                ['os' => 'linux', 'arch' => 'arm64', 'kind' => 'tar', 'name' => 'ThachMediaPro-1.0.0-beta.2-Linux-arm64.tar.gz', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/ThachMediaPro-1.0.0-beta.2-Linux-arm64.tar.gz', 'size' => 6241869, 'sha256' => 'a198a56b0cb3a601e232476e8501b6d446df3d678f98aac5f264fb9a5197f259'],
                ['os' => 'linux', 'arch' => 'amd64', 'kind' => 'tar', 'name' => 'ThachMediaPro-1.0.0-beta.2-Linux-x64.tar.gz', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/ThachMediaPro-1.0.0-beta.2-Linux-x64.tar.gz', 'size' => 6666491, 'sha256' => '25a928ace440747837a81d029af3b6c88255e363a196628ce4e61cb252e73df3'],
                ['os' => 'linux', 'arch' => 'amd64', 'kind' => 'deb', 'name' => 'thachmedia-pro_1.0.0~beta.2_amd64.deb', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/thachmedia-pro_1.0.0~beta.2_amd64.deb', 'size' => 5521288, 'sha256' => 'e6fc83d4630881bade35a9c287314680458711ba92def6d7cf6624cc3afed458'],
                ['os' => 'linux', 'arch' => 'arm64', 'kind' => 'deb', 'name' => 'thachmedia-pro_1.0.0~beta.2_arm64.deb', 'url' => 'https://raw.githubusercontent.com/tangngocthach-cyber/ViettelKhuVuc/0dd20c161b5bf05d368c5f22b4f13573916d41d3/phan-mem/tep/thachmedia-pro_1.0.0~beta.2_arm64.deb', 'size' => 5021672, 'sha256' => '5ad50fcf01dfa8051f879637fd1b4c6e7959ffb47bd9022ba4c175ef25c1c51f'],
            ],
        ];
        foreach ($l as $vkvIdx => $vkvRelease) {
            if (($vkvRelease['version'] ?? '') !== '1.0.0-beta.2' || ($vkvRelease['channel'] ?? '') !== 'thu-nghiem') continue;
            $vkvNames = array_column($vkvRelease['files'], 'name');
            foreach ($vkvExtra[$app] as $vkvAsset) {
                if (in_array($vkvAsset['name'], $vkvNames, true) || !pm_noi_tai_dung($vkvAsset['url'])) continue;
                $l[$vkvIdx]['files'][] = $vkvAsset;
            }
        }
    }
    usort($l, static function ($a, $b) { return pm_so($b['version'], $a['version']); });
    return array_values($l);
}
/** Bản nên tải: ổn định mới nhất, chưa có thì lấy thử nghiệm mới nhất. */
function pm_hien_hanh(string $app): ?array {
    $l = pm_ban($app);
    foreach ($l as $r) if ($r['channel'] === 'on-dinh') return $r;
    return $l[0] ?? null;
}
/** Câu giới thiệu có kèm điều kiện: 'android' (bản này có bộ cài cho hệ đó), '>=1.0.0-beta.3' hoặc '<1.0.0-beta.3'. Chưa phát hành bản nào thì hiện như bản mới nhất. */
function pm_hop(?string $dk, ?array $r): bool {
    if ($dk === null || $dk === '') return true;
    if (!$r) return $dk[0] !== '<';
    if ($dk[0] === '<') return pm_so($r['version'], substr($dk, 1)) < 0;
    if (strncmp($dk, '>=', 2) === 0) return pm_so($r['version'], substr($dk, 2)) >= 0;
    return in_array($dk, array_column($r['files'], 'os'), true);
}
function pm_tep_chinh(array $r, string $he, string $chip = ''): ?array {
    foreach (PM_UU_TIEN[$he] ?? [] as $loai) {
        $ds = array_values(array_filter($r['files'], static function ($f) use ($he, $loai) { return $f['os'] === $he && $f['kind'] === $loai; }));
        foreach ([$chip, 'universal', 'amd64', 'arm64'] as $c) foreach ($ds as $f) if ($c !== '' && $f['arch'] === $c) return $f;
    }
    return null;
}
function pm_loai(array $f): string { return $f['kind'] === 'tar' && substr($f['name'], -3) === '.xz' ? 'TAR.XZ' : PM_LOAI[$f['kind']]; }
function pm_co(int $n): string { return $n >= 1048576 ? number_format($n / 1048576, 1, ',', '.') . ' MB' : number_format($n / 1024, 0, ',', '.') . ' KB'; }
function pm_link_tai(string $app, string $ver, string $ten): string { return '/phan-mem/tai.php?' . http_build_query(['pm' => $app, 'v' => $ver, 'tep' => $ten]); }

/** Ghi lại tệp JSON công khai cho phần mềm tự hỏi bản mới. Chưa công khai thì danh sách trống. */
function pm_xuat_api(): void {
    if (!is_dir(PM_API) && !@mkdir(PM_API, 0755, true) && !is_dir(PM_API)) throw new RuntimeException('Không tạo được thư mục phan-mem/api.');
    $mo = pm_cong_khai() && pm_quy_tac(pm_du_lieu_quyen() ?? [],'pm')['nhom']==='tat-ca';
    foreach (pm_noi_dung() as $app => $a) {
        $ds = array_map(static function ($r) { return ['version' => $r['version'], 'channel' => $r['channel'], 'date' => $r['date'], 'required' => !empty($r['bat_buoc']), 'notes' => $r['notes'], 'files' => $r['files']]; }, $mo && ($a['xem'] ?? 'moi-nguoi') === 'moi-nguoi' ? pm_ban($app) : []);
        $s = json_encode(['app' => $app, 'releases' => $ds], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR); $p = PM_API . '/' . $app . '.json'; $t = $p . '.tmp';
        if (@file_put_contents($t, $s, LOCK_EX) !== strlen($s) || !@rename($t, $p)) { @unlink($t); throw new RuntimeException('Không ghi được phan-mem/api. Kiểm tra quyền ghi của thư mục.'); }
    }
}

// ---- lượt tải, không lưu thông tin người tải
function pm_dem_tai(string $app, string $ver, string $ten): void {
    pm_sua('luot-tai', static function (array $d) use ($app, $ver, $ten) {
        $d['tep'][$app][$ver][$ten] = ($d['tep'][$app][$ver][$ten] ?? 0) + 1;
        $n = pm_ngay('Y-m-d'); $d['ngay'][$app][$n] = ($d['ngay'][$app][$n] ?? 0) + 1;
        if (count($d['ngay'][$app]) > 400) { ksort($d['ngay'][$app]); $d['ngay'][$app] = array_slice($d['ngay'][$app], -400, null, true); }
        return $d;
    }, false);
}
function pm_tong_tai(string $app, ?string $ver = null): int {
    $t = pm_doc('luot-tai')['tep'][$app] ?? []; $n = 0;
    foreach ($t as $v => $l) if ($ver === null || $v === $ver) $n += array_sum($l);
    return $n;
}

function pm_ghi_nhat_ky(string $viec): void {
    $ai = (string)($_SESSION['admin_name'] ?? $_SESSION['admin_username'] ?? ('#' . (int)($_SESSION['admin_id'] ?? 0)));
    pm_sua('nhat-ky', static function (array $d) use ($viec, $ai) { array_unshift($d, ['luc' => time(), 'ai' => $ai, 'viec' => $viec]); return array_slice($d, 0, 300); }, false);
    if (function_exists('log_action')) { try { log_action('Trung tâm phần mềm: ' . $viec, 'phan_mem', 0); } catch (\Throwable $e) { /* nhật ký chung lỗi không làm hỏng thao tác */ } }
}

/** Quyền web. Từng phần mềm vẫn áp dụng giới hạn riêng. */
function pm_dang_nhung(): bool {
    return ($_GET['app'] ?? null) === '1' || ($_SESSION['platform'] ?? '') === 'app';
}
function pm_du_lieu_quyen(): ?array {
    $raw = @file_get_contents(pm_tep('danh-muc'));
    if ($raw === false || !str_starts_with($raw, PM_CHAN)) return null;
    $d = json_decode(substr($raw, strlen(PM_CHAN)), true);
    return is_array($d) && array_key_exists('cong_khai', $d) ? $d : null;
}
function pm_quy_tac(array $d, string $ma): array {
    if (!in_array($ma, ['pm','sd'], true)) throw new DomainException('Module không hợp lệ.');
    $q = $d['quyen_web'] ?? [];
    if (!is_array($q) || (array_key_exists($ma,$q) && !is_array($q[$ma]))) throw new DomainException('Không đọc được quyền.');
    $a = ($q[$ma] ?? []) + ['bat'=>true, 'nhom'=>'tat-ca', 'ds'=>[]];
    if ($ma === 'pm') $a['bat'] = !empty($d['cong_khai']);
    if (!is_bool($a['bat']) || !in_array($a['nhom'], ['tat-ca','thanh-vien','da-cap'],true) || !is_array($a['ds'])) throw new DomainException('Cấu hình quyền chưa hợp lệ.');
    return $a;
}
function pm_dinh_danh(array $r): string {
    return hash('sha256',serialize([(int)$r['id'],(string)$r['created_at'],(string)$r['email']]));
}
function pm_thanh_vien(int $id): ?array {
    global $pdo;
    if ($id < 1) return null;
    $st=$pdo->prepare('SELECT id,name,email,created_at,status FROM customers WHERE id=? AND status=1 LIMIT 1');
    $st->execute([$id]);
    return $st->fetch(PDO::FETCH_ASSOC) ?: null;
}
function pm_cho_phep(array $q, ?array $tv): bool {
    if (!$q['bat']) return false;
    if ($q['nhom']==='tat-ca') return true;
    if (!$tv || (int)$tv['status']!==1) return false;
    return $q['nhom']==='thanh-vien' || ($q['nhom']==='da-cap' && ($q['ds'][(int)$tv['id']]??'') === pm_dinh_danh($tv));
}
function pm_quan_tri_vien(bool $super=false): bool {
    global $pdo;
    if (empty($_SESSION['admin_id']) || (!$super && pm_dang_nhung())) return false;
    try {
        $id=(int)$_SESSION['admin_id'];
        $st=$pdo->prepare('SELECT a.role,s.setting_value AS revoked FROM admin_users a LEFT JOIN settings s ON s.setting_key=? WHERE a.id=?');
        $st->execute(['vkv_admin_revoked_'.$id,$id]);
        $row=$st->fetch(PDO::FETCH_ASSOC);
        if (!$row || ($row['revoked']!==null && (float)$row['revoked']>=(float)($_SESSION['vkv_admin_authenticated_at']??0))) return false;
        $role=$row['role'];
        return $role==='super_admin' || (!$super && $role && function_exists('current_admin_role') && $role===current_admin_role() && function_exists('admin_can_access') && admin_can_access('content'));
    } catch (Throwable $e) { return false; }
}
function pm_web_xem(string $ma): bool {
    if ($ma==='sd' && pm_dang_nhung()) return false;
    try {
        if (pm_quan_tri_vien()) return true;
        $d=pm_du_lieu_quyen();
        if (!$d) return false;
        $q=pm_quy_tac($d,$ma);
        if (!$q['bat'] || $q['nhom']==='tat-ca') return $q['bat'];
        if (!function_exists('is_customer_logged_in') || !is_customer_logged_in()) return false;
        return pm_cho_phep($q, pm_thanh_vien((int)($_SESSION['customer_id']??0)));
    } catch (Throwable $e) { return false; }
}
function pm_chan_web(string $ma): void {
    header('Cache-Control: private, no-store, max-age=0');
    if (pm_web_xem($ma)) return;
    http_response_code(403);
    header('Content-Type: text/html; charset=UTF-8');
    exit('<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Quyền truy cập</title><main style="max-width:32rem;margin:16vh auto;padding:1rem;font:16px/1.6 system-ui"><h1>Chưa thể mở trang</h1><p>Chức năng đang tắt hoặc tài khoản chưa được cấp quyền.</p><a href="/tai-khoan-dang-nhap.php">Đăng nhập</a> · <a href="/">Trang chủ</a></main></html>');
}
