(() => {
  'use strict';
  const shell = document.querySelector('.vm-shell');
  if (!shell) return;
  const tabs = shell.querySelector('.vm-tabs');
  const selected = tabs?.querySelector('[aria-current]');
  if (selected) {
    const center = () => {
      const tab = selected.getBoundingClientRect();
      tabs.scrollLeft += tab.left - tabs.getBoundingClientRect().left + (tab.width - tabs.clientWidth) / 2;
    };
    center();
    document.fonts?.ready.then(center);
    window.addEventListener('resize', center, {passive:true});
  }
  if (document.documentElement.classList.contains('vm-app')) {
    const routes = new Set(['e-tai-lieu', 'tai-lieu-xem', 'kho-du-lieu-excel', 'tien-ich-noi-bo',
      'khoa-hoc', 'khoa-hoc-chi-tiet', 'lich-su-hoc-tap', 'chung-chi-cua-toi', 'xac-thuc-chung-chi',
      'e-hoc', 'e-hoc-lam-bai', 'e-hoc-ket-qua'].map(route => '/' + route + '.php'));
    const flags = {app:'1', giao_dien:document.documentElement.dataset.theme === 'dark' ? 'toi' : 'sang'};
    function decorate(node) {
      const form = node.tagName === 'FORM';
      if (!form && (node.hasAttribute('download') || node.getAttribute('href')?.startsWith('#'))) return;
      let url;
      try { url = new URL(form ? node.action : node.href, location.href); } catch { return; }
      if (url.origin !== location.origin || url.username || url.password ||
          !routes.has(url.pathname) || url.searchParams.has('raw')) return;
      for (const [name, value] of Object.entries(flags)) {
        if (form && node.method.toLowerCase() === 'get') {
          let field = node.elements.namedItem(name);
          if (!field) {
            field = document.createElement('input');
            field.type = 'hidden';
            field.name = name;
            node.appendChild(field);
          }
          field.value = value;
        } else url.searchParams.set(name, value);
      }
      if (form) node.action = url.href;
      else {
        node.href = url.href;
        node.target = '_self';
      }
    }
    shell.querySelectorAll('a[href],form').forEach(decorate);
  } else {
    const chat = document.getElementById('vtChatbotWidget');
    if (chat) shell.insertAdjacentElement('afterend', chat);
  }
  const tools = shell.querySelector('#vm-tools');
  if (!tools || !tools.querySelector('.vm-toolbox')) return;
  const key = 'vkv.tools.star.1.' + tools.dataset.owner;
  const favorite = new Set();
  try {
    const ids = JSON.parse(localStorage.getItem(key) || '[]');
    if (Array.isArray(ids)) ids.forEach(id => favorite.add(String(id)));
  } catch { /* The page continues to work even with storage blocked. */ }
  const fold = t => t.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd');
  const entries = Array.from(tools.querySelectorAll('[data-vm-item]'), node => ({
    node, id:node.dataset.vmItem, search:fold(node.textContent), star:node.querySelector('[data-vm-fav]')
  }));
  const modes = tools.querySelectorAll('[data-vm-filter]');
  const input = tools.querySelector('#vm-find');
  const group = tools.querySelector('#vm-group');
  const empty = tools.querySelector('#vm-empty');
  let mode = 'all';
  function filter() {
    const words = fold(input.value.trim()).split(/\s+/);
    let count = 0;
    for (const item of entries) {
      const {node,id,search,star} = item;
      const on = favorite.has(id);
      star.setAttribute('aria-pressed', String(on));
      star.firstElementChild.className = on ? 'fa-solid fa-star' : 'fa-regular fa-star';
      node.hidden = (mode === 'fav' && !on) || (mode === 'pin' && node.dataset.pinned !== '1')
        || (group.value && group.value !== node.dataset.cat) || !words.every(word => search.includes(word));
      if (!node.hidden) count++;
    }
    modes.forEach(button => button.setAttribute('aria-pressed', String(button.dataset.vmFilter === mode)));
    tools.querySelector('#vm-count').textContent = count + ' tiện ích';
    empty.hidden = count > 0;
    if (!count) empty.querySelector('p').textContent = mode === 'fav' && !group.value && !input.value
      ? 'Chọn ngôi sao trên một tiện ích để lưu tại đây.' : 'Không tìm thấy tiện ích phù hợp.';
  }
  for (const {star,id} of entries) {
    star.hidden = false;
    star.addEventListener('click', () => {
      if (favorite.has(id)) favorite.delete(id); else favorite.add(id);
      try { localStorage.setItem(key, JSON.stringify([...favorite])); }
      catch { tools.querySelector('#vm-storage').hidden = false; }
      filter();
    });
  }
  modes.forEach(button => button.addEventListener('click', () => {mode = button.dataset.vmFilter; filter();}));
  input.addEventListener('input', filter);
  group.addEventListener('change', filter);
  empty.querySelector('button').addEventListener('click', () => {
    input.value = group.value = '';
    mode = 'all';
    filter();
    input.focus();
  });
  tools.querySelector('.vm-toolbox').hidden = false;
  filter();
})();
