/* Lõi: lưu trữ, danh mục giọng, máy đọc, hàng đợi, xuất tệp. */
'use strict';
const $ = (s, g = document) => g.querySelector(s);
const $$ = (s, g = document) => [...g.querySelectorAll(s)];
const h = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 7);
const mb = (b) => (b / 1048576).toFixed(b > 10485760 ? 0 : 1) + ' MB';
const thoiLuong = (s) => (s >= 3600 ? Math.floor(s / 3600) + ' giờ ' : '') + Math.floor((s % 3600) / 60) + ':' + String(Math.round(s % 60)).padStart(2, '0');

function bao(t, lau = 3500) {
  const e = $('#bao');
  e.textContent = t;
  e.style.display = 'block';
  clearTimeout(bao.hen);
  bao.hen = setTimeout(() => { e.style.display = 'none'; }, lau);
}

/** Lỗi của trình duyệt và thư viện là tiếng Anh: đổi sang câu người dùng hiểu được. */
function loiViet(e) {
  const t = String(e?.message || e || '');
  if (e?.name === 'TimeoutError' || e?.name === 'AbortError' || /timed out|signal is aborted|operation was aborted/i.test(t)) return 'Chờ quá lâu chưa có phản hồi, hãy thử lại';
  if (/failed to fetch|networkerror|load failed|network error|importscripts|dynamically imported module/i.test(t)) return 'Không kết nối được mạng. Kiểm tra mạng rồi thử lại';
  if (e?.name === 'QuotaExceededError' || /quota.*exceeded/i.test(t)) return 'Bộ nhớ trình duyệt đã đầy. Xoá bớt thành phẩm trong Quản lý dữ liệu';
  if (/out of memory|allocation failed|memory access out of bounds|invalid typed array length/i.test(t)) return 'Thiết bị không đủ bộ nhớ cho việc này. Hãy chia nhỏ nội dung';
  if (e?.name === 'EncodingError' || /decodeaudiodata|unable to decode/i.test(t)) return 'Không đọc được tiếng trong tệp này';
  return t || 'Có lỗi, hãy thử lại';
}

const luu = {
  doc(k, md) { try { const v = localStorage.getItem('tvas.' + k); return v === null ? md : JSON.parse(v); } catch { return md; } },
  ghi(k, v) { try { localStorage.setItem('tvas.' + k, JSON.stringify(v)); } catch { bao('Trình duyệt không cho lưu cài đặt'); } },
};

const CD = Object.assign({ mau: 'viettel', toi: false, donGian: true, rate: 22050, tuTiep: true, giong: 'piper:vi_VN-vais1000-medium#0', mayUrl: 'http://127.0.0.1:8777' }, luu.doc('caidat', {}));
const luuCD = () => luu.ghi('caidat', CD);
let TU_DIEN = luu.doc('tudien', VnText.TU_DIEN_VIETTEL);
if (!Array.isArray(TU_DIEN)) TU_DIEN = VnText.TU_DIEN_VIETTEL;
const YEU_THICH = new Set(luu.doc('yeuthich', []));
const KIEM_DINH = new Set(luu.doc('kiemdinh', []));
const NHAN = luu.doc('nhan', {});

/* ---------- IndexedDB ---------- */
let dbp;
const moDB = () => dbp || (dbp = new Promise((ok, loi) => {
  const r = indexedDB.open('tvas', 1);
  r.onupgradeneeded = () => {
    r.result.createObjectStore('viec', { keyPath: 'id' });
    r.result.createObjectStore('khuc', { keyPath: ['viec', 'i'] });
  };
  r.onsuccess = () => ok(r.result);
  r.onerror = () => loi(r.error);
}));
async function tx(kho, che, lam) {
  const db = await moDB();
  return new Promise((ok, loi) => {
    const t = db.transaction(kho, che);
    const r = lam(t.objectStore(kho));
    t.oncomplete = () => ok(r && r.result);
    t.onerror = () => loi(t.error);
    t.onabort = () => loi(t.error);
  });
}
const DB = {
  viec: () => tx('viec', 'readonly', (s) => s.getAll()),
  layViec: (id) => tx('viec', 'readonly', (s) => s.get(id)),
  ghiViec: (v) => tx('viec', 'readwrite', (s) => s.put(v)),
  ghiKhuc: (viec, i, pcm) => tx('khuc', 'readwrite', (s) => s.put({ viec, i, pcm: new Blob([pcm]) })),
  khuc: (id) => tx('khuc', 'readonly', (s) => s.getAll(IDBKeyRange.bound([id, 0], [id, Infinity]))),
  async xoa(id) {
    await tx('khuc', 'readwrite', (s) => s.delete(IDBKeyRange.bound([id, 0], [id, Infinity])));
    await tx('viec', 'readwrite', (s) => s.delete(id));
  },
};

