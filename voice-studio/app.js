/* Giao diện. */
'use strict';
const TRANG = {
  'tong-quan': ['home', 'Tổng quan', '#d6002a'], 'kho-giong': ['mic', 'Kho giọng AI', '#7c3aed'], 'tao-audio': ['taoAudio', 'Tạo Audio', '#ea580c'], 'tro-ly-ai': ['ai', 'Trợ lý AI', '#db2777'],
  'hoi-thoai': ['chat', 'Hội thoại AI', '#0284c7'], 'voice-clone': ['nguoi', 'Voice Clone', '#475569'], studio: ['chinh', 'Audio Studio', '#0d9488'],
  podcast: ['radio', 'Podcast AI', '#4338ca'], 'long-tieng': ['phim', 'Lồng tiếng', '#be123c'], 'sach-noi': ['sach', 'Sách nói AI', '#15803d'],
  'hang-doi': ['gio', 'Hàng đợi', '#92400e'], 'thanh-pham': ['tainghe', 'Thành phẩm', '#1565d8'], engine: ['chip', 'Engine & Model', '#475569'],
  'du-lieu': ['kho', 'Quản lý dữ liệu', '#475569'], 'cai-dat': ['banhrang', 'Cài đặt & giao diện', '#475569'], 'huong-dan': ['hoi', 'Hướng dẫn', '#475569'],
};
const NHOM = [['LÀM VIỆC', ['tong-quan', 'tao-audio', 'kho-giong', 'tro-ly-ai', 'hoi-thoai', 'podcast', 'long-tieng', 'sach-noi', 'studio', 'voice-clone', 'hang-doi', 'thanh-pham']], ['HỆ THỐNG', ['engine', 'du-lieu', 'cai-dat', 'huong-dan']]];
const KIEU = {
  'tu-nhien': ['Tự nhiên', 1, 1, 0.25, 0.6], 'ban-tin': ['Bản tin', 1.05, 1, 0.22, 0.55], 'quang-cao': ['Quảng cáo', 1.12, 1.03, 0.15, 0.35],
  'ke-chuyen': ['Kể chuyện', 0.9, 0.98, 0.45, 0.9], 'dao-tao': ['Đào tạo', 0.92, 1, 0.4, 0.8], 'tong-dai': ['Tổng đài', 0.97, 1, 0.3, 0.6],
};
const MAU_CAU = {
  'Chào khách hàng': 'Xin chào Quý khách! Viettel Khu vực Vĩnh Hưng hân hạnh được phục vụ. Internet cáp quang FTTH tốc độ cao, lắp đặt nhanh trong ngày.',
  'Bản tin KPI': 'Bản tin KPI ngày 05/01/2027. Toàn khu vực đạt 82,5% kế hoạch FTTH. Đề nghị các đồng chí CNKD tập trung bám địa bàn, hoàn thành trước 17h.',
  'Truyền thông Tammi': 'Mời bà con cài đặt Tammi để tra cước, nạp tiền và nhận ưu đãi 5G ngay trên điện thoại.',
  'Kể chuyện': 'Ngày xửa ngày xưa, ở một làng quê yên bình bên dòng sông Vàm Cỏ, có hai anh em sống rất thuận hòa.',
};
const P = Object.assign({ tocDo: 1, cao: 1, amLuong: 1, nghiCau: 0.25, nghiDoan: 0.6 }, luu.doc('giongdoc', {}));
const NHAP = { van: luu.doc('nhap', ''), thoai: 'MC: Chào mừng bà con đến với bản tin chuyển đổi số xã nhà.\nKhách: Cho tôi hỏi, đăng ký 5G ở đâu?\nMC: Dạ, anh chị có thể đăng ký ngay trên Tammi hoặc tại cửa hàng Viettel gần nhất.', vai: {} };

const giongVi = () => GIONG.filter((g) => g.lang.startsWith('vi'));

function truot(k, nhan, min, max, buoc, lop = '') {
  return `<label class="truot ${lop}">${nhan}: <b id="v-${k}">${P[k]}</b><input type="range" data-p="${k}" min="${min}" max="${max}" step="${buoc}" value="${P[k]}"></label>`;
}
const bangChinh = () => `<div class="the"><h3>${ic('chinh')} Cách đọc</h3>
<div class="hang"><label>Phong cách <select id="kieu"><option value="">— tùy chỉnh —</option>${Object.entries(KIEU).map(([k, v]) => `<option value="${k}">${v[0]}</option>`).join('')}</select></label><button type="button" id="ngheKieu" class="phu">${ic('phat')} Nghe thử</button></div>
<div class="nho mo">Phong cách chỉnh nhịp và quãng nghỉ, không đổi cảm xúc của giọng.</div>
${truot('tocDo', 'Tốc độ', 0.6, 1.6, 0.02)}${truot('cao', 'Cao độ', 0.85, 1.2, 0.01, 'nangCao')}${truot('amLuong', 'Âm lượng', 0.5, 1.8, 0.05)}
${truot('nghiCau', 'Nghỉ giữa câu (giây)', 0, 1.5, 0.05, 'nangCao')}${truot('nghiDoan', 'Nghỉ giữa đoạn (giây)', 0, 3, 0.1, 'nangCao')}</div>`;
function noiChinh() {
  $$('[data-p]').forEach((e) => { e.oninput = () => { P[e.dataset.p] = Number(e.value); $('#v-' + e.dataset.p).textContent = e.value; luu.ghi('giongdoc', P); $('#van')?.oninput?.(); }; });
  if ($('#ngheKieu')) $('#ngheKieu').onclick = (e) => {
    const id = $('#giong')?.value || $('#vai0')?.value || CD.giong;
    const cau = $('#van') ? VnText.chiaDoan($('#van').value)[0]?.text : '';
    ngheThu(id, e.currentTarget, cau);
  };
  if ($('#kieu')) $('#kieu').onchange = (e) => {
    const k = KIEU[e.target.value];
    if (!k) return;
    Object.assign(P, { tocDo: k[1], cao: k[2], nghiCau: k[3], nghiDoan: k[4] });
    luu.ghi('giongdoc', P);
    $$('[data-p]').forEach((x) => { x.value = P[x.dataset.p]; $('#v-' + x.dataset.p).textContent = P[x.dataset.p]; });
    $('#van')?.oninput?.();
  };
}

/* ---------- Danh sách công việc ---------- */
const TT = { cho: 'Đang chờ', chay: 'Đang tạo', xong: 'Hoàn thành', loi: 'Lỗi', 'tam-dung': 'Tạm dừng' };
const giayViec = (v) => v.mau.reduce((a, b) => a + b, 0) / v.rate;
const CHO_XOA = new Set(); // bài đang chờ bấm xoá lần hai; giữ ngoài giao diện vì danh sách vẽ lại liên tục
function theViec(v) {
  const pc = Math.round((100 * v.xong) / v.doan.length);
  return `<div class="the" data-viec="${v.id}">
  <div class="hang"><b>${h(v.ten)}</b><span class="tag">${h(v.loai)}</span><span class="tag ${v.trangThai === 'xong' ? 'tot' : v.trangThai === 'loi' ? 'canh' : ''}">${TT[v.trangThai]}</span><span class="nho mo">${new Date(v.tao).toLocaleString('vi-VN')} · ${v.xong}/${v.doan.length} đoạn · ${thoiLuong(giayViec(v))}</span></div>
  ${v.trangThai !== 'xong' ? `<div class="thanh"><i style="width:${pc}%"></i></div>` : ''}
  ${HANG.dangChay === v.id && HANG.taiGiong != null ? `<div class="nho">Đang tải mô hình giọng lần đầu: ${Math.round(HANG.taiGiong * 100)}%</div>` : ''}
  ${v.loi ? `<div class="nho" style="color:#d97706">${h(v.loi)}</div>` : ''}
  <div class="hang" style="margin-top:6px">
  ${v.trangThai === 'xong' ? `<button data-v="nghe" class="chinh">${ic('phat')} Nghe</button><button data-v="wav">${ic('tai')} WAV</button><button data-v="mp3">${ic('tai')} MP3</button><button data-v="srt" class="nangCao">${ic('phude')} SRT</button><button data-v="vtt" class="nangCao">${ic('phude')} VTT</button><button data-v="studio">${ic('chinh')} Sửa</button><button data-v="ten" class="nangCao">${ic('sua')} Đổi tên</button>` : ''}
  ${v.trangThai === 'chay' || v.trangThai === 'cho' ? `<button data-v="dung">${ic('ngung')} Tạm dừng</button>` : ''}
  ${v.trangThai === 'tam-dung' || v.trangThai === 'loi' ? `<button data-v="tiep">${ic('phat')} Tiếp tục</button>` : ''}
  <button data-v="xoa">${ic('xoa')} ${CHO_XOA.has(v.id) ? 'Bấm lần nữa để xoá' : 'Xoá'}</button></div><div data-may></div></div>`;
}

