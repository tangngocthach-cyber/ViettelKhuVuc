"""Kiểm thử các tình huống lỗi đã gặp khi rà soát. Không cần mạng: thư viện đọc từ THUVIEN nếu có."""
import functools, http.server, json, math, os, subprocess, sys, threading, wave, zipfile
from playwright.sync_api import sync_playwright

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANH = os.environ.get("SHOTS", "/tmp/tvas-loi")
THUVIEN = os.environ.get("THUVIEN", "")
os.makedirs(ANH, exist_ok=True)

class Im(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

may = http.server.ThreadingHTTPServer(("127.0.0.1", 8003), functools.partial(Im, directory=GOC))
threading.Thread(target=may.serve_forever, daemon=True).start()
URL = "http://127.0.0.1:8003/"

GIA = """window.goiTho = async (viec, t) => {
  if (viec !== 'doc') return {};
  await new Promise((r) => setTimeout(r, window.CHAM || 0));
  const n = Math.round(22050 * Math.max(0.6, t.text.length / 18) * t.length);
  return { audio: Float32Array.from({ length: n }, (_, i) => Math.sin(i / 12) * 0.3), rate: 22050 };
};"""

# Tệp thử
wav = f"{ANH}/a.wav"
rate = 16000
mau = []
for _ in range(2):
    mau += [0] * rate + [int(9000 * math.sin(i / 9)) for i in range(rate * 2)]
with wave.open(wav, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
    w.writeframes(b"".join(int(x).to_bytes(2, "little", signed=True) for x in mau))
def ff(*a): subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *a], check=True)
video = f"{ANH}/v.webm"
ff("-f", "lavfi", "-i", "testsrc2=size=320x180:rate=20:duration=6", "-i", wav, "-c:v", "libvpx", "-c:a", "libopus", "-shortest", video)
khong_dai = f"{ANH}/khong-thoi-luong.webm"  # giống tệp quay màn hình: không ghi thời lượng
ff("-i", video, "-c", "copy", "-f", "webm", "-live", "1", khong_dai)
hong = f"{ANH}/hong.docx"; open(hong, "wb").write(b"khong phai tep zip")
hong_video = f"{ANH}/hong.mp4"; open(hong_video, "wb").write(b"khong phai video" * 100)
hong_pdf = f"{ANH}/hong.pdf"; open(hong_pdf, "wb").write(b"khong phai pdf" * 100)
epub = f"{ANH}/thieu.epub"
with zipfile.ZipFile(epub, "w") as z: z.writestr("a.txt", "x")
saoluu = f"{ANH}/sai.json"; open(saoluu, "w").write('{"tudien": "abc"}')

ket = []
def kiem(ten, dieu_kien, chi_tiet=""):
    ket.append((ten, bool(dieu_kien)))
    print(("  DAT  " if dieu_kien else "  LOI  ") + ten + ("" if dieu_kien else f"  -> {chi_tiet}"))

def mang(route):
    u = route.request.url
    if u.startswith(URL) or u.startswith("blob:"): return route.continue_()
    if THUVIEN:
        for khoa, tep in [("fflate@", "fflate/umd/index.js"), ("lamejs@", "lamejs/lame.min.js"), ("pdf.worker", "pdfjs-dist/build/pdf.worker.min.js"), ("pdf.min", "pdfjs-dist/build/pdf.min.js")]:
            if khoa in u:
                return route.fulfill(path=f"{THUVIEN}/{tep}", content_type="application/javascript", headers={"Access-Control-Allow-Origin": "*"})
    return route.abort()

