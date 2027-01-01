/* Bộ biểu tượng, mẫu giao diện, nghe thử và bảng chọn giọng. */
'use strict';
const HINH = {
  home: 'M3 11l9-8 9 8M5 10v10h5v-6h4v6h5V10',
  mic: 'M12 3a3 3 0 0 0-3 3v5a3 3 0 0 0 6 0V6a3 3 0 0 0-3-3zM5 11a7 7 0 0 0 14 0M12 18v3M8 21h8',
  taoAudio: 'M4 20L15 9M14 5l1-2 1 2 2 1-2 1-1 2-1-2-2-1zM19 12l1 2 2 1-2 1-1 2-1-2-2-1 2-1z',
  chat: 'M4 5h16v11H9l-5 4zM8 9h8M8 12h5',
  nguoi: 'M9 4a4 4 0 1 1 0 8 4 4 0 0 1 0-8zM3 21c0-4 3-6 6-6s6 2 6 6M16 4.5a4 4 0 0 1 0 7M18 15c2 .8 3 3 3 6',
  chinh: 'M5 4v16M12 4v16M19 4v16M3 14h4M10 8h4M17 16h4',
  radio: 'M12 10a2 2 0 1 0 0 4 2 2 0 0 0 0-4zM8 8a6 6 0 0 0 0 8M16 8a6 6 0 0 1 0 8M5 5a10 10 0 0 0 0 14M19 5a10 10 0 0 1 0 14',
  phim: 'M4 4h16v16H4zM8 4v16M16 4v16M4 9h4M4 15h4M16 9h4M16 15h4',
  sach: 'M4 5a3 3 0 0 1 3-2h13v15H7a3 3 0 0 0-3 3zM4 21V5M20 18v3H7',
  gio: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7v5l3 3',
  tainghe: 'M4 15v-3a8 8 0 0 1 16 0v3M4 15h3v6H5a1 1 0 0 1-1-1zM20 15h-3v6h2a1 1 0 0 0 1-1z',
  chip: 'M7 7h10v10H7zM10 10h4v4h-4zM9 3v4M15 3v4M9 17v4M15 17v4M3 9h4M3 15h4M17 9h4M17 15h4',
  kho: 'M12 3c4.4 0 8 1.3 8 3s-3.6 3-8 3-8-1.3-8-3 3.6-3 8-3zM4 6v12c0 1.700 3.6 3 8 3s8-1.3 8-3V6M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3',
  banhrang: 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2',
  hoi: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .9-1 1.7M12 17h.01',
  ai: 'M11 3l2 6 6 2-6 2-2 6-2-6-6-2 6-2zM19 15l.8 2.2L22 18l-2.200.8L19 21l-.8-2.200L16 18l2.200-.8z',
  phat: 'M8 5l11 7-11 7z',
  dung: 'M7 7h10v10H7z',
  ngung: 'M9 5v14M15 5v14',
  tai: 'M12 3v12M7 11l5 5 5-5M4 20h16',
  len: 'M12 16V4M7 9l5-5 5 5M4 20h16',
  xoa: 'M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6',
  tep: 'M6 3h9l4 4v14H6zM14 3v5h5',
  tim: 'M12 20s-8-5-8-11a4.500 4.500 0 0 1 8-3 4.500 4.500 0 0 1 8 3c0 6-8 11-8 11z',
  kinhlup: 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM20 20l-4-4',
  menu: 'M4 7h16M4 12h16M4 17h16',
  mau: 'M12 3a9 9 0 1 0 0 18c1.500 0 2-1 1.500-2.200-.5-1.300.2-2.300 1.500-2.300h2.500c2 0 3.500-1.500 3.500-3.800C21 7 17 3 12 3zM7.500 12h.01M9.500 7.800h.01M14.500 7.800h.01',
  nang: 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.500 1.500M17.500 17.500L19 19M19 5l-1.500 1.500M6.500 17.500L5 19',
  xuong: 'M7 10l5 5 5-5',
  dong: 'M6 6l12 12M18 6L6 18',
  ok: 'M5 13l4 4L19 7',
  sua: 'M4 20h4L19 9l-4-4L4 16zM13 7l4 4',
  phude: 'M3 5h18v14H3zM7 12h4M13 12h4M7 16h8',
  keo: 'M6 4.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5zM6 14.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5zM8 8.500L20 17M8 15.500L20 7',
  lui: 'M9 7l-5 5 5 5M4 12h10a6 6 0 0 1 6 6',
  them: 'M5 12h.01M12 12h.01M19 12h.01',
};
const ic = (k) => `<svg class="ic" viewBox="0 0 24 24" aria-hidden="true"><path d="${HINH[k] || HINH.them}"/></svg>`;

