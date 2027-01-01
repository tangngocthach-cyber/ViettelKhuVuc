"""So độ chính xác các mô hình nhận dạng tiếng Việt chạy trong trình duyệt (giọng tổng hợp, chỉ để chọn mô hình)."""
import difflib, functools, http.server, os, re, threading, time
from playwright.sync_api import sync_playwright

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

class Im(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

may = http.server.ThreadingHTTPServer(("127.0.0.1", 8000), functools.partial(Im, directory=GOC))
threading.Thread(target=may.serve_forever, daemon=True).start()

CAU = [
    "Xin chào quý khách, mời bà con đến cửa hàng trong khu vực để đăng ký.",
    "Gói cước mới cho phép truy cập internet tốc độ cao, phù hợp với gia đình có con đang học trực tuyến.",
    "Đội kỹ thuật sẽ có mặt trong ngày để kiểm tra đường dây và lắp đặt thiết bị cho khách hàng.",
    "Sáng nay ủy ban nhân dân xã tổ chức hội nghị triển khai công tác chuyển đổi số đến từng ấp.",
]
GIONG = ["piper:vi_VN-vais1000-medium#0", "piper:vi_VN-csa-voice-piper-v3-medium#2", "piper:vi_VN-csa-voice-piper-v3-medium#4"]
THU = [
    ("whisper-base q8", "Xenova/whisper-base", "q8"),
    ("whisper-small q8", "Xenova/whisper-small", "q8"),
    ("whisper-small fp32+q4", "Xenova/whisper-small", {"encoder_model": "fp32", "decoder_model_merged": "q4"}),
    ("PhoWhisper-base q8", "huuquyet/PhoWhisper-base", "q8"),
    ("PhoWhisper-small q8", "huuquyet/PhoWhisper-small", "q8"),
]
chuan = lambda s: re.sub(r"[^\w\s]", " ", s.lower()).split()

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_context(service_workers="block").new_page()
    pg.goto("http://127.0.0.1:8000/index.html")
    pg.wait_for_function("window.GIONG ? true : typeof GIONG !== 'undefined' && GIONG.length > 700", timeout=120000)
    pg.evaluate("""async ([g, c]) => {
      window.MAU_ASR = [];
      for (const id of g) for (const cau of c) {
        const k = await docMotDoan(id, chuanCho(id, cau), {});
        const blob = new Blob(AudioTool.wavParts([AudioTool.pcm16(k.audio)], k.rate));
        MAU_ASR.push({ cau, a: await giaiMa(new File([blob], 'a.wav'), 16000) });
      }
    }""", [GIONG, CAU])
    for ten, model, dtype in THU:
        t0 = time.time()
        try:
            kq = pg.evaluate("""async ([model, dtype]) => {
              const ra = []; let tong = 0; let dau = null;
              for (const m of MAU_ASR) {
                const k = await goiNhanDang({ model, dtype, moc: false, lang: 'vi', doan: m.a.slice() }, (t) => { tong = Math.max(tong, t.tong); });
                dau ??= performance.now();
                ra.push([m.cau, k.text]);
              }
              return { ra, tong, giay: (performance.now() - dau) / 1000 };
            }""", [model, dtype])
        except Exception as e:
            print("ASR", ten, "LOI:", str(e).splitlines()[0][:300], flush=True)
            continue
        dung = sum(sum(x.size for x in difflib.SequenceMatcher(None, chuan(a), chuan(t), autojunk=False).get_matching_blocks()) for a, t in kq["ra"])
        tu = sum(len(chuan(a)) for a, _ in kq["ra"])
        print(f"ASR {ten}: {100 * dung / tu:.0f}% tu dung | tai {kq['tong'] / 1e6:.0f} MB | nghe {len(kq['ra']) - 1} cau het {kq['giay']:.0f}s | ca luot {time.time() - t0:.0f}s", flush=True)
        for a, t in kq["ra"][:3]:
            print("      ", t.strip())
    b.close()
may.shutdown()