async function veDanhSach(el, loc, trong, toiDa = 100) {
  const ds = (await DB.viec()).filter(loc).sort((a, b) => b.tao - a.tao).slice(0, toiDa);
  // Giữ trình phát đang mở khi vẽ lại.
  const giu = new Map($$('[data-viec]', el).map((e) => [e.dataset.viec, $('[data-may]', e).firstElementChild]));
  el.innerHTML = ds.length ? ds.map(theViec).join('') : `<div class="the mo">${trong}</div>`;
  $$('[data-viec]', el).forEach((e) => { const a = giu.get(e.dataset.viec); if (a) $('[data-may]', e).append(a); });
}

async function lamViec(e) {
  const nut = e.target.closest('button[data-v]');
  if (!nut) return;
  const id = nut.closest('[data-viec]').dataset.viec, lenh = nut.dataset.v;
  if (lenh === 'xoa') {
    if (CHO_XOA.delete(id)) return dungViec(id, true);
    CHO_XOA.add(id);
    nut.textContent = 'Bấm lần nữa để xoá';
    setTimeout(() => { if (CHO_XOA.delete(id)) baoDoi(); }, 6000);
    return;
  }
  if (lenh === 'dung') return dungViec(id, false);
  if (lenh === 'tiep') return tiepViec(id);
  const v = await DB.layViec(id);
  if (!v) return baoDoi();
  try {
    if (lenh === 'nghe') {
      const o = $('[data-may]', nut.closest('[data-viec]'));
      o.innerHTML = '<audio controls autoplay></audio>';
      o.firstChild.src = URL.createObjectURL(await wavCua(v));
    } else if (lenh === 'wav') taiVe(await wavCua(v), v.ten + '.wav');
    else if (lenh === 'mp3') { bao('Đang nén MP3…'); taiVe(await mp3Tu(await pcmCua(id), v.rate), v.ten + '.mp3'); }
    else if (lenh === 'srt' || lenh === 'vtt') taiVe(new Blob([VnText.phuDe(mocPhuDe(v), lenh)]), v.ten + '.' + lenh);
    else if (lenh === 'studio') { await STUDIO.nap(await mauCua(id), v.rate, v.ten); location.hash = '#studio'; }
    else if (lenh === 'ten') {
      const o = $('[data-may]', nut.closest('[data-viec]'));
      o.innerHTML = '<div class="hang"><input><button type="button">Lưu tên</button></div>';
      $('input', o).value = v.ten;
      $('button', o).onclick = async () => { v.ten = $('input', o).value.trim() || v.ten; o.innerHTML = ''; await DB.ghiViec(v); baoDoi(); };
    }
  } catch (err) { bao(loiViet(err), 6000); }
}

/* ---------- Các trang ---------- */
const VE = {};

VE['tong-quan'] = async (m) => {
  const ds = await DB.viec(), tai = await modelDaTai();
  if (!m.isConnected) return; // đã chuyển sang trang khác trong lúc chờ
  const o = (so, nhan) => `<div class="the"><div class="so-lon">${so}</div><div class="mo">${nhan}</div></div>`;
  const oChuc = ['tao-audio', 'kho-giong', 'tro-ly-ai', 'hoi-thoai', 'podcast', 'long-tieng', 'sach-noi', 'studio', 'thanh-pham'];
  m.innerHTML = `<div class="bia"><div><span class="eyeline">THẠCH VOICE &nbsp; / &nbsp; AI STUDIO</span><h1>Tổng quan</h1><p>Tạo giọng đọc từ văn bản, hội thoại và sách nói ngay trên máy.${MC.giong.length ? ' Giọng máy chủ có hạn mức ký tự mỗi ngày.' : ''}</p><div class="hang"><a class="nut" href="#tao-audio">${ic('taoAudio')} Tạo audio ngay</a><a class="nut trong" href="#kho-giong">${ic('mic')} Chọn giọng</a><a class="nut trong" href="dubbing/">Lồng tiếng video ↗</a></div></div><div class="wave" aria-hidden="true">${Array.from({length:59},(_,i)=>'<i style="height:'+Math.round(9+Math.pow(Math.sin(i*.175),2)*(.25+.75*Math.abs(Math.cos(i*2.15)))*86)+'%"></i>').join('')}</div></div>
  <div class="o-luoi">${oChuc.map((k) => `<a class="o" href="#${k}" style="--m:${TRANG[k][2]}"><i>${ic(TRANG[k][0])}</i>${TRANG[k][1]}</a>`).join('')}</div>
  <div class="luoi chi-so">${o(giongVi().filter((g) => g.loai === 'piper').length, `giọng Việt trong danh mục (${giongVi().filter((g) => g.loai === 'piper' && g.thuongMai === true).length} dùng cho kinh doanh được)`)}${o(GIONG.filter((g) => g.loai === 'piper').length, 'giọng trình duyệt phát hiện')}${o(KIEM_DINH.size, 'giọng đã nghe thử thành công')}${o(tai.size, 'mô hình đã tải về')}${o(ds.filter((v) => v.trangThai === 'xong').length, 'thành phẩm')}${o(thoiLuong(ds.reduce((t, v) => t + giayViec(v), 0)), 'thời lượng đã tạo')}</div>
  <h3 style="margin-top:14px">Gần đây</h3><div id="ds"></div>`;
  const ve = () => veDanhSach($('#ds'), () => true, 'Chưa có bài nào. Vào Tạo Audio để bắt đầu.', 5);
  $('#ds').onclick = lamViec;
  await ve();
  return ve;
};

const LOC = { q: '', lang: 'vi_VN', kieu: 'dung-ngay', so: 60, mo: null };
const NHAN_GIONG = ['Nam', 'Nữ', 'Trẻ em', 'Người cao tuổi', 'Miền Bắc', 'Miền Trung', 'Miền Nam', 'MC - Thời sự', 'Quảng cáo', 'Kể chuyện', 'Đào tạo', 'Tổng đài', 'Lồng tiếng'];
const nhanCua = (g) => [...new Set([...(g.coSan || []), ...(NHAN[g.id] || [])])];