/* ---------- Danh mục giọng ---------- */
const HF_GOC = 'https://huggingface.co/rhasspy/piper-voices/resolve/main/';
const GIAY_PHEP = {
  'vi_VN-vais1000-medium': { ten: 'CC BY 4.0', thuongMai: true },
  'vi_VN-vivos-x_low': { ten: 'CC BY-NC-SA 4.0', thuongMai: false },
  'vi_VN-25hours_single-low': { ten: 'Chưa rõ', thuongMai: null },
  'en_US-libritts_r-medium': { ten: 'CC BY 4.0', thuongMai: true },
};
const DU_PHONG = {
  'vi_VN-vais1000-medium': ['vi/vi_VN/vais1000/medium/', 'vais1000', 'medium', 1, 63104526],
  'vi_VN-25hours_single-low': ['vi/vi_VN/25hours_single/low/', '25hours_single', 'low', 1, 63104526],
  'vi_VN-vivos-x_low': ['vi/vi_VN/vivos/x_low/', 'vivos', 'x_low', 65, 27789413],
};
/* Giọng có sẵn của VieNeu-TTS v3 Turbo (Apache 2.0): [tên, giới tính, miền, phong cách] theo chính thư viện vieneu 3.9.2 công bố. */
const VIENEU = [
  ['Adam bựa', 'Nam', 'Bắc', 'Tự nhiên'],
  ['Trúc Ly', 'Nữ', 'Bắc', 'Tự nhiên'],
  ['Thiện Minh', 'Nam', 'Bắc', 'Kể chuyện'],
  ['Mai Anh', 'Nữ', 'Bắc', 'Tin tức'],
  ['Hải Đăng', 'Nam', 'Bắc', 'Tự nhiên'],
  ['Thùy Dung', 'Nữ', 'Nam', 'Tin tức'],
  ['Thiền Tâm Đức', 'Nam', 'Bắc', 'Kể chuyện'],
  ['Ngọc Huyền', 'Nữ', 'Bắc', 'Tự nhiên'],
  ['Quang Sơn', 'Nam', 'Trung', 'Tự nhiên'],
  ['Ngọc Trân', 'Nữ', 'Trung', 'Tự nhiên'],
  ['Minh Đức', 'Nam', 'Bắc', 'Tin tức'],
  ['Phạm Tuyên', 'Nam', 'Bắc', 'Tự nhiên'],
  ['Thái Sơn', 'Nam', 'Nam', 'Kể chuyện'],
  ['Xuân Vĩnh', 'Nam', 'Bắc', 'Tự nhiên'],
  ['Thanh Bình', 'Nam', 'Bắc', 'Kể chuyện'],
  ['Ngọc Linh', 'Nữ', 'Bắc', 'Kể chuyện'],
  ['Đoan Trang', 'Nữ', 'Bắc', 'Tự nhiên'],
  ['Thục Đoan', 'Nữ', 'Nam', 'Kể chuyện'],
  ['Minh Triết', 'Nam', 'Nam', 'Tin tức'],
  ['Mỹ Duyên', 'Nữ', 'Nam', 'Đọc truyện'],
  ['Quỳnh Anh', 'Nữ', 'Bắc', 'Đọc truyện'],
  ['Đức Trí', 'Nam', 'Nam', 'Đọc truyện'],
  ['Kim Thanh', 'Nữ', 'Nam', 'Đọc truyện'],
  ['Adam', 'Nam', 'Nam', 'Tự nhiên'],
  ['Quốc Tuấn', 'Nam', 'Bắc', 'Tự nhiên'],
];
const NHAN_PHONG_CACH = { 'Tin tức': 'MC - Thời sự', 'Kể chuyện': 'Kể chuyện', 'Đọc truyện': 'Kể chuyện' };

/* Bộ 5 giọng Việt CakeByVPBank/piper-v3 (MIT). Theo thẻ mô hình, đây là giọng tổng hợp bằng AI. [tên, giới tính, miền, phong cách] */
const CAKE_KHO = 'https://huggingface.co/CakeByVPBank/piper-v3-vietnamese-5speakers';
const CAKE_KEY = 'vi_VN-csa-voice-piper-v3-medium';
const CAKE = [['Ngọc Lan', 'Nữ', 'Bắc'], ['Minh Anh', 'Nữ', 'Bắc'], ['Quang Huy', 'Nam', 'Bắc'], ['Thu Hà', 'Nữ', 'Bắc', 'Tổng đài'], ['Yến Nhi', 'Nữ', 'Nam', 'Quảng cáo']];

let GIONG = [];
const GIONG_THEO_ID = new Map();
const CHAT_LUONG = { high: 4, medium: 3, low: 2, x_low: 1 };

const tenGon = (v, nguoi) => {
  if (v.name === 'vais1000') return 'Mai VAIS';
  if (v.name === 'vivos') return 'VIVOS ' + (nguoi.replace(/^VIVOSSPK/i, '') || '1');
  if (v.name === '25hours_single') return '25 Hours';
  return v.name + (nguoi ? ' · ' + nguoi : '');
};

