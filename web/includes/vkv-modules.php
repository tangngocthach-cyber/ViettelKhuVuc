<?php
/** Shared presentation only. Each endpoint enforces its own access policy. */
function vkv_module_start(string $key, string $title, string $icon): void {
    global $pdo;
    $signed = is_customer_logged_in();
    // Older mobile builds establish an app session but send no URL flags.
    $embedded = ($_GET['app'] ?? null) === '1' ||
        (!isset($_GET['app']) && $signed && ($_SESSION['platform'] ?? '') === 'app');
    $theme = ($_GET['giao_dien'] ?? '') === 'toi' ? 'dark' : 'light';
    $exam = in_array($key, ['exams','exam','results'], true);
    $active = ['lesson'=>'courses','exam'=>'exams','results'=>'exams','reader'=>'library'][$key] ?? $key;
    $tabs = [];
    if (is_module_enabled('module_documents_enabled')) $tabs['library'] = ['e-tai-lieu','folder-open','Tài liệu'];
    if ($signed) {
        if (is_module_enabled('module_excel_warehouse_enabled') && has_excel_warehouse_access())
            $tabs['sales'] = ['kho-du-lieu-excel','chart-column','Dữ liệu'];
        $courses = is_module_enabled('module_courses_enabled');
        if ($courses && has_course_access()) $tabs['courses'] = ['khoa-hoc','book-open','Khóa học'];
        if (is_module_enabled('module_elearning_enabled') && has_elearning_access()) {
            $tabs['exams'] = ['e-hoc','clipboard-check','Phòng thi'];
            $tabs['history'] = ['lich-su-hoc-tap','clock-rotate-left','Lịch sử học'];
        }
        if ($courses) $tabs['certificates'] = ['chung-chi-cua-toi','award','Chứng chỉ'];
        if (is_module_enabled('module_internal_links_enabled')) {
            $access = $pdo->prepare('SELECT internal_links_access FROM customers WHERE id = ?');
            $access->execute([(int)$_SESSION['customer_id']]);
            if ($access->fetchColumn()) $tabs['tools'] = ['tien-ich-noi-bo','grip','Tiện ích'];
        }
    }
    ?>
    <script>
    document.documentElement.classList.add('vm-page'<?= $embedded ? ",'vm-app'" : '' ?>);
    <?php if ($embedded && isset($_GET['giao_dien'])): ?>
    document.documentElement.dataset.theme = '<?= $theme ?>';
    <?php elseif ($embedded): ?>
    if (window.matchMedia('(prefers-color-scheme: dark)').matches) document.documentElement.dataset.theme = 'dark';
    <?php endif ?>
    </script>
    <link rel="stylesheet" href="/assets/css/vkv-modules.css?v=20261223.1">
    <script src="/assets/js/vkv-modules.js?v=20261223.1" defer></script>
    <main class="vm-shell<?= $exam ? ' vkv-learn' : '' ?>" data-module="<?= h($key) ?>">
    <?php if (!$exam): ?>
    <h1 class="vm-title"><span><i class="fa-solid <?= h($icon) ?>" aria-hidden="true"></i></span><?= h($title) ?></h1>
    <?php endif; ?>
    <?php if (count($tabs) > 1 && $key !== 'exam'): ?>
    <nav aria-label="Không gian làm việc" class="vm-tabs">
        <?php foreach ($tabs as $id => [$route, $symbol, $label]): ?>
        <a href="/<?= $route ?>.php<?= $embedded ? '?app=1&amp;giao_dien='.($theme==='dark'?'toi':'sang') : '' ?>"<?= $active === $id ? ' aria-current="page"' : '' ?>><i class="fa-solid fa-<?= $symbol ?>" aria-hidden="true"></i><?= $label ?></a>
        <?php endforeach; ?>
    </nav>
    <?php endif;
}

function vkv_module_end(): void {
    echo '</main>';
}
