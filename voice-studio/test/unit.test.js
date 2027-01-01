const test = require('node:test');
const assert = require('node:assert');
const V = require('../vn-text.js');
const A = require('../audio.js');

test('đọc số tiếng Việt', () => {
  const cap = { 0: 'không', 5: 'năm', 15: 'mười lăm', 21: 'hai mươi mốt', 24: 'hai mươi tư', 105: 'một trăm linh năm', 1000: 'một nghìn', 1005: 'một nghìn không trăm linh năm', 2027: 'hai nghìn không trăm hai mươi bảy', 1500000: 'một triệu năm trăm nghìn', 1000000000: 'một tỷ' };
  for (const [n, chu] of Object.entries(cap)) assert.strictEqual(V.docSo(n), chu, n);
});

test('ngày, giờ, phần trăm, tiền, điện thoại', () => {
  assert.strictEqual(V.chuanHoaSo('ngày 05/01/2027'), 'ngày năm tháng một năm hai nghìn không trăm hai mươi bảy');
  assert.strictEqual(V.chuanHoaSo('đạt 82,5%'), 'đạt tám mươi hai phẩy năm phần trăm');
  assert.strictEqual(V.chuanHoaSo('trước 17h30'), 'trước mười bảy giờ ba mươi phút');
  assert.strictEqual(V.chuanHoaSo('giá 1.250.000đ'), 'giá một triệu hai trăm năm mươi nghìn đồng');
  assert.strictEqual(V.chuanHoaSo('gọi 096.8888.005.'), 'gọi không chín sáu tám tám tám tám không không năm.');
  assert.strictEqual(V.chuanHoaSo('gói 5G'), 'gói 5G');
});

test('từ điển chỉ thay nguyên từ, chữ viết hoa phân biệt', () => {
  const s = V.chuanHoa('Ai đăng ký FTTH và 5G qua Tammi?');
  assert.strictEqual(s, 'Ai đăng ký ép ti ti hắt và năm gi qua tam mi?');
});

test('chia đoạn giữ đủ chữ và không vượt độ dài', () => {
  const van = 'Câu một. Câu hai rất dài, '.repeat(60) + '\nĐoạn hai! Hết.';
  const d = V.chiaDoan(van, 200);
  assert.ok(d.every((x) => x.text.length <= 201));
  assert.strictEqual(d.map((x) => x.text).join('').replace(/\s/g, ''), van.replace(/\s/g, ''));
  assert.ok(d.at(-1).hetDoan);
  const dai = V.chiaDoan('x'.repeat(1000000) + '.', 280);
  assert.strictEqual(dai.reduce((t, x) => t + x.text.length, 0), 1000001);
});

test('phân vai và phụ đề', () => {
  const p = V.phanVai('MC: Chào.\nKhách: Hỏi.\nthêm ý\nMC: Đáp.');
  assert.deepStrictEqual(p.vai, ['MC', 'Khách']);
  assert.strictEqual(p.luot[1].text, 'Hỏi. thêm ý');
  assert.strictEqual(V.phuDe([{ dau: 0, cuoi: 1.5, text: 'a' }]), '1\n00:00:00,000 --> 00:00:01,500\na\n');
});

test('âm thanh: WAV đúng đầu tệp, cắt lặng, đổi mẫu', () => {
  const a = Float32Array.from({ length: 22050 }, (_, i) => Math.sin(i / 10) * 0.5);
  assert.strictEqual(A.laiMau(a, 2).length, 11025);
  assert.ok(A.boLang(A.noi([a, A.im(3, 22050), a]), 22050).length < 22050 * 2.4);
  const [dau, pcm] = A.wavParts([A.pcm16(a)], 22050);
  assert.strictEqual(new DataView(dau).getUint32(40, true), pcm.length * 2);
  assert.strictEqual(A.xoaKhuc(a, 22050, 0, 0.5).length, 11025);
});

test('catCau tách câu theo khoảng lặng, mốc thời gian đúng', () => {
  const { catCau, chiaDong } = require('../phude.js');
  const rate = 16000;
  const a = new Float32Array(rate * 6);
  const noi = (tu, den) => { for (let i = tu * rate; i < den * rate; i++) a[i] = 0.3 * Math.sin(i / 7); };
  noi(0.5, 2); noi(3, 5.5);
  const k = catCau(a, rate);
  assert.equal(k.length, 2);
  assert.ok(Math.abs(k[0].dau - 0.38) < 0.1 && Math.abs(k[1].cuoi - 5.62) < 0.1);
  assert.deepEqual(catCau(new Float32Array(rate), rate), []);
  const d = chiaDong([{ dau: 0, cuoi: 10, text: 'một hai ba bốn năm sáu bảy tám chín mười '.repeat(4) }]);
  assert.ok(d.length > 1 && d.every((x) => x.text.length <= 84) && Math.abs(d.at(-1).cuoi - 10) < 1e-9);
});

test('mọi tệp JS/CSS đều gọi kèm số bản dựng, khớp với sw.js', () => {
  const fs = require('node:fs');
  const path = require('node:path');
  const doc = (p) => fs.readFileSync(path.join(__dirname, '..', p), 'utf8');
  const pb = doc('sw.js').match(/const PB = '(\?v=\d+)'/)[1];
  for (const trang of ['index.html', 'dubbing/index.html']) {
    const ds = [...doc(trang).matchAll(/(?:<script src|rel="stylesheet" href)="([^"]+)"/g)].map((m) => m[1]);
    assert.ok(ds.length >= 7, trang);
    for (const u of ds) assert.ok(u.endsWith(pb), `${trang}: ${u} thiếu ${pb}`);
  }
  for (const p of ['core.js', 'ai.js', 'dubbing/dubbing.js']) {
    for (const m of doc(p).matchAll(/new Worker\(([^;]*?)(?:, \{[^}]*\})?\)/g)) assert.ok(m[1].includes('BAN_DUNG'), `${p}: ${m[0]}`);
  }
});

test('phụ đề: dòng chia đều, đưa sang đọc thì nối lại thành câu', () => {
  const { chiaDong } = require('../phude.js');
  const VnText = require('../vn-text.js');
  const cau = 'Chào mừng quý khách đến với cửa hàng của chúng tôi hôm nay chúng tôi giới thiệu gói cước mới cho gia đình.';
  const d = chiaDong([{ dau: 0, cuoi: 5, text: cau }]);
  assert.equal(d.length, 2);
  assert.ok(Math.min(...d.map((x) => x.text.length)) > 40, d.map((x) => x.text).join(' | '));
  assert.equal(VnText.docSrt(VnText.phuDe(d, 'srt')), cau);
  assert.equal(VnText.docSrt('1\n00:00:00,000 --> 00:00:01,000\nXin chào.\n\n2\n00:00:01,000 --> 00:00:02,000\nMC: mời anh\n'), 'Xin chào.\nMC: mời anh');
});