function dungDanhMuc(voices, mayDoc) {
  const chon = new Map(); // bỏ trùng: cùng người đọc ở nhiều chất lượng chỉ tính một lần
  for (const v of Object.values(voices)) {
    if (v.name === 'libritts' && voices['en_US-libritts_r-medium']) continue; // cùng người đọc với libritts_r
    const k = v.language.code + '/' + v.name;
    const co = chon.get(k);
    if (!co || CHAT_LUONG[v.quality] > CHAT_LUONG[co.quality]) chon.set(k, v);
  }
  const ds = [];
  for (const v of chon.values()) {
    const onnx = Object.keys(v.files).find((f) => f.endsWith('.onnx'));
    if (!onnx) continue;
    const nguoi = v.num_speakers > 1
      ? Object.entries(v.speaker_id_map).map(([ten, sid]) => [ten, sid]) : [['', 0]];
    const gp = GIAY_PHEP[v.key];
    for (const [ten, sid] of nguoi) {
      ds.push({
        id: `piper:${v.key}#${sid}`, loai: 'piper', key: v.key, sid, path: onnx,
        ten: tenGon(v, ten), lang: v.language.code,
        coSan: v.key === 'vi_VN-vais1000-medium' ? ['Nữ', 'Miền Bắc'] : undefined,
        tenLang: v.language.name_native + ' (' + v.language.country_english + ')',
        chatLuong: v.quality, dungLuong: v.files[onnx].size_bytes,
        giayPhep: gp ? gp.ten : null, thuongMai: gp ? gp.thuongMai : null,
        card: onnx.replace(/[^/]+$/, 'MODEL_CARD'),
      });
    }
  }
  CAKE.forEach(([ten, gioi, vung, kieu], sid) => ds.push({
    id: `piper:${CAKE_KEY}#${sid}`, loai: 'piper', key: CAKE_KEY, sid, path: `${CAKE_KHO}/resolve/main/${CAKE_KEY}.onnx`,
    ten, lang: 'vi_VN', tenLang: 'Tiếng Việt (Vietnam)', chatLuong: 'medium', dungLuong: 77100991, coSan: [gioi, 'Miền ' + vung, kieu].filter(Boolean), giayPhep: 'MIT', thuongMai: true, trang: CAKE_KHO,
  }));
  for (const [ten, gioi, vung, kieu] of VIENEU) {
    ds.push({ id: 'may:' + ten, loai: 'may', key: 'vieneu', ten, lang: 'vi_VN', tenLang: 'Tiếng Việt (VieNeu)', chatLuong: '48 kHz', coSan: [gioi, 'Miền ' + vung, NHAN_PHONG_CACH[kieu]].filter(Boolean), giayPhep: 'Apache 2.0', thuongMai: true });
  }
  for (const ten of mayDoc || []) {
    if (!ds.some((x) => x.id === 'may:' + ten)) ds.push({ id: 'may:' + ten, loai: 'may', key: 'vieneu', ten, lang: 'vi_VN', tenLang: 'Tiếng Việt (máy đọc)', chatLuong: '48 kHz', giayPhep: null, thuongMai: null });
  }
  const hang = (g) => (g.id === 'piper:vi_VN-vais1000-medium#0' ? 0 : g.key === CAKE_KEY ? 1 : g.loai === 'may' ? 3 : 2);
  ds.sort((a, b) => (b.lang === 'vi_VN') - (a.lang === 'vi_VN') || a.lang.localeCompare(b.lang) || hang(a) - hang(b));
  GIONG = ds;
  GIONG_THEO_ID.clear();
  ds.forEach((g) => GIONG_THEO_ID.set(g.id, g));
  themGiongMayChu();
}

function danhMucDuPhong() {
  const ra = {};
  for (const [key, [dir, name, quality, n, size]] of Object.entries(DU_PHONG)) {
    ra[key] = {
      key, name, quality, num_speakers: n,
      speaker_id_map: n > 1 ? Object.fromEntries(Array.from({ length: n }, (_, i) => ['người ' + (i + 1), i])) : {},
      language: { code: 'vi_VN', name_native: 'Tiếng Việt', country_english: 'Vietnam' },
      files: { [dir + key + '.onnx']: { size_bytes: size } },
    };
  }
  return ra;
}

async function napDanhMuc() {
  let voices = null, duPhong = false;
  try {
    const kho = await caches.open('tvas-danhmuc');
    let res = null;
    try {
      res = await fetch(HF_GOC + 'voices.json', { signal: AbortSignal.timeout(15000) });
      if (!res.ok) throw new Error(res.status);
      await kho.put('voices.json', res.clone());
    } catch {
      res = await kho.match('voices.json');
    }
    if (res) voices = await res.json();
  } catch { /* dùng danh mục dự phòng */ }
  if (!voices) { voices = danhMucDuPhong(); duPhong = true; }
  dungDanhMuc(voices);
  return !duPhong;
}