VE['kho-giong'] = async (m) => {
  const tai = await modelDaTai();
  if (!m.isConnected) return; // đã chuyển sang trang khác trong lúc chờ
  const langs = [...new Map(GIONG.map((g) => [g.lang, g.lang === 'vi_VN' ? 'Tiếng Việt (Vietnam)' : g.tenLang]))];
  m.innerHTML = `<h1>Kho giọng AI</h1><p class="mo">${GIONG.length} giọng, ${langs.length} ngôn ngữ. Đã bỏ các bản trùng người đọc. Giọng VieNeu có sẵn nhãn giới tính, miền, phong cách; giọng khác bạn tự gắn sau khi nghe.</p>
  ${GIONG.some((g) => g.loai === 'sv') ? `<p class="nho">Có ${GIONG.filter((g) => g.loai === 'sv').length} giọng máy chủ (${h([...new Set(MC.giong.map((n) => n.ten))].join(', '))}): chữ được gửi lên máy chủ khi đọc${MC.con != null ? `, hôm nay còn ${MC.con.toLocaleString('vi-VN')} ký tự` : ''}.</p>` : MC.loi ? `<p class="nho mo">${h(MC.loi)}</p>` : ''}
  <div class="hang"><input id="q" placeholder="Tìm tên giọng, nhãn…" value="${h(LOC.q)}">
  <select id="lang"><option value="">Mọi ngôn ngữ</option>${langs.map(([c, t]) => `<option value="${c}"${c === LOC.lang ? ' selected' : ''}>${h(t)}</option>`).join('')}</select></div>
  <div class="hang" id="chips" style="margin:8px 0">${[['dung-ngay', 'Dùng được ngay'], ...(GIONG.some((g) => g.loai === 'sv') ? [['may-chu', 'Giọng máy chủ']] : []), ['tat-ca', 'Tất cả'], ['yeu-thich', 'Yêu thích'], ['da-tai', 'Đã tải'], ['kiem-dinh', 'Đã đọc thử'], ['trinh-duyet', 'Chạy trên trình duyệt'], ['may', 'Cần máy đọc'], ['thuong-mai', 'Dùng thương mại được'], ...NHAN_GIONG.map((n) => ['nhan:' + n, n])].map(([k, t]) => `<button data-k="${h(k)}" class="${LOC.kieu === k ? 'chon' : ''}">${t}</button>`).join('')}</div>
  <div class="hai"><div><div id="dem" class="nho mo"></div><div class="luoi" id="ds"></div><button id="them">Xem thêm</button></div><div id="ct"></div></div>`;
  const loc = () => GIONG.filter((g) => (!LOC.lang || g.lang === LOC.lang)
    && (!LOC.q || (g.ten + ' ' + g.tenLang + ' ' + nhanCua(g).join(' ')).toLowerCase().includes(LOC.q.toLowerCase()))
    && (LOC.kieu === 'tat-ca' || (LOC.kieu === 'dung-ngay' && dungDuoc(g)) || (LOC.kieu === 'yeu-thich' && YEU_THICH.has(g.id)) || (LOC.kieu === 'da-tai' && tai.has(g.key)) || (LOC.kieu === 'kiem-dinh' && KIEM_DINH.has(g.id))
      || (LOC.kieu === 'may-chu' && g.loai === 'sv') || (LOC.kieu === 'trinh-duyet' && g.loai === 'piper') || (LOC.kieu === 'may' && g.loai === 'may') || (LOC.kieu === 'thuong-mai' && g.thuongMai === true) || (LOC.kieu.startsWith('nhan:') && nhanCua(g).includes(LOC.kieu.slice(5)))));
  const tags = (g) => `<span class="tag">${h(g.chatLuong)}</span>${g.loai === 'sv' ? '<span class="tag canh">Qua máy chủ</span>' : g.loai === 'may' ? '<span class="tag canh">Cần máy đọc</span>' : `<span class="tag ${tai.has(g.key) ? 'tot' : ''}">${tai.has(g.key) ? 'Đã tải' : 'Cần tải ' + mb(g.dungLuong)}</span>`}${KIEM_DINH.has(g.id) ? '<span class="tag tot">Đã đọc thử</span>' : ''}${g.thuongMai === false ? '<span class="tag canh">Phi thương mại</span>' : ''}${nhanCua(g).map((n) => `<span class="tag">${h(n)}</span>`).join('')}`;
  const veDs = () => {
    const ds = loc();
    $('#dem').textContent = ds.length + ' giọng phù hợp';
    $('#ds').innerHTML = ds.slice(0, LOC.so).map((g) => `<div class="the" data-g="${h(g.id)}"><div class="hang" style="flex-wrap:nowrap">${anhGiong(g)}<div style="flex:1;min-width:0"><b>${h(g.ten)}</b><div class="nho mo">${h(g.tenLang)}</div></div><button class="tron${YEU_THICH.has(g.id) ? ' dang' : ''}" data-a="thich" title="Yêu thích" aria-label="Yêu thích">${ic('tim')}</button></div><div class="nhanG">${tags(g)}</div><div class="nutG">${dungDuoc(g) ? `<button data-a="nghe" class="phu">${ic('phat')} Nghe thử</button><button data-a="dung" class="chinh">${ic('ok')} Dùng giọng</button>` : `<a class="nut" href="#engine">${ic('chip')} Bật máy đọc để nghe</a>`}<button data-a="ct">${ic('hoi')} Chi tiết</button></div></div>`).join('');
    $('#them').style.display = ds.length > LOC.so ? '' : 'none';
  };
  const veCt = async () => {
    const g = GIONG_THEO_ID.get(LOC.mo);
    if (!g) { $('#ct').innerHTML = '<div class="the mo">Bấm “Chi tiết” để xem giấy phép, gắn nhãn và đọc thử câu riêng.</div>'; return; }
    $('#ct').innerHTML = `<div class="the"><h3>${h(g.ten)}</h3><div class="nho mo">${h(g.tenLang)} · ${g.loai === 'sv' ? 'Dịch vụ giọng đọc trên máy chủ' : g.loai === 'may' ? 'VieNeu-TTS v3 Turbo' : 'Piper (VITS)'}</div>
    <p class="nho">Giấy phép: <b id="gp">${h(g.giayPhep || 'đang đọc thẻ mô hình…')}</b>${g.loai === 'piper' ? ` · <a href="${h(g.trang || 'https://huggingface.co/rhasspy/piper-voices/blob/main/' + g.card)}" target="_blank" rel="noopener">thẻ mô hình</a>` : ''}</p>${g.trang ? '<p class="nho mo">Giọng tổng hợp bằng AI; tác giả mô hình không công bố việc xin đồng ý của người có giọng gốc.</p>' : ''}
    ${g.thuongMai === false ? '<p class="nho" style="color:#d97706">Giọng này không được dùng cho quảng cáo, bán hàng hay mục đích kinh doanh.</p>' : ''}
    <div class="hang">${NHAN_GIONG.map((n) => `<label class="nho"><input type="checkbox" data-n="${h(n)}"${(NHAN[g.id] || []).includes(n) ? ' checked' : ''}>${n}</label>`).join('')}</div>
    <textarea id="cau" style="min-height:70px">Xin chào Quý khách, cảm ơn đã sử dụng dịch vụ Viettel.</textarea><button id="thu" class="phu">${ic('phat')} Đọc thử câu này</button></div>`;
    $('#thu').onclick = (e) => ngheThu(g.id, e.currentTarget, $('#cau').value);
    $$('#ct [data-n]').forEach((c) => { c.onchange = () => { NHAN[g.id] = $$('#ct [data-n]:checked').map((x) => x.dataset.n); luu.ghi('nhan', NHAN); veDs(); }; });
    if (!g.giayPhep && g.loai === 'piper') {
      let t = 'chưa đọc được, xem thẻ mô hình';
      try { t = ((await (await fetch(HF_GOC + g.card)).text()).match(/License:\s*(.+)/i) || [])[1] || t; } catch { /* không có mạng */ }
      if (LOC.mo === g.id && $('#gp')) $('#gp').textContent = t;
    }
  };
  $('#q').oninput = (e) => { LOC.q = e.target.value; LOC.so = 60; veDs(); };
  $('#lang').onchange = (e) => { LOC.lang = e.target.value; LOC.so = 60; veDs(); };
  $('#chips').onclick = (e) => { const b = e.target.closest('button'); if (!b) return; LOC.kieu = b.dataset.k; LOC.so = 60; $$('#chips button').forEach((x) => x.classList.toggle('chon', x === b)); veDs(); };
  $('#them').onclick = () => { LOC.so += 60; veDs(); };
  $('#ds').onclick = (e) => {
    const b = e.target.closest('button[data-a]');
    if (!b) return;
    const id = b.closest('[data-g]').dataset.g;
    if (b.dataset.a === 'nghe') ngheThu(id, b);
    else if (b.dataset.a === 'thich') { YEU_THICH.has(id) ? YEU_THICH.delete(id) : YEU_THICH.add(id); luu.ghi('yeuthich', [...YEU_THICH]); veDs(); }
    else if (b.dataset.a === 'dung') { CD.giong = id; luuCD(); location.hash = '#tao-audio'; }
    else { LOC.mo = id; veCt(); $('#ct').scrollIntoView({ block: 'nearest' }); }
  };
  veDs();
  veCt();
  window.onDaDoc = (g) => {
    if (g.loai === 'piper') tai.add(g.key);
    $$('#ds [data-g]').forEach((c) => { const x = GIONG_THEO_ID.get(c.dataset.g); if (x) c.querySelector('.nhanG').innerHTML = tags(x); });
  };
};
window.addEventListener('tvas-da-doc', (e) => window.onDaDoc?.(e.detail));

const LA_VIET = /[ăâđêôơưàảãáạằẳẵắặầẩẫấậèẻẽéẹềểễếệìỉĩíịòỏõóọồổỗốộờởỡớợùủũúụừửữứựỳỷỹýỵ]/i;
let TAB = 'mot';

