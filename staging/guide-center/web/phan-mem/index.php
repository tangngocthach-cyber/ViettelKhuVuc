<?php
/** Trung tâm phần mềm: danh sách và trang của từng phần mềm. Mở /phan-mem/ hoặc /phan-mem/thachlink/ */
require_once __DIR__ . '/../includes/functions.php';
require_once __DIR__ . '/../includes/phan_mem.php';
$pmDs = pm_noi_dung();
$pmChon = $pmChon ?? (is_string($_GET['pm'] ?? null) ? $_GET['pm'] : '');
$pmQuanTri = !empty($_SESSION['admin_id']);
$pmMo = pm_cong_khai();
$pmCan = $pmMo && !$pmQuanTri && ($pmDs[$pmChon]['xem'] ?? '') === 'dang-nhap' && !pm_duoc_xem($pmDs[$pmChon]); // trang có thật nhưng cần đăng nhập
$pmKhong = $pmCan || (!$pmMo && !$pmQuanTri) || ($pmChon !== '' && (!isset($pmDs[$pmChon]) || !pm_duoc_xem($pmDs[$pmChon])));
$pmDs = array_filter($pmDs, 'pm_duoc_xem');
if ($pmKhong) http_response_code($pmCan ? 403 : 404);
if (!$pmMo || $pmCan || ($pmDs[$pmChon]['xem'] ?? 'moi-nguoi') !== 'moi-nguoi') { header('X-Robots-Tag: noindex, nofollow'); header('Cache-Control: private, no-store'); }
$pmTrongApp = ($_GET['app'] ?? null) === '1' || (!isset($_GET['app']) && function_exists('is_customer_logged_in') && is_customer_logged_in() && ($_SESSION['platform'] ?? '') === 'app');
$pmToi = ($_GET['giao_dien'] ?? '') === 'toi';
$pmDuoi = $pmTrongApp ? '?app=1' . (isset($_GET['giao_dien']) ? '&amp;giao_dien=' . ($pmToi ? 'toi' : 'sang') : '') : '';
// Đoán hệ điều hành ở máy chủ để trang vẫn đúng khi trình duyệt tắt JavaScript.
$pmUA = (string)($_SERVER['HTTP_USER_AGENT'] ?? '');
$pmHe = preg_match('/Android/i', $pmUA) ? 'android' : (preg_match('/iPhone|iPad|iPod/', $pmUA) ? 'ios' : (preg_match('/Windows/i', $pmUA) ? 'windows' : (preg_match('/Macintosh/i', $pmUA) ? 'darwin' : (preg_match('/Linux|X11/i', $pmUA) ? 'linux' : 'windows'))));
$pmA = $pmChon !== '' && !$pmKhong ? $pmDs[$pmChon] : null;
$page_title = ($pmA ? $pmA['ten'] . ' - ' : '') . 'Trung tâm phần mềm - ' . get_setting('site_name');
$meta_description = $pmA ? $pmA['cau'] . '. ' . $pmA['mo_ta'] : 'Phần mềm của Tăng Ngọc Thạch: điều khiển máy tính từ xa, tải và chuyển đổi media, máy ảo Android. Bộ cài kèm mã SHA-256.';
require_once __DIR__ . '/../includes/header.php';
$pmLk = static function (string $id) use ($pmDuoi): string { $d = pm_duong($id); return h($d) . ($pmDuoi === '' || strpos($d, '?') === false ? $pmDuoi : '&amp;' . substr($pmDuoi, 1)); };
// Phần mềm đã có trang tải riêng trên web thì dẫn tới đó, cho tới khi bản phát hành được nạp vào đây.
$pmRieng = static function (array $a): string { $t = $a['trang_rieng'] ?? ''; return $t !== '' && is_file(__DIR__ . '/..' . $t) ? $t : ''; };
$pmV = static function (string $p): string { $f = __DIR__ . '/..' . $p; return $p . '?v=' . (is_file($f) ? filemtime($f) : 1); };
?>
<link rel="stylesheet" href="<?= $pmV('/assets/css/phan-mem.css') ?>">
<script src="<?= $pmV('/assets/js/phan-mem.js') ?>" defer></script>
<?php if ($pmTrongApp): ?><script>document.documentElement.classList.add('pm-app');<?= isset($_GET['giao_dien']) ? "document.documentElement.dataset.theme='" . ($pmToi ? 'dark' : 'light') . "';" : "if(matchMedia('(prefers-color-scheme: dark)').matches)document.documentElement.dataset.theme='dark';" ?></script><?php endif; ?>
<main class="pm" data-he="<?= h($pmHe) ?>">
<?php if ($pmKhong): ?>
  <?php if ($pmCan): ?><section class="pm-trong"><h1>Cần đăng nhập</h1><p>Phần mềm này dành cho người đã đăng nhập web Viettel Khu Vực.</p><a class="pm-nut" href="/tai-khoan-dang-nhap.php">Đăng nhập</a></section>
  <?php else: ?><section class="pm-trong"><h1>Chưa có trang này</h1><p>Phần mềm bạn tìm chưa được phát hành hoặc liên kết đã đổi.</p><a class="pm-nut" href="/">Về trang chủ</a></section><?php endif; ?>