async function modelDaTai() {
  const co = new Set();
  try {
    const kho = await caches.open('tvas-models-v1');
    for (const r of await kho.keys()) if (r.url.endsWith('.onnx')) co.add(decodeURIComponent(r.url.split('/').pop()).slice(0, -5));
  } catch { /* không có Cache API */ }
  return co;
}

/* ---------- Máy đọc ---------- */
const GOC_TM = new URL('.', document.currentScript.src).href;

/* ---------- Máy chủ viettelkhuvuc.com: giọng máy chủ (Viettel AI…) và AI soạn thảo ---------- */
const MC_URL = new URL('../../api/thach-voice/ai.php', GOC_TM).href;
const MC = { san: false, soan: false, loi: '', csrf: '', con: null, giong: [] };
const MC_NHO = new Map(); // âm thanh đã đọc trong phiên: nghe lại không tốn thêm hạn mức

async function hoiMayChu() {
  let d = null;
  try {
    const r = await fetch(MC_URL, { credentials: 'same-origin', cache: 'no-store', signal: AbortSignal.timeout(6000) });
    d = await r.json();
  } catch { /* không có máy chủ (chạy riêng hoặc mất mạng) */ }
  MC.san = !!d?.san;
  MC.soan = !!d?.soan;
  MC.loi = d?.loi || '';
  MC.csrf = d?.csrf || '';
  MC.con = d?.ky_tu_con_lai ?? null;
  MC.giong = Array.isArray(d?.giong) ? d.giong : [];
  themGiongMayChu();
}
function themGiongMayChu() {
  for (let i = GIONG.length - 1; i >= 0; i--) if (GIONG[i].loai === 'sv') { GIONG_THEO_ID.delete(GIONG[i].id); GIONG.splice(i, 1); }
  // Giọng Viettel đứng trước các nhà cung cấp khác.
  for (const n of [...MC.giong].sort((a, b) => (b.ncc === 'viettel_tts') - (a.ncc === 'viettel_tts'))) {
    for (const [ma, ten] of Object.entries(n.ds || {})) {
      const g = { id: `sv:${n.ncc}:${ma}`, loai: 'sv', key: 'sv', ncc: n.ncc, ma, ten: String(ten), lang: 'vi_VN', tenLang: `Tiếng Việt (${n.ten})`, chatLuong: n.ten, giayPhep: `Theo hợp đồng dịch vụ ${n.ten}`, thuongMai: null };
      GIONG.push(g);
      GIONG_THEO_ID.set(g.id, g);
    }
  }
}
async function guiMayChu(viec, than, thuLai = true) {
  let r;
  try {
    r = await fetch(MC_URL, { method: 'POST', credentials: 'same-origin', headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': MC.csrf }, body: JSON.stringify({ viec, ...than }), signal: AbortSignal.timeout(180000) });
  } catch (e) { throw new Error(loiViet(e)); }
  const d = await r.json().catch(() => ({}));
  const hetPhien = r.status === 401 || r.status === 403;
  // Mã chống giả mạo đổi khi đăng nhập lại: lấy mã mới rồi gửi lại một lần.
  if (hetPhien && thuLai) { await hoiMayChu(); if (MC.csrf) return guiMayChu(viec, than, false); }
  if (!r.ok || !d.ok) throw new Error(d.loi || (hetPhien ? 'Phiên đăng nhập đã hết, hãy đăng nhập lại viettelkhuvuc.com' : 'Máy chủ AI chưa trả lời được'));
  return d;
}
const aiSoan = async (prompt) => (await guiMayChu('soan', { prompt })).text;

/** Đọc bằng giọng máy chủ. Trả về {audio, rate, toc: tốc độ máy chủ đã đọc}. */
async function docMayChu(g, text, tocDo) {
  const toc = Math.round(Math.max(0.7, Math.min(1.3, tocDo)) * 100) / 100;
  const khoa = `${g.id}|${toc}|${text}`;
  let kq = MC_NHO.get(khoa);
  if (!kq) {
    if (text.length > 1500) throw new Error('Giọng máy chủ đọc tối đa 1.500 ký tự mỗi đoạn, hãy ngắt thành các câu ngắn hơn.');
    await xinDongYMayChu();
    const d = await guiMayChu('tts', { van_ban: text, ncc: g.ncc, giong: g.ma, toc_do: toc });
    if (d.ky_tu_con_lai != null) MC.con = d.ky_tu_con_lai;
    const bytes = Uint8Array.from(atob(d.am_thanh), (c) => c.charCodeAt(0));
    const am = await new OfflineAudioContext(1, 1, 24000).decodeAudioData(bytes.buffer);
    kq = { audio: am.getChannelData(0).slice(), rate: am.sampleRate };
    MC_NHO.set(khoa, kq);
    if (MC_NHO.size > 200) MC_NHO.delete(MC_NHO.keys().next().value);
  }
  return { audio: kq.audio.slice(), rate: kq.rate, toc };
}
// Máy chủ cho trình duyệt giữ tệp JS 7 ngày: mọi tệp phải gọi kèm số bản dựng, nếu không máy cũ sẽ trộn tệp cũ với mới.
const BAN_DUNG = new URL(document.currentScript.src).search;
let tho = null;
const cho = new Map();
function goiTho(viec, tham, onTienDo) {
  if (!tho) {
    tho = new Worker(GOC_TM + 'engine-worker.js' + BAN_DUNG);
    tho.onmessage = (e) => {
      const c = cho.get(e.data.id);
      if (!c) return;
      if (e.data.tienDo) { if (c.onTienDo) c.onTienDo(e.data.tienDo); return; }
      cho.delete(e.data.id);
      if (e.data.ok) c.ok(e.data); else c.loi(new Error(e.data.loi));
    };
    tho.onerror = (e) => {
      for (const c of cho.values()) c.loi(new Error(e.message || 'Không khởi động được máy đọc (cần mạng cho lần đầu)'));
      cho.clear();
      tho.terminate();
      tho = null;
    };
  }
  return new Promise((ok, loi) => {
    const id = uid();
    cho.set(id, { ok, loi, onTienDo });
    tho.postMessage({ id, viec, ...tham });
  });
}

async function hoiMayDoc() {
  const res = await fetch(CD.mayUrl + '/giong', { signal: AbortSignal.timeout(4000) });
  if (!res.ok) throw new Error('Máy đọc trả lỗi ' + res.status);
  return (await res.json()).giong;
}

/** Đọc một đoạn đã chuẩn hóa. Trả về {audio, rate}. */
async function docMotDoan(idGiong, text, p, onTienDo) {
  const g = GIONG_THEO_ID.get(idGiong);
  if (!g) throw new Error(idGiong.startsWith('sv:') ? 'Giọng máy chủ chỉ dùng được khi đã đăng nhập viettelkhuvuc.com' : 'Không tìm thấy giọng đã chọn');
  const cao = p.cao || 1, tocDo = p.tocDo || 1;
  let audio, rate;
  if (g.loai === 'sv') {
    const kq = await docMayChu(g, text, tocDo / cao);
    rate = kq.rate;
    audio = AudioTool.laiMau(kq.audio, tocDo / kq.toc); // bù phần máy chủ không chỉnh: cao độ và tốc độ ngoài 0,7–1,3
  } else if (g.loai === 'may') {
    let res;
    try {
      res = await fetch(CD.mayUrl + '/doc', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ text, giong: g.ten }) });
    } catch {
      throw new Error('Chưa kết nối được máy đọc VieNeu trên máy này. Xem mục Engine & Model.');
    }
    if (!res.ok) throw new Error('Máy đọc báo lỗi: ' + (await res.text()).slice(0, 200));
    rate = Number(res.headers.get('X-Sample-Rate')) || 48000;
    audio = AudioTool.tuPcm16(new Int16Array(await res.arrayBuffer()));
    audio = AudioTool.laiMau(audio, tocDo * cao); // máy đọc không chỉnh nhịp riêng nên đổi cả tốc độ và cao độ
  } else {
    const kq = await goiTho('doc', { model: { key: g.key, path: g.path }, sid: g.sid, text, length: cao / tocDo }, onTienDo);
    rate = kq.rate;
    audio = AudioTool.laiMau(kq.audio, cao);
  }
  if (p.amLuong && p.amLuong !== 1) audio = AudioTool.khuech(audio, p.amLuong);
  if (!KIEM_DINH.has(idGiong)) { KIEM_DINH.add(idGiong); luu.ghi('kiemdinh', [...KIEM_DINH]); }
  return { audio, rate };
}

