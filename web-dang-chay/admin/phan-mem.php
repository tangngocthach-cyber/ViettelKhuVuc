<?php
/** Admin: Trung tâm phần mềm. Quản lý phiên bản, kênh phát hành, khôi phục bản cũ, lượt tải và báo lỗi. Không dùng cơ sở dữ liệu. */
require_once __DIR__ . '/includes/auth.php';
require_login();
if (!admin_can_access('content')) { http_response_code(403); exit('Không đủ quyền.'); }
require_once __DIR__ . '/../includes/phan_mem.php';
$laSuper = current_admin_role() === 'super_admin';
$pmDs = pm_noi_dung(); $trang = '/admin/phan-mem.php';
header('Cache-Control: private, no-store');

$pmTabs=['tai'=>'Liên kết tải','sach'=>'Hướng dẫn','quyen'=>'Bật/tắt và phân quyền'];
$pmMode=is_string($_GET['muc']??null) && isset($pmTabs[$_GET['muc']]) ? $_GET['muc'] : (!isset($_GET['muc']) && !isset($_GET['pm']) && empty($_SESSION['pm_tin'])?'tai':'');
$pmNhom=['tat-ca'=>'Mọi người','thanh-vien'=>'Tài khoản đã đăng nhập','da-cap'=>'Chỉ tài khoản được cấp quyền'];
$pmModules=['pm'=>'Trung tâm phần mềm','sd'=>'Sơ đồ trang web'];
$pmPhanQuyen=($pmMode==='quyen' || ($_POST['viec']??'')==='quyen-web');
$pmLoc=is_string($_GET['tim']??null)?trim(mb_substr($_GET['tim'],0,70)):'';
$pmPage=max(1,min(10000,(int)($_GET['trang']??1)));
$pmOnly=is_string($_GET['loc']??null) && isset($pmModules[$_GET['loc']]) ? $_GET['loc'] : '';
function pm_rev_web(array $d): string {
    return hash('sha256',serialize([$d['cong_khai']??null,$d['quyen_web']??[]]));
}
function pm_xu_ly_web(array $d,array $data,?array $tv): array {
    if (!is_string($data['rev']??null) || !hash_equals(pm_rev_web($d),$data['rev'])) throw new DomainException('Quyền vừa thay đổi. Kiểm tra lại trước khi lưu.');
    $ma = $data['ma']??'';
    if (!in_array($ma,['pm','sd'],true)) throw new DomainException('Sai module.');
    $q=pm_quy_tac($d,$ma);
    $act=$data['tacvu']??'';
    if ($act==='luu') {
        if (!in_array($data['nhom']??null,['tat-ca','thanh-vien','da-cap'],true) || !in_array($data['bat']??null,['0','1'],true)) throw new DomainException('Kiểm tra lại trạng thái và phạm vi.');
        $q['bat']=$data['bat']==='1';
        $q['nhom']=$data['nhom'];
        if ($ma==='pm') $d['cong_khai']=$q['bat'];
    } elseif (in_array($act,['cap','thu'],true)) {
        $id=filter_var($data['uid']??null,FILTER_VALIDATE_INT);
        if (!$id || $id<1) throw new DomainException('Thiếu tài khoản.');
        if ($act==='cap') {
            if (!$tv || (int)$tv['id']!==$id || (int)$tv['status']!==1 || ($data['dau']??null)!==pm_dinh_danh($tv)) throw new DomainException('Tài khoản đã thay đổi hoặc bị khóa. Tìm lại trước khi cấp quyền.');
            $q['ds'][$id]=pm_dinh_danh($tv);
        } else unset($q['ds'][$id]);
    } else throw new DomainException('Thao tác không hợp lệ.');
    $d['quyen_web'][$ma]=$q;
    return $d;
}
if ($pmPhanQuyen) {
    require_once __DIR__.'/includes/bao_mat_admin.php';
    vh_bm_kiem_phien(true);
    if (!$laSuper || !pm_quan_tri_vien(true)) { http_response_code(403); exit('Chỉ quản trị viên toàn quyền được thay đổi quyền web.'); }
    header('Referrer-Policy: same-origin');
}
if (($_SERVER['REQUEST_METHOD']??'GET')==='POST' && ($_POST['viec']??'')==='quyen-web') {
    if (!is_string($_POST['csrf_token']??null) || !verify_csrf()) { http_response_code(403); exit('Phiên làm việc đã hết hạn.'); }
    try {
        $pmAct=$_POST['tacvu']??'';
        $pmTV=$pmAct==='cap'?pm_thanh_vien((int)($_POST['uid']??0)):null;
        pm_sua('danh-muc',static function(array $d) use ($pmTV) {
            if (!$d || $d!==pm_du_lieu_quyen()) throw new DomainException('Không xác nhận được danh mục gốc. Đã dừng ghi.');
            return pm_xu_ly_web($d,$_POST,$pmTV);
        });
        $pmMsg=['luu'=>'Đã lưu cấu hình','cap'=>'Đã thêm vào danh sách được cấp quyền','thu'=>'Đã bỏ khỏi danh sách được cấp quyền'][$pmAct].' · '.$pmModules[$_POST['ma']];
        pm_ghi_nhat_ky($pmMsg.($pmAct==='luu' ? ' · '.$_POST['bat'].' · '.$pmNhom[$_POST['nhom']] : ' · #'.(int)$_POST['uid']));
        if ($_POST['ma']==='pm' && $pmAct==='luu') pm_xuat_api();
        $pmTin=['tot',$pmMsg];
    } catch (DomainException $e) { $pmTin=['hong',$e->getMessage()]; }
      catch (Throwable $e) { $pmTin=['hong','Không xác nhận được toàn bộ thay đổi. Kiểm tra lại cấu hình và danh sách bản phát hành.']; }
    $_SESSION['pm_tin']=$pmTin;
    header('Location: '.$trang.'?'.http_build_query(['muc'=>'quyen','tim'=>$pmLoc,'trang'=>$pmPage,'loc'=>$pmOnly]).($pmAct==='luu'?'':'#tai-khoan'),true,303);exit;
}

