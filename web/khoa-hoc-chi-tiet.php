<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_courses_enabled')) redirect('/index.php');
require_customer_login();
if (!has_course_access()) {
    $page_title = 'Khóa học trực tuyến - ' . get_setting('site_name');
    require_once __DIR__ . '/includes/header.php';
    echo '<div class="container py-5 text-center"><h1>Chưa được cấp quyền</h1><p class="text-muted">Tài khoản của bạn chưa được quản trị viên cấp quyền xem Khóa học trực tuyến. Vui lòng liên hệ ' . h(get_setting('admin_phone')) . ' để được hỗ trợ.</p><a href="/index.php" class="btn btn-vt">Về trang chủ</a></div>';
    require_once __DIR__ . '/includes/footer.php';
    exit;
}

$courseId = (int)($_GET['id'] ?? 0);
$stmt = $pdo->prepare("SELECT * FROM courses WHERE id = ? AND status = 1");
$stmt->execute([$courseId]);
$course = $stmt->fetch();
if (!$course) redirect('/khoa-hoc.php');

$customerId = (int)$_SESSION['customer_id'];

$chStmt = $pdo->prepare("SELECT id, title FROM course_chapters WHERE course_id = ? ORDER BY sort_order ASC, id ASC");
$chStmt->execute([$courseId]);
$chapters = $chStmt->fetchAll();

