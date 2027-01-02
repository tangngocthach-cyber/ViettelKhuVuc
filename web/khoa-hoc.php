<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_courses_enabled')) redirect('/index.php');

if (!is_customer_logged_in()) {
    $_SESSION['login_redirect'] = '/khoa-hoc.php';
    redirect('/tai-khoan-dang-nhap.php');
}
if (!has_course_access()) {
    $page_title = 'Khóa học trực tuyến - ' . get_setting('site_name');
    require_once __DIR__ . '/includes/header.php';
    echo '<div class="container py-5 text-center"><h1>Chưa được cấp quyền</h1><p class="text-muted">Tài khoản của bạn chưa được quản trị viên cấp quyền xem Khóa học trực tuyến. Vui lòng liên hệ ' . h(get_setting('admin_phone')) . ' để được hỗ trợ.</p><a href="/index.php" class="btn btn-vt">Về trang chủ</a></div>';
    require_once __DIR__ . '/includes/footer.php';
    exit;
}

$page_title = 'Khóa học trực tuyến - ' . get_setting('site_name');
$courses = $pdo->query("SELECT id, title, description, thumbnail FROM courses WHERE status = 1 ORDER BY created_at DESC, id DESC")->fetchAll();

$myProgress = [];
$stats = $pdo->prepare('SELECT c.course_id, COUNT(DISTINCT l.id) AS total, COUNT(DISTINCT p.lesson_id) AS done
    FROM course_chapters c
    JOIN courses co ON co.id=c.course_id AND co.status=1
    JOIN course_lessons l ON l.chapter_id=c.id
    LEFT JOIN course_lesson_progress p ON p.lesson_id=l.id AND p.customer_id=?
    GROUP BY c.course_id');
$stats->execute([$_SESSION['customer_id']]);
foreach ($stats->fetchAll() as $row) {
    $row['percent'] = (int)$row['done'] === (int)$row['total'] ? 100 : min(99, round($row['done']*100/$row['total']));
    $myProgress[$row['course_id']] = $row;
}

require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-learning.php';
$ongoing = $finished = 0;
$resume = null;
foreach ($courses as $course) {
    $row = $myProgress[$course['id']] ?? null;
    if (!$row || !$row['done']) continue;
    if ($row['percent'] === 100) {
        $finished++;
    } else {
        $ongoing++;
        if (!$resume || $row['percent'] > $myProgress[$resume['id']]['percent']) $resume = $course;
    }
}
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('courses', 'Khóa học trực tuyến', 'fa-book-open');
?>
<link rel="stylesheet" href="/assets/css/vkv-learning.css?v=20261221">
<link rel="stylesheet" href="/assets/css/vkv-study.css?v=20261223">
<section class="vkv-learn vs-app" aria-label="Danh mục khóa học">
  <?php if ($courses): ?>
    <div class="vs-summary">
      <div><strong><?= count($courses) ?></strong>Khóa học</div>
      <div><strong><?= $ongoing ?></strong>Đang học</div>
      <div><strong><?= $finished ?></strong>Hoàn thành</div>
    </div>
    <?php if ($resume): $p = $myProgress[$resume['id']]; ?>
      <section class="vs-spot">
        <div>
          <div class="vl-kicker">Học tiếp · Còn <?= (int)$p['total'] - (int)$p['done'] ?> bài</div>
          <h2><?= h($resume['title']) ?></h2>
          <div class="vl-between"><small><?= (int)$p['done'] ?> / <?= (int)$p['total'] ?> bài hoàn thành</small><strong><?= (int)$p['percent'] ?>%</strong></div>
          <progress aria-label="Tiến độ khóa đang học" max="<?= (int)$p['total'] ?>" value="<?= (int)$p['done'] ?>"></progress>
        </div>
        <a href="/khoa-hoc-chi-tiet.php?id=<?= (int)$resume['id'] ?>#vl-lesson" class="vl-action">Bài chưa hoàn thành <i class="fa-solid fa-arrow-right" aria-hidden="true"></i></a>
      </section>
    <?php endif;
    $filters = ['ongoing'=>'Đang học', 'new'=>'Chưa học', 'done'=>'Hoàn thành'];
    if (count($courses) > count($myProgress)) $filters['waiting'] = 'Đang cập nhật';
    vkv_learning_filter('Tìm tên hoặc mô tả khóa học', $filters); ?>
    <div class="vs-controls" hidden>
      <select data-vs-sort aria-label="Sắp xếp khóa học">
        <option value="">Mới nhất</option>
        <option value="desc">Tiến độ cao nhất</option>
        <option value="name">Tên khóa học A–Z</option>
      </select>
      <button type="button" class="vl-link" data-vs-compact aria-pressed="false">Thu gọn ảnh</button>
    </div>
    <div class="vl-grid vs-courses" data-vs-list>
      <?php foreach ($courses as $i => $c):
          $p = $myProgress[$c['id']] ?? null;
          $state = !$p ? 'waiting' : ($p['percent'] === 100 ? 'done' : ($p['done'] ? 'ongoing' : 'new'));
          $label = ['waiting'=>'Xem thông tin', 'done'=>'Ôn tập', 'ongoing'=>'Học tiếp', 'new'=>'Bắt đầu học'][$state];
          $link = '/khoa-hoc-chi-tiet.php?id=' . (int)$c['id'];
      ?>
        <article class="vl-panel vl-card" data-vl-item="<?= $state ?>" data-vs-rank="<?= (int)($p['percent'] ?? -1) ?>">
          <div class="vs-cover">
            <i aria-hidden="true" class="fa-solid fa-<?= ['book-open','graduation-cap','layer-group'][$i%3] ?>"></i>
            <?php if (!empty($c['thumbnail'])): ?>
              <img src="<?= h($c['thumbnail']) ?>" loading="<?= $i < 2 ? 'eager' : 'lazy' ?>" decoding="async" alt="">
            <?php endif; ?>
            <span><?= $filters[$state] ?? 'Đang cập nhật' ?></span>
          </div>
          <h2><a href="<?= h($link) ?>"><?= h($c['title']) ?></a></h2>
          <?php if (!empty($c['description'])): ?><p><?= h($c['description']) ?></p><?php endif; ?>
          <div class="vs-course-progress">
            <?php if ($p): ?>
              <div class="vl-between"><small><?= (int)$p['done'] ?> / <?= (int)$p['total'] ?> bài</small><strong><?= (int)$p['percent'] ?>%</strong></div>
              <progress aria-label="Tiến độ khóa học" max="<?= (int)$p['total'] ?>" value="<?= (int)$p['done'] ?>"></progress>
            <?php else: ?><small>Đang cập nhật nội dung.</small><?php endif; ?>
          </div>
          <a class="vl-action <?= $state === 'ongoing' ? '' : 'vl-soft' ?>" href="<?= h($link . ($state === 'ongoing' ? '#vl-lesson' : '')) ?>"><?= $label ?><i class="fa-solid fa-arrow-right" aria-hidden="true"></i></a>
        </article>
      <?php endforeach; ?>
    </div>
  <?php else: ?>
    <div class="vs-empty"><i class="fa-solid fa-book-open" aria-hidden="true"></i><h2>Chưa có khóa học đang mở</h2></div>
  <?php endif; ?>
</section>
<script defer src="/assets/js/vkv-learning.js?v=20261221"></script>
<script defer src="/assets/js/vkv-study.js?v=20261223"></script>
<?php vkv_module_end(); require_once __DIR__ . '/includes/footer.php'; ?>