const chuanCho = (idGiong, text) => {
  const vi = (GIONG_THEO_ID.get(idGiong)?.lang || 'vi_VN').startsWith('vi');
  return VnText.chuanHoa(text, { tuDien: vi ? TU_DIEN : [], tiengViet: vi });
};

/* ---------- Hàng đợi ---------- */
const HANG = { dangChay: null, dung: false, nghe: new Set() };
const baoDoi = () => HANG.nghe.forEach((f) => f());

/** luot: [{text, giong, p}] -> công việc đã chia đoạn. */
function taoViec(ten, loai, luot, them = {}) {
  const doan = [];
  for (const l of luot) {
    const ds = l.giuNguyen ? [{ text: l.text, hetDoan: false }] : VnText.chiaDoan(l.text);
    ds.forEach((d, i) => doan.push({
      text: d.text, giong: l.giong, p: l.p,
      nghi: i === ds.length - 1 ? (l.p.nghiDoan ?? 0.6) : d.hetDoan ? (l.p.nghiDoan ?? 0.6) : (l.p.nghiCau ?? 0.25),
      ...(l.moc !== undefined ? { moc: l.moc, han: l.han } : {}),
    }));
  }
  return { id: uid(), ten, loai, tao: Date.now(), trangThai: 'cho', doan, xong: 0, mau: [], rate: CD.rate, ...them };
}

