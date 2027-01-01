/* Cắt câu theo khoảng lặng và chia dòng phụ đề, dùng chung cho Voice Studio và Dubbing Studio. */
'use strict';

// Tiếng Việt dùng PhoWhisper (VinAI, BSD-3; bản ONNX của huuquyet), tiếng khác dùng Whisper.
const NHAN_DANG = [['base', 'Nhanh (tải khoảng 80 MB)'], ['small', 'Chính xác hơn (khoảng 250 MB, nên dùng máy tính)']];
const moHinhNghe = (co, lang) => `${lang === 'vi' ? 'huuquyet/PhoWhisper' : 'Xenova/whisper'}-${co === 'small' ? 'small' : 'base'}`;
const vietHoaDau = (t) => String(t || '').trim().replace(/^\p{Ll}/u, (c) => c.toUpperCase());

/**
 * Tách tiếng 16 kHz thành từng câu nói theo chỗ ngừng. Mốc thời gian lấy từ chính chỗ ngừng nên
 * không phụ thuộc mô hình nhận dạng có trả mốc hay không, và đoạn im lặng không bị đưa vào máy nghe.
 */
function catCau(a, rate = 16000, { nghi = 0.35, toiDa = 9, dem = 0.12 } = {}) {
  const khung = Math.round(0.03 * rate);
  const muc = [];
  for (let i = 0; i < a.length; i += khung) {
    let t = 0;
    const het = Math.min(a.length, i + khung);
    for (let j = i; j < het; j++) t += a[j] * a[j];
    muc.push(Math.sqrt(t / (het - i)));
  }
  const xep = [...muc].sort((x, y) => x - y);
  const cao = xep[Math.floor(xep.length * 0.95)] || 0;
  if (cao < 0.005) return [];
  const nguong = Math.max(0.004, Math.min(cao * 0.12, (xep[Math.floor(xep.length * 0.15)] || 0) * 3 + 0.004));
  const giay = khung / rate;
  const vung = [];
  for (let i = 0; i < muc.length; i++) {
    if (muc[i] < nguong) continue;
    const cuoi = vung[vung.length - 1];
    if (cuoi && (i - cuoi[1]) * giay < nghi) cuoi[1] = i + 1; else vung.push([i, i + 1]);
  }
  // Đoạn quá dài: bẻ ở chỗ nhỏ tiếng nhất trong khoảng giữa.
  const nho = [];
  const be = ([d, c]) => {
    if ((c - d) * giay <= toiDa) { nho.push([d, c]); return; }
    let chon = d + Math.floor((c - d) / 2), min = Infinity;
    const tu = d + Math.floor(2 / giay), den = Math.min(c - Math.floor(2 / giay), d + Math.floor(toiDa / giay));
    for (let i = tu; i < den; i++) if (muc[i] < min) { min = muc[i]; chon = i; }
    be([d, chon]);
    be([chon, c]);
  };
  vung.filter(([d, c]) => (c - d) * giay >= 0.2).forEach(be);
  return nho.map(([d, c], k) => {
    const dau = Math.max(k ? nho[k - 1][1] * giay : 0, d * giay - dem);
    const cuoi = Math.min(k < nho.length - 1 ? nho[k + 1][0] * giay : a.length / rate, c * giay + dem);
    return { dau, cuoi, mau: a.slice(Math.round(dau * rate), Math.round(cuoi * rate)) };
  });
}

/** Câu dài được chia thành nhiều dòng phụ đề, thời gian chia theo số ký tự. */
function chiaDong(moc, toiDa = 84) {
  const ra = [];
  for (const m of moc) {
    const tu = m.text.trim().split(/\s+/).filter(Boolean);
    if (!tu.length) continue;
    const nhom = [''];
    // Chia các dòng dài gần bằng nhau, để không còn một dòng cuối chỉ vài chữ.
    const dai = tu.join(' ').length, soDong = Math.ceil(dai / toiDa), dich = dai / soDong;
    for (const w of tu) {
      const cuoi = nhom[nhom.length - 1];
      if (cuoi && (cuoi.length + w.length + 1 > toiDa || (nhom.length < soDong && cuoi.length + (w.length + 1) / 2 > dich) || (/[.!?…]$/.test(cuoi) && cuoi.length > 30))) nhom.push(w);
      else nhom[nhom.length - 1] = cuoi ? cuoi + ' ' + w : w;
    }
    const tong = nhom.reduce((t, x) => t + x.length, 0);
    let t = m.dau;
    for (const text of nhom) {
      const het = t + ((m.cuoi - m.dau) * text.length) / tong;
      ra.push({ dau: t, cuoi: het, text });
      t = het;
    }
  }
  return ra;
}

if (typeof module !== 'undefined') module.exports = { catCau, chiaDong };
