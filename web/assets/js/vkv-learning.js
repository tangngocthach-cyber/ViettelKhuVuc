(() => {
  'use strict';
  const root = document.querySelector('.vkv-learn');
  if (!root) return;
  const fold = value => value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
    .replace(/đ/g, 'd').replace(/\s+/g, ' ').trim();
  const panel = root.querySelector('[data-vl-filter]');
  if (panel) {
    const rows = Array.from(root.querySelectorAll('[data-vl-item]'), item => ({
      item, text: fold(item.textContent), labels: item.dataset.vlItem.split(' ')
    }));
    const input = panel.querySelector('input');
    const tabs = Array.from(panel.querySelectorAll('[data-filter]'));
    const clear = panel.querySelector('[data-vl-clear]');
    const output = panel.querySelector('output');
    let active = 'all', nextFrame = 0;
    function apply() {
      const terms = fold(input.value).split(' ');
      let count = 0;
      rows.forEach(({item, text, labels}) => {
        const match = (active === 'all' || labels.includes(active)) && terms.every(term => text.includes(term));
        if (item.hidden === match) item.hidden = !match;
        if (match) count++;
      });
      tabs.forEach(t => t.setAttribute('aria-pressed', String(t.dataset.filter === active)));
      output.textContent = count ? count + ' / ' + rows.length : 'Không có kết quả phù hợp';
      clear.hidden = active === 'all' && !input.value;
    }
    input.addEventListener('input', () => {
      cancelAnimationFrame(nextFrame);
      nextFrame = requestAnimationFrame(apply);
    });
    tabs.forEach(t => t.addEventListener('click', () => {
      active = t.dataset.filter;
      apply();
    }));
    clear.addEventListener('click', () => {
      input.value = '';
      active = 'all';
      apply();
      input.focus();
    });
    if (rows.length) { panel.hidden = false; apply(); }
  }
  const nav = document.getElementById('mainNavbar');
  function measureNav() {
    const offset = nav ? nav.getBoundingClientRect().height : 0;
    root.style.setProperty('--vl-offset', Math.ceil(offset + 6) + 'px');
  }
  measureNav();
  if (nav && 'ResizeObserver' in window) new ResizeObserver(measureNav).observe(nav);
  const focusMode = root.querySelector('[data-vl-focus]');
  if (focusMode) {
    focusMode.hidden = false;
    focusMode.addEventListener('click', () => {
      const active = root.classList.toggle('vl-focus-mode');
      focusMode.setAttribute('aria-pressed', String(active));
      focusMode.textContent = active ? 'Hiện mục lục' : 'Học tập trung';
    });
  }
})();
(() => {
  function openQuiz() {
    if (!/^#quiz-[0-9]+$/.test(location.hash)) return;
    const target = document.getElementById(location.hash.slice(1));
    if (target && target.closest('#historyAccordion')) {
      target.open = true;
      target.scrollIntoView({block:'start'});
    }
  }
  window.addEventListener('hashchange', openQuiz);
  openQuiz();
})();