async function themViec(v) {
  if (!v.doan.length) { bao('Chưa có nội dung để đọc'); return null; }
  await DB.ghiViec(v);
  baoDoi();
  chayHang();
  return v.id;
}

async function chayHang() {
  if (HANG.dangChay) return;
  const ds = (await DB.viec()).filter((v) => v.trangThai === 'cho').sort((a, b) => a.tao - b.tao);
  if (!ds.length || HANG.dangChay) return;
  const v = ds[0];
  HANG.dangChay = v.id;
  dangXuLy(true);
  HANG.dung = false;
  v.trangThai = 'chay';
  try {
    await DB.ghiViec(v);
    let viTri = v.mau.slice(0, v.xong).reduce((a, b) => a + b, 0);
    for (let i = v.xong; i < v.doan.length; i++) {
      if (HANG.dung) break;
      const d = v.doan[i];
      const tienDo = ({ nhan, tong }) => { HANG.taiGiong = tong ? nhan / tong : 0; baoDoi(); };
      const text = chuanCho(d.giong, d.text);
      let kq = /[\p{L}\p{N}]/u.test(text) ? await docMotDoan(d.giong, text, d.p, tienDo) : { audio: new Float32Array(0), rate: v.rate };
      HANG.taiGiong = null;
      let a = AudioTool.laiMau(kq.audio, kq.rate / v.rate);
      if (d.moc !== undefined) { // lồng tiếng: khớp mốc phụ đề
        const khung = d.han - d.moc, dai = a.length / v.rate;
        if (dai > khung * 1.05) {
          const nhanh = Math.min(1.6, dai / khung);
          kq = await docMotDoan(d.giong, text, { ...d.p, tocDo: (d.p.tocDo || 1) * nhanh }, tienDo);
          a = AudioTool.laiMau(kq.audio, kq.rate / v.rate);
        }
        a = AudioTool.noi([AudioTool.im(Math.max(0, d.moc - viTri / v.rate), v.rate), a]);
      } else {
        a = AudioTool.noi([a, AudioTool.im(d.nghi, v.rate)]);
      }
      if (HANG.dung) break;
      viTri += a.length;
      await DB.ghiKhuc(v.id, i, AudioTool.pcm16(a));
      v.mau[i] = a.length;
      v.xong = i + 1;
      await DB.ghiViec(v);
      baoDoi();
    }
    if (HANG.dung === 'xoa') { await DB.xoa(v.id); }
    else {
      v.trangThai = v.xong >= v.doan.length ? 'xong' : 'tam-dung';
      let loiNhac = '';
      if (v.trangThai === 'xong' && v.nhacNen) {
        // Nhạc hỏng không được làm mất phần lời đã đọc xong.
        try { await tronNhacNen(v); } catch { delete v.nhacNen; loiNhac = 'Không đọc được tệp nhạc nền, bài được giữ không có nhạc: '; }
      }
      await DB.ghiViec(v);
      if (v.trangThai === 'xong') bao((loiNhac || 'Đã tạo xong: ') + v.ten, loiNhac ? 8000 : 3500);
    }
  } catch (e) {
    v.trangThai = 'loi';
    v.loi = loiViet(e);
    await DB.ghiViec(v);
    bao('Lỗi: ' + v.loi, 7000);
  } finally {
    HANG.dangChay = null;
    HANG.taiGiong = null;
    dangXuLy(false);
    baoDoi();
    chayHang();
  }
}

async function dungViec(id, xoa) {
  if (HANG.dangChay === id) { HANG.dung = xoa ? 'xoa' : true; return; }
  if (xoa) await DB.xoa(id);
  else { const v = await DB.layViec(id); if (v) { v.trangThai = 'tam-dung'; await DB.ghiViec(v); } }
  baoDoi();
}

async function tiepViec(id) {
  const v = await DB.layViec(id);
  if (!v) return baoDoi();
  v.trangThai = 'cho';
  delete v.loi;
  await DB.ghiViec(v);
  baoDoi();
  chayHang();
}

/* ---------- Xuất tệp ---------- */
async function pcmCua(id) {
  const ds = await DB.khuc(id);
  const ra = [];
  for (const k of ds) ra.push(new Int16Array(await k.pcm.arrayBuffer()));
  return ra;
}
async function mauCua(id) { return AudioTool.tuPcm16(await noiPcm(id)); }
async function noiPcm(id) {
  const ds = await pcmCua(id);
  const ra = new Int16Array(ds.reduce((t, a) => t + a.length, 0));
  let o = 0;
  for (const a of ds) { ra.set(a, o); o += a.length; }
  return ra;
}

