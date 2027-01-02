<?php
function vh_cert_status(array $cert): array {
    $months = (int)($cert['han_su_dung_thang'] ?? 0);
    $until = $months > 0 ? strtotime("+$months months", strtotime($cert['issued_at'])) : null;
    $expired = $until !== null && $until <= time();
    return [$expired, $until ? date('d/m/Y H:i', $until) : 'Không thời hạn'];
}

function vh_cert_image_path(array $cert): string {
    $path=$cert['image_path'] ?? '';
    return preg_match('~\A/assets/(?:certificates|uploads)/[a-zA-Z0-9_.-]+\.(?:png|jpe?g|webp)\z~i',$path) && is_file(__DIR__.'/..'.$path) ? $path : '';
}

function vh_cert_card(array $cert, bool $detail = false): void {
    [$expired,$until] = vh_cert_status($cert);
    $path=vh_cert_image_path($cert);
    $code=$cert['certificate_code'];
    $url='/xac-thuc-chung-chi.php?code='.rawurlencode($code);
    ?>
    <article class="cc-card <?= $detail?'cc-detail':'' ?>" data-status="<?= $expired?'expired':'valid' ?>">
      <div class="cc-media">
        <?php if ($path): ?>
          <a href="<?= h($path) ?>" aria-label="Phóng to ảnh chứng chỉ" target="_blank" rel="noopener"><img src="<?= h($path) ?>" loading="<?= $detail?'eager':'lazy' ?>" alt="Chứng chỉ <?= h($cert['course_title']) ?>"></a>
        <?php else: ?>
          <p>Chưa có ảnh chứng chỉ. Bạn vẫn có thể tra cứu thông tin bằng mã bên dưới.</p>
        <?php endif; ?>
      </div>
      <div class="cc-body">
        <span class="cc-status <?= $expired?'cc-expired':'' ?>"><?= $expired?'Đã hết hạn':'Còn hiệu lực' ?></span>
        <h2><?= h($cert['course_title']) ?></h2>
        <dl>
          <?php if ($detail): ?><dt>Học viên</dt><dd><?= h($cert['customer_name']) ?></dd><?php endif; ?>
          <dt>Mã chứng chỉ</dt><dd><?= h($code) ?></dd>
          <dt>Ngày cấp</dt><dd><?= h(date('d/m/Y',strtotime($cert['issued_at']))) ?></dd>
          <dt><?= $expired?'Hết hạn lúc':'Thời hạn' ?></dt><dd data-until><?= h($until) ?></dd>
          <?php if ($cert['final_score_percent']!==null): ?><dt>Điểm thi</dt><dd><?= (int)$cert['final_score_percent'] ?>%</dd><?php endif; ?>
          <?php if ($detail): ?><dt>Đơn vị cấp</dt><dd><?= h(get_setting('site_name')) ?></dd><?php endif; ?>
        </dl>
        <div class="cc-actions">
          <?php if (!$detail): ?><a class="cc-main" href="<?= h($url) ?>">Xác thực</a><?php endif; ?>
          <?php if ($path): ?><a href="<?= h($path) ?>" download="<?= h($code) ?>.<?= h(pathinfo($path, PATHINFO_EXTENSION)) ?>">Tải ảnh</a><?php endif; ?>
          <?php if ($detail): ?><button class="cc-main" data-print type="button">In / Lưu PDF</button><?php endif; ?>
          <button type="button" data-share="<?= h($url) ?>">Chia sẻ</button>
        </div>
        <div class="cc-feedback" role="status"></div>
      </div>
    </article>
    <?php
}

