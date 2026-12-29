(() => {
  'use strict';
  const root = document.getElementById('vkv-sitemap');
  if (!root) return;
  const output = root.querySelector('#sm-groups');
  const q = root.querySelector('#sm-search');
  const status = root.querySelector('#sm-status');
  const fold = s => String(s).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/đ/g,'d').trim();
  const label = element => (element?.textContent || element?.getAttribute('aria-label') || element?.getAttribute('title') || '').replace(/[\uE000-\uF8FF]/g,'').replace(/\s+/g,' ').trim();
  function safeHref(a) {
    if (!a || a.hasAttribute('download') || a.closest('[hidden],[aria-hidden="true"],.d-none:not(.d-xxl-inline-flex)')) return null;
    const raw = a.getAttribute('href');
    if (!raw || raw.startsWith('#') || raw.startsWith('//') || /[\\\x00-\x20]/.test(raw)) return null;
    let dest;try { dest=new URL(raw,location.origin); } catch (_) {return null;}
    if(dest.origin!==location.origin || dest.username || dest.password || dest.hash || !['https:','http:'].includes(dest.protocol))return null;
    const path=dest.pathname;
    // Only navigation pages and public directory links; no APIs, admin, mutation links or arbitrary query data.
    if(!/^\/(?:[a-z0-9-]+\.php|phan-mem\/?|huong-dan\/?)$/i.test(path))return null;
    if(/(?:^|[-/])(?:admin|api|config|auth|logout|dang-xuat|xoa|delete|toggle|backup|ghi-log|luu|cap-nhat|them|sua)(?:[-/.]|$)/i.test(path))return null;
    if([...dest.searchParams.keys()].some(k=>k!=='cat') || (dest.searchParams.has('cat') && (path!=='/san-pham.php'||!/^[1-9]\d{0,8}$/.test(dest.searchParams.get('cat'))||dest.searchParams.getAll('cat').length!==1)))return null;
    if(path==='/so-do-trang.php')return null;
    return path+dest.search;
  }
  function collect() {
    const menu=document.querySelector('#mainNavLinks');
    const nav=document.querySelector('#mainNavbar');
    if(!menu||!nav)return [];
    const groups=new Map(),seen=new Set();
    function add(group,a) {
      const href=safeHref(a),name=label(a);if(!href||!name||seen.has(href))return;
      seen.add(href);if(!groups.has(group))groups.set(group,[]);groups.get(group).push({name,href});
    }
    for(const li of menu.children) {
      if(li.matches('.mobile-utility-row'))continue;
      const main=li.querySelector(':scope > a,:scope > button');
      const group=label(main)||'Thông tin chung';
      if(main?.tagName==='A')add(li.querySelector('.mega-panel,.dropdown-menu')?group:'Thông tin chung',main);
      for(const col of li.querySelectorAll('.mega-col')) {
        const title=label(col.querySelector('h6'))||group;
        col.querySelectorAll('a[href]').forEach(a=>add(group+' · '+title,a));
      }
      for(const sub of li.querySelectorAll('.dropdown-menu')) {
        let title=group;
        for(const row of sub.children) {
          const heading=row.querySelector('.dropdown-header');
          if(heading){title=group+' · '+label(heading);continue;}
          row.querySelectorAll('a[href]').forEach(a=>add(title,a));
        }
      }
    }
    nav.querySelectorAll('.vh-nav-actions a[href],.mobile-utility-row a[href]').forEach(a=>add('Tiện ích website',a));
    return [...groups].filter(([,items])=>items.length);
  }
  function render() {
    const needle=fold(q.value);let total=0;
    output.replaceChildren();
    for(const [title,items] of collect()) {
      const matches=items.filter(i=>fold(title+' '+i.name).includes(needle));if(!matches.length)continue;
      total+=matches.length;const detail=document.createElement('details');detail.open=true;
      const sum=document.createElement('summary');sum.textContent=title;
      const count=document.createElement('span');count.className='sm-count';count.textContent=matches.length;sum.append(count);detail.append(sum);
      const ul=document.createElement('ul');
      for(const item of matches){const li=document.createElement('li'),a=document.createElement('a');a.href=item.href;a.textContent=item.name;li.append(a);ul.append(li);}
      detail.append(ul);output.append(detail);
    }
    status.textContent=total?total+' liên kết phù hợp':(needle?'Không tìm thấy chức năng phù hợp.':'Chưa có danh mục khả dụng. Hãy dùng menu hiện tại hoặc tải lại trang.');
  }
  q.addEventListener('input',render);
  root.querySelector('#sm-clear').addEventListener('click',()=>{q.value='';render();q.focus();});
  root.querySelector('#sm-expand').addEventListener('click',()=>output.querySelectorAll('details').forEach(d=>d.open=true));
  root.querySelector('#sm-collapse').addEventListener('click',()=>output.querySelectorAll('details').forEach(d=>d.open=false));
  // Read after all DOMContentLoaded permission/menu removal hooks. Never persist the resulting list.
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',()=>queueMicrotask(render),{once:true});
  else setTimeout(render,0);
  window.addEventListener('pageshow',event=>{if(event.persisted) location.reload(); else render();});
})();