async function tronNhacNen(v) {
  const loi = await mauCua(v.id);
  const nhac = AudioTool.laiMau(await giaiMa(v.nhacNen, v.rate), 1);
  const tron = AudioTool.tronNhac(loi, nhac, v.rate);
  // Xoá và ghi trong cùng một giao dịch: hết bộ nhớ thì bản không nhạc vẫn còn nguyên.
  await tx('khuc', 'readwrite', (s) => {
    s.delete(IDBKeyRange.bound([v.id, 0], [v.id, Infinity]));
    s.put({ viec: v.id, i: 0, pcm: new Blob([AudioTool.pcm16(tron)]) });
  });
  delete v.nhacNen;
}

async function giaiMa(blob, rate) {
  const ctx = new OfflineAudioContext(1, 1, rate);
  const buf = await ctx.decodeAudioData(await blob.arrayBuffer());
  const ra = new Float32Array(buf.length);
  for (let c = 0; c < buf.numberOfChannels; c++) {
    const d = buf.getChannelData(c);
    for (let i = 0; i < ra.length; i++) ra[i] += d[i] / buf.numberOfChannels;
  }
  return ra;
}

/** WAV ghép thẳng từ các khúc đã lưu, không nạp cả bài vào bộ nhớ. */
async function wavCua(v) {
  const ds = (await DB.khuc(v.id)).map((k) => k.pcm);
  const gia = { length: ds.reduce((t, b) => t + b.size, 0) / 2 };
  const [dau] = AudioTool.wavParts([gia], v.rate);
  return new Blob([dau, ...ds], { type: 'audio/wav' });
}

const daNap = new Map();
function napJs(url) {
  if (!daNap.has(url)) {
    daNap.set(url, new Promise((ok, loi) => {
      const s = document.createElement('script');
      s.crossOrigin = 'anonymous';
      s.src = url;
      s.onload = ok;
      s.onerror = () => { daNap.delete(url); loi(new Error('Không tải được thư viện, kiểm tra mạng')); };
      document.head.append(s);
    }));
  }
  return daNap.get(url);
}
const LAME = 'https://cdn.jsdelivr.net/npm/lamejs@1.2.1/lame.min.js';
const FFLATE = 'https://cdn.jsdelivr.net/npm/fflate@0.8.2/umd/index.js';
const PDFJS = 'https://cdn.jsdelivr.net/npm/pdfjs-dist@3.11.174/build/pdf.min.js';

async function mp3Tu(dsPcm, rate) {
  await napJs(LAME);
  return new Blob(AudioTool.mp3Parts(window.lamejs, dsPcm, rate), { type: 'audio/mpeg' });
}

async function guiVaoApp(blob, ten) {
  const CO = 262143; // chia hết cho 3
  const id = uid(), n = Math.max(1, Math.ceil(blob.size / CO));
  bao('Đang chuyển tệp sang ứng dụng…');
  for (let i = 0; i < n; i++) {
    const u = new Uint8Array(await blob.slice(i * CO, (i + 1) * CO).arrayBuffer());
    let s = '';
    for (let j = 0; j < u.length; j += 32768) s += String.fromCharCode(...u.subarray(j, j + 32768));
    window.FlutterLuuFile.postMessage(JSON.stringify({ id, ten, mime: blob.type || 'application/octet-stream', i, n, data: btoa(s) }));
    await new Promise((ok) => setTimeout(ok, 0));
  }
}