/** Lấy danh mục từ bản phát hành công khai trên GitHub. Kho riêng tư thì tải danh-muc.json về máy rồi nạp bằng tay. */
$tuGitHub = static function (string $app) use ($pmDs): array {
    if (!function_exists('curl_init')) throw new DomainException('Hosting chưa bật cURL. Hãy nạp danh-muc.json bằng tay.');
    $kho = pm_kho($app, $pmDs[$app]); if ($kho === '') throw new DomainException('Phần mềm này chưa ghi tên kho GitHub. Điền ở mục Sửa giới thiệu.');
    $url = 'https://github.com/' . PM_CHU_KHO . '/' . $kho . '/releases/latest/download/danh-muc.json';
    for ($i = 0; $i < 5; $i++) {
        $u = parse_url($url);
        if (($u['scheme'] ?? '') !== 'https' || !in_array($u['host'] ?? '', ['github.com', 'release-assets.githubusercontent.com', 'objects.githubusercontent.com'], true)) throw new DomainException('GitHub chuyển tới địa chỉ lạ, đã dừng.');
        $c = curl_init($url); $s = '';
        curl_setopt_array($c, [CURLOPT_FOLLOWLOCATION => false, CURLOPT_CONNECTTIMEOUT => 10, CURLOPT_TIMEOUT => 25, CURLOPT_USERAGENT => 'TrungTamPhanMem', CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
            CURLOPT_WRITEFUNCTION => static function ($c, $k) use (&$s) { $s .= $k; return strlen($s) > 2097152 ? 0 : strlen($k); }]);
        curl_exec($c); $ma = (int)curl_getinfo($c, CURLINFO_RESPONSE_CODE); $toi = (string)curl_getinfo($c, CURLINFO_REDIRECT_URL); curl_close($c);
        if ($ma === 200) { $d = json_decode($s, true); if (!is_array($d)) throw new DomainException('Tệp danh-muc.json trên GitHub không đọc được.'); return $d; }
        if (!in_array($ma, [301, 302, 303, 307, 308], true) || $toi === '') throw new DomainException($ma === 404 ? 'Kho chưa có bản phát hành công khai, hoặc kho đang riêng tư. Tải danh-muc.json về máy rồi nạp bằng tay.' : "GitHub trả lời mã $ma. Thử lại sau.");
        $url = $toi;
    }
    throw new DomainException('GitHub chuyển hướng quá nhiều lần.');
};

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST') {
    if (!is_string($_POST['csrf_token'] ?? null) || !verify_csrf()) { http_response_code(403); exit('Phiên làm việc đã hết hạn. Vui lòng tải lại trang.'); }
    $viec = is_string($_POST['viec'] ?? null) ? $_POST['viec'] : ''; $app = is_string($_POST['pm'] ?? null) && isset($pmDs[$_POST['pm']]) ? $_POST['pm'] : ''; $v = is_string($_POST['v'] ?? null) ? $_POST['v'] : ''; $tin = ['tot', ''];
    try {
        if (!$laSuper && $viec !== 'bao-loi') throw new DomainException('Chỉ tài khoản toàn quyền được thay đổi phiên bản.');
        $sua = static function (callable $f) use ($app, $v): void { // sửa đúng một bản, báo lỗi nếu bản đó vừa bị người khác xóa
            $thay = false;
            pm_sua('danh-muc', static function (array $d) use ($app, $v, $f, &$thay) {
                foreach ($d['ban'][$app] ?? [] as $i => $r) if ($r['version'] === $v) { $r = $f($r); $thay = true; if ($r === null) { unset($d['ban'][$app][$i]); $d['ban'][$app] = array_values($d['ban'][$app]); } else $d['ban'][$app][$i] = $r; break; }
                return $thay ? $d : null;
            });
            if (!$thay) throw new DomainException('Bản này không còn trong danh sách. Tải lại trang.');
        };
        $ten = $app !== '' ? $pmDs[$app]['ten'] : '';
        if ($viec === 'nap' && $app !== '') {
            if (($_POST['nguon'] ?? '') === 'github') $d = $tuGitHub($app);
            elseif (($_POST['nguon'] ?? '') === 'van-ban') {
                $raw = $_POST['danh_muc'] ?? '';
                if (!is_string($raw) || strlen($raw) > 2097152 || trim($raw) === '') throw new DomainException('Dán danh mục JSON hợp lệ, tối đa 2 MB.');
                $d = json_decode(trim($raw), true);
                if (!is_array($d)) throw new DomainException('Nội dung chưa đúng định dạng JSON. Kiểm tra lại danh mục.');
            }
            else {
                $f = $_FILES['tep'] ?? null;
                if (!is_array($f) || is_array($f['error'] ?? null) || ($f['error'] ?? 4) !== UPLOAD_ERR_OK || !is_uploaded_file($f['tmp_name']) || $f['size'] > 2097152) throw new DomainException('Chọn tệp danh-muc.json (tối đa 2 MB) nằm cạnh các bộ cài.');
                $d = json_decode((string)file_get_contents($f['tmp_name']), true);
            }
            $moi = pm_kiem_danh_muc($d, $app); $them = $bo = 0;
            pm_sua('danh-muc', static function (array $d) use ($moi, $app, &$them, &$bo) {
                foreach ($moi as $r) {
                    foreach ($d['ban'][$app] ?? [] as $i => $cu) if ($cu['version'] === $r['version']) {
                        if ($cu['trang_thai'] !== 'nhap') { $bo++; continue 2; } // bản đã phát hành thì không cho thay tệp bên trong
                        $d['ban'][$app][$i] = ['trang_thai' => 'nhap', 'nap_luc' => time()] + $r; $them++; continue 2;
                    }
                    $d['ban'][$app][] = ['trang_thai' => 'nhap', 'nap_luc' => time()] + $r; $them++;
                }
                return $them ? $d : null;
            });
            if ($them) pm_ghi_nhat_ky("Nạp $them bản của $ten: " . implode(', ', array_column($moi, 'version')));
            $tin[1] = $them ? "Đã nạp $them bản ở trạng thái Nháp. Kiểm tra rồi bấm Phát hành." : 'Không có bản mới.'; if ($bo) $tin[1] .= " Bỏ qua $bo bản đã từng phát hành: muốn đổi tệp thì tăng số phiên bản.";
        } elseif ($viec === 'phat-hanh' && $app !== '') {
            $sua(static function ($r) {
                foreach ($r['files'] as $item) {
                    $url = $item['url'];
                    if (strtolower((string)parse_url($url, PHP_URL_HOST)) !== 'viettelkhuvuc.com' || strpos((string)parse_url($url, PHP_URL_PATH), '/phan-mem/tep/') !== 0) continue;
                    $local = __DIR__ . '/../phan-mem/tep/' . basename($item['name']);
                    if (!is_file($local) || is_link($local) || !is_readable($local) || filesize($local) !== $item['size'] || !hash_equals($item['sha256'], (string)hash_file('sha256', $local))) {
                        throw new DomainException('Chưa thể phát hành. Thiếu tệp hoặc sai dung lượng, SHA-256 của ' . $item['name']);
                    }
                }
                return ['trang_thai' => 'phat-hanh', 'phat_hanh_luc' => time()] + $r; }); pm_xuat_api(); pm_ghi_nhat_ky("Phát hành $ten $v"); $tin[1] = "$ten $v đã phát hành.";
        } elseif ($viec === 'thu-hoi' && $app !== '') {
            $sua(static function ($r) { return ['trang_thai' => 'thu-hoi'] + $r; }); pm_xuat_api(); $r = pm_hien_hanh($app); pm_ghi_nhat_ky("Thu hồi $ten $v"); $tin[1] = "Đã thu hồi $ten $v. " . ($r ? "Trang tải và phần mềm quay về bản {$r['version']}." : 'Hiện không còn bản nào để tải.');
        } elseif ($viec === 'kenh' && $app !== '' && isset(PM_KENH[$_POST['kenh'] ?? ''])) {
            $k = $_POST['kenh']; $sua(static function ($r) use ($k) { return ['channel' => $k] + $r; }); pm_xuat_api(); pm_ghi_nhat_ky("Chuyển $ten $v sang kênh " . PM_KENH[$k]); $tin[1] = "$ten $v đã sang kênh " . PM_KENH[$k] . '.';
        } elseif ($viec === 'bat-buoc' && $app !== '') {
            $bat = ($_POST['bat'] ?? '') === '1'; $sua(static function ($r) use ($bat) { if ($bat) $r['bat_buoc'] = true; else unset($r['bat_buoc']); return $r; }); pm_xuat_api(); pm_ghi_nhat_ky(($bat ? 'Đặt bắt buộc cập nhật ' : 'Bỏ bắt buộc cập nhật ') . "$ten $v");
            $tin[1] = $bat ? "$ten $v là bản bắt buộc: máy đang dùng bản cũ hơn sẽ được yêu cầu cập nhật." : "$ten $v không còn bắt buộc.";
        } elseif ($viec === 'xem' && $app !== '' && isset(PM_XEM[$_POST['xem'] ?? ''])) {
            $x = $_POST['xem']; pm_sua('danh-muc', static function (array $d) use ($app, $x) { if ($x === 'moi-nguoi') unset($d['phan_mem'][$app]['xem']); else $d['phan_mem'][$app]['xem'] = $x; return $d; }); pm_xuat_api();
            pm_ghi_nhat_ky("$ten: ai xem được đổi thành " . PM_XEM[$x]); $tin[1] = "$ten: " . mb_strtolower(PM_XEM[$x]) . ($x === 'an' ? '. Phần mềm đã cài cũng không thấy bản mới.' : ' xem và tải được.');
        } elseif ($viec === 'sua' && $app !== '') {
            $m = pm_doc_bieu_mau($_POST, $app, $pmDs[$app], false); $anh = $pmDs[$app]['anh']; $bo = is_array($_POST['bo'] ?? null) ? $_POST['bo'] : []; $chu = is_array($_POST['chu'] ?? null) ? $_POST['chu'] : [];
            foreach ($anh as $i => [$t, $c]) { $moi = is_string($chu[$i] ?? null) ? mb_substr(trim(preg_replace('/\s+/u', ' ', $chu[$i])), 0, 120) : $c; if (isset($bo[$i])) unset($anh[$i]); else $anh[$i][1] = $moi === '' ? $c : $moi; }
            $anh = array_values($anh);
            if (($_FILES['anh']['error'] ?? 4) !== UPLOAD_ERR_NO_FILE) { if (count($anh) >= 8) throw new DomainException('Mỗi phần mềm tối đa 8 ảnh màn hình.'); $c = is_string($_POST['chu_moi'] ?? null) ? mb_substr(trim($_POST['chu_moi']), 0, 120) : ''; $anh[] = [pm_luu_anh($_FILES['anh'], $app . '-' . bin2hex(random_bytes(4)) . '.webp', 1600), $c === '' ? $m['ten'] ?? $pmDs[$app]['ten'] : $c]; }
            if ($anh !== (pm_noi_dung_goc()[$app]['anh'] ?? null)) $m['anh'] = $anh;
            if (!empty($pmDs[$app]['them']) && ($_FILES['bieu_tuong']['error'] ?? 4) !== UPLOAD_ERR_NO_FILE) pm_luu_anh($_FILES['bieu_tuong'], "$app.png", 256, true);
            pm_sua('danh-muc', static function (array $d) use ($app, $m) { $cu = $d['phan_mem'][$app] ?? []; $d['phan_mem'][$app] = array_intersect_key($cu, ['xem' => 1, 'them' => 1]) + $m; if (!$d['phan_mem'][$app]) unset($d['phan_mem'][$app]); return $d; });
            pm_ghi_nhat_ky("Sửa giới thiệu $ten"); $tin[1] = 'Đã lưu giới thiệu.';
        } elseif ($viec === 've-goc' && $app !== '' && empty($pmDs[$app]['them'])) {
            pm_sua('danh-muc', static function (array $d) use ($app) { $x = array_intersect_key($d['phan_mem'][$app] ?? [], ['xem' => 1]); if ($x) $d['phan_mem'][$app] = $x; else unset($d['phan_mem'][$app]); return $d; }); pm_ghi_nhat_ky("Trả giới thiệu $ten về bản gốc"); $tin[1] = 'Giới thiệu đã về bản gốc.';
        } elseif ($viec === 'them') {
            $ma = is_string($_POST['ma'] ?? null) ? strtolower(trim($_POST['ma'])) : '';
            if (!preg_match('/^[a-z][a-z0-9]{2,29}$/', $ma) || in_array($ma, ['anh', 'api', 'tep', 'tai', 'index'], true)) throw new DomainException('Mã phần mềm gồm 3 đến 30 chữ thường không dấu hoặc số, bắt đầu bằng chữ. Ví dụ: thachghichu.');
            if (isset($pmDs[$ma])) throw new DomainException("Mã $ma đã có. Chọn mã khác.");
            if (count($pmDs) >= 30) throw new DomainException('Đã có 30 phần mềm, xóa bớt trước khi thêm.');
            $m = pm_doc_bieu_mau($_POST, $ma, [], true); pm_luu_anh($_FILES['bieu_tuong'] ?? [], "$ma.png", 256, true);
            pm_sua('danh-muc', static function (array $d) use ($ma, $m) { if (isset($d['phan_mem'][$ma])) throw new DomainException("Mã $ma vừa được người khác thêm."); $d['phan_mem'][$ma] = ['them' => true, 'xem' => 'an'] + $m; return $d; });
            pm_xuat_api(); pm_ghi_nhat_ky("Thêm phần mềm {$m['ten']}"); $tin[1] = "Đã thêm {$m['ten']}, đang ẩn với khách. Nạp bản phát hành rồi đổi mục Ai xem được."; $app = $ma;
        } elseif ($viec === 'xoa-pm' && $app !== '' && !empty($pmDs[$app]['them'])) {
            if (pm_ban($app)) throw new DomainException('Còn bản đang phát hành. Thu hồi hết các bản trước khi xóa phần mềm.');
            pm_sua('danh-muc', static function (array $d) use ($app) { unset($d['phan_mem'][$app], $d['ban'][$app]); return $d; }); pm_xuat_api();
            foreach (array_merge(["$app.png"], array_column($pmDs[$app]['anh'], 0)) as $t) if (preg_match('/^' . $app . '(-[0-9a-f]{8})?\.(png|webp)$/', $t)) @unlink(__DIR__ . '/../phan-mem/anh/' . $t); @unlink(PM_API . "/$app.json");
            pm_ghi_nhat_ky("Xóa phần mềm $ten"); $tin[1] = "Đã xóa $ten."; $app = '';
        } elseif ($viec === 'xoa-nhap' && $app !== '') {
            $sua(static function ($r) { if ($r['trang_thai'] !== 'nhap') throw new DomainException('Chỉ xóa được bản nháp. Bản đã phát hành thì dùng Thu hồi để còn khôi phục.'); return null; }); pm_ghi_nhat_ky("Xóa bản nháp $ten $v"); $tin[1] = "Đã xóa bản nháp $ten $v.";
        } elseif ($viec === 'bao-loi' && preg_match('/^[0-9a-f]{12}$/', (string)($_POST['ma'] ?? '')) && in_array($_POST['tt'] ?? '', ['moi', 'dang-xem', 'xong', 'xoa'], true)) {
            $ma = $_POST['ma']; $tt = $_POST['tt'];
            pm_sua('bao-loi', static function (array $d) use ($ma, $tt) { foreach ($d['muc'] ?? [] as $i => $m) if ($m['ma'] === $ma) { if ($tt === 'xoa') { unset($d['muc'][$i]); $d['muc'] = array_values($d['muc']); } else $d['muc'][$i]['tt'] = $tt; return $d; } return null; });
            $tin[1] = $tt === 'xoa' ? 'Đã xóa báo lỗi.' : 'Đã đổi trạng thái báo lỗi.';
        } else throw new DomainException('Yêu cầu không hợp lệ.');
    } catch (DomainException $e) { $tin = ['hong', $e->getMessage()]; if ($viec === 'them' || $viec === 'sua') $_SESSION['pm_nhap'] = [$viec === 'them' ? '' : $app, array_intersect_key($_POST, array_flip(['ma', 'ten', 'cau', 'mo_ta', 'he', 'diem', 'luu_y', 'giay_phep', 'kho']))]; } // giữ lại chữ đã gõ
    catch (\Throwable $e) { error_log('phan-mem admin: ' . $e->getMessage()); $tin = ['hong', $e instanceof RuntimeException ? $e->getMessage() : 'Có lỗi khi lưu. Xem nhật ký lỗi của hosting.']; }
    $_SESSION['pm_tin'] = $tin; header('Location: ' . $trang . ($viec === 'bao-loi' ? '?muc=bao-loi' : ($viec === 'them' && $tin[0] !== 'tot' ? '?muc=them' : ($app !== '' ? '?pm=' . $app : ''))), true, 303); exit;
}

