<?php
// Both controllers have already enforced their independent module permissions.
if (!isset($vmRows, $vmSales, $vmSignedIn, $vmPrivate) || !is_array($vmRows)) {
    http_response_code(404);
    exit;
}
$vfPath = $vmSales ? '/kho-du-lieu-excel.php' : '/e-tai-lieu.php';
$vfTypes = [
    'pdf' => 'PDF', 'word' => 'Word', 'excel' => 'Excel', 'powerpoint' => 'PowerPoint',
    'video' => 'Video', 'audio' => 'Âm thanh', 'zip' => 'Tệp nén', 'other' => 'Khác',
];
$vfOrder = [
    'newest' => $vmSales ? 'Mới cập nhật' : 'Mới đăng', 'oldest' => 'Cũ nhất',
    'name_asc' => 'Tên A – Z', 'name_desc' => 'Tên Z – A',
    'size' => 'Dung lượng lớn',
];
if ($vmSales) $vfOrder['period'] = 'Kỳ gần nhất';
else $vfOrder += ['updated' => 'Mới cập nhật', 'popular' => 'Tải nhiều'];
if ($vmSignedIn) $vfOrder['last'] = 'Vừa tải về';
$vfModes = ['all' => 'Tất cả', 'pinned' => 'Đã ghim'];
if ($vmSignedIn) $vfModes += ['downloaded' => 'Đã tải', 'unread' => 'Chưa tải'];
if ($vmSales) $vfModes['revised'] = 'Có bản mới';
else $vfModes['multi'] = 'Nhiều tệp';