/* ---------- Mẫu giao diện ---------- */
const MAU = {
  viettel: ['Đỏ Viettel', '#d6002a'], 'cong-nghe': ['Xanh công nghệ', '#1565d8'], 'tim-ai': ['Tím AI', '#7c3aed'], 'den-sang': ['Vàng đồng', '#a8842c'],
  ngoc: ['Xanh ngọc', '#0d9488'], la: ['Xanh lá', '#15803d'], cam: ['Cam', '#ea580c'], hong: ['Hồng', '#db2777'],
  cham: ['Chàm', '#4338ca'], troi: ['Xanh trời', '#0284c7'], nau: ['Nâu đất', '#92400e'], xam: ['Xám thép', '#475569'],
};
const BO_CUC = { ben: 'Menu bên trái', tren: 'Menu trên cùng', duoi: 'Thanh công cụ dưới' };
const KHOI = { noi: 'Thẻ nổi', phang: 'Phẳng', vien: 'Gọn, góc vuông', kinh: 'Kính mờ' };
/* tên mẫu: [nhãn, bố cục, kiểu khối, màu, tối] */
const MAU_GD = {
  'ung-dung': ['Ứng dụng di động', 'duoi', 'noi', 'viettel', false],
  studio: ['Studio Viettel', 'ben', 'noi', 'viettel', false],
  'phong-thu': ['Phòng thu tối', 'ben', 'phang', 'cam', true],
  aurora: ['Kính Aurora', 'duoi', 'kinh', 'tim-ai', true],
  'van-phong': ['Văn phòng', 'tren', 'vien', 'cong-nghe', false],
  'sang-trong': ['Đen vàng sang trọng', 'duoi', 'noi', 'den-sang', true],
  'ngoc-bich': ['Ngọc bích', 'tren', 'noi', 'ngoc', false],
  'toi-gian': ['Tối giản', 'ben', 'vien', 'xam', false],
};
function apMau(k) {
  const m = MAU_GD[k];
  if (!m) return;
  Object.assign(CD, { bo: m[1], kieu: m[2], mau: m[3], toi: m[4] });
  luuCD();
}
function apGiaoDien() {
  const r = document.documentElement;
  r.dataset.toi = CD.toi ? '1' : '';
  r.dataset.bo = CD.bo || (matchMedia('(max-width:820px)').matches ? 'duoi' : 'ben');
  r.dataset.kieu = CD.kieu || 'noi';
  r.style.setProperty('--nhan', (MAU[CD.mau] || MAU.viettel)[1]);
  document.body.classList.toggle('donGian', CD.donGian);
  if ($('#cheDo')) $('#cheDo').textContent = CD.donGian ? 'Đơn giản' : 'Nâng cao';
  $('meta[name=theme-color]')?.setAttribute('content', (MAU[CD.mau] || MAU.viettel)[1]);
}