$tin = $_SESSION['pm_tin'] ?? null; $nhap = $_SESSION['pm_nhap'] ?? null; unset($_SESSION['pm_tin'], $_SESSION['pm_nhap']);
$muc = in_array($_GET['muc'] ?? '', $laSuper ? ['bao-loi', 'nhat-ky', 'them'] : ['bao-loi', 'nhat-ky'], true) ? $_GET['muc'] : ''; $app = is_string($_GET['pm'] ?? null) && isset($pmDs[$_GET['pm']]) ? $_GET['pm'] : array_key_first($pmDs);
$mo = pm_cong_khai(); $bl = pm_doc('bao-loi')['muc'] ?? []; $blMoi = count(array_filter($bl, static function ($m) { return $m['tt'] === 'moi'; })); $lt = pm_doc('luot-tai');
$page_title = 'Trung tâm phần mềm'; $active_module = $pmMode===''?'phan_mem':'pm_'.$pmMode;
require_once __DIR__ . '/includes/admin_header.php';
$TT = ['nhap' => 'Nháp', 'phat-hanh' => 'Đang phát hành', 'thu-hoi' => 'Đã thu hồi'];
$nut = static function (string $viec, string $chu, string $cls, array $them = [], string $hoi = '') use ($app): string {
    $s = '<form method="post"' . ($hoi !== '' ? ' data-hoi="' . h($hoi) . '"' : '') . '>' . csrf_field() . '<input type="hidden" name="viec" value="' . h($viec) . '"><input type="hidden" name="pm" value="' . h($app) . '">';
    foreach ($them as $k => $v) $s .= '<input type="hidden" name="' . h($k) . '" value="' . h($v) . '">';
    return $s . '<button class="pma-nut ' . $cls . '">' . $chu . '</button></form>';
};
$cssV = @filemtime(__DIR__ . '/../assets/css/phan-mem-admin.css') ?: 1;
/** Biểu mẫu dùng chung cho thêm phần mềm và sửa giới thiệu. Lần gửi trước bị từ chối thì điền lại chữ đã gõ. */
$bieuMau = static function (string $id, array $a, ?array $r, string $kho) use ($nhap): void {
    $x = ['ten' => $a['ten'] ?? '', 'cau' => $a['cau'] ?? '', 'mo_ta' => $a['mo_ta'] ?? '', 'giay_phep' => $a['giay_phep'] ?? '', 'kho' => $kho, 'diem' => implode("\n", $a ? pm_dong_diem($a, $r) : []), 'luu_y' => implode("\n", $a ? pm_dong_luu_y($a, $r) : [])]; $he = $a['he'] ?? ['windows'];
    if ($nhap && $nhap[0] === $id) { foreach ($x as $k => $_) if (is_string($nhap[1][$k] ?? null)) $x[$k] = $nhap[1][$k]; if (is_array($nhap[1]['he'] ?? null)) $he = $nhap[1]['he']; } ?>
  <div class="pma-2"><label>Tên <input name="ten" required maxlength="60" value="<?= h($x['ten']) ?>"></label><label>Câu giới thiệu <input name="cau" required maxlength="120" value="<?= h($x['cau']) ?>"></label></div>
  <label>Mô tả <textarea name="mo_ta" rows="2" maxlength="400"><?= h($x['mo_ta']) ?></textarea></label>
  <fieldset><legend>Chạy trên</legend><?php foreach (['windows', 'darwin', 'linux', 'android'] as $k): ?><label><input type="checkbox" name="he[]" value="<?= $k ?>"<?= in_array($k, $he, true) ? ' checked' : '' ?>> <?= PM_HE[$k][0] ?></label><?php endforeach; ?></fieldset>
  <label>Làm được gì <small>Mỗi dòng một việc, dạng Tiêu đề: nội dung</small><textarea name="diem" rows="7" maxlength="6000"><?= h($x['diem']) ?></textarea></label>
  <label>Nên biết trước khi dùng <small>Mỗi dòng một câu</small><textarea name="luu_y" rows="5" maxlength="4000"><?= h($x['luu_y']) ?></textarea></label>
  <div class="pma-2"><label>Giấy phép <input name="giay_phep" maxlength="300" value="<?= h($x['giay_phep']) ?>"></label><label>Kho GitHub của <?= PM_CHU_KHO ?> <input name="kho" maxlength="100" pattern="[A-Za-z0-9._\-]+" value="<?= h($x['kho']) ?>" placeholder="ThachLinkPro"></label></div>
<?php };
?>
<link rel="stylesheet" href="/assets/css/phan-mem-admin.css?v=<?= $cssV ?>">
<style>
/* V8 ghim cột theo thanh điều hướng. Trong khung cuộn riêng, giữ tiêu đề sát hàng đầu. */
.pma .pma-ban .pma-bang table > thead > tr > th { position: static !important; top: auto !important; }
</style>
<style>
.vcp{--vc:#b30938;--border:#dce2eb;color:#172b47;font-size:15px;line-height:1.5;margin:0 auto 20px;overflow-wrap:anywhere;max-width:1260px;min-width:0}
.vcp *{box-sizing:border-box}.vcp .vhead{border-radius:18px;background:#152b49;color:#fff;padding:21px 22px;display:flex;gap:14px;align-items:center;justify-content:space-between;flex-wrap:wrap}.vcp h1,.vcp h2,.vcp h3{margin:0;font-weight:750;line-height:1.3;letter-spacing:-.02em;color:inherit}.vcp h1{font-size:clamp(22px,3vw,29px)}.vcp h2{font-size:19px}.vcp h3{font-size:16px}
.vcp .eyebrow{color:#a7d8ef;text-transform:uppercase;letter-spacing:.12em;font-size:11px;font-weight:bold;margin-bottom:4px}.vcp .buttons,.vcp .vrow,.vcp nav{display:flex;align-items:center;gap:8px;flex-wrap:wrap}.vcp nav{margin:14px 0}.vcp a,.vcp button,.vcp select,.vcp input{min-height:42px;padding:9px 13px;border:1px solid #cdd6e1;border-radius:11px;color:#19375b;background:white;font:inherit;font-size:14px;font-weight:600;max-width:100%;margin:0}.vcp a,.vcp button{cursor:pointer;display:inline-flex;align-items:center;justify-content:center;gap:7px;text-decoration:none}.vcp a:hover,.vcp button:hover{border-color:#b30938;color:#a00630;background:#fff3f5}.vcp [aria-current=page],.vcp .primary{color:white;background:var(--vc);border-color:var(--vc)}
.vcp .vbox{margin:12px 0;background:white;border:1px solid var(--border);border-radius:16px;padding:16px;min-width:0;scroll-margin:90px}.vcp .vrow{gap:12px;justify-content:space-between;padding:12px 0}.vcp .vrow+.vrow{border-top:1px solid var(--border)}.vcp .vrow>div:first-child{flex:1;min-width:165px}.vcp .vrow:last-child{padding-bottom:0}.vcp .vgrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,310px),1fr));gap:12px}.vcp .vgrid .vbox{margin:0;display:flex;flex-direction:column;gap:10px}.vcp .vgrid .buttons{margin-top:auto}
.vcp small,.vcp p{display:block;color:#53667b;font-size:14px;margin:4px 0}.vcp summary{cursor:pointer;color:#35547d;font-size:13px}.vcp code{white-space:normal;overflow-wrap:anywhere;font-size:12px}.vcp .vnote{background:#fff4db;border-left:4px solid #ebaa36;padding:10px 14px;color:#734514;border-radius:8px;font-size:14px;margin:12px 0}.vcp label{display:grid;gap:4px;font-weight:600}.vcp .pill{color:#116251;font-size:13px;display:inline-block;background:#dbf6ef;padding:5px 10px;border-radius:9px;font-weight:650}.vcp .off{background:#ffe9e8;color:#a00f2c}.vcp img{object-fit:contain;border-radius:11px}.vcp .buttons input{flex:1;min-width:140px}
@media(max-width:550px){.vcp .vbox,.vcp .vhead{padding:13px}.vcp .vrow>.buttons,.vcp .vrow>div:first-child{flex-basis:100%}.vcp a,.vcp button{flex:auto;padding:9px 10px}.vcp nav{display:grid;grid-template-columns:1fr 1fr}.vcp .vrow form{flex:auto}.vcp .vrow form button{width:100%}.vcp .vrow{gap:7px}}
</style>
<section class="vcp" aria-label="Trung tâm phần mềm">
<header class="vhead"><div><div class="eyebrow">Quản trị website</div><h1>Trung tâm phần mềm</h1></div>
<div class="buttons"><a href="/phan-mem/" target="_blank" rel="noopener">Xem trang web ↗</a><a href="/so-do-trang.php" target="_blank" rel="noopener">Sơ đồ trang ↗</a></div></header>
<nav aria-label="Quản lý phần mềm">
<?php foreach (['tai'=>'Liên kết tải','sach'=>'Hướng dẫn',''=>'Phiên bản']+($laSuper?['quyen'=>'Bật/tắt và phân quyền']:[]) as $id=>$t): ?>
<a href="?<?= $id===''?'pm='.h($app):'muc='.$id ?>" <?= $pmMode===$id?'aria-current="page"':'' ?>><?= h($t) ?></a>
<?php endforeach; ?>
</nav>
<?php if ($pmMode!=='' && $tin): ?><div role="status" class="<?= $tin[0]==='tot'?'pill':'vnote' ?>"><?= h($tin[1]) ?></div><?php endif; ?>
<?php if ($pmMode==='tai'):
$pmSort=array_unique(array_merge(['androidthach'],array_keys($pmDs))); ?>
<div class="buttons"><?php foreach ($pmSort as $ma) if(isset($pmDs[$ma]) && pm_hien_hanh($ma)): ?><a href="#tai-<?= h($ma) ?>"><?= h($pmDs[$ma]['ten']) ?></a><?php endif; ?><a href="#tai-vkv">Viettel Khu Vực</a></div>
<?php foreach ($pmSort as $ma): if(!isset($pmDs[$ma]) || !($ban=pm_hien_hanh($ma))) continue; $sp=$pmDs[$ma]; ?>
<section class="vbox" id="tai-<?= h($ma) ?>">
<div class="vrow"><div class="buttons"><img src="/phan-mem/anh/<?= h($ma) ?>.png" width="40" height="40" alt=""><h2><?= h($sp['ten']) ?></h2><span class="pill"><?= count($ban['files']) ?> bộ cài</span></div><a href="?pm=<?= h($ma) ?>">Quản lý phiên bản</a></div>
<?php if (!$mo || ($sp['xem']??'')==='an'): ?><p class="vnote">Đang ẩn với người dùng. Chỉ dùng liên kết dưới đây để kiểm tra nội bộ.</p><?php endif; ?>
<?php if ($ban['channel']==='thu-nghiem' || str_contains($ban['version'],'beta')): ?><p class="vnote">Bản thử nghiệm.<?php if(in_array($ma,['thachlink','thachmedia'],true) && $ban['version']==='1.0.0-beta.2'): ?> Windows chưa ký số. Bản macOS đang chờ xác minh chữ ký.<?= $ma==='thachmedia'?' Chưa có APK ThachMedia Pro.':'' ?><?php endif; ?></p><?php endif; ?>
<?php foreach ($ban['files'] as $f):
$os=$f['os']; $he=$f['kind']==='deb'?'Ubuntu / Debian':(PM_HE[$os][0]??$os);
$chip=($os==='darwin'?(['arm64'=>'Apple Silicon','amd64'=>'Intel'][$f['arch']]??null):null)??PM_CHIP[$f['arch']]??$f['arch'];
$ver=($ma==='androidthach' && preg_match('/^AndroidThach-([0-9.]+)[.]apk$/D',$f['name'],$m))?$m[1]:$ban['version'];
$href=pm_link_tai($ma,$ban['version'],$f['name']); ?>
<div class="vrow"><div><h3><?= h($he.' · '.$chip) ?></h3><small><?= h(pm_loai($f).' · '.$ver.' · '.pm_co($f['size'])) ?></small>
<details><summary>Tên tệp và SHA-256</summary><small><?= h($f['name']) ?></small><code><?= h($f['sha256']) ?></code></details></div>
<div class="buttons"><a class="primary" href="<?= h($href) ?>" rel="noreferrer" aria-label="Tải <?= h($sp['ten'].' '.$he.' '.$chip.' '.pm_loai($f)) ?>">Tải về</a><button type="button" data-copy>Sao chép link</button></div></div>
<?php endforeach; ?></section>
<?php endforeach; ?>
<section class="vbox" id="tai-vkv">
  <h2>Viettel Khu Vực</h2>
  <div class="vrow"><div><h3><i class="fa-brands fa-windows" aria-hidden="true"></i> Windows</h3><small>Windows 10 (1809 trở lên) hoặc Windows 11 · 64 bit · Bộ cài tiếng Việt</small></div>
    <div class="buttons"><a class="primary" href="/tai-app-windows.php">Mở trang tải Windows</a><button type="button" data-copy aria-live="polite" aria-label="Sao chép link Viettel Khu Vực cho Windows">Sao chép link</button></div></div>
  <div class="vrow"><div><h3><i class="fa-brands fa-android" aria-hidden="true"></i> Android</h3><small>Điện thoại và máy tính bảng Android · Tệp APK</small></div>
    <div class="buttons"><a class="primary" href="/tai-app.php">Mở trang tải APK</a><button type="button" data-copy aria-live="polite" aria-label="Sao chép link Viettel Khu Vực cho Android">Sao chép link</button></div></div>
</section>
<script>
document.querySelectorAll('.vcp [data-copy]').forEach(function(b){b.addEventListener('click',async function(){
const link=b.parentElement.querySelector('a').href;
try{await navigator.clipboard.writeText(link);b.textContent='Đã sao chép';setTimeout(()=>b.textContent='Sao chép link',1800)}
catch(e){window.prompt('Sao chép đường dẫn này',link)}
})});
</script>
<?php elseif($pmMode==='sach'): ?>
<div class="vgrid">
<?php foreach(['viettel-khu-vuc'=>'Viettel Khu Vực','android-thach'=>'Android Thạch','thachlink-pro'=>'ThachLink Pro','thachmedia-pro'=>'ThachMedia Pro','studio-chinh-anh'=>'Studio chỉnh ảnh hàng loạt','studio-chuyen-doi'=>'Studio chuyển đổi định dạng'] as $slug=>$ten): ?>
<div class="vbox"><h2><?= h($ten) ?></h2><div class="buttons"><a href="/huong-dan/index.php#<?= $slug ?>">Đọc ngay</a><a class="primary" href="/huong-dan/tai-xuong.php?book=<?= $slug ?>&amp;download=1">Tải PDF</a></div></div>
<?php endforeach; ?>
<div class="vbox"><h2>Sơ đồ trang web</h2><div class="buttons"><a href="/huong-dan/so-do-trang/index.html">Đọc ngay</a><a href="/huong-dan/so-do-trang/huong-dan.pdf" download>Tải PDF</a></div></div>
<?php if ($laSuper): foreach(['web-admin'=>'Hướng dẫn Web Admin','tra-cuu'=>'Tra cứu 126 chức năng','nghiep-vu'=>'Nghiệp vụ quản trị'] as $slug=>$ten): ?>
<div class="vbox"><h2><?= h($ten) ?></h2><small>Chỉ dành cho quản trị viên toàn quyền</small><div class="buttons"><a href="/admin/huong-dan-web-admin.php?book=<?= $slug ?>">Xem sách</a><a href="/admin/huong-dan-web-admin.php?book=<?= $slug ?>&amp;pdf=download">Tải PDF</a></div></div>
<?php endforeach;endif; ?>
</div>
<?php elseif($pmMode==='quyen'): ?>
<?php
$pmDuLieu=pm_du_lieu_quyen();
if (!$pmDuLieu): ?><div class="vnote">Không đọc được cấu hình hiện tại. Đã khóa thao tác lưu.</div><?php else:
$pmRev=pm_rev_web($pmDuLieu);
$pmCfg=[];
$pmFields=static function(string $ma) use ($pmRev):void {echo csrf_field().'<input type="hidden" name="viec" value="quyen-web"><input type="hidden" name="ma" value="'.$ma.'"><input type="hidden" name="rev" value="'.$pmRev.'">';};
?>
<div class="vgrid">
<?php foreach ($pmModules as $ma=>$ten): $q=$pmCfg[$ma]=pm_quy_tac($pmDuLieu,$ma); ?>
<form class="vbox" method="post">
<?php $pmFields($ma); ?>
<input type="hidden" name="tacvu" value="luu">
<h2><?= h($ten) ?></h2>
<div><span class="pill <?= $q['bat']?'':'off' ?>"><?= $q['bat']?'Đang bật':'Đang tắt' ?></span> · <?= count($q['ds']) ?> tài khoản trong danh sách</div>
<label>Trạng thái<select name="bat" aria-label="Trạng thái <?= h($ten) ?>"><option value="1" <?= $q['bat']?'selected':'' ?>>Bật</option><option value="0" <?= $q['bat']?'':'selected' ?>>Tắt</option></select></label>
<label>Ai được truy cập<select name="nhom" aria-label="Phạm vi <?= h($ten) ?>"><?php foreach($pmNhom as $key=>$title): ?><option value="<?= $key ?>" <?= $key===$q['nhom']?'selected':'' ?>><?= h($title) ?></option><?php endforeach; ?></select></label>
<p><?= $ma==='pm'?'Từng phần mềm vẫn áp dụng giới hạn riêng. Quyền trên website không thay đổi quyền tải tệp công khai trên GitHub.':'Chỉ áp dụng cho website. Các trang trong sơ đồ vẫn kiểm tra quyền riêng.' ?></p>
<div class="buttons"><button class="primary" type="submit" aria-label="Lưu <?= h($ten) ?>">Lưu cấu hình</button></div></form>
<?php endforeach; ?>
</div>
<div class="vnote">Chọn “Chỉ tài khoản được cấp quyền” để áp dụng danh sách bên dưới. Khi tắt, danh sách vẫn được giữ. Quản trị viên có quyền quản lý vẫn xem trước được.</div>
<div class="vbox" id="tai-khoan">
<h2>Cấp quyền theo tài khoản</h2>
<form method="get" class="buttons" style="margin:14px 0"><input type="hidden" name="muc" value="quyen">
<input type="search" name="tim" aria-label="Tìm tài khoản" value="<?= h($pmLoc) ?>" placeholder="Nhập họ tên hoặc ID tài khoản" maxlength="70">
<select name="loc" aria-label="Danh sách đã cấp"><option value="">Tất cả tài khoản</option><?php foreach($pmModules as $m=>$n): ?><option value="<?= $m ?>" <?= $m===$pmOnly?'selected':'' ?>>Đã cấp · <?= h($n) ?></option><?php endforeach; ?></select>
<button type="submit">Tìm</button></form>
<?php
try {
    $pmBinds=[];$pmWhere='1=1';
    if($pmLoc!==''){
        $pmWhere.=" AND (name LIKE ? ESCAPE '!' OR id=?)";
        $pmBinds[]='%'.strtr($pmLoc,['!'=>'!!','%'=>'!%','_'=>'!_']).'%';
        $pmBinds[]=preg_match('/^[1-9][0-9]*$/D',$pmLoc)?(int)$pmLoc:0;
    }
    if($pmOnly!==''){
        $pmIds=array_map('intval',array_keys($pmCfg[$pmOnly]['ds']));
        $pmWhere.=' AND id IN ('.implode(',',$pmIds?:[0]).')';
    }
    $pmQ=$pdo->prepare("SELECT id,name,email,created_at,status FROM customers WHERE ".$pmWhere." ORDER BY name,id LIMIT 16 OFFSET ".(($pmPage-1)*15));
    $pmQ->execute($pmBinds);$pmRows=$pmQ->fetchAll(PDO::FETCH_ASSOC);
    if (!$pmRows) echo '<p>Không có tài khoản phù hợp.</p>';
    foreach(array_slice($pmRows,0,15) as $r): $uid=(int)$r['id']; $dau=pm_dinh_danh($r); ?>
    <div class="vrow"><div><strong><?= h($r['name']) ?></strong><small>ID <?= $uid ?><?= (int)$r['status']===1?'':' · Đã khóa' ?></small></div>
    <div class="buttons"><?php foreach($pmModules as $ma=>$ten): $q=$pmCfg[$ma];$co=isset($q['ds'][$uid]);$khop=$co && $q['ds'][$uid]===$dau; ?>
    <form method="post"><?php $pmFields($ma); ?><input type="hidden" name="uid" value="<?= $uid ?>"><input type="hidden" name="dau" value="<?= $dau ?>">
    <button name="tacvu" value="<?= $co?'thu':'cap' ?>" class="<?= $co?'off':'' ?>" <?= !$co && (int)$r['status']!==1?'disabled':'' ?>><?= $co?($khop?'Thu hồi':'Gỡ quyền cũ'):'Cấp' ?> · <?= $ma==='pm'?'Phần mềm':'Sơ đồ' ?></button>
    <small><?= pm_cho_phep($q,$r)?'Có thể truy cập':'Chưa thể truy cập' ?></small></form>
    <?php endforeach;?></div></div>
    <?php endforeach;
    foreach([-1=>'Trang trước',1=>'Trang sau'] as $step=>$caption): if($step<0?$pmPage>1:count($pmRows)>15): ?>
    <a href="?<?= h(http_build_query(['muc'=>'quyen','tim'=>$pmLoc,'loc'=>$pmOnly,'trang'=>$pmPage+$step])) ?>#tai-khoan"><?= $caption ?></a>
    <?php endif; endforeach;
} catch (Throwable $e) { echo '<div class="vnote">Chưa đọc được danh sách tài khoản. Vui lòng tải lại.</div>'; }
?></div>
<?php endif; ?>

<?php endif; ?></section>
<?php if($pmMode!==''){require_once __DIR__.'/includes/admin_footer.php';return;} ?>

<div class="pma">
  <div class="pma-dau"><div><h2>Quản lý phiên bản</h2><p>Chọn phần mềm để xem bộ cài, nhật ký và báo lỗi.</p></div>
  <div class="pma-mo <?= $mo?'bat':'' ?>"><span><b><?= $mo?'Đang bật':'Đang tắt' ?></b><small><?= h($pmNhom[pm_quy_tac(pm_doc('danh-muc'),'pm')['nhom']]) ?></small></span><?php if($laSuper): ?><a class="pma-nut" href="?muc=quyen">Phân quyền</a><?php endif; ?></div></div>
  <?php if ($tin): ?><p class="pma-tin <?= $tin[0] === 'tot' ? 'tot' : 'hong' ?>" role="status"><?= h($tin[1]) ?></p><?php endif; ?>
  <nav class="pma-tab"><?php foreach ($pmDs as $k => $a): ?><a href="?pm=<?= $k ?>"<?= $muc === '' && $k === $app ? ' aria-current="page"' : '' ?>><img src="/phan-mem/anh/<?= h($k) ?>.png?v=<?= (int) @filemtime(__DIR__ . '/../phan-mem/anh/' . $k . '.png') ?>" alt="" width="24" height="24"><?= h($a['ten']) ?><?= ($a['xem'] ?? '') === 'an' ? ' <small>ẩn</small>' : '' ?></a><?php endforeach; ?><a href="?muc=bao-loi"<?= $muc === 'bao-loi' ? ' aria-current="page"' : '' ?>>Báo lỗi<?= $blMoi ? ' <em>' . $blMoi . '</em>' : '' ?></a><a href="?muc=nhat-ky"<?= $muc === 'nhat-ky' ? ' aria-current="page"' : '' ?>>Nhật ký</a><?php if ($laSuper): ?><a href="?muc=them"<?= $muc === 'them' ? ' aria-current="page"' : '' ?>>Thêm phần mềm</a><?php endif; ?></nav>
<?php if ($muc === 'them'): ?>
  <section class="pma-the"><h2>Thêm phần mềm</h2><p>Phần mềm mới ở trạng thái ẩn, chỉ quản trị viên thấy, cho tới khi đổi mục Ai xem được.</p>
    <form method="post" enctype="multipart/form-data" class="pma-form"><?= csrf_field() ?><input type="hidden" name="viec" value="them">
      <div class="pma-2"><label>Mã <small>Chữ thường không dấu và số, không đổi được về sau</small><input name="ma" required pattern="[a-z][a-z0-9]{2,29}" placeholder="thachghichu" autocapitalize="none" spellcheck="false" value="<?= h($nhap && $nhap[0] === '' && is_string($nhap[1]['ma'] ?? null) ? $nhap[1]['ma'] : '') ?>"></label><label>Biểu tượng <small>PNG, JPG hoặc WebP vuông, từ 96 điểm ảnh</small><input type="file" name="bieu_tuong" accept="image/png,image/jpeg,image/webp" required></label></div>
      <?php $bieuMau('', [], null, ''); ?><div><button class="pma-nut chinh">Thêm phần mềm</button></div></form></section>
<?php elseif ($muc === 'bao-loi'): ?>
  <?php if (!$bl): ?><p class="pma-trong">Chưa có báo lỗi nào.</p><?php endif; ?>
  <?php foreach ($bl as $m): ?><article class="pma-bl tt-<?= h($m['tt']) ?>"><header><b><?= h($pmDs[$m['pm']]['ten'] ?? $m['pm']) ?></b> <?= h($m['phien_ban'] ?: 'không rõ bản') ?>, <?= h(PM_HE[$m['he']][0] ?? ($m['he'] === 'ios' ? 'iPhone, iPad' : 'Máy khác')) ?> <time><?= pm_ngay('d/m/Y H:i', (int)$m['luc']) ?></time></header><p><?= nl2br(h($m['mo_ta'])) ?></p><?php if ($m['lien_he'] !== ''): ?><p class="pma-lh">Liên hệ: <?= h($m['lien_he']) ?></p><?php endif; ?>
    <footer><?php foreach (['moi' => 'Mới', 'dang-xem' => 'Đang xem', 'xong' => 'Đã xử lý'] as $k => $t) echo $nut('bao-loi', $t, $m['tt'] === $k ? 'chon' : '', ['ma' => $m['ma'], 'tt' => $k]); echo $nut('bao-loi', 'Xóa', 'do', ['ma' => $m['ma'], 'tt' => 'xoa'], 'Xóa hẳn báo lỗi này?'); ?></footer></article><?php endforeach; ?>
<?php elseif ($muc === 'nhat-ky'): $nk = pm_doc('nhat-ky'); ?>
  <?php if (!$nk): ?><p class="pma-trong">Chưa có thao tác nào.</p><?php else: ?><ol class="pma-nk"><?php foreach ($nk as $x): ?><li><time><?= pm_ngay('d/m/Y H:i', (int)$x['luc']) ?></time><b><?= h($x['ai']) ?></b><span><?= h($x['viec']) ?></span></li><?php endforeach; ?></ol><?php endif; ?>
<?php else: $ban = pm_ban($app, true); $hh = pm_hien_hanh($app); $ngay = $lt['ngay'][$app] ?? []; $ds = []; for ($i = 29; $i >= 0; $i--) { $d = pm_ngay('Y-m-d', strtotime("-$i day")); $ds[$d] = $ngay[$d] ?? 0; } $dinh = max(1, max($ds)); ?>
  <?php
    $pmMucXem = $pmDs[$app]['xem'] ?? 'moi-nguoi';
    $pmNhanXem = !$mo ? 'Trung tâm đang ẩn' : ($pmMucXem === 'an' ? 'Phần mềm đang ẩn' : ($pmMucXem === 'dang-nhap' ? 'Chỉ người đã đăng nhập' : 'Đang công khai'));
  ?>
  <section class="pma-so"><div><small>Bản phát hành hiện tại</small><b><?= $hh ? h($hh['version']) : 'Chưa có' ?></b><span><?= $hh ? h(PM_KENH[$hh['channel']]) . ', ' . h($hh['date']) : 'Phát hành một bản để bắt đầu' ?></span></div><div><small>Tổng lượt tải</small><b><?= number_format(pm_tong_tai($app), 0, ',', '.') ?></b><span><?= number_format(array_sum($ds), 0, ',', '.') ?> trong 30 ngày</span></div>
    <figure aria-label="Lượt tải 30 ngày qua, cao nhất <?= $dinh ?> lượt một ngày"><svg viewBox="0 0 300 60" preserveAspectRatio="none" aria-hidden="true"><?php $i = 0; foreach ($ds as $d => $n) { $c = $n ? max(2, 56 * $n / $dinh) : 1; printf('<rect x="%.1f" y="%.1f" width="8" height="%.1f" rx="1.5"><title>%s: %d lượt</title></rect>', $i++ * 10 + 1, 60 - $c, $c, date('d/m', strtotime($d)), $n); } ?></svg><figcaption><span><?= date('d/m', strtotime(array_key_first($ds))) ?></span><span>Hôm nay</span></figcaption></figure></section>
  <?php if ($laSuper): ?><section class="pma-nap"><h2>Nạp bản mới</h2><p>Chọn tệp <code>danh-muc.json</code> nằm cạnh các bộ cài. Bản nạp vào ở trạng thái Nháp, khách chưa thấy.</p><form method="post" enctype="multipart/form-data"><?= csrf_field() ?><input type="hidden" name="viec" value="nap"><input type="hidden" name="pm" value="<?= h($app) ?>"><input type="file" name="tep" accept=".json,application/json" required aria-label="Tệp danh-muc.json"><button class="pma-nut chinh">Nạp</button></form><?= $nut('nap', 'Lấy bản mới nhất từ GitHub', '', ['nguon' => 'github']) ?>
  <details style="margin-top:12px;flex-basis:100%;min-width:0"><summary style="cursor:pointer;font-weight:600;padding:8px 0">Dán danh mục JSON</summary>
    <form method="post" style="display:grid;grid-template-columns:minmax(0,1fr);gap:8px;align-items:start">
      <?= csrf_field() ?><input type="hidden" name="viec" value="nap"><input type="hidden" name="pm" value="<?= h($app) ?>"><input type="hidden" name="nguon" value="van-ban">
      <label for="pm-json">Nội dung danh mục</label>
      <textarea id="pm-json" name="danh_muc" rows="6" maxlength="2097152" required spellcheck="false" style="box-sizing:border-box;width:100%;border:1px solid #b6bfcd;padding:10px;border-radius:10px;font:14px/1.5 monospace;resize:vertical"></textarea>
      <button class="pma-nut chinh" type="submit" style="justify-self:start">Nạp bản nháp</button>
    </form>
  </details></section><?php endif; ?>
  <?php if ($laSuper): $pa = $pmDs[$app]; $them = !empty($pa['them']); $daSua = !$them && array_diff_key(pm_doc('danh-muc')['phan_mem'][$app] ?? [], ['xem' => 1]); ?><section class="pma-the pma-ql"><form method="post"><?= csrf_field() ?><input type="hidden" name="viec" value="xem"><input type="hidden" name="pm" value="<?= h($app) ?>"><label>Ai xem được <select name="xem"><?php foreach (PM_XEM as $k => $t): ?><option value="<?= $k ?>"<?= ($pa['xem'] ?? 'moi-nguoi') === $k ? ' selected' : '' ?>><?= $t ?></option><?php endforeach; ?></select></label><button class="pma-nut">Lưu</button></form><?= $them ? $nut('xoa-pm', 'Xóa phần mềm', 'do', [], "Xóa hẳn {$pa['ten']} cùng ảnh và các bản nháp?") : '' ?>
    <p>Giới hạn trang giới thiệu và nút tải. Ai đã có sẵn liên kết của tệp thì vẫn tải được.</p>
    <details<?= $nhap && $nhap[0] === $app ? ' open' : '' ?>><summary>Sửa giới thiệu<?= $daSua ? ' <small>đã sửa khác bản gốc</small>' : '' ?></summary><form method="post" enctype="multipart/form-data" class="pma-form"><?= csrf_field() ?><input type="hidden" name="viec" value="sua"><input type="hidden" name="pm" value="<?= h($app) ?>">
      <?php $bieuMau($app, $pa, $hh, pm_kho($app, $pa)); ?>
      <?php if ($pa['anh']): ?><div class="pma-anh"><?php foreach ($pa['anh'] as $i => [$t, $c]): ?><figure><img src="/phan-mem/anh/<?= h($t) ?>" alt="" loading="lazy"><input name="chu[<?= $i ?>]" maxlength="120" value="<?= h($c) ?>" aria-label="Chú thích ảnh <?= $i + 1 ?>"><label><input type="checkbox" name="bo[<?= $i ?>]" value="1"> Bỏ ảnh này</label></figure><?php endforeach; ?></div><?php endif; ?>
      <div class="pma-2"><label>Thêm ảnh màn hình <input type="file" name="anh" accept="image/png,image/jpeg,image/webp"></label><label>Chú thích ảnh mới <input name="chu_moi" maxlength="120"></label></div>
      <?php if ($them): ?><label>Đổi biểu tượng <input type="file" name="bieu_tuong" accept="image/png,image/jpeg,image/webp"></label><?php endif; ?>
      <div><button class="pma-nut chinh">Lưu giới thiệu</button></div></form><?= $daSua ? $nut('ve-goc', 'Trở về bản gốc', '', [], 'Bỏ các chỗ đã sửa, dùng lại giới thiệu gốc?') : '' ?></details></section><?php endif; ?>
  <section><h2>Các phiên bản</h2><?php if (!$ban): ?><p class="pma-trong">Chưa có bản nào của <?= h($pmDs[$app]['ten']) ?>.</p><?php endif; ?>
  <?php foreach ($ban as $r): $st = $r['trang_thai']; $dem = $lt['tep'][$app][$r['version']] ?? []; ?><article class="pma-ban <?= h($st) ?>"><header><b><?= h($r['version']) ?></b><span class="pma-tt"><?= $TT[$st] ?></span><span class="pma-kenh"><?= PM_KENH[$r['channel']] ?></span><?= !empty($r['bat_buoc']) ? '<span class="pma-hh">Bắt buộc cập nhật</span>' : '' ?><?= $hh && $hh['version'] === $r['version'] ? '<span class="pma-hh">' . h($pmNhanXem) . '</span>' : '' ?><small><?= h($r['date']) ?>, <?= count($r['files']) ?> tệp, <?= number_format(array_sum($dem), 0, ',', '.') ?> lượt tải</small></header>
    <details><summary>Ghi chú và tệp</summary><ul><?php foreach ($r['notes'] as $n): ?><li><?= h($n) ?></li><?php endforeach; ?></ul><div class="pma-bang"><table class="vh-giu-bang"><thead><tr><th>Tệp</th><th>Dung lượng</th><th>Lượt tải</th><th>SHA-256</th></tr></thead><tbody><?php foreach ($r['files'] as $f): ?><tr><td><a href="<?= h($f['url']) ?>" rel="noopener noreferrer" target="_blank"><?= h($f['name']) ?></a></td><td><?= pm_co($f['size']) ?></td><td><?= $dem[$f['name']] ?? 0 ?></td><td><code title="<?= h($f['sha256']) ?>"><?= h(substr($f['sha256'], 0, 16)) ?>…</code></td></tr><?php endforeach; ?></tbody></table></div></details>
    <?php if ($laSuper): ?><footer><?php
      if ($st === 'nhap') echo $nut('phat-hanh', 'Phát hành', 'chinh', ['v' => $r['version']], "Phát hành {$pmDs[$app]['ten']} {$r['version']}? Khách sẽ tải được ngay" . ($mo ? '.' : ' khi bật công khai.')), $nut('xoa-nhap', 'Xóa nháp', 'do', ['v' => $r['version']], 'Xóa bản nháp này?');
      if ($st === 'phat-hanh') echo $nut('thu-hoi', 'Thu hồi', 'do', ['v' => $r['version']], 'Thu hồi bản này? Trang tải và phần mềm quay về bản phát hành liền trước.');
      if ($st === 'thu-hoi') echo $nut('phat-hanh', 'Khôi phục', 'chinh', ['v' => $r['version']], 'Đưa bản này trở lại trang tải?');
      $k = $r['channel'] === 'on-dinh' ? 'thu-nghiem' : 'on-dinh'; echo $nut('kenh', 'Chuyển sang ' . PM_KENH[$k], '', ['v' => $r['version'], 'kenh' => $k]);
      if ($st !== 'thu-hoi') echo empty($r['bat_buoc']) ? $nut('bat-buoc', 'Đặt bắt buộc', '', ['v' => $r['version'], 'bat' => '1'], 'Máy đang dùng bản cũ hơn sẽ được yêu cầu cập nhật ngay khi mở. Chỉ dùng cho lỗi nặng hoặc lỗi bảo mật. Đặt bắt buộc?') : $nut('bat-buoc', 'Bỏ bắt buộc', '', ['v' => $r['version'], 'bat' => '0']); ?></footer><?php endif; ?></article><?php endforeach; ?></section>
<?php endif; ?>
</div>
<script>
(function(){
  var root=document.querySelector('.pma'), approved=new WeakSet();
  if(!root)return;
  root.addEventListener('submit',function(e){
    var f=e.target,q=f.dataset.hoi;
    if(q&&!approved.has(f)){
      if(typeof HTMLDialogElement==='undefined'||!HTMLDialogElement.prototype.showModal){if(!window.confirm(q)){e.preventDefault();return;}}
      else{
        e.preventDefault();
        var dlg=document.createElement('dialog');
        dlg.setAttribute('aria-label','Xác nhận thao tác');
        dlg.style.cssText='border:1px solid #e4d5d9;border-radius:16px;padding:24px;max-width:min(440px,88vw);box-shadow:0 12px 48px #0004;color:#17212b';
        var h=document.createElement('h2');h.textContent='Xác nhận thao tác';h.style.marginTop='0';
        var p=document.createElement('p');p.textContent=q;
        var actions=document.createElement('div');actions.style.cssText='display:flex;gap:12px;justify-content:flex-end;margin-top:20px';
        var cancel=document.createElement('button');cancel.type='button';cancel.textContent='Hủy';cancel.autofocus=true;cancel.style.cssText='padding:10px 18px;border-radius:8px;border:1px solid #ddd;background:#fff';
        var ok=document.createElement('button');ok.type='button';ok.textContent='Xác nhận';ok.style.cssText='padding:10px 18px;border-radius:8px;border:0;background:#c9002b;color:white;font-weight:600';
        actions.append(cancel,ok);dlg.append(h,p,actions);document.body.append(dlg);
        dlg.addEventListener('close',function(){dlg.remove();},{once:true});
        cancel.addEventListener('click',function(){dlg.close();});
        ok.addEventListener('click',function(){approved.add(f);dlg.close();f.requestSubmit();});
        dlg.showModal();return;
      }
    }
    approved.delete(f);
    var b=f.querySelector('button');if(b)setTimeout(function(){b.disabled=true},0);
  });
})();
</script>
<?php require_once __DIR__ . '/includes/admin_footer.php'; ?>
