"""Kiểm thử Dubbing Studio trên Chromium. REAL=1: đọc, nhận dạng thật (cần mạng); mặc định: giả máy đọc và máy nghe."""
import functools, http.server, os, subprocess, sys, threading, wave
from playwright.sync_api import sync_playwright, expect

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
THAT = os.environ.get("REAL") == "1"
ANH = os.environ.get("SHOTS", "/tmp/tvdub-shots")
os.makedirs(ANH, exist_ok=True)

class Im(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

may = http.server.ThreadingHTTPServer(("127.0.0.1", 8001), functools.partial(Im, directory=GOC))
threading.Thread(target=may.serve_forever, daemon=True).start()
URL = "http://127.0.0.1:8001/dubbing/index.html"

GIA = """window.goiTho = async (viec, t) => {
  if (viec !== 'doc') return {};
  const n = Math.round(22050 * Math.max(0.6, t.text.length / 18) * t.length);
  return { audio: Float32Array.from({ length: n }, (_, i) => Math.sin(i / 12) * 0.3), rate: 22050 };
};
window.goiAI = async () => ({ text: 'câu nghe được' });"""

def chay(lenh):
    subprocess.run(lenh, check=True, capture_output=True)

def tao_video(wav, ra, giay):
    chay(["ffmpeg", "-y", "-f", "lavfi", "-i", f"testsrc2=size=640x360:rate=25:duration={giay}", "-i", wav,
          "-c:v", "libvpx", "-b:v", "600k", "-c:a", "libopus", "-shortest", ra])

def thong_tin(tep):
    ra = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,width,height", "-of", "csv=p=0", tep], capture_output=True, text=True).stdout
    # Tệp ghi bằng MediaRecorder có thể thiếu thời lượng trong phần đầu: giải mã hết để đo.
    do = subprocess.run(["ffmpeg", "-i", tep, "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
    t = [d for d in do.split() if d.startswith("time=")][-1][5:].split(":")
    muc = [d for d in do.splitlines() if "max_volume" in d]
    return ra.split(), int(t[0]) * 3600 + int(t[1]) * 60 + float(t[2]), float(muc[-1].split(":")[1].replace("dB", "")) if muc else -99

loi = []
with sync_playwright() as p:
    b = p.chromium.launch(args=["--autoplay-policy=no-user-gesture-required"])
    ctx = b.new_context(viewport={"width": 1366, "height": 850}, accept_downloads=True, service_workers="block")
    pg = ctx.new_page()
    pg.on("pageerror", lambda e: loi.append("pageerror: " + str(e)))
    pg.on("dialog", lambda d: d.accept())
    if not THAT:
        pg.route(lambda u: not u.startswith("http://127.0.0.1:8001") and not u.startswith("blob:"), lambda r: r.abort())
    pg.goto(URL)
    pg.wait_for_selector("body[data-san]", timeout=120000)
    if not THAT:
        pg.evaluate(GIA)

    def chup(ten):
        pg.evaluate("document.getElementById('bao').style.display='none'")
        pg.wait_for_timeout(400)
        pg.screenshot(path=f"{ANH}/dub-{ten}.png")

    def xong():
        pg.wait_for_function("!R.dangLam", timeout=900000)
        t = pg.locator("#bao").text_content()
        print("  thong bao:", t)
        return t

    def buoc(k):
        pg.click(f"[data-buoc={k}]")

    # Video thử: hai câu, cách nhau bằng khoảng lặng.
    wav = f"{ANH}/nguon.wav"
    if THAT:
        CAU = ["Chào mừng quý khách đến với cửa hàng của chúng tôi.", "Hôm nay chúng tôi giới thiệu gói cước mới cho gia đình."]
        so = pg.evaluate("""async (c) => {
          const ra = [];
          for (const [i, t] of c.entries()) {
            const g = ['piper:vi_VN-vais1000-medium#0', 'piper:vi_VN-csa-voice-piper-v3-medium#2'][i];
            const k = await docMotDoan(g, chuanCho(g, t), {});
            const x = new Float32Array(Math.round(k.rate * 0.8) + k.audio.length); x.set(k.audio, Math.round(k.rate * 0.4));
            ra.push([...AudioTool.pcm16(x)]);
          }
          return { ra, rate: 22050 };
        }""", CAU)
        mau = [x for khuc in so["ra"] for x in khuc]
        rate = so["rate"]
    else:
        import math
        rate = 16000
        mau = []
        for dau, dai in [(0.5, 1.5), (0.8, 2.0)]:
            mau += [0] * int(rate * dau) + [int(9000 * math.sin(i / 9)) for i in range(int(rate * dai))]
        mau += [0] * rate
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(b"".join(int(x).to_bytes(2, "little", signed=True) for x in mau))
    giay = len(mau) / rate
    video = f"{ANH}/nguon.webm"
    tao_video(wav, video, giay)

    chup("1-trong")
    pg.set_input_files("#fVideo", video)
    pg.wait_for_function("v.videoWidth === 640 && D.video")
    assert pg.evaluate("cv.width >= 640 && cv.height >= 360")

    # Nhận dạng.
    buoc("phude")
    pg.select_option("#nguon", "vi")
    pg.click("#nhanDang")
    xong()
    cau = pg.evaluate("D.segs.map(s => [s.dau.toFixed(2), s.cuoi.toFixed(2), s.goc])")
    print("PHU DE:", cau)
    assert len(cau) >= 2

    # Dịch bằng cách dán kết quả.
    buoc("dich")
    pg.select_option("#dich", "en")
    pg.select_option("#dich", "vi")
    pg.select_option("#nguon", "en")
    loi_nhac = pg.evaluate("loiNhacDich(canDich())")
    assert "1| " in loi_nhac and "số| bản dịch" in loi_nhac
    n = pg.evaluate("D.segs.length")
    pg.fill("#dan", "\n".join(f"{i+1}| Đây là câu dịch số {i+1}." for i in range(n)))
    pg.click("#nhan")
    assert pg.evaluate("D.segs.every(s => s.dich)")
    pg.select_option("[data-i='1'] [data-o=nguoi]", "B")

    # Lồng tiếng hai giọng.
    buoc("giong")
    expect(pg.locator(".vai")).to_have_count(2)
    assert pg.evaluate("D.vai.A !== D.vai.B")
    chup("2-giong")
    pg.click("#long")
    xong()
    assert pg.evaluate("D.segs.every(s => s.audio && s.datCuoi > s.datDau)")
    assert pg.evaluate("D.segs.every((s, i) => !i || s.datDau >= D.segs[i-1].datCuoi)"), "cau long chong nhau"
    muc = pg.evaluate("R.tron.getChannelData(0).slice(0, 48000 * 3).reduce((m, x) => Math.max(m, Math.abs(x)), 0)")
    print("tron:", pg.evaluate("R.tron.duration"), "giay, dinh", round(muc, 2))
    assert abs(pg.evaluate("R.tron.duration") - giay) < 0.6 and muc > 0.05

    # Khung dọc, logo, che mờ, kiểu chữ.
    buoc("kieu")
    pg.select_option("#khung", "9:16")
    assert pg.evaluate("cv.height > cv.width")
    pg.check("#cheBat")
    pg.fill("#cNoiDung", "Viettel Vinh Hung")
    pg.set_input_files("#fLogo", f"{GOC}/icons/icon-192.png")
    pg.click("[data-mau=noi]")
    pg.wait_for_function("R.logo")
    pg.evaluate("toi((D.segs[0].datDau + D.segs[0].datCuoi) / 2)")
    pg.wait_for_timeout(700)
    chup("3-khung-doc")
    pg.evaluate("cv.toDataURL()") 
    import base64
    open(f"{ANH}/dub-khung.png", "wb").write(base64.b64decode(pg.evaluate("cv.toDataURL().split(',')[1]")))

    # Phát thử cùng tiếng đã trộn.
    pg.click("#chay")
    pg.wait_for_timeout(1500)
    assert pg.evaluate("R.choi && !!R.nguonAm && v.muted && v.currentTime > 0.3")
    pg.click("#chay")

    # Xuất video, âm thanh, phụ đề.
    buoc("xuat")
    chup("4-xuat")
    with pg.expect_download(timeout=300000) as d:
        pg.click("#xVideo")
    ra = f"{ANH}/xuat." + d.value.suggested_filename.rsplit(".", 1)[1]
    d.value.save_as(ra)
    xong()
    dong, dai, dinh = thong_tin(ra)
    print("VIDEO:", os.path.getsize(ra), "byte", dong, f"{dai:.1f}s / {giay:.1f}s, dinh {dinh} dB")
    assert any(x.startswith("video") for x in dong) and "audio" in dong and abs(dai - giay) < 1.5 and dinh > -30
    chay(["ffmpeg", "-y", "-ss", str(round(pg.evaluate("D.segs[0].datDau") + 0.6, 2)), "-i", ra, "-frames:v", "1", f"{ANH}/dub-khung-xuat.png"])
    with pg.expect_download() as d:
        pg.click("#xWav")
    d.value.save_as(f"{ANH}/xuat.wav")
    xong()
    with wave.open(f"{ANH}/xuat.wav") as w:
        assert abs(w.getnframes() / w.getframerate() - giay) < 0.6
    for duoi in ["srt", "vtt", "ass", "txt"]:
        with pg.expect_download() as d:
            pg.click(f"[data-sub={duoi}]")
        d.value.save_as(f"{ANH}/xuat.{duoi}")
        assert "câu dịch số 2" in open(f"{ANH}/xuat.{duoi}", encoding="utf-8").read()

    # Nạp lại SRT và ASS vừa xuất.
    for duoi in ["srt", "ass"]:
        kq = pg.evaluate("t => docPhuDeTep(t).map(x => [x.text, x.nguoi])", open(f"{ANH}/xuat.{duoi}", encoding="utf-8").read())
        assert len(kq) == n and kq[1][0] == "Đây là câu dịch số 2.", kq
    assert pg.evaluate("docPhuDeTep('1\\n00:00:01,000 --> 00:00:02,500\\nKhách: Xin chào\\n')[0].nguoi") == "Khách"

    # Lưu dự án, tải lại trang, mở lại.
    pg.evaluate("luuNgay()")
    pg.reload()
    pg.wait_for_selector("body[data-san]", timeout=120000)
    pg.click("#dsDA [data-m=mo]")
    pg.wait_for_function("D.segs.length && v.videoWidth === 640")
    assert pg.evaluate("D.segs[1].nguoi === 'B' && D.cai.khung === '9:16' && !!R.logo")
    # Giọng đã lồng còn nguyên sau khi mở lại: xuất video không được mất tiếng lồng.
    assert pg.evaluate("D.segs.every(s => s.audio instanceof Float32Array && s.datCuoi > s.datDau)")
    assert pg.evaluate("tronTieng().then(b => b.getChannelData(0).slice(0, 48000 * 3).reduce((m, x) => Math.max(m, Math.abs(x)), 0))") > 0.05

    # Sửa câu: tách, gộp, xóa.
    pg.click("[data-i='0'] [data-c=tach]")
    assert pg.evaluate("D.segs.length") == n + 1
    pg.click("[data-i='0'] [data-c=gop]")
    assert pg.evaluate("D.segs.length") == n

    # Khổ điện thoại.
    pg.set_viewport_size({"width": 390, "height": 844})
    for k in ["video", "phude", "dich", "giong", "kieu", "xuat", "them"]:
        buoc(k)
        pg.wait_for_timeout(200)
        rong = pg.evaluate("document.documentElement.scrollWidth")
        assert rong <= 392, (k, rong, pg.evaluate("[...document.querySelectorAll('body *')].filter(e=>e.getBoundingClientRect().right>395 && !e.closest('#buoc')).slice(0,5).map(e=>[e.tagName,e.id,e.className])"))
    pg.set_viewport_size({"width": 320, "height": 700})
    for k in ["video", "phude", "dich", "giong", "kieu", "xuat", "them"]:
        buoc(k)
        pg.wait_for_timeout(200)
        assert pg.evaluate("document.documentElement.scrollWidth") <= 322, k
    pg.set_viewport_size({"width": 390, "height": 844})
    buoc("giong")
    chup("5-dien-thoai")
    b.close()
may.shutdown()
if loi:
    print("\n".join(loi)); sys.exit(1)
print("DAT")
