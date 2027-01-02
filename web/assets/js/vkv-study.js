(() => {
  'use strict';
  const scope = document.querySelector('.vs-app');
  if (!scope) return;

  // The shared learning script handles the main search, clear, status chips,
  // history anchors and focus mode. Sorting reorders its original nodes.
  const list = scope.querySelector('[data-vs-list]');
  const controls = scope.querySelector('.vs-controls');
  if (list && controls) {
    const rows = Array.from(list.querySelectorAll('[data-vl-item]'), (node, index) => ({
      node, index, rank: Number(node.dataset.vsRank),
      name: (node.querySelector('[data-vs-name], h2') || node).textContent.trim(),
    }));
    const sort = controls.querySelector('[data-vs-sort]');
    const compact = controls.querySelector('[data-vs-compact]');
    const expand = controls.querySelector('[data-vs-expand]');
    const applyOrder = () => {
      const compare = {
        name: (a, b) => a.name.localeCompare(b.name, 'vi', {numeric: true}),
        asc: (a, b) => a.rank - b.rank,
        desc: (a, b) => b.rank - a.rank,
      }[sort.value];
      rows.slice().sort((a, b) => (compare ? compare(a, b) : 0) || a.index - b.index)
        .forEach(({node}) => list.appendChild(node));
    };
    sort.addEventListener('change', applyOrder);
    if (sort.value) applyOrder();
    if (compact) {
      compact.addEventListener('click', () => {
        const pressed = list.classList.toggle('vs-compact');
        compact.setAttribute('aria-pressed', String(pressed));
        compact.textContent = pressed ? 'Hiện ảnh' : 'Thu gọn ảnh';
      });
    }
    if (expand) {
      const visible = () => rows.filter(({node}) => !node.hidden);
      const state = () => {
        const shown = visible();
        expand.disabled = shown.length === 0;
        expand.textContent = shown.length && shown.every(({node}) => node.open)
          ? 'Thu gọn tất cả' : 'Mở tất cả';
      };
      expand.addEventListener('click', () => {
        const shown = visible();
        const open = !shown.every(({node}) => node.open);
        shown.forEach(({node}) => { node.open = open; });
        state();
      });
      list.addEventListener('toggle', state, true);
      new MutationObserver(state).observe(list, {attributes: true, attributeFilter: ['hidden'], subtree: true});
      state();
    }
    controls.hidden = false;
  }

  scope.querySelectorAll('.vs-cover img').forEach(img => {
    img.addEventListener('error', () => { img.hidden = true; }, {once: true});
    if (img.complete && img.naturalWidth === 0) img.hidden = true;
  });

  // Never fall back to displaying the private attachment URL when copying.
  scope.querySelectorAll('[data-vs-copy]').forEach(btn => {
    const row = btn.closest('[data-vl-item]');
    const feedback = row.querySelector('.cc-feedback');
    const actions = row.querySelector('.cc-actions');
    if (actions) actions.appendChild(btn);
    btn.hidden = false;
    btn.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(btn.dataset.vsCopy);
        feedback.textContent = 'Đã sao chép mã chứng chỉ.';
      } catch (_) {
        feedback.textContent = 'Chạm giữ để sao chép mã ' + btn.dataset.vsCopy;
      }
    });
  });

  const lookup = scope.querySelector('[data-vs-lookup]');
  if (lookup) {
    const normalize = value => value.normalize('NFD').toLowerCase()
      .replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').trim();
    const input = lookup.querySelector('input[type=search]');
    const pending = lookup.querySelector('input[type=checkbox]');
    const output = lookup.querySelector('output');
    const clear = lookup.querySelector('button');
    const chapters = Array.from(scope.querySelectorAll('.vl-chapters details'), (node) => ({
      node,
      opened: node.open,
      lessons: Array.from(node.querySelectorAll('[data-vs-done]'), link => ({
        link, text: normalize(node.querySelector('summary').textContent + ' ' + link.textContent),
      })),
    }));
    let filtering = false;
    const filter = () => {
      const query = normalize(input.value);
      const terms = query.split(/\s+/);
      const active = Boolean(query || pending.checked);
      let found = 0;
      chapters.forEach(chapter => {
        if (!filtering && active) chapter.opened = chapter.node.open;
        let count = 0;
        chapter.lessons.forEach(({link, text}) => {
          const match = (!pending.checked || link.dataset.vsDone === '0') &&
            terms.every(term => text.includes(term));
          link.hidden = !match;
          if (match) count++;
        });
        chapter.node.hidden = active && !count;
        if (active) chapter.node.open = count > 0;
        else if (filtering) chapter.node.open = chapter.opened;
        found += count;
      });
      filtering = active;
      clear.hidden = !active;
      output.textContent = active ? found + ' bài phù hợp' : '';
    };
    input.addEventListener('input', filter);
    pending.addEventListener('change', filter);
    clear.addEventListener('click', () => {
      input.value = '';
      pending.checked = false;
      filter();
      input.focus();
    });
    lookup.hidden = false;
    filter();
  }

  const complete = scope.querySelector('.btn-complete-lesson');
  if (!complete) return;
  const feedback = scope.querySelector('[data-vs-feedback]');
  const label = complete.textContent;
  const reset = () => {
    complete.disabled = false;
    complete.textContent = label;
    complete.removeAttribute('aria-busy');
  };
  window.addEventListener('pageshow', event => {
    if (event.persisted) reset();
  });
  complete.addEventListener('click', async () => {
    if (complete.disabled) return;
    complete.disabled = true;
    complete.textContent = 'Đang lưu…';
    complete.setAttribute('aria-busy', 'true');
    feedback.textContent = '';
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 20000);
    try {
      const response = await fetch('/hoan-thanh-bai-hoc.php', {
        method: 'POST',
        credentials: 'same-origin',
        signal: controller.signal,
        body: new URLSearchParams({
          csrf_token: complete.dataset.vsToken,
          lesson_id: complete.dataset.lessonId,
          course_id: complete.dataset.courseId,
        }),
      });
      if (response.redirected || response.status === 401) {
        feedback.textContent = 'Phiên học có thể đã hết hạn. Hãy tải lại trang và đăng nhập.';
        reset();
        return;
      }
      const data = await response.json();
      if (!response.ok || !data.success) {
        feedback.textContent = data.message || 'Chưa thể xác nhận hoàn thành. Hãy kiểm tra điều kiện của bài.';
        reset();
        return;
      }
      const message = data.certificate_issued
        ? 'Bạn đã hoàn thành khóa học và được cấp chứng chỉ!'
        : 'Đã lưu tiến độ.';
      feedback.textContent = message;
      if (data.certificate_issued || data.message) {
        window.alert([message, data.message].filter(Boolean).join('\n'));
      }
      window.location.reload();
    } catch (error) {
      feedback.textContent = error.name === 'AbortError'
        ? 'Chưa nhận được phản hồi. Tải lại trang để kiểm tra tiến độ trước khi thử lại.'
        : 'Chưa xác nhận được tiến độ. Kiểm tra kết nối và tải lại trang.';
      reset();
    } finally {
      clearTimeout(timeout);
    }
  });
})();
