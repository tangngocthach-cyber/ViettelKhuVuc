(() => {
  'use strict';
  const fold = value => String(value ?? '').toLowerCase().normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').trim();

  function library(root) {
    const form = root.querySelector('form');
    const list = root.querySelector('.vf-list');
    const total = root.querySelector('[data-vf-count]');
    const empty = root.querySelector('.vf-empty');
    const rows = Array.from(list.children);
    const keys = ['q', 'cat', 'type', 'month', 'year', 'sort', 'scope'];
    const defaults = {sort: 'newest', scope: 'all'};
    const order = new Intl.Collator('vi', {numeric: true, sensitivity: 'base'});
    const advanced = form.querySelector('#vf-detail');
    const expand = form.querySelector('[data-vf-expand]');
    const narrow = window.matchMedia('(max-width: 780px)');
    let showFilters = false;
    function layout() {
      advanced.hidden = narrow.matches && !showFilters;
      form.querySelector('.vf-submit').hidden = narrow.matches;
      expand.hidden = !narrow.matches;
      expand.setAttribute('aria-expanded', String(!advanced.hidden));
    }
    expand.addEventListener('click', () => { showFilters = !showFilters; layout(); });
    if (narrow.addEventListener) narrow.addEventListener('change', layout);
    else narrow.addListener(layout);
    layout();
    let lastSort = '';
    let pending;
    const render = (sync = true) => {
      clearTimeout(pending);
      const filters = {};
      keys.forEach(key => { filters[key] = form.elements.namedItem(key).value; });
      const criteria = ['cat','type','month','year','sort'].filter(key => filters[key] && filters[key] !== defaults[key]);
      expand.querySelector('span').textContent = criteria.length ? '(' + criteria.length + ')' : '';
      const words = fold(filters.q).split(/\s+/).filter(Boolean);
      let count = 0;
      for (const row of rows) {
        const d = row.dataset;
        row.hidden = (filters.cat && filters.cat !== d.cat)
          || (filters.year && filters.year !== d.year)
          || (filters.month && filters.month !== d.month)
          || (filters.type && !d.type.split(' ').includes(filters.type))
          || !d.scope.split(' ').includes(filters.scope)
          || !words.every(word => d.q.includes(word));
        if (!row.hidden) count++;
      }
      if (lastSort !== filters.sort) {
        lastSort = filters.sort;
        rows.sort((left, right) => {
          const a = left.dataset;
          const b = right.dataset;
          let diff;
          switch (lastSort) {
            case 'newest': diff = b.pinned - a.pinned || b.newest - a.newest; break;
            case 'oldest': diff = a.newest - b.newest; break;
            case 'name_asc': diff = order.compare(a.name, b.name); break;
            case 'name_desc': diff = order.compare(b.name, a.name); break;
            default: diff = b[lastSort] - a[lastSort];
          }
          return diff || b.id - a.id;
        });
        const batch = document.createDocumentFragment();
        rows.forEach(row => batch.appendChild(row));
        list.appendChild(batch);
      }
      total.textContent = count;
      empty.hidden = !!count;
      if (!sync) return;
      try {
        const url = new URL(location.href);
        keys.forEach(key => {
          const value = filters[key];
          if (value && value !== defaults[key]) url.searchParams.set(key, value);
          else url.searchParams.delete(key);
        });
        history.replaceState(history.state, '', url);
      } catch (_) {
        // Older WebViews can disable history updates; the controls still work.
      }
    };
    form.addEventListener('input', event => {
      if (event.target.name !== 'q' || event.isComposing) return;
      clearTimeout(pending);
      pending = setTimeout(render, 100);
    });
    form.addEventListener('change', () => render());
    form.addEventListener('submit', event => {
      event.preventDefault();
      render();
    });
    root.querySelectorAll('[data-vf-reset]').forEach(link => {
      link.addEventListener('click', event => {
        event.preventDefault();
        keys.forEach(key => { form.elements.namedItem(key).value = defaults[key] || ''; });
        render();
        form.elements.namedItem('q').focus();
      });
    });
    window.addEventListener('pageshow', () => render(false));
    render(false);
  }

  async function workbook(root) {
    const status = root.querySelector('[role="status"]');
    const table = root.querySelector('table');
    const select = root.querySelector('select');
    const query = root.querySelector('input');
    const tools = root.querySelector('.vf-controls');
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 20000);
    const fail = () => {
      status.textContent = 'Chưa mở được bảng tính. Hãy tải về để xem bản đầy đủ.';
      table.replaceChildren();
    };
    try {
      const response = await fetch(root.dataset.vfBook, {
        signal: controller.signal, credentials: 'same-origin', redirect: 'error', cache: 'no-store'
      });
      if (!response.ok || !window.XLSX ||
          response.headers.get('Content-Type')?.includes('text/html') ||
          Number(response.headers.get('Content-Length')) > 12 * 1024 * 1024) {
        throw new Error('Preview unavailable');
      }
      const bytes = await response.arrayBuffer();
      if (!bytes.byteLength || bytes.byteLength > 12 * 1024 * 1024) throw new Error('Invalid size');
      const xlsx = window.XLSX;
      const book = xlsx.read(bytes, {type: 'array', sheetRows: 150, cellHTML: false, cellFormula: false});
      book.SheetNames.forEach((name, i) => {
        if (!book.Workbook?.Sheets?.[i]?.Hidden) select.add(new Option(name, name));
      });
      if (!select.options.length) throw new Error('No visible sheet');
      const show = () => {
        let count = 0;
        const term = fold(query.value);
        for (const row of table.rows) {
          row.hidden = !row.dataset.q.includes(term);
          if (!row.hidden) count++;
        }
        status.textContent = count + ' dòng hiển thị · Xem trước tối đa 150 dòng và 30 cột đầu của trang tính.';
      };
      function readSheet() {
        try {
          query.value = '';
          const sheet = book.Sheets[select.value];
          const data = xlsx.utils.sheet_to_json(sheet, {
            header: 1, raw: false, blankrows: false, range: 'A1:AD150',
          });
          const body = document.createElement('tbody');
          data.forEach(cells => {
            const row = body.insertRow();
            row.dataset.q = fold(cells.join(' '));
            for (let index = 0; index < cells.length; index++) {
              row.insertCell().textContent = cells[index] ?? '';
            }
          });
          table.replaceChildren(body);
          show();
        } catch (_) { fail(); }
      }
      tools.hidden = false;
      select.addEventListener('change', readSheet);
      query.addEventListener('input', show);
      readSheet();
    } catch (_) {
      fail();
    } finally {
      clearTimeout(timeout);
    }
  }

  document.querySelectorAll('[data-vf-list]').forEach(library);
  // Defer until the local SheetJS script placed below the module has loaded.
  const open = () => document.querySelectorAll('[data-vf-book]').forEach(workbook);
  if (document.readyState === 'complete') open();
  else document.addEventListener('DOMContentLoaded', open, {once: true});
})();
