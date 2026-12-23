<?php
require_once __DIR__ . '/includes/functions.php';
if (!is_module_enabled('module_elearning_enabled')) redirect('/index.php');
require_customer_login();
if (!has_elearning_access()) redirect('/e-hoc.php');

$page_title = 'Lịch sử học tập - ' . get_setting('site_name');
$customerId = (int)$_SESSION['customer_id'];

// Toàn bộ bài thi/khảo sát đang hoạt động
$quizzes = $pdo->query("SELECT id, title, type, max_attempts FROM quizzes WHERE status = 1 ORDER BY created_at DESC, id DESC")->fetchAll();

$stmt = $pdo->prepare('SELECT r.id, r.quiz_id, r.attempt_number, r.score, r.total_questions, r.is_passed, r.time_taken_seconds, r.created_at
    FROM quiz_responses r JOIN quizzes q ON q.id=r.quiz_id
    WHERE r.customer_id = ? AND q.status = 1 ORDER BY r.created_at DESC, r.id DESC');
$stmt->execute([$customerId]);
$byQuiz = [];
foreach ($stmt->fetchAll() as $row) $byQuiz[$row['quiz_id']][] = $row;
$history = [];
$lastAttempt = null;
foreach ($quizzes as $quiz) {
    $attempts = $byQuiz[$quiz['id']] ?? [];
    if ($attempts && ($lastAttempt === null ||
        [$attempts[0]['created_at'], (int)$attempts[0]['id']] >
        [$lastAttempt['created_at'], (int)$lastAttempt['id']])) {
        $lastAttempt = $attempts[0] + ['title' => $quiz['title']];
    }
    $best = null;
    foreach ($attempts as $attempt) {
        if ($attempt['score'] !== null && $attempt['total_questions'] > 0 && ($best === null ||
            $attempt['score'] * $best['total_questions'] > $best['score'] * $attempt['total_questions'])) {
            $best = $attempt;
        }
    }
    $history[] = [
        'quiz' => $quiz, 'attempts' => $attempts, 'attempt_count' => count($attempts),
        'best' => $best,
    ];
}
$duration = static function ($seconds): string {
    if ($seconds === null) return '—';
    $t = max(0, (int)$seconds);
    return ($t >= 3600 ? intdiv($t,3600).':' : '') . sprintf('%02d:%02d', intdiv($t,60)%60, $t%60);
};

require_once __DIR__ . '/includes/header.php';
require_once __DIR__ . '/includes/vkv-learning.php';
require_once __DIR__ . '/includes/vkv-modules.php';
vkv_module_start('history', 'Lịch sử học tập', 'fa-clock-rotate-left');
?>
<link rel="stylesheet" href="/assets/css/vkv-learning.css?v=20261221">
<link rel="stylesheet" href="/assets/css/vkv-study.css?v=20261223">
<section class="vkv-learn vs-app" aria-label="Kết quả cá nhân">
<?php if ($history): ?>
  <div class="vs-summary">
    <div><strong><?= count($byQuiz) ?></strong>Đã tham gia</div>
    <div><strong><?= count($quizzes)-count($byQuiz) ?></strong>Chưa làm</div>
    <div><strong><?= array_sum(array_map('count', $byQuiz)) ?></strong>Lượt nộp</div>
  </div>
  <?php if ($lastAttempt): ?>
    <section class="vs-spot">
      <div>
        <div class="vl-kicker">Lần nộp gần nhất</div>
        <h2><?= h($lastAttempt['title']) ?></h2>
        <small><?= h(date('d/m/Y · H:i', strtotime($lastAttempt['created_at']))) ?> · Lượt <?= (int)$lastAttempt['attempt_number'] ?></small>
      </div>
      <a class="vl-action" href="/e-hoc-ket-qua.php?response_id=<?= (int)$lastAttempt['id'] ?>">Xem kết quả <i class="fa-solid fa-arrow-right" aria-hidden="true"></i></a>
    </section>
  <?php endif;
  vkv_learning_filter('Tìm tên đề hoặc ngày nộp', ['taken'=>'Đã tham gia','new'=>'Chưa làm','passed'=>'Đã đạt','retry'=>'Cần ôn lại']); ?>
  <div class="vs-controls" hidden>
    <select data-vs-sort aria-label="Sắp xếp lịch sử">
      <option value="">Đề mới nhất</option>
      <option value="desc">Nộp gần nhất</option>
      <option value="name">Tên đề A–Z</option>
    </select>
    <button type="button" class="vl-link" data-vs-expand>Mở tất cả</button>
  </div>
  <p>Chỉ hiện các đề đang mở. Điểm cao nhất tính theo tỷ lệ câu đúng của từng đề.</p>
<?php endif; ?>
<div id="historyAccordion" data-vs-list>
  <?php foreach ($history as $item):
      $quiz = $item['quiz'];
      $test = $quiz['type']==='trac_nghiem';
      $taken = $item['attempt_count'];
      $remaining = $quiz['max_attempts'] === null ? null : max(0, (int)$quiz['max_attempts'] - $taken);
      $recent = $item['attempts'][0] ?? null;
      $grades = array_map('intval',array_filter(array_column($item['attempts'],'is_passed'),static fn($value) => $value !== null));
      $state = !$test || !$grades ? '' : (in_array(1,$grades,true) ? 'passed' : 'retry');
  ?>
    <details class="vl-panel" id="quiz-<?= (int)$quiz['id'] ?>" data-vs-rank="<?= $recent ? (int)strtotime($recent['created_at']) : 0 ?>" data-vl-item="<?= $taken ? 'taken' : 'new' ?> <?= $state ?>">
      <summary>
        <span data-vs-name><?= h($quiz['title']) ?></span>
        <span class="vl-history">
          <small><?= $test ? 'Trắc nghiệm' : 'Khảo sát' ?> · <?= $taken ? $taken.' lượt' : 'Chưa tham gia' ?></small>
          <?php if ($recent): ?><small><?= h(date('d/m/Y', strtotime($recent['created_at']))) ?></small><?php endif; ?>
          <?php if ($remaining !== null): ?><small><?= $remaining ? 'Còn '.$remaining.' lượt' : 'Đã hết lượt' ?></small><?php endif; ?>
          <?php if ($test && $item['best']): ?><small>Cao nhất <?= (int)$item['best']['score'] ?>/<?= (int)$item['best']['total_questions'] ?></small><?php endif; ?>
          <?php if ($state): ?><span class="vl-tag <?= $state === 'passed' ? 'vl-good' : '' ?>"><?= $state === 'passed' ? 'Đã đạt' : 'Cần ôn lại' ?></span><?php endif; ?>
        </span>
      </summary>
      <?php if (!$taken && $remaining !== 0): ?>
        <a href="/e-hoc-lam-bai.php?id=<?= (int)$quiz['id'] ?>" class="vl-action"><?= $test ? 'Làm bài ngay' : 'Tham gia khảo sát' ?></a>
      <?php elseif ($taken): ?>
            <table class="table table-sm mb-2">
              <thead><tr><th>Lượt</th><th>Ngày giờ</th><?php if ($quiz['type']==='trac_nghiem'): ?><th>Điểm</th><th>Kết quả</th><?php endif; ?><th>Thời gian hoàn thành</th><th><span class="visually-hidden">Chi tiết</span></th></tr></thead>
              <tbody>
                <?php foreach ($item['attempts'] as $a): ?>
                <tr>
                  <td data-label="Lượt">Lần <?= (int)$a['attempt_number'] ?></td>
                  <td data-label="Ngày nộp" class="small text-muted"><?= h(date('d/m/Y H:i', strtotime($a['created_at']))) ?></td>
                  <?php if ($quiz['type']==='trac_nghiem'): ?>
                  <td data-label="Điểm"><?= $a['score'] !== null && $a['total_questions'] > 0 ? (int)$a['score'].'/'.(int)$a['total_questions'] : '—' ?></td>
                  <td data-label="Kết quả">
                    <?php if ($a['is_passed'] === null): ?><span class="text-muted small">-</span>
                    <?php elseif ($a['is_passed']): ?><span class="badge bg-success">Đạt</span>
                    <?php else: ?><span class="badge bg-danger">Không đạt</span><?php endif; ?>
                  </td>
                  <?php endif; ?>
                  <td data-label="Thời gian" class="small"><?= $duration($a['time_taken_seconds']) ?></td>
                  <td><a href="/e-hoc-ket-qua.php?response_id=<?= (int)$a['id'] ?>" class="vl-link">Xem lại</a></td>
                </tr>
                <?php endforeach; ?>
              </tbody>
            </table>
            <?php if ($remaining !== 0): ?>
              <a href="/e-hoc-lam-bai.php?id=<?= (int)$quiz['id'] ?>" class="vl-action">Làm lại</a>
            <?php endif; ?>
      <?php else: ?>
        <p>Đề này hiện không còn lượt tham gia.</p>
      <?php endif; ?>

    </details>
  <?php endforeach; ?>
  <?php if (!$history): ?><p>Chưa có bài thi hoặc khảo sát nào.</p><?php endif; ?>
</div>
</section>
<script defer src="/assets/js/vkv-learning.js?v=20261221"></script>
<script defer src="/assets/js/vkv-study.js?v=20261223"></script>
<?php vkv_module_end(); require_once __DIR__ . '/includes/footer.php'; ?>
