/* Nhận dạng tiếng nói (Whisper) chạy ngay trên máy người dùng; âm thanh không gửi đi đâu. */
import { pipeline, env } from 'https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.7.6/dist/transformers.min.js';
env.allowLocalModels = false;
env.backends.onnx.wasm.numThreads = 1;

let may = null, tenMay = '';
onmessage = async (e) => {
  const { id, model, doan, lang, dtype = 'q8', moc = true } = e.data;
  try {
    if (tenMay !== model + JSON.stringify(dtype)) {
      await may?.dispose();
      may = null;
      const tep = new Map();
      may = await pipeline('automatic-speech-recognition', model, {
        dtype,
        progress_callback: (p) => {
          if (p.status !== 'progress') return;
          tep.set(p.file, [p.loaded, p.total]);
          const [a, b] = [...tep.values()].reduce((t, v) => [t[0] + v[0], t[1] + v[1]], [0, 0]);
          postMessage({ id, tai: { nhan: a, tong: b } });
        },
      });
      tenMay = model + JSON.stringify(dtype);
    }
    const tuyChon = { return_timestamps: moc, task: 'transcribe' };
    if (lang) tuyChon.language = lang;
    const kq = await may(doan, tuyChon);
    postMessage({ id, ok: true, chunks: kq.chunks || [], text: kq.text });
  } catch (err) {
    tenMay = '';
    may = null;
    postMessage({ id, ok: false, loi: String(err?.message || err) });
  }
};