/* ---------- Nghe thử: chỉ một tiếng phát tại một thời điểm ---------- */
const PHAT = { ctx: null, nguon: null, nut: null, lan: 0 };
function moLoa() { // phải gọi ngay trong lúc người dùng bấm, iPhone mới cho phát
  if (!PHAT.ctx || PHAT.ctx.state === 'closed') PHAT.ctx = new AudioContext();
  PHAT.ctx.resume?.();
  return PHAT.ctx;
}
function trangNut(nut, trang, chu) {
  if (!nut) return;
  if (nut.dataset.goc === undefined) nut.dataset.goc = nut.innerHTML;
  nut.classList.toggle('dang', trang !== 'nghi');
  if (trang === 'nghi') { nut.innerHTML = nut.dataset.goc; return; }
  // Nút chỉ có biểu tượng (nút tròn, nút trong bảng câu) không đủ chỗ cho chữ.
  const chiHinh = nut.classList.contains('tron') || !nut.dataset.goc.replace(/<[^>]*>/g, '').trim();
  const nhan = chiHinh ? '' : trang === 'tai' ? ` ${chu || 'Đang đọc…'}` : ' Dừng';
  nut.innerHTML = trang === 'tai' ? `<span class="nho">${chiHinh ? chu || '…' : ''}</span>${nhan}` : ic('dung') + nhan;
}
function dungPhat() {
  PHAT.lan++;
  try { PHAT.nguon?.stop(); } catch { /* đã dừng */ }
  PHAT.nguon = null;
  trangNut(PHAT.nut, 'nghi');
  PHAT.nut = null;
}
function phat(audio, rate, nut) {
  const ctx = moLoa();
  try { PHAT.nguon?.stop(); } catch { /* đã dừng */ }
  const b = ctx.createBuffer(1, Math.max(1, audio.length), rate);
  b.copyToChannel(audio, 0);
  const s = ctx.createBufferSource();
  s.buffer = b;
  s.connect(ctx.destination);
  s.onended = () => { if (PHAT.nguon === s) { PHAT.nguon = null; trangNut(nut, 'nghi'); if (PHAT.nut === nut) PHAT.nut = null; } };
  PHAT.nguon = s;
  s.start();
  return s;
}
const cauMau = (g) => (g.lang.startsWith('vi') ? 'Xin chào Quý khách, đây là giọng đọc thử của Thạch Voice AI Studio.' : g.lang.startsWith('en') ? 'Hello, this is a sample of this voice.' : g.ten);
async function ngheThu(id, nut, cau, p) {
  if (nut && PHAT.nut === nut) { dungPhat(); return; }
  dungPhat();
  moLoa();
  const g = GIONG_THEO_ID.get(id);
  if (!g) { bao('Chưa chọn giọng'); return; }
  const lan = PHAT.lan;
  PHAT.nut = nut;
  trangNut(nut, 'tai');
  try {
    const kq = await docMotDoan(id, chuanCho(id, cau || cauMau(g)), p || P, ({ nhan, tong }) => { if (tong && lan === PHAT.lan) trangNut(nut, 'tai', Math.round((100 * nhan) / tong) + '%'); });
    if (lan !== PHAT.lan) return; // người dùng đã bấm giọng khác
    trangNut(nut, 'phat');
    phat(kq.audio, kq.rate, nut);
    window.dispatchEvent(new CustomEvent('tvas-da-doc', { detail: g }));
  } catch (e) {
    if (lan === PHAT.lan) { dungPhat(); bao(loiViet(e), 7000); }
  }
}

/* ---------- Ô chọn giọng ---------- */
const dungDuoc = (g) => g.loai === 'piper' || g.loai === 'sv' || !!CD.mayOK;

/** Hỏi một lần trước khi gửi chữ lên máy chủ để đọc. */
let DANG_XIN = null;
function xinDongYMayChu() {
  if (CD.dongYMayChu) return Promise.resolve();
  return DANG_XIN ||= new Promise((ok, loi) => {
    const d = document.createElement('dialog');
    d.id = 'hoiMay';
    d.innerHTML = `<form method="dialog"><h3>Dùng giọng máy chủ?</h3><p>Nội dung cần đọc sẽ được gửi qua máy chủ viettelkhuvuc.com tới dịch vụ giọng đọc (ví dụ Viettel AI), tính vào hạn mức ký tự mỗi ngày và có thể phát sinh cước của nhà cung cấp.</p><p class="nho mo">Không dùng cho dữ liệu mật hoặc thông tin khách hàng. Chỉ hỏi một lần trên trình duyệt này.</p><div class="hang"><button value="khong">Huỷ</button><button value="co" class="chinh">Đồng ý gửi</button></div></form>`;
    d.addEventListener('close', () => {
      d.remove();
      DANG_XIN = null;
      if (d.returnValue === 'co') { CD.dongYMayChu = true; luuCD(); ok(); } else loi(new Error('Chưa đồng ý gửi nội dung lên máy chủ nên chưa đọc'));
    });
    document.body.append(d);
    d.showModal();
  });
}
const mauAnh = (s) => [...s].reduce((t, c) => (t * 31 + c.charCodeAt(0)) % 360, 7);
const anhGiong = (g) => `<span class="anh" style="--h:${mauAnh(g.id)}">${h((g.ten.trim().split(/\s+/).pop() || '?')[0].toUpperCase())}</span>`;
const moTaGiong = (g) => [g.lang.startsWith('vi') ? 'Tiếng Việt' : g.tenLang, ...(g.coSan || []), g.loai === 'may' ? 'qua máy đọc' : g.loai === 'sv' ? 'qua máy chủ' : '', g.thuongMai === false ? 'phi thương mại' : ''].filter(Boolean).join(' · ');
const ruotGiong = (g) => `${anhGiong(g)}<span><b>${h(g.ten)}</b><small>${h(moTaGiong(g))}</small></span>${ic('xuong')}`;