VE['tao-audio'] = async (m) => {
  m.innerHTML = `<h1>Tạo Audio</h1>
  <div class="hang"><button data-tab="mot" class="${TAB === 'mot' ? 'chon' : ''}">${ic('mic')} Một giọng</button><a class="nut" href="#hoi-thoai">${ic('chat')} Nhiều người</a><button data-tab="ngu" class="${TAB === 'ngu' ? 'chon' : ''}">${ic('phude')} Đa ngôn ngữ</button><a class="nut" href="#tro-ly-ai">${ic('ai')} Trợ lý AI</a></div>
  <div class="hai"><div><div class="the">
  <div class="hang"><label class="nut">${ic('tep')} Chọn tệp<input type="file" id="tep" accept=".txt,.md,.csv,.docx,.pdf,.xlsx,.epub,.srt,.vtt" hidden></label>
  <select id="maucau"><option value="">Câu mẫu…</option>${Object.keys(MAU_CAU).map((k) => `<option>${k}</option>`).join('')}</select>
  <button id="khoiPhuc" hidden>Hoàn tác xoá</button><button id="xoaVan">${ic('xoa')} Xoá trắng</button></div>
  <textarea id="van" placeholder="Dán hoặc gõ nội dung cần đọc…">${h(NHAP.van)}</textarea>
  <div class="nho mo" id="dem"></div>
  <div class="hang" style="margin-top:8px"><span>${TAB === 'ngu' ? 'Giọng tiếng Việt' : 'Giọng đọc'}</span>${chonGiong('giong', CD.giong)}</div>
  ${TAB === 'ngu' ? `<div class="hang" style="margin-top:8px"><span>Đoạn không dấu</span>${chonGiong('giong2', (GIONG.find((g) => g.lang === 'en_US' && !g.ten.includes('·')) || GIONG[0]).id)}</div>` : ''}
  <div class="hang" style="margin-top:10px"><button id="thu" class="phu">${ic('phat')} Nghe thử đoạn đầu</button><button id="tao" class="chinh">${ic('taoAudio')} Tạo audio</button></div></div>
  <h3>Lịch sử</h3><div id="ds"></div></div><div>${bangChinh()}</div></div>`;
  const van = $('#van');
  const dem = () => {
    if (van.value) $('#khoiPhuc').hidden = true;
    NHAP.van = van.value;
    if (van.value.length < 500000) luu.ghi('nhap', van.value);
    const tu = van.value.trim() ? van.value.trim().split(/\s+/).length : 0;
    $('#dem').textContent = `${van.value.length.toLocaleString('vi-VN')} ký tự · ${tu.toLocaleString('vi-VN')} từ · ước tính ${thoiLuong(tu / (3.6 * P.tocDo))}`;
    if (van.value.length >= 500000) $('#dem').textContent += ' · Bản dài chỉ giữ trong phiên này. Hãy lưu tệp gốc.';
  };
  van.oninput = dem;
  dem();
  noiChinh();
  $$('[data-tab]').forEach((b) => { b.onclick = () => { TAB = b.dataset.tab; ve(); }; });
  const giong = $('#giong');
  giong.onchange = () => { CD.giong = giong.value; luuCD(); };
  $('#maucau').onchange = (e) => { if (e.target.value) { van.value = MAU_CAU[e.target.value]; dem(); } };
  let truocXoa = '';
  const khoiPhuc = $('#khoiPhuc');
  $('#xoaVan').onclick = () => {
    if (!van.value) return;
    truocXoa = van.value;
    van.value = '';
    khoiPhuc.hidden = false;
    dem(); van.focus();
  };
  khoiPhuc.onclick = () => {
    if (!truocXoa || van.value) return;
    van.value = truocXoa; truocXoa = ''; khoiPhuc.hidden = true;
    dem(); van.focus();
  };
  $('#tep').onchange = async (e) => {
    const f = e.target.files[0];
    if (!f) return;
    const textBefore = van.value;
    bao('Đang đọc tệp…', 60000);
    try {
      const c = await docTep(f);
      if (!van.isConnected || van.value !== textBefore) return bao('Nội dung đã thay đổi. Hãy chọn lại tệp để nhập.', 5000);
      const text = c.map((x) => x.text).join('\n\n');
      if (!text.trim()) return bao('Không tìm thấy văn bản. Đã giữ nội dung đang soạn.', 5000);
      van.value = text;
      dem();
      bao('Đã đọc tệp');
    } catch (err) { bao(loiViet(err), 6000); }
    e.target.value = '';
  };
  $('#thu').onclick = (e) => { const d = VnText.chiaDoan(van.value)[0]; if (d) ngheThu(CD.giong, e.currentTarget, d.text); else bao('Chưa có nội dung'); };
  const tao = () => {
    const ten = tenNgan(van.value.trim().split('\n')[0]);
    const luot = TAB === 'ngu'
      ? van.value.split(/\n+/).filter((x) => x.trim()).map((text) => ({ text, giong: LA_VIET.test(text) ? CD.giong : $('#giong2').value, p: { ...P } }))
      : [{ text: van.value, giong: CD.giong, p: { ...P } }];
    themViec(taoViec(ten, TAB === 'ngu' ? 'Đa ngôn ngữ' : 'Một giọng', luot));
  };
  $('#tao').onclick = tao;
  $('#tao').title = 'Tạo audio (Ctrl hoặc ⌘ + Enter)';
  van.onkeydown = (e) => {
    if (!e.isComposing && !e.repeat && (e.ctrlKey || e.metaKey) && e.key === 'Enter') {
      e.preventDefault(); $('#tao').click();
    }
  };
  van.onkeydown = (e) => { if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) tao(); };
  const veDs = () => veDanhSach($('#ds'), (v) => v.loai === 'Một giọng' || v.loai === 'Đa ngôn ngữ', 'Bài tạo xong sẽ hiện ở đây.', 8);
  $('#ds').onclick = lamViec;
  await veDs();
  return veDs;
};

async function trangThoai(m, podcast) {
  // Chỉ tự gán giọng chắc chắn đọc được và được dùng thương mại.
  const viMacDinh = giongVi().filter((g) => g.thuongMai === true && dungDuoc(g));
  m.innerHTML = `<h1>${podcast ? 'Podcast AI' : 'Hội thoại AI'}</h1><p class="mo">Mỗi lượt một dòng theo mẫu <b>Tên: lời thoại</b>. ${podcast ? 'Có thể thêm nhạc nền, nhạc tự nhỏ lại khi có lời.' : ''}</p>
  <div class="hai"><div><div class="the"><textarea id="thoai">${h(NHAP.thoai)}</textarea><div id="vai"></div>
  <div class="hang" style="margin-top:8px">${podcast ? '<label>Nhạc nền (tệp bạn có quyền dùng) <input type="file" id="nhac" accept="audio/*"></label>' : ''}<button id="tao" class="chinh">${ic(podcast ? 'radio' : 'chat')} Tạo ${podcast ? 'podcast' : 'hội thoại'}</button><a class="nut" href="#tro-ly-ai">${ic('ai')} Soạn thoại bằng AI</a></div></div><div id="ds"></div></div><div>${bangChinh()}</div></div>`;
  noiChinh();
  const veVai = () => {
    NHAP.thoai = $('#thoai').value;
    const { vai } = VnText.phanVai(NHAP.thoai);
    vai.forEach((v, i) => { if (!GIONG_THEO_ID.has(NHAP.vai[v]) || !dungDuoc(GIONG_THEO_ID.get(NHAP.vai[v]))) NHAP.vai[v] = viMacDinh[i % viMacDinh.length]?.id; });
    $('#vai').innerHTML = vai.map((v, i) => `<div class="hang" style="margin-top:6px"><b style="min-width:90px">${h(v)}</b>${chonGiong('vai' + i, NHAP.vai[v])}<select id="cao${i}" title="Cao độ của vai">${[[0.92, 'Trầm'], [1, 'Vừa'], [1.1, 'Cao']].map(([c, t]) => `<option value="${c}"${(NHAP.cao?.[v] ?? 1) === c ? ' selected' : ''}>${t}</option>`).join('')}</select></div>`).join('');
    vai.forEach((v, i) => {
      $('#vai' + i).onchange = (e) => { NHAP.vai[v] = e.target.value; };
      $('#cao' + i).onchange = (e) => { (NHAP.cao ||= {})[v] = Number(e.target.value); };
    });
  };
  $('#thoai').onchange = veVai;
  veVai();
  $('#tao').onclick = () => {
    veVai();
    const { luot } = VnText.phanVai(NHAP.thoai);
    const nhac = podcast ? $('#nhac').files[0] : null;
    themViec(taoViec(tenNgan(luot[0]?.text || 'Hội thoại'), podcast ? 'Podcast' : 'Hội thoại',
      luot.map((l) => ({ text: l.text, giong: NHAP.vai[l.vai], p: { ...P, cao: P.cao * (NHAP.cao?.[l.vai] ?? 1) } })), nhac ? { nhacNen: nhac } : {}));
  };
  const veDs = () => veDanhSach($('#ds'), (v) => v.loai === (podcast ? 'Podcast' : 'Hội thoại'), 'Chưa có bài.', 8);
  $('#ds').onclick = lamViec;
  await veDs();
  return veDs;
}
VE['hoi-thoai'] = (m) => trangThoai(m, false);
VE.podcast = (m) => trangThoai(m, true);