// Rút gọn tên bài/tệp mà không cắt giữa chữ.
function tenNgan(s, n = 50) {
  let t = String(s).replace(/\s+/g, ' ').trim();
  if (t.length > n) { t = t.slice(0, n + 1); const i = t.lastIndexOf(' '); t = t.slice(0, i > n * 0.6 ? i : n).trim(); }
  return t;
}
function taiVe(blob, ten) {
  const duoi = (ten.match(/\.[a-z0-9]{2,5}$/i) || [''])[0];
  const than = tenNgan(ten.slice(0, ten.length - duoi.length).replace(/\//g, '-').replace(/[\\:*?"<>|]+/g, ' '), 80) || 'audio';
  if (window.FlutterLuuFile) { guiVaoApp(blob, than + duoi).catch(() => bao('Không chuyển được tệp sang ứng dụng')); return; }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = than + duoi;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 60000);
}

/** Báo cho app Android đừng tải lại trang trong lúc đang xử lý nặng. */
const dangXuLy = (co) => window.FlutterDangXuLy?.postMessage(co ? '1' : '0');

function mocPhuDe(v) {
  let t = 0;
  return v.doan.map((d, i) => {
    const dau = d.moc !== undefined ? d.moc : t;
    t += (v.mau[i] || 0) / v.rate;
    return { dau, cuoi: d.moc !== undefined ? d.han : Math.max(dau, t - d.nghi), text: d.text };
  });
}

/* ---------- Đọc tệp văn bản ---------- */
const boThe = (xml) => {
  const d = new DOMParser().parseFromString(xml.replace(/<\/(w:p|p|div|h\d|li|tr|br)>/g, '\n</$1>').replace(/<br\s*\/?>/g, '\n'), 'text/html');
  d.querySelectorAll('script,style').forEach((e) => e.remove());
  return (d.body.textContent || '').replace(/[ \t]+/g, ' ').replace(/\n\s*\n+/g, '\n').trim();
};

/** Tệp chữ lưu kiểu UTF-16 (Notepad "Unicode") vẫn đọc đúng. */
async function docChu(f) {
  const b = new Uint8Array(await f.arrayBuffer());
  const kieu = b[0] === 0xff && b[1] === 0xfe ? 'utf-16le' : b[0] === 0xfe && b[1] === 0xff ? 'utf-16be' : 'utf-8';
  return new TextDecoder(kieu).decode(b);
}

/** Trả về [{ten, text}] — mỗi phần tử là một chương (tệp thường chỉ có một). */
async function docTep(f) {
  let ds;
  try {
    ds = (await tachTep(f)).filter((c) => c.text.trim());
  } catch (e) {
    if (e?.name === 'PasswordException') throw new Error('Tệp PDF có mật khẩu. Hãy gỡ mật khẩu rồi chọn lại.');
    const t = loiViet(e);
    // Câu tiếng Việt là lỗi mình chủ động báo; còn lại là lỗi của thư viện khi gặp tệp hỏng.
    throw new Error(/[ăâđêôơưạảấầậắặẹẻẽếềệịỉọỏốồộớờợụủứừựỳỵỷ]/i.test(t) ? t : 'Không đọc được tệp này. Tệp có thể bị hỏng hoặc đặt mật khẩu.');
  }
  if (!ds.length) throw new Error('Tệp này không có chữ để đọc');
  return ds;
}

async function tachTep(f) {
  const duoi = f.name.split('.').pop().toLowerCase();
  const ten = f.name.replace(/\.[^.]+$/, '');
  if (['txt', 'md', 'csv'].includes(duoi)) return [{ ten, text: await docChu(f) }];
  if (['srt', 'vtt'].includes(duoi)) return [{ ten, text: VnText.docSrt(await docChu(f)) }];
  if (duoi === 'pdf') {
    await napJs(PDFJS);
    pdfjsLib.GlobalWorkerOptions.workerSrc = PDFJS.replace('pdf.min', 'pdf.worker.min');
    const pdf = await pdfjsLib.getDocument({ data: await f.arrayBuffer() }).promise;
    let text = '';
    for (let i = 1; i <= pdf.numPages; i++) {
      const tc = await (await pdf.getPage(i)).getTextContent();
      text += tc.items.map((x) => x.str + (x.hasEOL ? '\n' : '')).join('') + '\n';
    }
    if (!text.trim()) throw new Error('PDF này là ảnh chụp, chưa có chữ để đọc (cần OCR)');
    return [{ ten, text: text.replace(/([^.!?:…\n])\n(?=\p{Ll})/gu, '$1 ') }];
  }
  if (['docx', 'xlsx', 'epub'].includes(duoi)) {
    await napJs(FFLATE);
    const zip = fflate.unzipSync(new Uint8Array(await f.arrayBuffer()));
    const chu = (p) => (zip[p] ? fflate.strFromU8(zip[p]) : '');
    if (duoi === 'docx') return [{ ten, text: boThe(chu('word/document.xml')) }];
    if (duoi === 'xlsx') {
      const xml = (s) => new DOMParser().parseFromString(s || '<x/>', 'application/xml');
      const chung = [...xml(chu('xl/sharedStrings.xml')).getElementsByTagName('si')].map((e) => e.textContent);
      return Object.keys(zip).filter((p) => /^xl\/worksheets\/sheet\d+\.xml$/.test(p)).sort().map((p, i) => ({
        ten: ten + ' - trang ' + (i + 1),
        text: [...xml(chu(p)).getElementsByTagName('row')].map((r) => [...r.getElementsByTagName('c')].map((c) => {
          const v = c.getElementsByTagName('v')[0]?.textContent ?? c.textContent;
          return c.getAttribute('t') === 's' ? chung[Number(v)] : v;
        }).filter(Boolean).join(', ')).filter(Boolean).join('.\n'),
      }));
    }
    const opfPath = (chu('META-INF/container.xml').match(/full-path="([^"]+)"/) || [])[1];
    if (!opfPath || !zip[opfPath]) throw new Error('Tệp EPUB thiếu mục lục, không đọc được');
    const opf = new DOMParser().parseFromString(chu(opfPath), 'application/xml');
    const goc = opfPath.replace(/[^/]*$/, '');
    const muc = new Map([...opf.getElementsByTagName('item')].map((e) => [e.getAttribute('id'), e.getAttribute('href')]));
    return [...opf.getElementsByTagName('itemref')].map((r) => {
      const html = chu(goc + decodeURIComponent(muc.get(r.getAttribute('idref')) || ''));
      const text = boThe(html.replace(/<head[\s\S]*?<\/head>/i, ''));
      return { ten: (text.split('\n')[0] || ten).slice(0, 70), text };
    }).filter((c) => c.text.length > 20);
  }
  throw new Error('Chưa hỗ trợ loại tệp .' + duoi);
}
