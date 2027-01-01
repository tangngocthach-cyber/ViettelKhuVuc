/* Lưu vỏ ứng dụng và thư viện để dùng khi mất mạng. Mô hình giọng do engine-worker tự lưu. */
'use strict';
const PB = '?v=128'; // đổi cùng số với index.html mỗi lần phát hành
const KHO = 'tvas-vo-1.2.8';
const VO = ['./', 'index.html', 'icons/icon-96.png', 'icons/icon-192.png', 'manifest.json', 'dubbing/', 'dubbing/index.html', 'dubbing/manifest.json',
  ...['style.css', 'ui.js', 'ai.js', 'phude.js', 'ai-worker.js', 'vn-text.js', 'audio.js', 'core.js', 'app.js', 'engine-worker.js', 'dubbing/dubbing.css', 'dubbing/dubbing.js'].map((x) => x + PB)];
const CDN = 'https://cdn.jsdelivr.net/npm/';
// Thư viện đọc: lưu sẵn để mất mạng vẫn đọc được giọng đã tải.
const THU_VIEN = ['onnxruntime-web@1.20.1/dist/ort.wasm.min.js', 'onnxruntime-web@1.20.1/dist/ort-wasm-simd-threaded.mjs',
  'onnxruntime-web@1.20.1/dist/ort-wasm-simd-threaded.wasm', '@diffusionstudio/piper-wasm@1.0.0/build/piper_phonemize.js'].map((x) => CDN + x);
self.addEventListener('install', (e) => e.waitUntil(caches.open(KHO).then(async (c) => {
  await c.addAll(VO.map((u) => new Request(u, { cache: 'reload' })));
  await Promise.all(THU_VIEN.map((u) => c.add(u).catch(() => {})));
}).then(() => self.skipWaiting())));
self.addEventListener('activate', (e) => e.waitUntil(
  caches.keys().then((ds) => Promise.all(ds.filter((k) => k.startsWith('tvas-vo-') && k !== KHO).map((k) => caches.delete(k)))).then(() => self.clients.claim())
));
self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET') return;
  const thuVien = u.host === 'cdn.jsdelivr.net' && !/\.(data|wasm)$/.test(u.pathname.replace(/ort-[^/]+$/, ''));
  const voApp = u.origin === location.origin && u.pathname.startsWith(new URL('./', location).pathname);
  if (!thuVien && !voApp) return;
  e.respondWith(caches.open(KHO).then(async (c) => {
    const co = (await c.match(e.request)) || (voApp ? await c.match(e.request, { ignoreSearch: true }) : undefined);
    const moi = () => fetch(e.request, voApp ? { cache: 'no-cache' } : undefined).then((r) => { if (r.ok) c.put(e.request, r.clone()); return r; });
    if (voApp) return moi().catch(() => co || Response.error()); // ưu tiên bản mới
    return co || moi();
  }));
});
