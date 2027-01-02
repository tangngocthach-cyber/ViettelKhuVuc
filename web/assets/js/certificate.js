(() => {
  const search = document.querySelector('#cc-search');
  const filter = document.querySelector('#cc-filter');
  const normalize = str => str.toLocaleLowerCase('vi').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd');
  if (search && filter) {
    const items = Array.from(document.querySelectorAll('.cc-card'), card => [card, normalize(card.innerText)]);
    const refresh = () => {
      const term = normalize(search.value.trim());
      let found = 0;
      for (const [card, text] of items) {
        card.hidden = !text.includes(term) || (filter.value !== '' && card.dataset.status !== filter.value);
        if (!card.hidden) found++;
      }
      document.querySelector('#cc-count').textContent = found ? found + ' chứng chỉ' : 'Không tìm thấy chứng chỉ phù hợp';
    };
    search.addEventListener('input', refresh);
    filter.addEventListener('change', refresh);
  }
  document.querySelectorAll('.cc-zone [data-share]').forEach(button => {
    button.addEventListener('click', async () => {
      const url = new URL(button.dataset.share, location.origin).href;
      const feedback = button.closest('.cc-body').querySelector('.cc-feedback');
      if (navigator.share) {
        try { await navigator.share({ title: 'Xác thực chứng chỉ', url }); return; }
        catch (e) { if (e.name === 'AbortError') return; }
      }
      try {
        await navigator.clipboard.writeText(url);
        feedback.textContent = 'Đã sao chép liên kết xác thực.';
      } catch (_) {
        feedback.textContent = url;
      }
    });
  });
  const print = document.querySelector('.cc-zone [data-print]');
  if (print) {
    print.addEventListener('click', async () => {
      const detail = print.closest('.cc-detail');
      const img = detail.querySelector('img');
      if (img && img.decode) {
        try { await img.decode(); }
        catch (_) { detail.querySelector('.cc-feedback').textContent = 'Chưa tải được ảnh. Hãy tải lại trang trước khi in.'; return; }
      }
      const sheet = detail.cloneNode(true);
      sheet.classList.add('cc-print');
      if (img) {
        const status = document.createElement('span');
        const until = detail.querySelector('[data-until]');
        status.textContent = detail.querySelector('.cc-status').textContent + ' · ' + until.previousElementSibling.textContent + ' ' + until.textContent;
        sheet.append(status);
      }
      document.body.append(sheet);
      document.body.classList.add('cc-printing');
      const cleanup = () => { sheet.remove(); document.body.classList.remove('cc-printing'); };
      window.addEventListener('afterprint', cleanup, { once: true });
      try { window.print(); } catch (_) { cleanup(); }
    });
  }
})();
