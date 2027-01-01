/* Luồng riêng chạy Piper (VITS) bằng ONNX Runtime ngay trên máy người dùng. */
'use strict';
const CDN_ORT = 'https://cdn.jsdelivr.net/npm/onnxruntime-web@1.20.1/dist/';
const CDN_PHIEN_AM = 'https://cdn.jsdelivr.net/npm/@diffusionstudio/piper-wasm@1.0.0/build/piper_phonemize';
const HF = 'https://huggingface.co/rhasspy/piper-voices/resolve/main/';
const KHO = 'tvas-models-v1';

importScripts(CDN_ORT + 'ort.wasm.min.js', CDN_PHIEN_AM + '.js');
ort.env.wasm.wasmPaths = CDN_ORT;
ort.env.wasm.numThreads = 1;

const phien = new Map(); // tối đa 2 mô hình nằm trong bộ nhớ
let dataPhienAm = null, wasmPhienAm = null;

async function taiCoCache(url, onTienDo) {
  const kho = await caches.open(KHO);
  const co = await kho.match(url);
  if (co) return co.arrayBuffer();
  const res = await fetch(url);
  if (!res.ok) throw new Error('Không tải được tệp (' + res.status + ')');
  const tong = Number(res.headers.get('content-length')) || 0;
  const doc = res.body.getReader();
  const manh = [];
  let nhan = 0;
  for (;;) {
    const { done, value } = await doc.read();
    if (done) break;
    manh.push(value);
    nhan += value.length;
    if (onTienDo) onTienDo(nhan, tong);
  }
  const blob = new Blob(manh);
  await kho.put(url, new Response(blob, { headers: { 'content-length': String(blob.size) } }));
  return blob.arrayBuffer();
}

async function napPhienAm() {
  if (!dataPhienAm) dataPhienAm = URL.createObjectURL(new Blob([await taiCoCache(CDN_PHIEN_AM + '.data')]));
  if (!wasmPhienAm) wasmPhienAm = URL.createObjectURL(new Blob([await taiCoCache(CDN_PHIEN_AM + '.wasm')], { type: 'application/wasm' }));
}

async function phienAm(text, giong) {
  await napPhienAm();
  return new Promise((ok, loi) => {
    createPiperPhonemize({
      print: (dong) => { try { ok(JSON.parse(dong)); } catch (e) { loi(e); } },
      printErr: (e) => loi(new Error(e)),
      locateFile: (u) => (u.endsWith('.wasm') ? wasmPhienAm : u.endsWith('.data') ? dataPhienAm : u),
    }).then((m) => m.callMain(['-l', giong, '--input', JSON.stringify([{ text }]), '--espeak_data', '/espeak-ng-data']))
      .catch(loi);
  });
}

async function napGiong(model, onTienDo) {
  const co = phien.get(model.key);
  if (co) { phien.delete(model.key); phien.set(model.key, co); return co; }
  while (phien.size >= 2) { const [k, v] = phien.entries().next().value; await v.session.release(); phien.delete(k); }
  const url = model.path.startsWith('https://') ? model.path : HF + model.path;
  const config = JSON.parse(new TextDecoder().decode(await taiCoCache(url + '.json')));
  const onnx = await taiCoCache(url, onTienDo);
  const session = await ort.InferenceSession.create(onnx, { executionProviders: ['wasm'] });
  const g = { session, config };
  phien.set(model.key, g);
  return g;
}

/** Mô hình kiểu "text" đọc theo ký tự, không qua espeak. */
function maKyTu(text, map) {
  const ids = [...(map['^'] || [])];
  for (const c of text.normalize('NFD').toLowerCase()) if (map[c]) ids.push(...map[c], ...(map._ || []));
  ids.push(...(map.$ || []));
  return ids;
}

/** Một số mô hình cũ dùng bảng âm vị ngắn hơn bảng mặc định: ghép lại theo bảng của chính mô hình. */
function maTheoMoHinh(pa, config) {
  const soKyHieu = config.num_symbols || 256;
  if (pa.phoneme_ids.every((i) => i < soKyHieu)) return pa.phoneme_ids;
  const map = config.phoneme_id_map, dem = map._ || [0];
  const ids = [...(map['^'] || []), ...dem];
  for (const p of pa.phonemes || []) if (map[p]) ids.push(...map[p], ...dem);
  ids.push(...(map.$ || []));
  return ids;
}

async function doc({ model, sid, text, length, noise, noiseW }, onTienDo) {
  const g = await napGiong(model, onTienDo);
  const ids = g.config.phoneme_type === 'text'
    ? maKyTu(text, g.config.phoneme_id_map)
    : maTheoMoHinh(await phienAm(text, g.config.espeak.voice), g.config);
  const inf = g.config.inference || {};
  const feeds = {
    input: new ort.Tensor('int64', BigInt64Array.from(ids, BigInt), [1, ids.length]),
    input_lengths: new ort.Tensor('int64', BigInt64Array.from([BigInt(ids.length)])),
    scales: new ort.Tensor('float32', Float32Array.from([
      noise ?? inf.noise_scale ?? 0.667,
      (length || 1) * (inf.length_scale ?? 1),
      noiseW ?? inf.noise_w ?? 0.8,
    ])),
  };
  if (g.config.num_speakers > 1) feeds.sid = new ort.Tensor('int64', BigInt64Array.from([BigInt(sid || 0)]));
  const { output } = await g.session.run(feeds);
  return { audio: new Float32Array(output.data), rate: g.config.audio.sample_rate };
}

let hang = Promise.resolve();
onmessage = (e) => {
  const { id, viec, ...tham } = e.data;
  const tienDo = (nhan, tong) => postMessage({ id, tienDo: { nhan, tong } });
  hang = hang.then(async () => {
    try {
      if (viec === 'doc') {
        const kq = await doc(tham, tienDo);
        postMessage({ id, ok: true, audio: kq.audio, rate: kq.rate }, [kq.audio.buffer]);
      } else if (viec === 'tai') {
        await napPhienAm();
        await napGiong(tham.model, tienDo);
        postMessage({ id, ok: true });
      } else if (viec === 'giai-phong') {
        for (const v of phien.values()) await v.session.release();
        phien.clear();
        postMessage({ id, ok: true });
      }
    } catch (err) {
      postMessage({ id, ok: false, loi: String(err && err.message || err) });
    }
  });
};