$lStmt = $pdo->prepare('SELECT l.id, l.chapter_id, l.title, l.lesson_type, l.content_url, l.file_path, l.quiz_id,
    (SELECT p.lesson_id FROM course_lesson_progress p WHERE p.lesson_id = l.id AND p.customer_id = ? LIMIT 1) AS completed
    FROM course_lessons l JOIN course_chapters c ON l.chapter_id=c.id
    WHERE c.course_id=? ORDER BY c.sort_order,c.id,l.sort_order,l.id');
$lStmt->execute([$customerId, $courseId]);
$allLessons = $lStmt->fetchAll();
$byChapter = $completedIds = [];
foreach ($allLessons as $l) {
    $byChapter[$l['chapter_id']][] = $l;
    if ($l['completed'] !== null) $completedIds[(int)$l['id']] = true;
}
foreach ($chapters as &$ch) $ch['lessons'] = $byChapter[$ch['id']] ?? [];
unset($ch);

$currentLessonId = (int)($_GET['lesson'] ?? 0);
$currentLesson = null;
foreach ($allLessons as $l) {
    if ($l['id'] == $currentLessonId) { $currentLesson = $l; break; }
}
if (!$currentLesson && $allLessons) {
    foreach ($allLessons as $l) {
        if (!isset($completedIds[(int)$l['id']])) { $currentLesson = $l; break; }
    }
    $currentLesson ??= $allLessons[0];
}

$progress = ['total'=>count($allLessons), 'done'=>count($completedIds)];
$progress['percent'] = !$allLessons ? 0 : ($progress['done'] === $progress['total'] ? 100 : min(99, round($progress['done']*100/$progress['total'])));
$certStmt = $pdo->prepare("SELECT certificate_code FROM certificates WHERE customer_id = ? AND course_id = ? ORDER BY issued_at DESC, id DESC LIMIT 1");
$certStmt->execute([$customerId, $courseId]);
$myCertificate = $certStmt->fetch();

$page_title = $course['title'];
require_once __DIR__ . '/includes/header.php';
$lessonTypeLabel = ['video'=>'Video','pdf'=>'PDF','word'=>'Word','excel'=>'Excel','slide'=>'Slide','quiz'=>'Bài kiểm tra'];
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('lesson', $course['title'], 'fa-book-open');
$lessonLink = static fn($id) => '/khoa-hoc-chi-tiet.php?id='.$courseId.'&lesson='.(int)$id.'#vl-lesson';
$currentIndex = $currentLesson ? array_search($currentLesson['id'],array_column($allLessons,'id'),true) : 0;
?>
<link rel="stylesheet" href="/assets/css/vkv-learning.css?v=20261221">
<link rel="stylesheet" href="/assets/css/vkv-study.css?v=20261223">
<section class="vkv-learn vs-app" aria-label="Nội dung khóa học">
<div class="vs-progress">
  <div class="vl-between">
    <a class="vl-link" href="/khoa-hoc.php"><i class="fa-solid fa-arrow-left" aria-hidden="true"></i>Tất cả khóa học</a>
    <span><?= count($chapters) ?> chương</span>
  </div>
  <?php if (!empty($course['description'])): ?>
    <details><summary>Giới thiệu khóa học</summary><p><?= h($course['description']) ?></p></details>
  <?php endif; ?>
  <div class="vl-between">
    <span><?= $progress['done'] ?> / <?= $progress['total'] ?> bài hoàn thành</span>
    <strong><?= (int)$progress['percent'] ?>%</strong>
  </div>
  <progress aria-label="Tiến độ khóa học" max="100" value="<?= (int)$progress['percent'] ?>"></progress>
</div>
<?php if ($myCertificate): ?>
  <div class="vl-panel vl-between">
    <strong>Đã cấp chứng chỉ hoàn thành khóa học</strong>
    <a class="vl-action vl-soft" href="/xac-thuc-chung-chi.php?code=<?= rawurlencode($myCertificate['certificate_code']) ?>">Xem chứng chỉ</a>
  </div>
<?php elseif (!empty($course['certificate_template_id']) && ($course['certificate_mode'] ?? 'pass_exam') === 'pass_exam'):
    $cutoff = (int)($course['pass_score_percent'] ?? 0); ?>
  <p class="vl-note"><strong>Điều kiện cấp chứng chỉ</strong> · Hoàn thành tất cả bài học và đạt yêu cầu từng bài thi.
    <?= $cutoff >= 1 && $cutoff <= 100 ? 'Điểm cuối khóa tối thiểu '.$cutoff.'%.' : 'Liên hệ quản trị viên để xác nhận ngưỡng điểm cuối khóa.' ?>
  </p>
<?php endif; ?>

<?php if (!$currentLesson): ?>
  <div class="vs-empty"><i class="fa-solid fa-book-open" aria-hidden="true"></i><h2>Khóa học chưa có nội dung</h2></div>
<?php else: ?>
<div class="vl-study">
  <aside class="vl-panel vl-chapters" id="vl-chapters">
    <h2>Mục lục khóa học</h2>
    <div class="vs-lookup" data-vs-lookup hidden>
      <label class="vl-find"><i class="fa-solid fa-magnifying-glass" aria-hidden="true"></i>
        <input type="search" autocomplete="off" aria-label="Tìm chương hoặc bài học" placeholder="Tìm chương, bài học">
      </label>
      <label><input type="checkbox"> Chưa hoàn thành</label>
      <output aria-live="polite"></output>
      <button type="button" class="vl-link" hidden>Xóa bộ lọc</button>
    </div>
    <?php foreach ($chapters as $index => $ch):
        $hasCurrent = $currentLesson['chapter_id'] == $ch['id'];
        $total = count($ch['lessons']);
        $done = count(array_filter($ch['lessons'], static fn($l) => $l['completed'] !== null));
    ?>
      <details <?= $hasCurrent ? 'open' : '' ?>>
        <summary>Chương <?= $index+1 ?> · <?= h($ch['title']) ?> <small>(<?= $done ?>/<?= $total ?>)</small></summary>
        <?php if ($total): ?><progress aria-label="Tiến độ chương <?= $index+1 ?>" max="<?= $total ?>" value="<?= $done ?>"></progress><?php endif; ?>
        <?php foreach ($ch['lessons'] as $i => $l):
            $active = $currentLesson['id'] == $l['id'];
            $doneLesson = $l['completed'] !== null;
        ?>
        <a data-vs-done="<?= $doneLesson ? '1' : '0' ?>" href="<?= h($lessonLink($l['id'])) ?>" <?= $active ? 'aria-current="step"' : '' ?>>
          <span><?= $index+1 ?>.<?= $i+1 ?> · <?= h($l['title']) ?></span>
          <small><?= h($lessonTypeLabel[$l['lesson_type']] ?? 'Tài liệu') ?> · <?= $doneLesson ? '✓ Đã học' : 'Chưa hoàn thành' ?></small>
        </a>
        <?php endforeach; ?>
      </details>
    <?php endforeach; ?>
    <a class="vl-link vl-mobile" href="#vl-lesson">Quay lại bài học</a>
  </aside>
  <article class="vl-panel" id="vl-lesson">
    <div class="vl-between">
      <span class="vl-tag">Bài <?= $currentIndex+1 ?> / <?= count($allLessons) ?> · <?= h($lessonTypeLabel[$currentLesson['lesson_type']] ?? 'Tài liệu') ?></span>
      <button type="button" data-vl-focus hidden class="vl-link" aria-pressed="false">Học tập trung</button>
      <a class="vl-link vl-mobile" href="#vl-chapters">Mục lục</a>
    </div>
    <h2><?= h($currentLesson['title']) ?></h2>
    <?php $isDone = $currentLesson['completed'] !== null; ?>
        <?php if ($currentLesson['lesson_type'] === 'video' && $currentLesson['content_url']): ?>
          <?= render_video_embed($currentLesson['content_url']) ?>
        <?php elseif ($currentLesson['lesson_type'] === 'quiz' && $currentLesson['quiz_id']): ?>
          <p>Bài kiểm tra bắt buộc để hoàn thành bài học này.</p>
          <a href="/e-hoc-lam-bai.php?id=<?= (int)$currentLesson['quiz_id'] ?>" class="vl-action" >Làm bài kiểm tra</a>
        <?php elseif ($currentLesson['file_path']): ?>
          <?php if (in_array($currentLesson['lesson_type'], ['slide','word'], true)): ?>
            <a href="<?= h($currentLesson['file_path']) ?>" download class="btn btn-outline-danger">Tải tài liệu để xem trên thiết bị</a>
          <?php else: ?>
            <?= render_document_preview($currentLesson['file_path'], $currentLesson['lesson_type'], true) ?>
          <?php endif; ?>
        <?php else: ?>
          <p class="text-muted">Chưa có nội dung.</p>
        <?php endif; ?>


    <div class="vl-divider vl-row">
        <?php $recheck = $isDone && $progress['total'] === $progress['done'] && !empty($currentLesson['quiz_id']) && $currentLesson['lesson_type']==='quiz' && !$myCertificate && !empty($course['certificate_template_id']) && in_array($course['certificate_mode'] ?? 'pass_exam', ['complete_only','pass_exam'], true); ?>
        <?php if (!$isDone || $recheck): ?>
        <button type="button" class="vl-action btn-complete-lesson" data-vs-token="<?= h(csrf_token()) ?>" data-lesson-id="<?= (int)$currentLesson['id'] ?>" data-course-id="<?= $courseId ?>"><?= $recheck ? 'Cập nhật điểm và xét lại chứng chỉ' : 'Đánh dấu đã hoàn thành' ?></button>
        <div role="status" aria-live="polite" data-vs-feedback></div>
        <?php else: ?>
          <span class="text-success"><i class="fa-solid fa-circle-check me-1"></i>Đã hoàn thành</span>
        <?php endif; ?>

    </div>
    <div class="vl-between">
      <?php if (isset($allLessons[$currentIndex-1])): ?>
        <a class="vl-link" href="<?= h($lessonLink($allLessons[$currentIndex-1]['id'])) ?>">← Bài trước</a>
      <?php endif; ?>
      <?php if (isset($allLessons[$currentIndex+1])): ?>
        <a class="vl-link" href="<?= h($lessonLink($allLessons[$currentIndex+1]['id'])) ?>">Bài tiếp theo →</a>
      <?php else: ?>
        <a class="vl-link" href="/khoa-hoc.php">Tất cả khóa học</a>
      <?php endif; ?>
    </div>
  </article>
</div>
<?php endif; ?>
</section>
<script defer src="/assets/js/vkv-learning.js?v=20261221"></script>
<script defer src="/assets/js/vkv-study.js?v=20261223"></script>
<?php vkv_module_end(); require_once __DIR__ . '/includes/footer.php'; ?>