<?php else: ?>
<?php if ($pmMo && $pmA && ($pmA['xem'] ?? '') === 'an'): ?><p class="pm-xem-truoc" role="status"><i class="fa-solid fa-eye-slash" aria-hidden="true"></i> <?= h($pmA['ten']) ?> đang ẩn với khách. Đổi ở <a href="/admin/phan-mem.php?pm=<?= h($pmChon) ?>">Admin, Trung tâm phần mềm</a>.</p><?php endif; ?>
<?php if (!$pmMo): ?><p class="pm-xem-truoc" role="status"><i class="fa-solid fa-eye-slash" aria-hidden="true"></i> Chỉ quản trị viên thấy trang này. Bật công khai ở <a href="/admin/phan-mem.php">Admin, Trung tâm phần mềm</a>.</p><?php endif; ?>
<?php if (!$pmA): // ---- danh sách ?>
  <header class="pm-dau"><h1>Trung tâm phần mềm</h1><p><a class="pm-nut" href="/huong-dan/phan-mem.html">Xem bộ cài đa nền tảng</a> <a class="pm-nut" href="/huong-dan/">Trung tâm Hướng dẫn</a></p><p>Phần mềm của Tăng Ngọc Thạch. Mỗi bộ cài kèm mã SHA-256 để bạn tự đối chiếu.</p></header>
  <?php if (!$pmDs): ?><p class="pm-ghi">Chưa có phần mềm nào được phát hành.</p><?php endif; ?>
  <div class="pm-ke">
  <?php foreach ($pmDs as $id => $a): $r = pm_hien_hanh($id); $rieng = $pmRieng($a); ?>
    <article class="pm-muc pm-<?= h($id) ?>" data-pm="<?= h($id) ?>">
      <img class="pm-icon" src="<?= $pmV("/phan-mem/anh/$id.png") ?>" alt="" width="96" height="96">
      <div class="pm-chu"><h2><a href="<?= $pmLk($id) ?>"><?= h($a['ten']) ?></a><?= ($a['xem'] ?? '') === 'an' ? ' <span class="pm-kenh">Đang ẩn</span>' : '' ?></h2><p class="pm-cau"><?= h($a['cau']) ?></p><p class="pm-mota"><?= h($a['mo_ta']) ?></p>
        <ul class="pm-he" aria-label="Chạy trên"><?php foreach ($a['he'] as $he): if (!pm_hop($he, $r)) continue; ?><li><i class="<?= PM_HE[$he][1] ?>" aria-hidden="true"></i> <?= PM_HE[$he][0] ?></li><?php endforeach; ?></ul></div>
      <div class="pm-lam">
        <?php if ($r): ?><a class="pm-nut" href="<?= $pmLk($id) ?>#tai"><i class="fa-solid fa-download" aria-hidden="true"></i> Tải về</a><small>Bản <?= h($r['version']) ?>, <?= h($r['date']) ?><?= $r['channel'] === 'thu-nghiem' ? '<br>Bản thử nghiệm' : '' ?></small>
        <?php elseif ($rieng): ?><a class="pm-nut" href="<?= h($rieng) ?>"><i class="fa-solid fa-download" aria-hidden="true"></i> Tải về</a><small>Trang tải riêng</small>
        <?php else: ?><a class="pm-nut pm-nhat" href="<?= $pmLk($id) ?>">Xem giới thiệu</a><small>Chưa có bản phát hành</small><?php endif; ?>
      </div>
    </article>
  <?php endforeach; ?>
  </div>
