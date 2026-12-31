/* Công cụ âm thanh trên mảng mẫu Float32 (đơn kênh). */
(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.AudioTool = api;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  function noi(ds) {
    const ra = new Float32Array(ds.reduce((t, a) => t + a.length, 0));
    let o = 0;
    for (const a of ds) { ra.set(a, o); o += a.length; }
    return ra;
  }

  const im = (giay, rate) => new Float32Array(Math.max(0, Math.round(giay * rate)));

  /** Đổi tần số mẫu / cao độ bằng nội suy tuyến tính. heSo > 1: ngắn lại. */
  function laiMau(a, heSo) {
    if (Math.abs(heSo - 1) < 1e-4) return a;
    const n = Math.max(1, Math.round(a.length / heSo));
    const ra = new Float32Array(n);
    for (let i = 0; i < n; i++) {
      const x = i * heSo, j = Math.floor(x), f = x - j;
      ra[i] = (a[j] || 0) * (1 - f) + (a[j + 1] ?? a[j] ?? 0) * f;
    }
    return ra;
  }

  function dinh(a) {
    let m = 0;
    for (let i = 0; i < a.length; i++) { const v = Math.abs(a[i]); if (v > m) m = v; }
    return m;
  }

  function khuech(a, he) {
    const ra = new Float32Array(a.length);
    for (let i = 0; i < a.length; i++) ra[i] = Math.max(-1, Math.min(1, a[i] * he));
    return ra;
  }

  const chuanHoa = (a, muc = 0.92) => { const d = dinh(a); return d > 0.001 ? khuech(a, muc / d) : a; };

  function moDan(a, rate, vao = 0, ra_ = 0) {
    const ra = a.slice();
    const nv = Math.min(ra.length, Math.round(vao * rate)), nr = Math.min(ra.length, Math.round(ra_ * rate));
    for (let i = 0; i < nv; i++) ra[i] *= i / nv;
    for (let i = 0; i < nr; i++) ra[ra.length - 1 - i] *= i / nr;
    return ra;
  }

  /** Rút ngắn các khoảng lặng dài hơn giuLai giây. */
  function boLang(a, rate, nguong = 0.01, giuLai = 0.25) {
    const o = Math.round(rate * 0.02), giu = Math.round(giuLai / 0.02);
    const manh = [];
    let lang = 0;
    for (let i = 0; i < a.length; i += o) {
      const k = a.subarray(i, i + o);
      lang = dinh(k) < nguong ? lang + 1 : 0;
      if (lang <= giu) manh.push(k);
    }
    return noi(manh);
  }

  const cat = (a, rate, tu, den) => a.slice(Math.max(0, Math.round(tu * rate)), Math.min(a.length, Math.round(den * rate)));
  const xoaKhuc = (a, rate, tu, den) => noi([cat(a, rate, 0, tu), cat(a, rate, den, a.length / rate)]);

  /** Lọc nhiễu đơn giản: cắt tiếng ù dưới ~80 Hz và hạ nền khi không có tiếng. */
  function locNhieu(a, rate) {
    const rc = 1 / (2 * Math.PI * 80), al = rc / (rc + 1 / rate);
    const ra = new Float32Array(a.length);
    for (let i = 1; i < a.length; i++) ra[i] = al * (ra[i - 1] + a[i] - a[i - 1]);
    const o = Math.round(rate * 0.01);
    let he = 1;
    for (let i = 0; i < ra.length; i += o) {
      const k = ra.subarray(i, i + o);
      const dich = dinh(k) < 0.015 ? 0.15 : 1;
      for (let j = 0; j < k.length; j++) { he += (dich - he) * 0.02; k[j] *= he; }
    }
    return ra;
  }

  /** Trộn nhạc nền (lặp lại cho đủ dài), tự hạ nhạc khi có lời. */
  function tronNhac(loi, nhac, rate, mucNhac = 0.25, mucKhiCoLoi = 0.08) {
    if (!nhac.length) return loi;
    const ra = new Float32Array(loi.length);
    const o = Math.round(rate * 0.05);
    let muc = mucNhac;
    for (let i = 0; i < loi.length; i += o) {
      const dich = dinh(loi.subarray(i, i + o)) > 0.02 ? mucKhiCoLoi : mucNhac;
      const n = Math.min(o, loi.length - i);
      for (let j = 0; j < n; j++) {
        muc += (dich - muc) * (dich < muc ? 0.004 : 0.0004);
        ra[i + j] = Math.max(-1, Math.min(1, loi[i + j] + nhac[(i + j) % nhac.length] * muc));
      }
    }
    return moDan(ra, rate, 0.2, 0.8);
  }

  function pcm16(a) {
    const ra = new Int16Array(a.length);
    for (let i = 0; i < a.length; i++) {
      const v = Math.max(-1, Math.min(1, a[i]));
      ra[i] = v < 0 ? v * 0x8000 : v * 0x7fff;
    }
    return ra;
  }

  function tuPcm16(p) {
    const ra = new Float32Array(p.length);
    for (let i = 0; i < p.length; i++) ra[i] = p[i] / 0x8000;
    return ra;
  }

  /** ds: một hay nhiều mảng Int16 nối tiếp. Trả về các phần của tệp WAV. */
  function wavParts(ds, rate) {
    const soByte = ds.reduce((t, p) => t + p.length * 2, 0);
    const h = new DataView(new ArrayBuffer(44));
    const chu = (o, s) => { for (let i = 0; i < s.length; i++) h.setUint8(o + i, s.charCodeAt(i)); };
    chu(0, 'RIFF'); h.setUint32(4, 36 + soByte, true); chu(8, 'WAVEfmt '); h.setUint32(16, 16, true);
    h.setUint16(20, 1, true); h.setUint16(22, 1, true); h.setUint32(24, rate, true); h.setUint32(28, rate * 2, true);
    h.setUint16(32, 2, true); h.setUint16(34, 16, true); chu(36, 'data'); h.setUint32(40, soByte, true);
    return [h.buffer, ...ds];
  }

  /** Cần thư viện lamejs đã nạp. */
  function mp3Parts(lame, ds, rate, kbps = 128) {
    const enc = new lame.Mp3Encoder(1, rate, kbps);
    const ra = [];
    for (const p of ds) {
      for (let i = 0; i < p.length; i += 1152) {
        const b = enc.encodeBuffer(p.subarray(i, i + 1152));
        if (b.length) ra.push(new Uint8Array(b));
      }
    }
    const cuoi = enc.flush();
    if (cuoi.length) ra.push(new Uint8Array(cuoi));
    return ra;
  }

  return { noi, im, laiMau, dinh, khuech, chuanHoa, moDan, boLang, cat, xoaKhuc, locNhieu, tronNhac, pcm16, tuPcm16, wavParts, mp3Parts };
});