VE['voice-clone'] = (m) => {
  m.innerHTML = `<h1>Voice Clone</h1><div class="the"><p><b>Chưa làm trong bản web này.</b> Trình duyệt chưa chạy được mô hình sao chép giọng một cách ổn định.</p>
  <p>Hướng triển khai giai đoạn sau: dùng máy đọc VieNeu cài trên máy (mô hình có hỗ trợ sao chép giọng từ đoạn mẫu ngắn), kèm bắt buộc xác nhận sự đồng ý của chủ giọng và không tải giọng lên máy chủ.</p>
  <p class="mo">Không dùng công cụ này để giả giọng người khác khi chưa được họ cho phép.</p></div>`;
};

/* ---------- Audio Studio ---------- */
const STUDIO = { a: null, rate: 22050, ten: 'studio', lui: [], tu: 0, den: 0 };
STUDIO.nap = async (a, rate, ten) => Object.assign(STUDIO, { a, rate, ten, lui: [], tu: 0, den: 0 });

VE.studio = (m) => {
  m.innerHTML = `<h1>Audio Studio</h1><div class="the"><div class="hang"><label class="nut">${ic('tep')} Mở tệp âm thanh<input type="file" id="tep" accept="audio/*,video/*" hidden></label><a class="nut" href="#thanh-pham">${ic('tainghe')} Mở từ Thành phẩm</a><span class="mo" id="tt"></span></div>
  <canvas id="song" width="1200" height="160"></canvas><div class="nho mo">Kéo trên sóng âm để chọn một đoạn.</div>
  <div class="hang" style="margin-top:8px">${[['phat', 'phat', 'Phát'], ['ngung', 'dung', 'Dừng'], ['cat', 'keo', 'Xoá đoạn chọn'], ['giu', 'ok', 'Chỉ giữ đoạn chọn'], ['lang', 'ngung', 'Cắt khoảng lặng'], ['chuan', 'chinh', 'Chuẩn hóa âm lượng'], ['nhieu', 'ai', 'Lọc nhiễu'], ['vao', 'len', 'Nhỏ dần đầu'], ['ra', 'tai', 'Nhỏ dần cuối'], ['lui', 'lui', 'Hoàn tác']].map(([k, i, t]) => `<button data-s="${k}">${ic(i)} ${t}</button>`).join('')}</div>
  <div class="hang" style="margin-top:8px"><label>Trộn nhạc nền <input type="file" id="nhac" accept="audio/*"></label></div>
  <div class="hang" style="margin-top:8px"><button data-s="wav" class="chinh">${ic('tai')} Xuất WAV</button><button data-s="mp3">${ic('tai')} Xuất MP3</button></div></div>`;
  const cv = $('#song'), g = cv.getContext('2d');
  const ve_ = () => {
    g.clearRect(0, 0, cv.width, cv.height);
    const a = STUDIO.a;
    $('#tt').textContent = a ? `${STUDIO.ten} · ${thoiLuong(a.length / STUDIO.rate)} · ${STUDIO.rate} Hz${STUDIO.den > STUDIO.tu ? ` · chọn ${STUDIO.tu.toFixed(2)}–${STUDIO.den.toFixed(2)} giây` : ''}` : 'Chưa mở tệp';
    if (!a) return;
    const dai = a.length / STUDIO.rate, mauNhan = getComputedStyle(document.documentElement).getPropertyValue('--nhan');
    g.globalAlpha = 0.2; g.fillStyle = mauNhan;
    g.fillRect((STUDIO.tu / dai) * cv.width, 0, ((STUDIO.den - STUDIO.tu) / dai) * cv.width, cv.height);
    g.globalAlpha = 1;
    const b = Math.max(1, Math.floor(a.length / cv.width));
    for (let x = 0; x < cv.width; x++) {
      const d = AudioTool.dinh(a.subarray(x * b, (x + 1) * b));
      g.fillRect(x, 80 - d * 76, 1, Math.max(1, d * 152));
    }
  };
  const doi = (a) => { STUDIO.lui.push(STUDIO.a); if (STUDIO.lui.length > 10) STUDIO.lui.shift(); STUDIO.a = a; STUDIO.tu = STUDIO.den = 0; ve_(); };
  const viTri = (e) => { const r = cv.getBoundingClientRect(); return Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)) * (STUDIO.a.length / STUDIO.rate); };
  let neo = null;
  cv.onpointerdown = (e) => { if (!STUDIO.a) return; cv.setPointerCapture(e.pointerId); neo = viTri(e); STUDIO.tu = STUDIO.den = neo; ve_(); };
  cv.onpointermove = (e) => { if (neo === null) return; const t = viTri(e); STUDIO.tu = Math.min(neo, t); STUDIO.den = Math.max(neo, t); ve_(); };
  cv.onpointerup = () => { neo = null; };
  $('#tep').onchange = async (e) => {
    const f = e.target.files[0];
    if (!f) return;
    try { await STUDIO.nap(await giaiMa(f, 48000), 48000, f.name.replace(/\.[^.]+$/, '')); ve_(); } catch { bao('Không đọc được tệp âm thanh này'); }
    e.target.value = '';
  };
  $('#nhac').onchange = async (e) => {
    const f = e.target.files[0];
    if (!f) return;
    e.target.value = '';
    if (!STUDIO.a) return bao('Mở tệp lời trước');
    try { doi(AudioTool.tronNhac(STUDIO.a, await giaiMa(f, STUDIO.rate), STUDIO.rate)); } catch { bao('Không đọc được tệp nhạc'); }
  };
  let nguon = null;
  m.onclick = async (e) => {
    const k = e.target.closest('button[data-s]')?.dataset.s;
    if (!k) return;
    if (k === 'ngung') { try { nguon?.stop(); } catch { /* đã dừng */ } return; }
    if (k === 'lui') { if (STUDIO.lui.length) { STUDIO.a = STUDIO.lui.pop(); STUDIO.tu = STUDIO.den = 0; ve_(); } return; }
    const { a, rate, tu, den } = STUDIO;
    if (!a) return bao('Chưa mở tệp');
    const chon = den - tu > 0.05;
    if (k === 'phat') nguon = phat(chon ? AudioTool.cat(a, rate, tu, den) : a, rate);
    else if (k === 'cat' || k === 'giu') {
      if (!chon) return bao('Kéo chọn một đoạn trước');
      const ra = k === 'cat' ? AudioTool.xoaKhuc(a, rate, tu, den) : AudioTool.cat(a, rate, tu, den);
      if (ra.length < rate * 0.05) return bao('Đoạn còn lại quá ngắn, hãy chọn lại');
      doi(ra);
    }
    else if (k === 'lang') doi(AudioTool.boLang(a, rate));
    else if (k === 'chuan') doi(AudioTool.chuanHoa(a));
    else if (k === 'nhieu') doi(AudioTool.locNhieu(a, rate));
    else if (k === 'vao') doi(AudioTool.moDan(a, rate, 1.5, 0));
    else if (k === 'ra') doi(AudioTool.moDan(a, rate, 0, 1.5));
    else if (k === 'wav') taiVe(new Blob(AudioTool.wavParts([AudioTool.pcm16(a)], rate), { type: 'audio/wav' }), STUDIO.ten + '.wav');
    else if (k === 'mp3') { try { taiVe(await mp3Tu([AudioTool.pcm16(a)], rate), STUDIO.ten + '.mp3'); } catch (err) { bao(loiViet(err)); } }
  };
  ve_();
};