<?php else: // ---- trang của một phần mềm
  $co = []; $id = $pmChon; $ban = pm_ban($id); $r = pm_hien_hanh($id); $moi = $ban[0] ?? null; $thu = $moi && $r && $moi['version'] !== $r['version'] ? $moi : null; $f = $r ? pm_tep_chinh($r, $pmHe) : null; ?>
  <nav class="pm-duong" aria-label="Đường dẫn"><a href="/phan-mem/<?= $pmDuoi ?>">Trung tâm phần mềm</a> <i class="fa-solid fa-chevron-right" aria-hidden="true"></i> <span><?= h($a = $pmA['ten']) ?></span></nav>
  <header class="pm-bia pm-<?= h($id) ?>">
    <img class="pm-icon" src="<?= $pmV("/phan-mem/anh/$id.png") ?>" alt="" width="132" height="132">
    <div><h1><?= h($pmA['ten']) ?></h1><p class="pm-cau"><?= h($pmA['cau']) ?></p><p class="pm-mota"><?= h($pmA['mo_ta']) ?></p>
      <?php if ($r): ?><div class="pm-chinh"><a class="pm-nut pm-to" id="pm-nut-chinh" href="<?= $f ? h(pm_link_tai($id, $r['version'], $f['name'])) : '#tai' ?>" <?= $f ? 'rel="nofollow"' : '' ?>><i class="fa-solid fa-download" aria-hidden="true"></i> <span><?= $f ? 'Tải cho ' . h(PM_HE[$f['os']][0]) : 'Chọn bản tải' ?></span></a>
        <p><b>Bản <?= h($r['version']) ?></b><?= $r['channel'] === 'thu-nghiem' ? ' (thử nghiệm)' : '' ?>, <?= h($r['date']) ?><br><span id="pm-chi-tiet"><?= $f ? h(pm_loai($f) . ', ' . pm_co($f['size'])) : 'Xem các bản bên dưới' ?></span></p></div>
      <?php elseif ($rieng = $pmRieng($pmA)): ?><div class="pm-chinh"><a class="pm-nut pm-to" id="pm-nut-chinh" href="<?= h($rieng) ?>"><i class="fa-solid fa-download" aria-hidden="true"></i> <span>Mở trang tải</span></a></div>
      <?php else: ?><p class="pm-chua">Chưa có bản phát hành.</p><?php endif; ?>
    </div>
    <?php if (!$pmTrongApp && is_file(__DIR__ . "/anh/qr-$id.svg")): ?><figure class="pm-qr"><img src="<?= $pmV("/phan-mem/anh/qr-$id.svg") ?>" alt="Mã QR mở trang <?= h($pmA['ten']) ?>" width="112" height="112"><figcaption>Quét để mở trên điện thoại</figcaption></figure><?php endif; ?>
  </header>
  <?php if ($r): ?>
  <section id="tai" class="pm-khoi"><h2>Tất cả bản tải</h2>
    <?php if ($thu): ?><p class="pm-ghi"><i class="fa-solid fa-flask" aria-hidden="true"></i> Có bản thử nghiệm mới hơn: <b><?= h($thu['version']) ?></b>. Xem ở <a href="#lich-su">Lịch sử phiên bản</a>.</p><?php endif; ?>
    <?php foreach ($r['files'] as $x) $co[$x['os']][] = $x; $dau = array_key_first(array_intersect_key(PM_HE, $co)); foreach (PM_HE as $he => [$ten, $ic]): if (empty($co[$he])) continue; usort($co[$he], static function ($p, $q) use ($he) { $t = array_flip(PM_UU_TIEN[$he]); return [$t[$p['kind']] ?? 9, $p['arch'] === 'arm64'] <=> [$t[$q['kind']] ?? 9, $q['arch'] === 'arm64']; }); ?>
    <details class="pm-he-khoi" data-khoi="<?= $he ?>"<?= $he === $pmHe || (empty($co[$pmHe]) && $he === $dau) ? ' open' : '' ?>><summary><i class="<?= $ic ?>" aria-hidden="true"></i> <?= $ten ?> <small><?= count($co[$he]) ?> tệp</small></summary>
      <ul class="pm-tep"><?php foreach ($co[$he] as $x): ?>
        <li><div><b><?= h(pm_loai($x)) ?></b> <span><?= h(PM_CHIP[$x['arch']]) ?>, <?= pm_co($x['size']) ?></span><button type="button" class="pm-sha" data-chep="<?= h($x['sha256']) ?>" title="<?= h($x['sha256']) ?>"><span>SHA-256 <?= h(substr($x['sha256'], 0, 12)) ?>…</span> <i class="fa-regular fa-copy" aria-hidden="true"></i></button></div>
          <a class="pm-nut pm-nho" rel="nofollow" href="<?= h(pm_link_tai($id, $r['version'], $x['name'])) ?>" data-tai="<?= $he ?>" data-chip="<?= h($x['arch']) ?>" data-loai="<?= h(pm_loai($x)) ?>" data-co="<?= pm_co($x['size']) ?>" data-kind="<?= h($x['kind']) ?>" aria-label="Tải <?= h($x['name']) ?>"><i class="fa-solid fa-download" aria-hidden="true"></i> <span>Tải</span></a></li><?php endforeach; ?></ul>
    </details>
    <?php endforeach; ?>
  </section>
  <?php endif; ?>
  <?php if ($pmA['diem']): ?><section class="pm-khoi"><h2>Làm được gì</h2><ul class="pm-diem"><?php foreach ($pmA['diem'] as $m): [$ic, $t, $c] = $m; if (!pm_hop($m[3] ?? null, $r)) continue; ?><li><i class="fa-solid fa-<?= h($ic) ?>" aria-hidden="true"></i><div><h3><?= h($t) ?></h3><p><?= h($c) ?></p></div></li><?php endforeach; ?></ul></section><?php endif; ?>
  <?php if ($pmA['anh']): ?><section class="pm-khoi"><h2>Ảnh màn hình</h2><div class="pm-anh"><?php foreach ($pmA['anh'] as [$t, $c]): ?><figure><a href="<?= $pmV("/phan-mem/anh/$t") ?>" data-phong><img src="<?= $pmV("/phan-mem/anh/$t") ?>" alt="<?= h($c) ?>" loading="lazy"></a><figcaption><?= h($c) ?></figcaption></figure><?php endforeach; ?></div></section><?php endif; ?>
  <section class="pm-khoi"><h2>Cách cài</h2><div class="pm-cai">
    <?php $cai = ($pmA['cai'] ?? []) + [
        'windows' => ['Windows 10, 11', ['Tải Bộ cài EXE rồi mở tệp. Không cần quyền quản trị.', 'Nếu Windows hiện khung xanh “Windows protected your PC”, bấm <b>More info</b>, rồi <b>Run anyway</b>. Khung này hiện vì bản thử nghiệm chưa ký số. Đối chiếu SHA-256 trước khi bấm nếu bạn nhận tệp từ người khác.', 'Chọn thư mục và biểu tượng, bấm Cài đặt. Cài bản mới đè lên bản cũ vẫn giữ dữ liệu.']],
        'darwin' => ['macOS 12 trở lên', ['Mở tệp DMG, kéo biểu tượng vào Applications.', 'Lần đầu mở: vào System Settings, Privacy &amp; Security, bấm <b>Open Anyway</b> cạnh tên phần mềm. Bản thử nghiệm chưa được Apple công chứng.']],
        'linux' => ['Linux', ['Ubuntu, Debian: <code>sudo apt install ./tên-tệp.deb</code>', 'Bản phân phối khác: dùng AppImage, cấp quyền chạy bằng <code>chmod +x</code> rồi mở.']],
        'android' => ['Android 7 trở lên, chip 64 bit', ['Tải tệp APK, mở từ thông báo tải xong.', 'Android hỏi quyền cài ứng dụng từ nguồn này: bật cho trình duyệt đang dùng, cài xong nên tắt lại.', 'Đang có bản thử nghiệm cũ mà Android báo không cài được thì gỡ bản cũ rồi cài lại.']],
    ]; foreach ($pmA['he'] as $he): if ($co && empty($co[$he])) continue; [$t, $buoc] = $cai[$he]; ?><details data-cai="<?= $he ?>"<?= $he === (in_array($pmHe, $pmA['he'], true) ? $pmHe : 'windows') ? ' open' : '' ?>><summary><i class="<?= PM_HE[$he][1] ?>" aria-hidden="true"></i> <?= $t ?></summary><ol><?php foreach ($buoc as $x): ?><li><?= $x ?></li><?php endforeach; ?></ol></details>
    <?php endforeach; ?>
    <details><summary><i class="fa-solid fa-fingerprint" aria-hidden="true"></i> Đối chiếu SHA-256</summary><ol><li>Windows, mở PowerShell: <code>Get-FileHash .\tên-tệp.exe</code></li><li>macOS, Linux, mở Terminal: <code>shasum -a 256 tên-tệp</code></li><li>Dãy ký tự phải giống hệt mã trên trang này. Khác dù một ký tự thì xóa tệp và tải lại.</li></ol></details>
  </div></section>
  <?php if ($pmA['luu_y'] || $pmA['giay_phep'] !== ''): ?><section class="pm-khoi"><h2>Nên biết trước khi dùng</h2><ul class="pm-luu-y"><?php foreach ($pmA['luu_y'] as $c): if (is_array($c)) { if (!pm_hop($c[1], $r)) continue; $c = $c[0]; } ?><li><?= h($c) ?></li><?php endforeach; ?><?php if ($pmA['giay_phep'] !== ''): ?><li><?= h($pmA['giay_phep']) ?></li><?php endif; ?></ul></section><?php endif; ?>
  <?php if ($ban): ?><section id="lich-su" class="pm-khoi"><h2>Lịch sử phiên bản</h2><?php foreach ($ban as $i => $x): ?>
    <details class="pm-ban"<?= $i === 0 ? ' open' : '' ?>><summary><b><?= h($x['version']) ?></b> <span class="pm-kenh pm-<?= h($x['channel']) ?>"><?= PM_KENH[$x['channel']] ?></span> <small><?= h($x['date']) ?></small></summary><ul><?php foreach ($x['notes'] as $n): ?><li><?= h($n) ?></li><?php endforeach; ?></ul>
      <?php if (!$r || $x['version'] !== $r['version']): ?><ul class="pm-cu"><?php foreach (PM_HE as $he => [$t]): $l = array_filter($x['files'], static function ($y) use ($he) { return $y['os'] === $he; }); if (!$l) continue; ?><li><b><?= $t ?></b><?php foreach ($l as $y): ?><a rel="nofollow" href="<?= h(pm_link_tai($id, $x['version'], $y['name'])) ?>"><?= h(explode(',', explode(' cho ', pm_loai($y))[0])[0] . ($y['arch'] === 'universal' ? '' : ' ' . (['amd64' => '64-bit', 'arm64' => 'ARM64'][$y['arch']]))) ?></a><?php endforeach; ?></li><?php endforeach; ?></ul><?php endif; ?></details><?php endforeach; ?></section><?php endif; ?>
  <section id="bao-loi" class="pm-khoi pm-bao"><h2>Báo lỗi, góp ý</h2>
    <form method="post" action="/phan-mem/bao-loi.php" id="pm-bao">
      <?= csrf_field() ?><input type="hidden" name="pm" value="<?= h($id) ?>"><input type="hidden" name="luc" value="<?= time() ?>"><p class="pm-bay" aria-hidden="true"><label>Để trống ô này <input name="trang_web" tabindex="-1" autocomplete="off"></label></p>
      <label>Bạn gặp chuyện gì? <textarea name="mo_ta" rows="5" minlength="10" maxlength="3000" required placeholder="Đang làm gì, thấy gì, mong đợi gì"></textarea></label>
      <div class="pm-2"><label>Phiên bản <select name="phien_ban"><?php foreach ($ban as $x): ?><option><?= h($x['version']) ?></option><?php endforeach; ?><option value="">Không rõ</option></select></label>
        <label>Máy đang dùng <select name="he"><?php foreach (['windows' => 'Windows', 'darwin' => 'macOS', 'linux' => 'Linux', 'android' => 'Android', 'ios' => 'iPhone, iPad', 'khac' => 'Khác'] as $k => $t): ?><option value="<?= $k ?>"<?= $k === $pmHe ? ' selected' : '' ?>><?= $t ?></option><?php endforeach; ?></select></label></div>
      <label>Cách liên hệ lại, không bắt buộc <input name="lien_he" maxlength="120" autocomplete="off" placeholder="Số điện thoại hoặc email"></label>
      <button class="pm-nut" type="submit"><i class="fa-solid fa-paper-plane" aria-hidden="true"></i> Gửi báo lỗi</button><p id="pm-bao-kq" role="status"><?= isset($_GET['da-gui']) ? 'Đã nhận. Cảm ơn bạn.' : '' ?></p>
    </form></section>
<?php endif; endif; ?>
</main>
<?php require_once __DIR__ . '/../includes/footer.php'; ?>
