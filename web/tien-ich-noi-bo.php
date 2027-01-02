<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_internal_links_enabled')) redirect('/index.php');
require_customer_login();
header('Cache-Control: private, no-store');
$vmOwner = (int)$_SESSION['customer_id'];
$vmStatement = $pdo->prepare('SELECT internal_links_access FROM customers WHERE id = ?');
$vmStatement->execute([$vmOwner]);
$vmAllowed = (bool)$vmStatement->fetchColumn();
if (!$vmAllowed) http_response_code(403);
$page_title = 'Tiện ích nội bộ - ' . get_setting('site_name');
require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('tools', 'Tiện ích nội bộ', 'fa-grip');
if (!$vmAllowed): ?>
<section class="vm-blank"><h2>Chưa được cấp quyền</h2><p>Liên hệ quản trị viên để được cấp quyền xem tiện ích nội bộ.</p><a href="/index.php">Về trang chủ</a></section>
<?php else:
$vmEntries = $pdo->query('SELECT * FROM internal_links WHERE status = 1 ORDER BY is_pinned DESC, sort_order ASC, id ASC')->fetchAll(PDO::FETCH_ASSOC);
$vmGroups = [
    'survey'=>['Khảo sát','clipboard-list','~khảo sát|khao sat|biểu mẫu|google forms|forms[.]gle~iu'],
    'network'=>['Hạ tầng','tower-cell','~hạ tầng|gpon|chấm tủ|bản đồ|hộp cáp|ftth~iu'],
    'study'=>['Học tập','graduation-cap','~học|đào tạo|tài liệu|đề thi~iu'],
    'work'=>['Công cụ','briefcase','~công cụ|file|tệp|báo cáo|kpi|dữ liệu|phần mềm~iu'],
    'more'=>['Khác','link','~.*~']
];
$vmCounts = [];
foreach ($vmEntries as &$item) {
    $url = trim((string)$item['url']);
    $info = parse_url($url);
    $item['safe'] = false;
    if ($info && !isset($info['user']) && !isset($info['pass']) && !preg_match('~[\x00-\x20\x7F\\\\]~', $url)) {
        $item['safe'] = (!isset($info['scheme']) && !isset($info['host']) && substr($url,0,2) !== '//' && $url !== '#')
            || (in_array(strtolower($info['scheme'] ?? ''), ['https','http'], true) && !empty($info['host']) && filter_var($url, FILTER_VALIDATE_URL));
    }
    foreach ($vmGroups as $key => $group) {
        if (preg_match($group[2], $item['name'].' '.($info['host'] ?? ''))) {
            $item['category'] = $key;
            $vmCounts[$key] = 1 + ($vmCounts[$key] ?? 0);
            break;
        }
    }
    $item['url'] = $url;
}
unset($item);
?>
<section id="vm-tools" data-owner="<?= $vmOwner ?>">
<?php if (!$vmEntries): ?>
<div class="vm-blank">Chưa có tiện ích nào được mở cho tài khoản này.</div>
<?php else: ?>
<div class="vm-toolbox" hidden>
    <label class="vm-find"><i aria-hidden="true" class="fa-solid fa-magnifying-glass"></i>
    <input type="search" id="vm-find" placeholder="Tìm tiện ích, khảo sát…" aria-label="Tìm tiện ích" autocomplete="off"></label>
    <select id="vm-group" aria-label="Nhóm tiện ích">
        <option value="">Tất cả nhóm</option>
        <?php foreach ($vmGroups as $key => $group): if (!isset($vmCounts[$key])) continue; ?>
        <option value="<?= $key ?>"><?= h($group[0]) ?> (<?= $vmCounts[$key] ?>)</option>
        <?php endforeach; ?>
    </select>
    <div class="vm-modes">
        <button type="button" data-vm-filter="all" aria-pressed="true">Tất cả</button>
        <button type="button" data-vm-filter="fav" aria-pressed="false"><i class="fa-regular fa-star" aria-hidden="true"></i> Yêu thích</button>
        <?php if (array_filter(array_column($vmEntries, 'is_pinned'))): ?><button type="button" data-vm-filter="pin" aria-pressed="false">Đã ghim</button><?php endif; ?>
    </div>
    <output id="vm-count" aria-live="polite"></output>
</div>
<div class="vm-grid">
<?php foreach ($vmEntries as $item):
    $group = $item['category'];
    $glyph = $item['icon'] ?? '';
    if (!preg_match('~^fa[-a-z0-9 ]*$~i', $glyph) || strpos($glyph, 'fa-link') !== false) $glyph = 'fa-solid fa-'.$vmGroups[$group][1];
    $color = preg_match('/^#[0-9a-f]{6}$/i', $item['color'] ?? '') ? $item['color'] : '';
    $name = trim((string)$item['name']) ?: 'Tiện ích';
?>
    <article data-vm-item="<?= (int)$item['id'] ?>" data-cat="<?= $group ?>" data-pinned="<?= (int)!!$item['is_pinned'] ?>">
        <div class="vm-row">
          <span class="vm-symbol"><i class="<?= h($glyph) ?>" aria-hidden="true"<?= $color && $group === 'more' ? ' style="color:'.h($color).'"' : '' ?>></i></span>
          <?php if ($item['is_pinned']): ?><small><i aria-hidden="true" class="fa-solid fa-thumbtack"></i> Ghim</small><?php endif; ?>
          <button type="button" hidden data-vm-fav aria-pressed="false" aria-label="Yêu thích <?= h($name) ?>"><i aria-hidden="true" class="fa-regular fa-star"></i></button>
        </div>
        <?php if ($item['safe']): ?>
        <a class="vm-open" href="<?= h($item['url']) ?>"<?= $item['open_new_tab'] ? ' target="_blank" rel="noopener noreferrer"' : '' ?>><?= h($name) ?></a>
        <?php else: ?>
        <strong><?= h($name) ?></strong><span class="vm-warn">Liên kết không hợp lệ</span>
        <?php endif; ?>
        <div class="vm-meta"><?= h($vmGroups[$group][0]) ?>
        <?php if ($item['safe']): ?><i aria-hidden="true" class="fa-solid <?= $item['open_new_tab'] ? 'fa-arrow-up-right-from-square' : 'fa-arrow-right' ?>"></i><?php endif; ?></div>
    </article>
<?php endforeach; ?>
</div>
<div class="vm-blank" id="vm-empty" hidden><p></p><button type="button">Xem tất cả tiện ích</button></div>
<p role="status" class="vm-warn" id="vm-storage" hidden>Trình duyệt chỉ giữ mục yêu thích đến khi đóng trang này.</p>
<?php endif; ?>
</section>
<?php endif; vkv_module_end(); require_once __DIR__ . '/includes/footer.php'; ?>