VE['long-tieng'] = async (m) => {
  m.innerHTML = `<h1>Lồng tiếng Video</h1><p class="mo">Chọn video và tệp phụ đề SRT tiếng Việt. Mỗi câu được đặt đúng mốc thời gian, câu dài sẽ đọc nhanh hơn (tối đa 1,6 lần). Kết quả là rãnh tiếng WAV để ghép vào video bằng phần mềm dựng.</p>
  <div class="the"><div class="hang"><label>Video <input type="file" id="video" accept="video/*"></label><label>Phụ đề SRT <input type="file" id="srt" accept=".srt,.vtt"></label></div>
  ${NHAP.srt ? '<p class="nho">Đang có sẵn phụ đề từ Trợ lý AI; chọn tệp khác nếu muốn thay.</p>' : ''}
  <div class="hang" style="margin-top:8px"><span>Giọng đọc</span>${chonGiong('giong', CD.giong)}</div><div class="hang" style="margin-top:8px"><button id="tao" class="chinh">${ic('phim')} Tạo rãnh lồng tiếng</button><a class="nut" href="#tro-ly-ai">${ic('phude')} Chưa có phụ đề? Tạo bằng AI</a><a class="nut phu" href="dubbing/">${ic('phim')} Mở Thạch Dubbing Studio (dịch, nhiều giọng, xuất video)</a></div>
  <video id="xem" controls style="max-height:360px;margin-top:8px"></video><div class="nho mo">Sau khi tạo xong, bấm “Xem cùng video” để nghe thử khớp hình.</div></div><div id="ds"></div>`;
  $('#video').onchange = (e) => { const f = e.target.files[0]; if (f) $('#xem').src = URL.createObjectURL(f); };
  $('#tao').onclick = async () => {
    const f = $('#srt').files[0];
    if (!f && !NHAP.srt) return bao('Chọn tệp phụ đề SRT');
    const giay = (s) => s.replace(',', '.').split(':').reduce((t, x) => t * 60 + Number(x), 0);
    const luot = (f ? await f.text() : NHAP.srt).replace(/\r/g, '').split(/\n\n+/).map((k) => {
      const mm = k.match(/([\d:]+[.,]\d+)\s*-->\s*([\d:]+[.,]\d+).*\n([\s\S]+)/);
      return mm && { text: mm[3].replace(/<[^>]+>/g, '').replace(/\n/g, ' ').trim(), giong: $('#giong').value, p: { ...P }, moc: giay(mm[1]), han: giay(mm[2]), giuNguyen: true };
    }).filter((x) => x && x.text);
    if (!luot.length) return bao('Không đọc được dòng phụ đề nào. Hãy chọn tệp SRT hoặc VTT đúng định dạng.', 6000);
    themViec(taoViec(f ? f.name.replace(/\.[^.]+$/, '') : 'Phụ đề AI', 'Lồng tiếng', luot));
  };
  let am = null;
  const xem = $('#xem');
  xem.onplay = () => { if (am) { am.currentTime = xem.currentTime; am.play(); xem.volume = 0.2; } };
  xem.onpause = () => am?.pause();
  xem.onseeked = () => { if (am) am.currentTime = xem.currentTime; };
  const veDs = async () => {
    await veDanhSach($('#ds'), (v) => v.loai === 'Lồng tiếng', 'Chưa có rãnh lồng tiếng.', 8);
    $$('#ds [data-viec]').forEach((e) => {
      if (!$('[data-v=wav]', e) || $('[data-khop]', e)) return;
      const b = document.createElement('button');
      b.dataset.khop = 1;
      b.textContent = 'Xem cùng video';
      b.onclick = async () => {
        if (!xem.src) return bao('Chọn video trước');
        am?.pause();
        am = new Audio(URL.createObjectURL(await wavCua(await DB.layViec(e.dataset.viec))));
        xem.currentTime = 0;
        xem.play();
      };
      $('[data-v=wav]', e).before(b);
    });
  };
  $('#ds').onclick = lamViec;
  await veDs();
  return veDs;
};

let SACH = [];
VE['sach-noi'] = async (m) => {
  m.innerHTML = `<h1>Sách nói AI</h1><p class="mo">Mở EPUB, DOCX, PDF hoặc TXT. Mỗi chương thành một bài trong hàng đợi, đóng trình duyệt giữa chừng vẫn đọc tiếp được.</p>
  <div class="the"><input type="file" id="tep" accept=".epub,.docx,.pdf,.txt,.md"><div id="chuong"></div>
  <div class="hang" style="margin-top:8px"><span>Giọng đọc</span>${chonGiong('giong', CD.giong)}</div><div class="hang" style="margin-top:8px"><button id="tao" class="chinh">${ic('sach')} Tạo các chương đã chọn</button></div></div><div id="ds"></div>`;
  const veChuong = () => { $('#chuong').innerHTML = SACH.length ? `<table>${SACH.map((c, i) => `<tr><td><input type="checkbox" data-c="${i}" checked></td><td>${h(c.ten)}</td><td class="nho mo">${c.text.length.toLocaleString('vi-VN')} ký tự</td></tr>`).join('')}</table>` : ''; };
  veChuong();
  $('#tep').onchange = async (e) => {
    const f = e.target.files[0];
    if (!f) return;
    bao('Đang đọc tệp…', 60000);
    try {
      SACH = await docTep(f);
      if (SACH.length === 1) { // tệp không chia chương sẵn: tách theo tiêu đề "Chương N"
        const phan = SACH[0].text.split(/\n(?=\s*(?:Chương|CHƯƠNG|Chapter)\s+[\dIVXLC]+)/);
        if (phan.length > 1) SACH = phan.map((t) => ({ ten: t.trim().split('\n')[0].slice(0, 70), text: t }));
      }
      veChuong();
      bao('Đã đọc tệp');
    } catch (err) { SACH = []; veChuong(); bao(loiViet(err), 6000); }
  };
  $('#tao').onclick = async () => {
    const ds = $$('[data-c]:checked').map((c) => SACH[c.dataset.c]);
    if (!ds.length) return bao('Mở sách và chọn ít nhất một chương');
    let i = 0;
    for (const c of ds) { const v = taoViec(c.ten, 'Sách nói', [{ text: c.text, giong: $('#giong').value, p: { ...P } }]); v.tao += i++; await themViec(v); }
    bao('Đã đưa ' + ds.length + ' chương vào hàng đợi');
  };
  const veDs = () => veDanhSach($('#ds'), (v) => v.loai === 'Sách nói', 'Chưa có chương nào.');
  $('#ds').onclick = lamViec;
  await veDs();
  return veDs;
};

async function trangDs(m, tieuDe, loc, trong) {
  m.innerHTML = `<h1>${tieuDe}</h1><div id="ds"></div>`;
  const veDs = () => veDanhSach($('#ds'), loc, trong);
  $('#ds').onclick = lamViec;
  await veDs();
  return veDs;
}
VE['hang-doi'] = (m) => trangDs(m, 'Hàng đợi xử lý', (v) => v.trangThai !== 'xong', 'Không có việc đang chờ.');
VE['thanh-pham'] = (m) => trangDs(m, 'Thành phẩm', (v) => v.trangThai === 'xong', 'Chưa có thành phẩm.');

