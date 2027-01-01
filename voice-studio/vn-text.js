/* Xử lý văn bản tiếng Việt trước khi đọc: số, ngày, tiền, viết tắt, chia đoạn, phân vai, phụ đề. */
(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.VnText = api;
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const CHU = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];

  function docBa(n, du) {
    const tram = Math.floor(n / 100), chuc = Math.floor((n % 100) / 10), dv = n % 10;
    const ra = [];
    if (tram || du) ra.push(CHU[tram], 'trăm');
    if (chuc > 1) ra.push(CHU[chuc], 'mươi');
    else if (chuc === 1) ra.push('mười');
    else if (dv && (tram || du)) ra.push('linh');
    if (dv) {
      if (dv === 1 && chuc > 1) ra.push('mốt');
      else if (dv === 5 && chuc > 0) ra.push('lăm');
      else if (dv === 4 && chuc > 1) ra.push('tư');
      else ra.push(CHU[dv]);
    }
    return ra.join(' ');
  }

  /** Đọc số nguyên không âm, truyền dạng chuỗi chữ số. */
  function docSo(chuoi) {
    let s = String(chuoi).replace(/^0+(?=\d)/, '');
    if (s === '0') return 'không';
    if (s.length > 15) return docTungSo(s);
    const nhom = [];
    while (s.length) { nhom.unshift(Number(s.slice(-3))); s = s.slice(0, -3); }
    const hang = ['', 'nghìn', 'triệu', 'tỷ', 'nghìn tỷ'];
    const ra = [];
    nhom.forEach((n, i) => {
      const h = nhom.length - 1 - i;
      if (n) ra.push(docBa(n, i > 0), hang[h]);
      else if (h === 3 && nhom.length > 4) ra.push('tỷ');
    });
    return ra.filter(Boolean).join(' ');
  }

  const docTungSo = (s) => String(s).split('').filter((c) => /\d/.test(c)).map((c) => CHU[c]).join(' ');

  function docThapPhan(nguyen, le) {
    const phanLe = le.length <= 2 && !le.startsWith('0') ? docSo(le) : docTungSo(le);
    return docSo(nguyen) + ' phẩy ' + phanLe;
  }

  const DON_VI = { Mbps: 'mê ga bít trên giây', Gbps: 'gi ga bít trên giây', Kbps: 'ki lô bít trên giây', GB: 'gi ga bai', MB: 'mê ga bai', TB: 'tê ra bai', 'km²': 'ki lô mét vuông', km2: 'ki lô mét vuông', 'm²': 'mét vuông', m2: 'mét vuông', km: 'ki lô mét', kg: 'ki lô gam', cm: 'xăng ti mét', mm: 'mi li mét', tr: 'triệu', k: 'nghìn' };
  const thang = (m) => (Number(m) === 4 ? 'tư' : docSo(m));
  const NGAY = '(0?[1-9]|[12]\\d|3[01])';
  const THANG = '(0?[1-9]|1[0-2])';

  /** Viết số, ngày, giờ, tiền, phần trăm thành chữ. */
  function chuanHoaSo(text) {
    let s = String(text);
    s = s.replace(new RegExp(`(?:ngày\\s+)?(?<![\\d/.\\-])${NGAY}([/.\\-])${THANG}\\2((?:19|20)\\d\\d)(?!\\d)`, 'giu'),
      (_, d, _c, m, y) => `ngày ${docSo(d)} tháng ${thang(m)} năm ${docSo(y)}`);
    s = s.replace(/(tháng\s+)?(?<![\d/]|[Ss]ố )(0?[1-9]|1[0-2])\/((?:19|20)\d\d)(?!\d)/gi,
      (_, _t, m, y) => `tháng ${thang(m)} năm ${docSo(y)}`);
    // Ngày không ghi năm chỉ nhận khi có chữ "ngày", "mùng" đứng trước, kể cả vế sau của một khoảng ngày.
    s = s.replace(new RegExp(`(ngày|mùng|mồng)\\s+${NGAY}/${THANG}(\\s*(?:đến|tới|–|-)\\s*)${NGAY}/${THANG}(?![/\\d])`, 'giu'),
      (_, n, d, m, noi, d2, m2) => `${n} ${docSo(d)} tháng ${thang(m)}${/[–-]/.test(noi) ? ' đến ' : noi}${docSo(d2)} tháng ${thang(m2)}`);
    s = s.replace(new RegExp(`(ngày|mùng|mồng)\\s+${NGAY}/${THANG}(?![/\\d])`, 'giu'), (_, n, d, m) => `${n} ${docSo(d)} tháng ${thang(m)}`);
    s = s.replace(/\b([01]?\d|2[0-3])[h:]([0-5]\d)\b/g,
      (_, h, m) => `${docSo(h)} giờ${Number(m) ? ' ' + docSo(m) + ' phút' : ''}`);
    s = s.replace(/\b([01]?\d|2[0-3])h\b/g, (_, h) => `${docSo(h)} giờ`);
    // Số điện thoại: đọc từng chữ số.
    s = s.replace(/(?<![\d.,])(?:\+84|0)(?:[\s.]?\d){8,10}(?![\d.,]*\d)/g, (m) => docTungSo(m.replace('+84', '0')));
    // Số phiên bản, số viết dấu chấm thập phân: đọc "chấm". Nhóm ba chữ số là dấu phân cách hàng nghìn.
    s = s.replace(/(?<![\d.])\d+(?:\.\d+)+(?![\d]|\.\d)/g, (m) => (/^\d{1,3}(?:\.\d{3})+$/.test(m) ? m : m.split('.').join(' chấm ')));
    s = s.replace(/(\d)\s?\/\s?(?=\d)/g, '$1 trên ');
    s = s.replace(/(\d)\s?(Mbps|Gbps|Kbps|GB|MB|TB|km²|km2|m²|m2|km|kg|cm|mm)(?![\p{L}\d])/gu, (_, n, dv) => `${n} ${DON_VI[dv]}`);
    s = s.replace(/(\d)(k|tr)(?![\p{L}\d])/gu, (_, n, dv) => `${n} ${DON_VI[dv]}`);
    const so = '(\\d{1,3}(?:\\.\\d{3})+|\\d+)(?:,(\\d+))?';
    const doc = (n, le) => (le ? docThapPhan(n.replace(/\./g, ''), le) : docSo(n.replace(/\./g, '')));
    s = s.replace(new RegExp(so + '\\s?%', 'g'), (_, n, le) => doc(n, le) + ' phần trăm');
    s = s.replace(new RegExp(so + '\\s?(?:VNĐ|VND|đồng|đ)(?![\\p{L}])', 'giu'), (_, n, le) => doc(n, le) + ' đồng');
    s = s.replace(new RegExp(so + '\\s?(?:USD|\\$)(?![\\p{L}])', 'giu'), (_, n, le) => doc(n, le) + ' đô la');
    s = s.replace(new RegExp('(?<![\\p{L}\\d])' + so + '(?![\\p{L}\\d])', 'gu'), (_, n, le) => {
      if (/^0\d/.test(n)) return docTungSo(n) + (le ? ' phẩy ' + docTungSo(le) : '');
      return doc(n, le);
    });
    // "90.000đ/tháng" đọc là "… đồng một tháng".
    s = s.replace(/(đồng|nghìn|triệu|tỷ|bai|phút|đô la)\s?\/\s?(tháng|ngày|năm|tuần|giờ|người|hộ|thuê bao)(?![\p{L}])/giu, '$1 một $2');
    return s;
  }

  const TU_DIEN_VIETTEL = [
    ['FTTH', 'ép ti ti hắt'], ['GPON', 'gi pon'], ['KPI', 'ca pi ai'], ['Tammi', 'tam mi'],
    ['MySign', 'mai sai'], ['5G', 'năm gi'], ['4G', 'bốn gi'], ['VoLTE', 'vo eo ti i'],
    ['CNKD', 'cá nhân kinh doanh'], ['CSKH', 'chăm sóc khách hàng'], ['SXKD', 'sản xuất kinh doanh'],
    ['UBND', 'ủy ban nhân dân'], ['THPT', 'trung học phổ thông'], ['THCS', 'trung học cơ sở'],
    ['TP.', 'thành phố'], ['Wifi', 'quai phai'], ['SIM', 'sim'], ['AI', 'ây ai'], ['OTP', 'o tê pê'],
    ['QR', 'quy a'], ['CCCD', 'căn cước công dân'], ['BHXH', 'bảo hiểm xã hội'],
  ];

  const thoat = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

  function apTuDien(text, tuDien) {
    let s = text;
    const ds = [...tuDien].filter((x) => x && x[0]).sort((a, b) => b[0].length - a[0].length);
    for (const [tu, doc] of ds) {
      // Từ viết hoa toàn bộ thì phân biệt hoa thường (tránh "ai" bị đọc như "AI").
      const co = tu === tu.toUpperCase() ? 'gu' : 'giu';
      s = s.replace(new RegExp(`(?<![\\p{L}\\d])${thoat(tu)}(?![\\p{L}\\d])`, co), () => doc);
    }
    return s;
  }

  function chuanHoa(text, { tuDien = TU_DIEN_VIETTEL, tiengViet = true } = {}) {
    let s = String(text).normalize('NFC').replace(/[\u200b\ufeff]/g, '');
    s = apTuDien(s, tuDien);
    if (tiengViet) s = chuanHoaSo(s);
    return s.replace(/[*_#>`|]+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  // Dấu chấm sau chữ viết tắt ("TP. Hồ Chí Minh", "Nguyễn V. An") không phải hết câu.
  const VIET_TAT = /(?:^|[\s(])(?:TP|Tp|TT|TX|ThS|TS|PGS|GS|BS|KS|Mr|Mrs|Dr|[A-ZĐ])\.$/;

  /** Chỉ ngắt câu khi sau dấu câu có khoảng trắng, để không cắt giữa số "1.000.000", địa chỉ web, số phiên bản. */
  function tachCau(p) {
    const ra = [];
    for (const manh of p.split(/(?<=[.!?…;]["”')\]]*)\s+|(?<=[。！？])/)) {
      if (ra.length && VIET_TAT.test(ra[ra.length - 1])) ra[ra.length - 1] += ' ' + manh;
      else ra.push(manh);
    }
    return ra;
  }

  /** Chia văn bản dài thành đoạn đọc (theo câu), đánh dấu chỗ hết đoạn văn. */
  function chiaDoan(text, toiDa = 280) {
    const ra = [];
    for (const para of String(text).split(/\n+/)) {
      const p = para.trim();
      if (!p) continue;
      const cau = tachCau(p);
      let dem = '';
      const day = () => { if (dem.trim()) ra.push({ text: dem.trim(), hetDoan: false }); dem = ''; };
      for (let c of cau) {
        c = c.trim();
        if (!c) continue;
        while (c.length > toiDa) {
          let cat = c.lastIndexOf(', ', toiDa - 1); // dấu phẩy có khoảng trắng: không cắt giữa "2,5"
          if (cat < toiDa / 3) cat = c.lastIndexOf(' ', toiDa);
          if (cat <= 0) cat = toiDa;
          day();
          ra.push({ text: c.slice(0, cat + 1).trim(), hetDoan: false });
          c = c.slice(cat + 1).trim();
        }
        // Gộp câu rất ngắn vào câu trước để nhịp đọc liền mạch.
        if (dem && (dem + ' ' + c).length <= toiDa && c.length < 40) dem += ' ' + c;
        else { day(); dem = c; }
      }
      day();
      if (ra.length) ra[ra.length - 1].hetDoan = true;
    }
    return ra;
  }

  /** "Tên: lời thoại" -> danh sách lượt; dòng không có tên nối vào người trước. */
  function phanVai(text) {
    const luot = [], vai = [];
    for (const dong of String(text).split(/\n+/)) {
      const d = dong.trim();
      if (!d) continue;
      const m = d.match(/^([^:：]{1,30})\s*[:：]\s*(.+)$/);
      if (m && !/^https?$/i.test(m[1]) && !/\d$/.test(m[1])) {
        const ten = m[1].trim();
        if (!vai.includes(ten)) vai.push(ten);
        luot.push({ vai: ten, text: m[2].trim() });
      } else if (luot.length) {
        luot[luot.length - 1].text += ' ' + d;
      } else {
        if (!vai.includes('Người dẫn')) vai.push('Người dẫn');
        luot.push({ vai: 'Người dẫn', text: d });
      }
    }
    return { vai, luot };
  }

  function gio(giay, dauLe) {
    const ms = Math.max(0, Math.round(giay * 1000));
    const h = String(Math.floor(ms / 3600000)).padStart(2, '0');
    const m = String(Math.floor(ms / 60000) % 60).padStart(2, '0');
    const s = String(Math.floor(ms / 1000) % 60).padStart(2, '0');
    return `${h}:${m}:${s}${dauLe}${String(ms % 1000).padStart(3, '0')}`;
  }

  /** moc: [{dau, cuoi, text}] tính bằng giây. */
  function phuDe(moc, kieu = 'srt') {
    const le = kieu === 'vtt' ? '.' : ',';
    const than = moc.map((c, i) => `${kieu === 'vtt' ? '' : i + 1 + '\n'}${gio(c.dau, le)} --> ${gio(c.cuoi, le)}\n${c.text}\n`).join('\n');
    return (kieu === 'vtt' ? 'WEBVTT\n\n' : '') + than;
  }

  function docSrt(noiDung) {
    return String(noiDung).replace(/\r/g, '').split('\n')
      .filter((d) => d.trim() && !/^\d+$/.test(d.trim()) && !/-->/.test(d) && !/^WEBVTT/.test(d))
      .map((d) => d.replace(/<[^>]+>/g, '').trim())
      // Một câu bị ngắt qua nhiều dòng phụ đề được nối lại, nếu không máy đọc sẽ dừng giữa câu.
      .reduce((ra, d) => (ra ? ra + (/[.!?…:]["”')\]]*$/.test(ra) || /^([-–]|[\p{L}\d ]{1,20}:\s)/u.test(d) ? '\n' : ' ') + d : d), '');
  }

  return { docSo, docTungSo, chuanHoaSo, chuanHoa, apTuDien, chiaDoan, phanVai, phuDe, docSrt, TU_DIEN_VIETTEL };
});