with sync_playwright() as p:
    b = p.chromium.launch(args=["--autoplay-policy=no-user-gesture-required"])
    ctx = b.new_context(viewport={"width": 1366, "height": 850}, accept_downloads=True, service_workers="block")
    ctx.route("**/*", mang)
    pg = ctx.new_page()
    loi = []
    pg.on("pageerror", lambda e: loi.append(str(e)))
    hop = []
    pg.on("dialog", lambda d: (hop.append(d.message), d.accept()))
    pg.goto(URL + "index.html")
    pg.wait_for_selector("main h1")
    pg.evaluate(GIA)
    bao = lambda: pg.evaluate("$('#bao').style.display === 'none' ? '' : $('#bao').textContent")
    xoa_bao = lambda: pg.evaluate("$('#bao').style.display='none'; $('#bao').textContent=''")
    def di(ma):
        pg.evaluate(f"location.hash='#{ma}'")
        pg.wait_for_timeout(500)

    print("Voice Studio")
    # 1. Huỷ hộp chọn tệp: không được lỗi.
    for trang, o in [("tao-audio", "#tep"), ("sach-noi", "#tep"), ("studio", "#tep"), ("long-tieng", "#video"), ("du-lieu", "#nhap"), ("tro-ly-ai", None)]:
        di(trang)
        if trang == "tro-ly-ai":
            pg.click("[data-tab=thoai]"); pg.wait_for_selector("#tep", state="attached"); o = "#tep"
        xoa_bao(); truoc = len(loi)
        pg.evaluate(f"$('{o}').dispatchEvent(new Event('change'))")
        pg.wait_for_timeout(500)
        t = bao()
        kiem(f"{trang}: huỷ chọn tệp không báo lỗi", len(loi) == truoc and not t, f"{loi[truoc:]} {t}")

    # 2. Tệp hỏng: báo tiếng Việt.
    di("sach-noi")
    for tep in [hong, hong_pdf, epub]:
        xoa_bao(); truoc = len(loi)
        pg.set_input_files("#tep", tep)
        pg.wait_for_timeout(1500)
        t = bao()
        kiem(f"tệp hỏng {os.path.basename(tep)}: báo lỗi tiếng Việt", len(loi) == truoc and any(c in t for c in "ăâđêôơưệộạảấầ") and not any(x in t for x in ["invalid", "Invalid", "Cannot", "undefined"]), f"{loi[truoc:]} '{t}'")

    # 3. Xoá một bài đang chạy: bấm hai lần phải xoá được dù danh sách vẽ lại liên tục.
    di("tao-audio")
    pg.evaluate("window.CHAM = 250")
    pg.fill("#van", "\n".join(f"Đây là đoạn số {i} của một bài dài cần đọc thử nghiệm." for i in range(40)))
    pg.click("#tao")
    pg.wait_for_selector("#ds [data-v=xoa]")
    pg.wait_for_timeout(600)
    pg.click("#ds [data-v=xoa]")
    pg.wait_for_timeout(900)
    nhan = pg.locator("#ds [data-v=xoa]").text_content()
    kiem("bài đang chạy: nút xác nhận xoá không bị mất khi vẽ lại", "lần nữa" in nhan, nhan)
    pg.click("#ds [data-v=xoa]")
    pg.wait_for_timeout(1500)
    n = pg.evaluate("DB.viec().then(v => v.length)")
    kiem("bài đang chạy: xoá được", n == 0, n)
    pg.evaluate("window.CHAM = 0")

    # 4. Mất mạng khi gọi máy chủ: thông báo tiếng Việt.
    pg.route("**/api/**", lambda r: r.abort())
    t = pg.evaluate("guiMayChu('tts', { van_ban: 'a' }).then(() => '', (e) => e.message)")
    pg.unroute("**/api/**")
    kiem("mất mạng khi gọi máy chủ: thông báo tiếng Việt", "mạng" in t and "fetch" not in t.lower(), t)

    # 5. Sao lưu sai cấu trúc không được làm hỏng ứng dụng.
    di("du-lieu")
    pg.set_input_files("#nhap", saoluu)
    pg.wait_for_timeout(1500)
    di("cai-dat")
    kiem("khôi phục tệp sao lưu sai: ứng dụng vẫn chạy", pg.locator("#td").count() == 1, loi[-2:])
    pg.evaluate("localStorage.removeItem('tvas.tudien')")

    # Sao lưu rồi khôi phục chính tệp đó phải được nhận.
    di("du-lieu")
    pg.evaluate("TU_DIEN.push(['ABC', 'a bê xê']); luu.ghi('tudien', TU_DIEN); YEU_THICH.add('x'); luu.ghi('yeuthich', [...YEU_THICH])")
    with pg.expect_download() as tai: pg.click("#xuat")
    tai.value.save_as(f"{ANH}/saoluu-that.json")
    pg.evaluate("localStorage.removeItem('tvas.tudien'); window.CHUA_TAI_LAI = 1")
    pg.set_input_files("#nhap", f"{ANH}/saoluu-that.json")
    pg.wait_for_function("!window.CHUA_TAI_LAI && typeof TU_DIEN !== 'undefined'", timeout=10000)
    pg.wait_for_selector("main h1")
    kiem("khôi phục đúng tệp sao lưu của chính ứng dụng", pg.evaluate("TU_DIEN.some(c => c[0] === 'ABC')"), bao())
    pg.evaluate("localStorage.clear()")
    pg.evaluate(GIA)

    # 6. Nhạc nền hỏng: vẫn giữ được bài đọc.
    di("podcast")
    xoa_bao()
    pg.set_input_files("#nhac", files=[{"name": "nhac.mp3", "mimeType": "audio/mpeg", "buffer": b"hong" * 200}])
    pg.click("#tao")
    for _ in range(100):
        tt = pg.evaluate("DB.viec().then(v => (v.find(x => x.loai === 'Podcast') || {}).trangThai)")
        if tt in ("xong", "loi"): break
        pg.wait_for_timeout(300)
    kiem("nhạc nền hỏng: bài đọc vẫn hoàn thành", tt == "xong", tt)

    # 7. Bảng chọn giọng phải đóng khi chuyển trang.
    di("tao-audio")
    pg.click("[data-mo=giong]")
    pg.evaluate("history.back()")
    pg.wait_for_timeout(600)
    kiem("đổi trang thì bảng chọn giọng đóng", not pg.evaluate("!!$('#bang')?.open"))
    pg.evaluate("$('#bang')?.close()")

    # 8. Hướng dẫn không nói sai tính năng.
    di("huong-dan")
    t = pg.locator("main").text_content()
    kiem("hướng dẫn cập nhật đúng tính năng", "viết kịch bản bằng AI" not in t and "ghép tiếng thẳng vào video" not in t)

    # ---------- Dubbing ----------
    print("Dubbing Studio")
    pg.goto(URL + "dubbing/index.html")
    pg.wait_for_selector("body[data-san]")
    pg.evaluate(GIA)
    buoc = lambda k: pg.click(f"[data-buoc={k}]")
    SRT = "1\n00:00:00,500 --> 00:00:02,000\nCâu thứ nhất.\n\n2\n00:00:03,000 --> 00:00:04,500\nCâu thứ hai.\n"
    open(f"{ANH}/a.srt", "w").write(SRT)

    # 9. Chỉ có phụ đề (không video): vẫn nghe thử được rãnh lồng tiếng.
    buoc("phude"); pg.select_option("#loaiTep", "dich"); pg.set_input_files("#fSub", f"{ANH}/a.srt")
    pg.wait_for_function("D.segs.length === 2")
    buoc("giong"); pg.click("#long"); pg.wait_for_function("!R.dangLam && D.segs.every(s => s.audio)")
    xoa_bao()
    pg.click("#chay"); pg.wait_for_timeout(1200)
    t = pg.evaluate("[!!R.nguonAm, $('#gio').textContent, $('#bao').textContent]")
    kiem("không có video vẫn phát được tiếng đã lồng", t[0] and not t[1].startswith("0:00 "), t)
    pg.click("#chay")

    # 10. Đổi tiếng đích: không được giữ bản dịch tiếng cũ mà không hỏi.
    buoc("dich"); hop.clear()
    pg.select_option("#dich", "en"); pg.wait_for_timeout(300)
    t = pg.evaluate("[D.segs.filter(s => s.dich).length, D.segs.filter(s => s.audio).length]")
    kiem("đổi tiếng đích thì hỏi và bỏ tiếng đã lồng", hop and t[1] == 0, [hop, t])
    pg.select_option("#dich", "vi")

    # 11. Ô thời gian để trống: giữ giá trị cũ.
    pg.fill("[data-i='1'] [data-o=dau]", ""); pg.press("[data-i='1'] [data-o=dau]", "Tab")
    t = pg.evaluate("D.segs[1].dau")
    kiem("ô thời gian trống không bị đổi thành 0", t == 3, t)

    # 12. Nạp phụ đề đè lên bản đã có công sức: phải hỏi.
    pg.evaluate("D.segs[0].dich = 'bản dịch của tôi'")
    buoc("phude"); hop.clear()
    pg.set_input_files("#fSub", f"{ANH}/a.srt"); pg.wait_for_timeout(600)
    kiem("nạp đè phụ đề đã dịch thì hỏi trước", bool(hop), hop)

    # 13. Video không ghi thời lượng.
    buoc("video")
    pg.set_input_files("#fVideo", khong_dai); pg.wait_for_function("v.videoWidth === 320", timeout=30000)
    pg.wait_for_timeout(1500)
    t = pg.evaluate("[v.duration, dai(), v.currentTime]")
    kiem("video thiếu thời lượng vẫn biết đúng độ dài", t[0] and 5.5 < t[1] < 6.6 and t[2] < 1, t)

    # 14. Tệp video hỏng không làm mất video đang mở.
    xoa_bao()
    pg.set_input_files("#fVideo", hong_video); pg.wait_for_timeout(2000)
    t = pg.evaluate("[!!D.video, v.videoWidth, D.video && D.video.name]")
    kiem("tệp hỏng không làm mất video đang mở", t[0] and t[1] == 320, t)

    # 15. Đang xử lý thì không cho đổi dự án (kết quả sẽ ghi nhầm chỗ).
    pg.set_input_files("#fVideo", video); pg.wait_for_function("v.videoWidth === 320")
    pg.evaluate("window.CHAM = 900; D.segs.forEach(s => { s.dich = s.dich || 'xin chào các bạn'; })")
    pg.evaluate("R.doc.clear()")
    buoc("giong"); pg.click("#long"); pg.wait_for_function("R.dangLam")
    ma = pg.evaluate("D.id")
    buoc("video"); pg.click("#moi"); pg.wait_for_timeout(500)
    kiem("đang lồng tiếng thì không đổi dự án", pg.evaluate("D.id") == ma)
    pg.wait_for_function("!R.dangLam", timeout=30000)
    pg.evaluate("window.CHAM = 0")

    # 16. Bấm phát khi đang xuất video không được làm treo.
    buoc("xuat")
    pg.evaluate("window.TAI = []; HTMLAnchorElement.prototype.click = function () { window.TAI.push(this.download || this.href); }; 0")
    pg.click("#xVideo"); pg.wait_for_function("R.dangXuat", timeout=20000); pg.wait_for_timeout(800)
    pg.click("#chay"); pg.wait_for_timeout(200)
    pg.evaluate("$('#keo').value = 0.1; $('#keo').dispatchEvent(new Event('input'))")
    try:
        pg.wait_for_function("!R.dangLam", timeout=20000); ok = True
    except Exception:
        ok = False; pg.evaluate("R.huy = true")
    tai = pg.evaluate("window.TAI.filter(t => /-long-tieng\\.(webm|mp4)$/.test(t))")
    kiem("bấm phát, kéo thanh khi đang xuất không làm treo", ok and len(tai) == 1, [ok, pg.evaluate("window.TAI"), pg.locator("#bao").text_content()])

    # 17. Xoá dự án đang mở: không được tự sống lại.
    pg.evaluate("luuNgay()"); pg.wait_for_timeout(300)
    buoc("video"); pg.wait_for_selector("#dsDA [data-m=xoa]")
    ma = pg.evaluate("D.id")
    pg.click(f"#dsDA [data-id='{ma}'] [data-m=xoa]"); pg.wait_for_timeout(500)
    pg.evaluate("luuNgay()"); pg.wait_for_timeout(500)
    con = pg.evaluate("id => kho('readonly', s => s.get(id)).then(x => !!x)", ma)
    kiem("dự án đã xoá không tự lưu lại", not con)

    # 18. Điện thoại: vẫn có đường sang Voice Studio và Hướng dẫn.
    pg.set_viewport_size({"width": 360, "height": 740})
    buoc("them")
    thay = pg.evaluate("['../', 'gioi-thieu.html'].map(h => [...document.querySelectorAll(`a[href='${h}']`)].some(a => a.offsetParent))")
    kiem("điện thoại: có đường sang Voice Studio và Hướng dẫn", all(thay), thay)
    rong = pg.evaluate("document.documentElement.scrollWidth")
    kiem("điện thoại 360px không tràn ngang", rong <= 362, rong)

    kiem("không có lỗi JavaScript", not loi, loi[:5])
    b.close()
may.shutdown()
hong_n = [t for t, ok in ket if not ok]
print(f"{len(ket) - len(hong_n)}/{len(ket)} dat")
sys.exit(1 if hong_n else 0)
