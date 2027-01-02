<?php
// UI chung chỉ tải trên các trang học, thi và kết quả. Quyền vẫn kiểm tra tại từng trang.
function vkv_learning_nav(string $page): void {
    ?>
    <link rel="stylesheet" href="/assets/css/vkv-learning.css?v=20261221">
    <script defer src="/assets/js/vkv-learning.js?v=20261221"></script>
    <?php
    // Các trang thi đóng </main> trực tiếp. Khung chung mở đúng một <main>
    // và giữ tiêu đề, biểu mẫu, đồng hồ cùng điều kiện xem điểm tại trang gốc.
    $routes = [
        'e-hoc.php' => ['exams', 'Phòng thi', 'fa-clipboard-check'],
        'e-hoc-lam-bai.php' => ['exam', 'Làm bài', 'fa-pen-to-square'],
        'e-hoc-ket-qua.php' => ['results', 'Kết quả thi', 'fa-chart-column'],
    ];
    $script = basename($_SERVER['SCRIPT_NAME'] ?? '');
    $route = $routes[$script] ?? $routes[basename($_SERVER['SCRIPT_FILENAME'] ?? '')] ?? null;
    if ($route && is_file(__DIR__ . '/vkv-modules.php')) {
        require_once __DIR__ . '/vkv-modules.php';
        echo '<link rel="stylesheet" href="/assets/css/vkv-study.css?v=20261223">';
        vkv_module_start($route[0], $route[1], $route[2]);
        return;
    }
    // Tương thích với các trang đang dùng giao diện cũ.
    $logged = is_customer_logged_in();
    $courses = $logged && is_module_enabled('module_courses_enabled') && has_course_access();
    $exam = $logged && is_module_enabled('module_elearning_enabled') && has_elearning_access();
    $items = [
        'khoa-hoc' => [$courses, 'book-open', 'Khóa học'],
        'e-hoc' => [$exam, 'clipboard-check', 'Phòng thi'],
        'lich-su-hoc-tap' => [$exam, 'clock-rotate-left', 'Lịch sử'],
        'chung-chi-cua-toi' => [$courses, 'award', 'Chứng chỉ'],
    ];
    ?>
    <main class="vkv-learn">
    <?php if ($courses || $exam): ?>
      <nav class="vl-nav" aria-label="Học tập">
        <?php foreach ($items as $slug => [$visible, $icon, $name]): if (!$visible) continue; ?>
          <a href="/<?= $slug ?>.php" <?= $page === $slug ? 'aria-current="page"' : '' ?>><i aria-hidden="true" class="fa-solid fa-<?= $icon ?>"></i><?= $name ?></a>
        <?php endforeach; ?>
      </nav>
    <?php endif;
}

function vkv_learning_intro(string $title, string $sub, string $type, array $metrics = []): void {
    ?>
    <header class="vl-banner">
      <div>
        <div class="vl-kicker"><?= h($type) ?></div>
        <h1><?= h($title) ?></h1>
        <?php if ($sub !== ''): ?><p><?= h($sub) ?></p><?php endif; ?>
      </div>
      <?php if ($metrics): ?>
      <div class="vl-metrics">
        <?php foreach ($metrics as $label => $value): ?>
          <div><strong><?= h((string)$value) ?></strong><?= h($label) ?></div>
        <?php endforeach; ?>
      </div>
      <?php endif; ?>
    </header>
    <?php
}

function vkv_learning_filter(string $label, array $filters): void {
    ?>
    <section class="vl-filters" aria-label="<?= h($label) ?>" hidden data-vl-filter>
      <label class="vl-find">
        <i class="fa-solid fa-magnifying-glass" aria-hidden="true"></i>
        <input type="search" aria-label="<?= h($label) ?>" placeholder="<?= h($label) ?>" autocomplete="off">
      </label>
      <div class="vl-row">
        <?php foreach (['all'=>'Tất cả'] + $filters as $key => $name): ?>
          <button type="button" data-filter="<?= h($key) ?>" aria-pressed="<?= $key === 'all' ? 'true' : 'false' ?>"><?= h($name) ?></button>
        <?php endforeach; ?>
      </div>
      <output aria-live="polite"></output>
      <button type="button" data-vl-clear hidden>Xóa bộ lọc</button>
    </section>
    <?php
}