VE.engine = async (m) => {
  const tai = await modelDaTai();
  if (!m.isConnected) return; // đã chuyển sang trang khác trong lúc chờ
  m.innerHTML = `<h1>Engine & Model</h1>
  <div class="the"><h3>Piper trên trình duyệt <span class="tag tot">Đang dùng</span></h3><div class="nho">WebAssembly: ${typeof WebAssembly === 'object' ? 'có' : 'không'} · ${navigator.hardwareConcurrency || '?'} luồng CPU · RAM khoảng ${navigator.deviceMemory ? navigator.deviceMemory + ' GB trở lên' : 'không rõ'} · WebGPU: ${navigator.gpu ? 'trình duyệt có hỗ trợ, bản này chưa dùng' : 'không'}</div>
  <p class="nho mo">Thư viện: ONNX Runtime Web (MIT), piper-phonemize/eSpeak NG (GPL-3.0). Mô hình giọng: xem giấy phép từng giọng.</p></div>
  <div class="the"><h3>Giọng máy chủ (Viettel AI…) ${MC.giong.length ? '<span class="tag tot">Đã nối</span>' : '<span class="tag">Chưa dùng được</span>'}</h3><p class="nho">${MC.giong.length ? `${h(MC.giong.map((n) => `${n.ten}: ${Object.keys(n.ds).length} giọng`).join(' · '))}. Xem tại Kho giọng, mục “Giọng máy chủ”.${MC.con != null ? ` Hôm nay còn ${MC.con.toLocaleString('vi-VN')} ký tự.` : ''}` : h(MC.loi || (MC.san ? 'Máy chủ chưa bật nhà cung cấp giọng đọc (Quản trị › Công cụ xử lý File › Nhà cung cấp AI).' : 'Chưa kết nối được máy chủ.'))}</p></div>
  <div class="the"><h3>Máy đọc VieNeu trên máy này (25 giọng Việt, 48 kHz, Apache 2.0)</h3>
  <p class="nho">Dành cho máy tính Windows. 1) Cài Python 3.10 trở lên từ python.org. 2) Tải <a href="may-doc/may-doc-thach-voice.zip" download>bộ máy đọc (.zip)</a> và giải nén. 3) Bấm đúp <b>chay-may-doc.bat</b>, giữ cửa sổ đó mở. Lần đầu cần mạng và chờ vài phút để tải mô hình.</p>
  <div class="hang"><input id="url" value="${h(CD.mayUrl)}" size="28"><button id="thu">Kiểm tra kết nối</button><span id="kq" class="nho"></span></div></div>
  <div class="the"><h3>Mô hình đã tải</h3>${tai.size ? `<table>${[...tai].map((k) => `<tr><td>${h(k)}</td><td>${mb(GIONG.find((g) => g.key === k)?.dungLuong || 0)}</td><td><button data-x="${h(k)}">Xoá</button></td></tr>`).join('')}</table>` : '<span class="mo">Chưa tải mô hình nào. Mô hình tự tải khi đọc thử lần đầu.</span>'}</div>
  <div class="the mo nho">Chưa tích hợp: Kokoro, F5-TTS, XTTS, MeloTTS (chủ yếu chưa có tiếng Việt hoặc giấy phép phi thương mại cần xem thêm).</div>`;
  $('#url').onchange = (e) => { CD.mayUrl = e.target.value.trim().replace(/\/+$/, ''); luuCD(); };
  $('#thu').onclick = async () => {
    $('#kq').textContent = 'Đang kiểm tra…';
    try { const ds = await hoiMayDoc(); CD.mayOK = true; luuCD(); $('#kq').textContent = 'Kết nối được, ' + ds.length + ' giọng'; ds.forEach((t) => { if (!GIONG_THEO_ID.has('may:' + t)) { const g = { id: 'may:' + t, loai: 'may', key: 'vieneu', ten: t, lang: 'vi_VN', tenLang: 'Tiếng Việt (máy đọc)', chatLuong: '48 kHz', giayPhep: null, thuongMai: null }; GIONG.push(g); GIONG_THEO_ID.set(g.id, g); } }); }
    catch { CD.mayOK = false; luuCD(); $('#kq').textContent = 'Chưa kết nối được. Kiểm tra cửa sổ máy đọc còn mở và cho phép trang truy cập mạng nội bộ nếu trình duyệt hỏi.'; }
  };
  $$('[data-x]').forEach((b) => { b.onclick = async () => {
    const kho = await caches.open('tvas-models-v1');
    for (const r of await kho.keys()) if (decodeURIComponent(r.url).includes('/' + b.dataset.x + '.onnx')) await kho.delete(r);
    if (tho) await goiTho('giai-phong', {}).catch(() => {});
    ve();
  }; });
};

VE['du-lieu'] = async (m) => {
  const u = (await navigator.storage?.estimate?.()) || {};
  if (!m.isConnected) return; // đã chuyển sang trang khác trong lúc chờ
  m.innerHTML = `<h1>Quản lý dữ liệu</h1><div class="the">Đang dùng <b>${mb(u.usage || 0)}</b> trên khoảng ${mb(u.quota || 0)} trình duyệt cho phép.<div class="nho mo">Xoá dữ liệu trình duyệt sẽ mất thành phẩm. Hãy tải về các bài quan trọng.</div></div>
  <div class="the hang"><button id="giu">Xin giữ dữ liệu lâu dài</button><button id="xuat">Sao lưu cài đặt, từ điển, nhãn</button><label class="nut">Khôi phục<input type="file" id="nhap" accept=".json" hidden></label><button id="xoa">Xoá toàn bộ thành phẩm</button></div>`;
  $('#giu').onclick = async () => bao((await navigator.storage?.persist?.()) ? 'Trình duyệt sẽ giữ dữ liệu' : 'Trình duyệt chưa đồng ý, hãy cài ứng dụng ra màn hình chính rồi thử lại');
  $('#xuat').onclick = () => taiVe(new Blob([JSON.stringify({ caidat: CD, tudien: TU_DIEN, yeuthich: [...YEU_THICH], nhan: NHAN, giongdoc: P }, null, 2)]), 'sao-luu-thach-voice.json');
  $('#nhap').onchange = async (e) => {
    const f = e.target.files[0];
    if (!f) return;
    e.target.value = '';
    const doiTuong = (x) => !!x && typeof x === 'object' && !Array.isArray(x);
    const dung = { caidat: doiTuong, tudien: (x) => Array.isArray(x) && x.every((c) => Array.isArray(c) && c.length === 2), yeuthich: Array.isArray, nhan: doiTuong, giongdoc: doiTuong };
    let d = null;
    try { d = JSON.parse(await f.text()); } catch { /* không phải JSON */ }
    const co = Object.keys(dung).filter((k) => d?.[k] !== undefined);
    if (!co.length || !co.every((k) => dung[k](d[k]))) return bao('Tệp sao lưu không hợp lệ');
    co.forEach((k) => luu.ghi(k, d[k]));
    location.reload();
  };
  $('#xoa').onclick = async (e) => {
    if (!e.target.dataset.chac) { e.target.dataset.chac = 1; e.target.textContent = 'Bấm lần nữa để xoá hết'; return; }
    for (const v of await DB.viec()) await dungViec(v.id, true);
    bao('Đã xoá');
    ve();
  };
};

VE['cai-dat'] = (m) => {
  const r = document.documentElement.dataset;
  const nutChon = (nhom, k, t, dang) => `<button data-${nhom}="${k}" class="${dang ? 'chon' : ''}">${t}</button>`;
  const xem = ([, bo, , mau, toi]) => `<span class="xem-truoc" data-b="${bo}" style="--n:${toi ? '#0d1117' : '#eef0f5'};--t:${toi ? '#222b3b' : '#fff'};--c:${MAU[mau][1]}"><u></u><i></i><s></s></span>`;
  m.innerHTML = `<h1>Cài đặt &amp; giao diện</h1>
  <div class="the"><h3>${ic('mau')} Chọn mẫu giao diện</h3><div class="mau-gd">${Object.entries(MAU_GD).map(([k, v]) => `<button data-gd="${k}" class="${CD.bo === v[1] && CD.kieu === v[2] && CD.mau === v[3] && CD.toi === v[4] ? 'chon' : ''}">${xem(v)}<span>${v[0]}</span></button>`).join('')}</div></div>
  <div class="the"><h3>${ic('chinh')} Tự phối</h3><p class="nho mo">Bố cục</p><div class="hang">${Object.entries(BO_CUC).map(([k, t]) => nutChon('bo', k, t, r.bo === k)).join('')}</div>
  <p class="nho mo">Kiểu khối</p><div class="hang">${Object.entries(KHOI).map(([k, t]) => nutChon('kieu', k, t, r.kieu === k)).join('')}</div>
  <p class="nho mo">Màu</p><div class="hang">${Object.entries(MAU).map(([k, v]) => `<button data-mau="${k}" class="cham${CD.mau === k ? ' chon' : ''}" style="--c:${v[1]}" title="${v[0]}" aria-label="${v[0]}"></button>`).join('')}</div>
  <p class="nho mo">Nền</p><div class="hang">${nutChon('toi', '0', ic('nang') + ' Sáng', !CD.toi)}${nutChon('toi', '1', 'Tối', CD.toi)}</div></div>
  <div class="the"><h3>Tạo audio</h3><label>Tần số mẫu <select id="rate"><option value="22050">22,05 kHz</option><option value="48000">48 kHz</option></select></label> <label><input type="checkbox" id="tuTiep"${CD.tuTiep ? ' checked' : ''}> Tự đọc tiếp việc dang dở khi mở lại</label></div>
  <div class="the"><h3>Từ điển phát âm</h3><p class="nho mo">Mỗi dòng: <b>từ = cách đọc</b>. Áp dụng cho giọng tiếng Việt.</p><textarea id="td">${h(TU_DIEN.map((x) => x[0] + ' = ' + x[1]).join('\n'))}</textarea>
  <div class="hang"><button id="luuTd" class="chinh">${ic('ok')} Lưu từ điển</button><button id="goc">${ic('lui')} Khôi phục mặc định</button></div></div>`;
  $('#rate').value = CD.rate;
  $('#rate').onchange = (e) => { CD.rate = Number(e.target.value); luuCD(); };
  $('#tuTiep').onchange = (e) => { CD.tuTiep = e.target.checked; luuCD(); };
  const doi = (chon, lam) => $$(chon, m).forEach((b) => { b.onclick = () => { lam(b.dataset); luuCD(); apGiaoDien(); ve(); }; });
  doi('[data-gd]', (d) => apMau(d.gd));
  doi('[data-mau]', (d) => { CD.mau = d.mau; });
  doi('[data-bo]', (d) => { CD.bo = d.bo; });
  doi('[data-kieu]', (d) => { CD.kieu = d.kieu; });
  doi('[data-toi]', (d) => { CD.toi = d.toi === '1'; });
  $('#luuTd').onclick = () => {
    TU_DIEN = $('#td').value.split('\n').map((d) => d.split('=').map((x) => x.trim())).filter((x) => x[0] && x[1]).map((x) => [x[0], x[1]]);
    luu.ghi('tudien', TU_DIEN);
    bao('Đã lưu ' + TU_DIEN.length + ' từ');
  };
  $('#goc').onclick = () => { TU_DIEN = VnText.TU_DIEN_VIETTEL; luu.ghi('tudien', TU_DIEN); ve(); };
};