$vfInput = static function ($key, $default = '') {
    $value = $_GET[$key] ?? $default;
    return is_string($value) && strlen($value) <= 600 ? trim($value) : $default;
};
$vfFold = static function ($text) {
    return strtolower(remove_vietnamese_accents(preg_replace('/\p{Mn}+/u', '', $text) ?? ''));
};
$vfQ = $vfInput('q');
$vfSort = $vfInput('sort', 'newest');
if (!isset($vfOrder[$vfSort])) $vfSort = 'newest';
$vfMode = $vfInput('scope', 'all');
if (!isset($vfModes[$vfMode])) $vfMode = 'all';
$vfTotals = array_fill_keys(array_keys($vfModes), 0);
$vfCategory = $vfInput('cat');
$vfType = $vfInput('type');
$vfMonth = (int)$vfInput('month');
$vfYear = (int)$vfInput('year');
if ($vfMonth < 1 || $vfMonth > 12) $vfMonth = 0;
if (!$vmSales && $vfCategory === '0') $vfCategory = '';
$vfCategories = $vfYears = $vfKinds = [];
$vfTokens = preg_split('/\s+/u', $vfFold($vfQ), -1, PREG_SPLIT_NO_EMPTY);
foreach ($vmRows as &$f) {
    $f['label'] = trim((string)($f['category_name'] ?? '')) ?: 'Chưa phân loại';
    $f['group'] = $vmSales ? (string)$f['label'] : (string)($f['category_id'] ?: -1);
    $vfCategories[$f['group']] = $f['label'];
    $f['stamp'] = strtotime($f['updated_at'] ?? $f['created_at'] ?? '') ?: 0;
    $f['newest'] = $vmSales ? $f['stamp'] : (strtotime($f['created_at'] ?? '') ?: 0);
    $f['last'] = strtotime($f['last_download'] ?? '') ?: 0;
    $f['month'] = $vmSales ? (int)$f['period_month'] : ($f['newest'] ? (int)date('n', $f['newest']) : 0);
    $f['year'] = $vmSales ? (int)$f['period_year'] : ($f['newest'] ? (int)date('Y', $f['newest']) : 0);
    if ($f['month'] < 1 || $f['month'] > 12) $f['month'] = 0;
    if ($f['year'] > 0) $vfYears[$f['year']] = $f['year'];
    $f['period'] = $f['year'] * 100 + $f['month'];
    $f['pinned'] = !empty($f['is_pinned']) ? 1 : 0;
    $f['popular'] = (int)($f['download_count'] ?? 0);
    $f['mine'] = $vmSignedIn ? (int)($f['my_count'] ?? 0) : 0;
    $f['updated'] = $f['stamp'];
    $f['size'] = array_sum(array_column($f['attachments'], 'size'));
    $f['kinds'] = array_values(array_unique(array_column($f['attachments'], 'type')));
    foreach ($f['kinds'] as $key) $vfKinds[$key] = $vfTypes[$key] ?? 'Khác';
    $f['modes'] = ['all'];
    if ($f['pinned']) $f['modes'][] = 'pinned';
    if ($vmSignedIn) $f['modes'][] = $f['mine'] ? 'downloaded' : 'unread';
    if ($vmSales && $f['mine'] && strtotime($f['version_date'] ?? '') > $f['last']) $f['modes'][] = 'revised';
    if (!$vmSales && count($f['attachments']) > 1) $f['modes'][] = 'multi';
    foreach ($f['modes'] as $key) ++$vfTotals[$key];
    $f['key'] = $vfFold($f['title']);
    $f['search'] = $vfFold(implode(' ', [
        $f['title'], $f['description'] ?? '', $f['label'],
        implode(' ', array_column($f['attachments'], 'name')), implode(' ', $f['kinds']),
        $f['version_note'] ?? '', $f['year'], $f['month'] . '/' . $f['year'],
    ]));
}
unset($f);
ksort($vfKinds);
krsort($vfYears, SORT_NUMERIC);
natcasesort($vfCategories);
if (!isset($vfCategories[$vfCategory])) $vfCategory = '';
if (!isset($vfKinds[$vfType])) $vfType = '';
if (!isset($vfYears[$vfYear])) $vfYear = 0;
$vfCount = 0;
foreach ($vmRows as &$f) {
    $f['visible'] = in_array($vfMode, $f['modes'], true)
        && ($vfCategory === '' || $vfCategory === $f['group'])
        && ($vfType === '' || in_array($vfType, $f['kinds'], true))
        && (!$vfMonth || $f['month'] === $vfMonth)
        && (!$vfYear || $f['year'] === $vfYear);
    foreach ($vfTokens as $term) {
        if (strpos($f['search'], $term) === false) { $f['visible'] = false; break; }
    }
    if ($f['visible']) ++$vfCount;
}
unset($f);
usort($vmRows, static function ($a, $b) use ($vfSort) {
    if ($vfSort === 'newest' && $a['pinned'] !== $b['pinned']) return $b['pinned'] <=> $a['pinned'];
    if ($vfSort === 'name_asc') $order = strnatcasecmp($a['key'], $b['key']);
    elseif ($vfSort === 'name_desc') $order = strnatcasecmp($b['key'], $a['key']);
    elseif ($vfSort === 'oldest') $order = $a['newest'] <=> $b['newest'];
    else $order = $b[$vfSort] <=> $a[$vfSort];
    return $order ?: ((int)$b['id'] <=> (int)$a['id']);
});
$vfSelect = static function ($name, $title, $choices, $selected, $placeholder = null) { ?>
  <label><span><?= h($title) ?></span>
    <select name="<?= h($name) ?>">
      <?php if ($placeholder !== null): ?><option value=""><?= h($placeholder) ?></option><?php endif; ?>
      <?php foreach ($choices as $key => $label): ?>
        <option value="<?= h((string)$key) ?>"<?= (string)$selected === (string)$key ? ' selected' : '' ?>><?= h((string)$label) ?></option>
      <?php endforeach; ?>
    </select>
  </label>
<?php };
$vfActions = static function ($file, $name) { ?>
  <div class="vf-actions">
    <?php if ($file['view']): ?>
      <a class="vf-btn" href="<?= h($file['view']) ?>" aria-label="<?= h('Xem trước ' . $name) ?>"><i class="fa-solid fa-eye" aria-hidden="true"></i> Xem</a>
    <?php endif; ?>
    <a class="vf-btn vf-primary" href="<?= h($file['get']) ?>" aria-label="<?= h('Tải xuống ' . $name) ?>"><i class="fa-solid fa-download" aria-hidden="true"></i> Tải xuống</a>
  </div>
<?php };
?>
<section class="vf" data-vf-list>
  <?php if (!$vmPrivate): ?>
    <p class="vf-public"><i class="fa-solid fa-globe"></i> Bạn đang xem tài liệu công khai. Tài liệu nội bộ chỉ hiện với tài khoản được cấp quyền thư viện.</p>
  <?php endif; ?>
  <form class="vf-filter" action="<?= $vfPath ?>" method="get">
    <div class="vf-search">
      <label>
        <i class="fa-solid fa-magnifying-glass" aria-hidden="true"></i>
        <input name="q" type="search" aria-label="Tìm kiếm" placeholder="<?= $vmSales ? 'Tìm tệp dữ liệu…' : 'Tìm tài liệu…' ?>" value="<?= h($vfQ) ?>" maxlength="150">
      </label>
      <button class="vf-btn vf-primary vf-submit" type="submit">Tìm</button>
      <button class="vf-btn vf-primary" type="button" data-vf-expand aria-controls="vf-detail" aria-expanded="false" hidden><i class="fa-solid fa-sliders" aria-hidden="true"></i> Bộ lọc<span></span></button>
    </div>
    <div class="vf-controls" id="vf-detail">
      <?php
      $vfSelect('cat', $vmSales ? 'Loại dữ liệu' : 'Danh mục', $vfCategories, $vfCategory, 'Tất cả');
      $vfSelect('type', 'Định dạng', $vfKinds, $vfType, 'Mọi loại');
      $vfSelect('month', $vmSales ? 'Tháng báo cáo' : 'Tháng đăng', array_combine(range(1, 12), range(1, 12)), $vfMonth, 'Mọi tháng');
      $vfSelect('year', $vmSales ? 'Năm báo cáo' : 'Năm đăng', $vfYears, $vfYear, 'Mọi năm');
      $vfSelect('sort', 'Sắp xếp', $vfOrder, $vfSort);
      ?>
      <a class="vf-btn" href="<?= $vfPath ?>" data-vf-reset><i class="fa-solid fa-rotate-left" aria-hidden="true"></i> Xóa lọc</a>
    </div>
    <div class="vf-chips" role="group" aria-label="Lọc nhanh">
      <?php foreach ($vfModes as $key => $label): ?>
        <label>
          <input type="radio" name="scope" value="<?= $key ?>"<?= $key === $vfMode ? ' checked' : '' ?>>
          <span><?= h($label) ?> <b><?= $vfTotals[$key] ?></b></span>
        </label>
      <?php endforeach; ?>
    </div>
  </form>
  <div class="vf-line vf-count">
    <span role="status" aria-live="polite"><strong data-vf-count><?= $vfCount ?></strong> / <?= count($vmRows) ?> <?= $vmSales ? 'tệp dữ liệu' : 'tài liệu' ?></span>
    <span><?= $vmSales ? 'Chỉ hiển thị bản mới nhất' : 'Tìm được cả tên tệp đính kèm' ?></span>
  </div>
  <div class="vf-list">
    <?php foreach ($vmRows as $f):
      $vfFiles = $f['attachments'];
      $vfFirst = $vfFiles[0] ?? null;
      $vfKind = $vfFirst['type'] ?? 'other';
      $vfDate = $vmSales ? $f['updated'] : $f['newest'];
      $vfRevision = in_array('revised', $f['modes'], true);
    ?>
    <article class="vf-row" data-id="<?= (int)$f['id'] ?>" data-q="<?= h($f['search']) ?>"
      data-cat="<?= h($f['group']) ?>" data-type="<?= h(implode(' ', $f['kinds'])) ?>"
      data-scope="<?= h(implode(' ', $f['modes'])) ?>" data-name="<?= h($f['key']) ?>"
      <?php foreach (['month','year','pinned','newest','updated','popular','period','size','last'] as $field): ?>
        data-<?= $field ?>="<?= (int)$f[$field] ?>"
      <?php endforeach; ?><?= !$f['visible'] ? ' hidden' : '' ?>>
      <div class="vf-symbol" data-kind="<?= h($vfKind) ?>">
        <i class="fa-solid <?= h(document_icon($vfKind)) ?>" aria-hidden="true"></i>
      </div>
      <div class="vf-info">
        <div class="vf-meta">
          <?php if ($f['pinned']): ?><b><i class="fa-solid fa-thumbtack"></i> Ghim</b><?php endif; ?>
          <?php if ($vfRevision): ?><b>Có bản mới</b>
          <?php elseif ($vfDate && $vfDate <= time() && $vfDate > time() - 604800): ?><b>Mới</b><?php endif; ?>
          <?php if ($vmSales && $f['year']): ?><strong>Kỳ <?= $f['month'] ? sprintf('%02d/', $f['month']) : '' ?><?= $f['year'] ?></strong><?php endif; ?>
          <span><?= h($f['label']) ?></span>
          <?php if (!$vmSales && $f['access_level'] !== 'public'): ?><span><i class="fa-solid fa-lock"></i> Nội bộ</span><?php endif; ?>
        </div>
        <h2><?= h($f['title']) ?></h2>
        <?php if (trim((string)($f['description'] ?? '')) !== ''): ?><p><?= h($f['description']) ?></p><?php endif; ?>
        <div class="vf-meta">
          <?php if ($vmSales && !empty($f['version_number'])): ?><strong>v<?= (int)$f['version_number'] ?></strong><?php endif; ?>
          <?php if ($vfFirst): ?><span><?= count($vfFiles) > 1 ? count($vfFiles) . ' tệp' : h($vfTypes[$vfKind] ?? 'Khác') ?></span><?php endif; ?>
          <?php if ($f['size']): ?><span><?= h(format_file_size($f['size'])) ?></span><?php endif; ?>
          <?php if ($vfDate): ?><span><?= $vmSales ? 'Cập nhật' : 'Đăng' ?> <?= date('d/m/Y', $vfDate) ?></span><?php endif; ?>
          <?php if (!$vmSales): ?><span><?= (int)$f['view_count'] ?> lượt xem</span><span><?= $f['popular'] ?> lượt tải</span><?php endif; ?>
        </div>
        <?php if ($vmSales && !empty($f['version_note']) && $f['version_number'] > 1): ?>
          <p class="vf-note"><?= h($f['version_note']) ?></p>
        <?php endif; ?>
        <?php if ($f['mine']): ?>
          <p class="vf-history"><i class="fa-solid fa-check"></i> Bạn đã tải <?= $f['mine'] ?> lần<?= $f['last'] ? ' · Gần nhất ' . date('d/m/Y H:i', $f['last']) : '' ?></p>
        <?php elseif ($vmSales): ?><p class="vf-history">Bạn chưa tải tệp này</p><?php endif; ?>
      </div>
      <?php if (count($vfFiles) > 1): ?>
        <details class="vf-files">
          <summary>Chọn trong <?= count($vfFiles) ?> tệp <i class="fa-solid fa-chevron-down"></i></summary>
          <?php foreach ($vfFiles as $part): ?>
            <div class="vf-part">
              <div><strong><?= h($part['name']) ?></strong>
                <small><?= h($vfTypes[$part['type']] ?? 'Khác') ?> · <?= h(format_file_size($part['size'])) ?></small>
              </div>
              <?php $vfActions($part, $part['name']); ?>
            </div>
          <?php endforeach; ?>
        </details>
      <?php elseif ($vfFirst): ?>
        <?php $vfActions($vfFirst, $f['title']); ?>
      <?php else: ?><span>Chưa có tệp</span><?php endif; ?>
    </article>
    <?php endforeach; ?>
  </div>
  <div class="vf-empty"<?= $vfCount ? ' hidden' : '' ?>>
    <i class="fa-solid fa-folder-open"></i>
    <h2><?= $vmRows ? 'Không tìm thấy kết quả phù hợp' : 'Chưa có tài liệu để hiển thị' ?></h2>
    <?php if ($vmRows): ?><a class="vf-btn" href="<?= $vfPath ?>" data-vf-reset>Xóa bộ lọc</a><?php endif; ?>
  </div>
</section>