function chonGiong(id, chon) {
  const g = GIONG_THEO_ID.get(chon) || GIONG[0];
  return `<span class="chon-giong"><input type="hidden" id="${id}" value="${h(g.id)}"><button type="button" class="nut-giong" data-mo="${id}" title="Đổi giọng">${ruotGiong(g)}</button><button type="button" class="tron" data-nghe="${id}" title="Nghe thử giọng này" aria-label="Nghe thử giọng này">${ic('phat')}</button></span>`;
}

const BANG = { o: null, q: '', tab: 'vi' };
function moBang(oNhap) {
  BANG.o = oNhap;
  BANG.q = '';
  let d = $('#bang');
  if (!d) {
    d = document.createElement('dialog');
    d.id = 'bang';
    document.body.append(d);
    d.addEventListener('close', dungPhat);
    d.addEventListener('click', (e) => { if (e.target === d) d.close(); });
  }
  d.innerHTML = `<div class="bang"><header><b>Chọn giọng đọc</b><span class="day"></span><button type="button" id="dongBang">${ic('dong')} Đóng</button></header>
  <div class="loc"><input id="bq" placeholder="Tìm tên giọng, miền, giới tính…" autocomplete="off">
  <div class="hang">${[['vi', 'Tiếng Việt'], ...(GIONG.some((g) => g.loai === 'sv') ? [['may-chu', 'Giọng máy chủ']] : []), ['thich', 'Yêu thích'], ['khac', 'Ngôn ngữ khác']].map(([k, t]) => `<button type="button" data-tab="${k}" class="${BANG.tab === k ? 'chon' : ''}">${t}</button>`).join('')}</div></div><div class="ds" id="bds"></div></div>`;
  const ve_ = () => {
    const q = BANG.q.toLowerCase();
    const ds = GIONG.filter((g) => dungDuoc(g) && (BANG.tab === 'vi' ? g.lang.startsWith('vi') : BANG.tab === 'may-chu' ? g.loai === 'sv' : BANG.tab === 'thich' ? YEU_THICH.has(g.id) : !g.lang.startsWith('vi'))
      && (!q || `${g.ten} ${g.tenLang} ${nhanCua(g).join(' ')}`.toLowerCase().includes(q)))
      .sort((a, b) => (a.thuongMai === false) - (b.thuongMai === false));
    const an = !CD.mayOK && BANG.tab === 'vi' ? '<p class="nho mo">25 giọng VieNeu cần máy đọc chạy trên máy tính nên đang được ẩn. Bật tại mục Engine &amp; Model.</p>' : '';
    $('#bds').innerHTML = (ds.slice(0, 120).map((g) => `<div class="dong ${g.id === BANG.o.value ? 'chon' : ''}" data-g="${h(g.id)}">${anhGiong(g)}<div><b>${h(g.ten)}</b><div class="nho mo">${h(moTaGiong(g))}</div></div><button type="button" class="tron" data-b="nghe" aria-label="Nghe thử ${h(g.ten)}">${ic('phat')}</button><button type="button" class="phu" data-b="chon">${ic('ok')} Chọn</button></div>`).join('') || '<p class="mo">Không có giọng phù hợp.</p>')
      + (ds.length > 120 ? `<p class="nho mo">Còn ${ds.length - 120} giọng, gõ tên hoặc ngôn ngữ để tìm.</p>` : '') + an;
  };
  $('#dongBang').onclick = () => d.close();
  $('#bq').oninput = (e) => { BANG.q = e.target.value; ve_(); };
  $$('[data-tab]', d).forEach((b) => { b.onclick = () => { BANG.tab = b.dataset.tab; $$('[data-tab]', d).forEach((x) => x.classList.toggle('chon', x === b)); ve_(); }; });
  $('#bds').onclick = (e) => {
    const b = e.target.closest('[data-b]');
    if (!b) return;
    const id = b.closest('[data-g]').dataset.g;
    if (b.dataset.b === 'nghe') return ngheThu(id, b);
    const o = BANG.o;
    o.value = id;
    o.parentElement.querySelector('[data-mo]').innerHTML = ruotGiong(GIONG_THEO_ID.get(id));
    d.close();
    o.dispatchEvent(new Event('change'));
  };
  ve_();
  d.showModal();
}

document.addEventListener('click', (e) => {
  const mo = e.target.closest('[data-mo]');
  if (mo) return moBang($('#' + mo.dataset.mo));
  const nghe = e.target.closest('[data-nghe]');
  if (nghe) return ngheThu($('#' + nghe.dataset.nghe).value, nghe);
});