VE['huong-dan'] = (m) => {
  m.innerHTML = `<h1>Hướng dẫn sử dụng</h1>
  <div class="the"><h3>Bắt đầu nhanh</h3><ol><li>Vào <a href="#kho-giong">Kho giọng</a>, bấm <b>Nghe thử</b>. Lần đầu cần mạng để tải mô hình (khoảng 28–63 MB).</li><li>Vào <a href="#tao-audio">Tạo Audio</a>, dán nội dung, bấm <b>Tạo audio</b>.</li><li>Tải WAV, MP3 hoặc phụ đề trong danh sách bên dưới.</li></ol></div>
  <div class="the"><h3>Cài như ứng dụng</h3><p>Chrome/Edge (máy tính, Android): menu ⋮ → <b>Cài đặt ứng dụng</b> / <b>Thêm vào màn hình chính</b>. iPhone, iPad: Safari → Chia sẻ → <b>Thêm vào MH chính</b>. Sau khi đã tải thư viện và giọng, có thể đọc khi mất mạng.</p></div>
  <div class="the"><h3>Giới hạn cần biết</h3><ul><li>Không giới hạn ký tự, nhưng tốc độ và dung lượng phụ thuộc máy. Bài rất dài nên chia chương.</li><li>Giọng VIVOS chỉ dùng phi thương mại.</li><li>Chưa có: sao chép giọng, OCR, đọc từ địa chỉ web, tóm tắt và dịch văn bản trong bản này, xuất FLAC/AAC/OGG/M4A, giao diện tiếng Anh.</li></ul></div>
  <div class="the"><h3>Trợ lý AI và video</h3><ul><li><a href="#tro-ly-ai">Trợ lý AI</a>: tạo phụ đề từ video hoặc ghi âm, soạn lời thoại từ bài viết.</li><li><a href="dubbing/">Thạch Dubbing Studio</a>: dịch phụ đề, lồng tiếng nhiều giọng và xuất video.</li></ul></div>`;
};

/* ---------- Khung ---------- */
let veLai = null, henVe = null;
async function veNav() {
  const cho_ = (await DB.viec().catch(() => [])).filter((v) => v.trangThai !== 'xong').length;
  const chon = location.hash.slice(1) || 'tong-quan';
  $('#nav').innerHTML = NHOM.map(([t, ds]) => `<h4>${t}</h4>${ds.map((k) => `<a href="#${k}" class="${k === chon ? 'chon' : ''}">${ic(TRANG[k][0])} ${TRANG[k][1]}${k === 'hang-doi' && cho_ ? `<span class="so">${cho_}</span>` : ''}</a>`).join('')}`).join('');
  $('#duoi').innerHTML = [['tong-quan', 'Trang chủ'], ['kho-giong', 'Kho giọng'], ['tao-audio', 'Tạo audio'], ['tro-ly-ai', 'Trợ lý AI']].map(([k, t]) => `<a href="#${k}" class="${k === chon ? 'chon' : ''}${k === 'tao-audio' ? ' giua' : ''}">${k === 'tao-audio' ? `<i>${ic(TRANG[k][0])}</i>` : ic(TRANG[k][0])}${t}</a>`).join('') + `<button type="button" id="themMenu">${ic('menu')}Thêm</button>`;
  $('#themMenu').onclick = () => $('#nav').classList.toggle('mo_');
  $('#trangThai').textContent = HANG.dangChay ? 'Đang tạo audio…' : navigator.onLine ? 'Sẵn sàng' : 'Đang ngoại tuyến';
}
async function ve() {
  const k = TRANG[location.hash.slice(1)] ? location.hash.slice(1) : 'tong-quan';
  dungPhat();
  const cu = $('#main'), m = cu.cloneNode(false); // khung mới để bỏ trình xử lý của trang trước
  cu.replaceWith(m);
  veLai = null;
  $('#nav').classList.remove('mo_');
  $('#bang')?.close(); // bảng chọn giọng của trang cũ không được ở lại
  veNav();
  try {
    const veLaiTrang = await VE[k](m);
    if (m.isConnected) veLai = veLaiTrang || null; // trang cũ vẽ xong muộn không được ghi đè trang đang mở
  } catch (e) {
    if (m.isConnected) m.innerHTML = `<h1>${h(TRANG[k][1])}</h1><div class="the">Không mở được trang này: ${h(loiViet(e))}. Hãy tải lại; nếu đang dùng chế độ ẩn danh, hãy mở cửa sổ thường.</div>`;
  }
}

HANG.nghe.add(() => {
  clearTimeout(henVe);
  henVe = setTimeout(() => { veNav(); veLai?.(); }, 150);
});

(async () => {
  apGiaoDien();
  $('#menu').onclick = () => $('#nav').classList.toggle('mo_');
  $('#cheDo').onclick = () => { CD.donGian = !CD.donGian; luuCD(); apGiaoDien(); };
  $('#sangToi').onclick = () => { CD.toi = !CD.toi; luuCD(); apGiaoDien(); };
  $('#nutMau').onclick = () => { location.hash = '#cai-dat'; };
  $('#menu').innerHTML = ic('menu'); $('#sangToi').innerHTML = ic('nang'); $('#nutMau').innerHTML = ic('mau');
  addEventListener('hashchange', ve);
  addEventListener('online', veNav);
  addEventListener('offline', veNav);
  const [day] = await Promise.all([napDanhMuc(), hoiMayChu()]);
  // Việc đang chạy lúc đóng trang: đưa lại vào hàng.
  let coKho = true;
  try {
    for (const v of await DB.viec()) if (v.trangThai === 'chay') { v.trangThai = CD.tuTiep ? 'cho' : 'tam-dung'; await DB.ghiViec(v); }
  } catch { coKho = false; }
  if (CD.mayOK) { try { await hoiMayDoc(); } catch { CD.mayOK = false; luuCD(); } }
  const gMacDinh = GIONG_THEO_ID.get(CD.giong);
  if (!gMacDinh || !dungDuoc(gMacDinh)) { CD.giong = 'piper:vi_VN-vais1000-medium#0'; luuCD(); }
  await ve();
  if (!day) bao('Chưa tải được danh mục đầy đủ, đang dùng danh sách giọng Việt dự phòng', 6000);
  if (coKho) chayHang(); else bao('Trình duyệt đang chặn lưu dữ liệu nên chưa tạo và lưu được bài', 9000);
  if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
})();
