"""Kiểm thử giọng máy chủ và AI soạn thảo với cầu nối giả (không gọi dịch vụ thật, không tốn phí)."""
import base64, functools, http.server, io, json, math, os, struct, threading, time, wave
from playwright.sync_api import sync_playwright, expect

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANH = os.environ.get("SHOTS", "/tmp/tvas-shots")
os.makedirs(ANH, exist_ok=True)

class Im(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

may = http.server.ThreadingHTTPServer(("127.0.0.1", 8002), functools.partial(Im, directory=GOC))
threading.Thread(target=may.serve_forever, daemon=True).start()

def wav(giay=1.0, rate=22050):
    b = io.BytesIO()
    with wave.open(b, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(9000 * math.sin(i / 12))) for i in range(int(rate * giay))))
    return base64.b64encode(b.getvalue()).decode()

TRANG_THAI = {"dang_nhap": True, "csrf": "ma-1", "gui": [], "get": 0}
GIONG_GIA = [{"ncc": "openai", "ten": "OpenAI", "ds": {"nova": "Nova thử"}}, {"ncc": "viettel_tts", "ten": "Viettel AI", "ds": {"hn-thu": "Giọng thử nữ miền Bắc", "hcm-thu": "Giọng thử nam miền Nam"}}]

def cau_noi(route):
    r = route.request
    def tra(d, ma=200): route.fulfill(status=ma, content_type="application/json", body=json.dumps(d))
    if r.method == "GET":
        TRANG_THAI["get"] += 1
        if not TRANG_THAI["dang_nhap"]:
            return tra({"san": False, "loi": "Đăng nhập viettelkhuvuc.com bằng tài khoản nội bộ."})
        return tra({"san": True, "soan": True, "giong": GIONG_GIA, "ky_tu_con_lai": 20000, "csrf": TRANG_THAI["csrf"]})
    d = json.loads(r.post_data)
    if r.headers.get("x-csrf-token") != TRANG_THAI["csrf"]:
        return tra({"ok": False, "loi": "Phiên không hợp lệ."}, 403)
    TRANG_THAI["gui"].append(d)
    if d["viec"] == "soan":
        return tra({"ok": True, "text": "**An:** Chào chị.\n\nBình: Chào anh."})
    return tra({"ok": True, "am_thanh": wav(1.3 / d["toc_do"]), "mime": "audio/wav", "ky_tu_con_lai": 19000})

def so_tts(): return len([x for x in TRANG_THAI["gui"] if x["viec"] == "tts"])

loi = []
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROME") or None)
    ctx = b.new_context(viewport={"width": 1366, "height": 850}, service_workers="block")
    ctx.route(lambda u: not u.startswith("http://127.0.0.1:8002") and not u.startswith("blob:"), lambda r: r.abort())
    ctx.route("**/api/thach-voice/ai.php", cau_noi)
    pg = ctx.new_page()
    pg.on("pageerror", lambda e: loi.append("pageerror: " + str(e)))
    pg.goto("http://127.0.0.1:8002/index.html")
    expect(pg.locator("h1")).to_have_text("Tổng quan")

    def di(ma, tieu_de):
        pg.evaluate(f"location.hash='#{ma}'")
        expect(pg.locator("main h1")).to_have_text(tieu_de)

    # Chuyển trang liên tục trước khi trang kịp vẽ xong: không được báo lỗi, trang cuối phải đúng.
    pg.evaluate("""async () => {
      const ds = Object.keys(TRANG);
      for (let v = 0; v < 6; v++) for (const a of ds) { location.hash = '#' + a; await new Promise(r => setTimeout(r, v)); }
    }""")
    pg.wait_for_timeout(800)
    assert not loi, loi[:5]
    di("kho-giong", "Kho giọng AI")
    expect(pg.locator("main")).to_contain_text("Có 3 giọng máy chủ (OpenAI, Viettel AI)")
    pg.click("#chips [data-k=may-chu]")
    expect(pg.locator("#ds [data-g]")).to_have_count(3)
    expect(pg.locator("#ds [data-g] >> nth=0")).to_contain_text("Qua máy chủ")
    pg.screenshot(path=ANH + "/may-chu-kho.png")
    assert pg.eval_on_selector("#lang option[value=vi_VN]", "o=>o.textContent") == "Tiếng Việt (Vietnam)"
    assert pg.eval_on_selector_all("#chips button.chon", "e=>e.map(x=>x.dataset.k)") == ["may-chu"], pg.eval_on_selector_all("#chips button.chon", "e=>e.map(x=>x.dataset.k)")
    xuong_dong = pg.eval_on_selector_all("#ds .nutG button", "e=>e.filter(x=>x.getBoundingClientRect().height>52).map(x=>x.textContent.trim())")
    assert not xuong_dong, ("nut bi xuong dong", xuong_dong)

    # Chưa đồng ý thì không được gửi chữ đi.
    pg.click("#ds [data-a=nghe] >> nth=0")
    expect(pg.locator("#hoiMay")).to_be_visible()
    pg.screenshot(path=ANH + "/may-chu-hoi.png")
    pg.click("#hoiMay button[value=khong]")
    expect(pg.locator("#hoiMay")).to_have_count(0)
    assert so_tts() == 0
    expect(pg.locator("#ds [data-a=nghe] >> nth=0")).to_contain_text("Nghe thử")
    pg.click("#ds [data-a=nghe] >> nth=0")
    pg.keyboard.press("Escape")
    expect(pg.locator("#hoiMay")).to_have_count(0)
    assert so_tts() == 0

    pg.click("#ds [data-a=nghe] >> nth=0")
    pg.click("#hoiMay button[value=co]")
    pg.wait_for_function("KIEM_DINH.has('sv:viettel_tts:hn-thu')")
    assert so_tts() == 1, TRANG_THAI["gui"]
    # Nghe lại cùng câu: lấy từ bộ nhớ, không gọi thêm.
    pg.evaluate("dungPhat()")
    pg.click("#ds [data-a=nghe] >> nth=0")
    pg.wait_for_timeout(500)
    assert so_tts() == 1, so_tts()
    pg.evaluate("dungPhat()")

    # Ô chọn giọng có mục riêng cho giọng máy chủ.
    di("tao-audio", "Tạo Audio")
    pg.click("[data-mo=giong] >> nth=0")
    pg.click("#bang [data-tab=may-chu]")
    expect(pg.locator("#bds .dong")).to_have_count(3)
    pg.click("#bds .dong >> nth=1 >> [data-b=chon]")
    expect(pg.locator("[data-mo=giong]").first).to_contain_text("nam miền Nam")
    pg.fill("#van", "Xin chào Quý khách. Hẹn gặp lại.")
    pg.click("#tao")
    het = time.time() + 60
    while not pg.evaluate("DB.viec().then(v=>v.some(x=>x.loai==='Một giọng'&&x.trangThai==='xong'))"):
        assert time.time() < het, pg.evaluate("DB.viec().then(v=>v.map(x=>[x.trangThai,x.loi]))")
        pg.wait_for_timeout(200)
    assert TRANG_THAI["gui"][-1]["giong"] == "hcm-thu", TRANG_THAI["gui"][-1]

    # Mã phiên đổi (đăng nhập lại): tự lấy mã mới, gửi lại đúng một lần.
    TRANG_THAI["csrf"] = "ma-2"
    truoc = so_tts()
    d = pg.evaluate("docMotDoan('sv:viettel_tts:hn-thu','Câu mới sau khi đổi mã.',{tocDo:1}).then(k=>k.audio.length/k.rate)")
    assert so_tts() == truoc + 1 and 1.2 < d < 1.4, (so_tts(), d)
    # Tốc độ ngoài 0,7–1,3: máy chủ đọc ở 1,3 rồi trình duyệt bù phần còn lại.
    d = pg.evaluate("docMotDoan('sv:viettel_tts:hn-thu','Câu đọc thật nhanh.',{tocDo:1.6}).then(k=>k.audio.length/k.rate)")
    assert TRANG_THAI["gui"][-1]["toc_do"] == 1.3 and abs(d - 1.3 / 1.6) < 0.05, (TRANG_THAI["gui"][-1], d)
    qua_dai = pg.evaluate("docMotDoan('sv:viettel_tts:hn-thu','a '.repeat(900),{}).then(()=>'',e=>e.message)")
    assert "1.500" in qua_dai, qua_dai

    di("tro-ly-ai", "Trợ lý AI")
    pg.click("[data-tab=thoai]")
    expect(pg.locator("main")).to_contain_text("AI soạn ngay")
    pg.fill("#nguon", "Cửa hàng mở cửa từ 7 giờ 30 đến 17 giờ các ngày trong tuần.")
    pg.click("#soan")
    expect(pg.locator("#kqs")).to_have_value("An: Chào chị.\nBình: Chào anh.")
    assert "không lặp lại" in TRANG_THAI["gui"][-1]["prompt"]

    # Dubbing Studio dùng chung giọng và cầu nối.
    dub = ctx.new_page()
    dub.on("pageerror", lambda e: loi.append("pageerror dub: " + str(e)))
    dub.goto("http://127.0.0.1:8002/dubbing/index.html")
    dub.wait_for_function("document.body.dataset.san === '1'")
    assert dub.evaluate("GIONG.filter(g=>g.loai==='sv' && dungDuoc(g)).length") == 3
    assert dub.evaluate("aiSoan('Dịch các câu sau sang tiếng Anh: xin chào')").startswith("**An:**")

    # Chưa đăng nhập: không hiện giọng máy chủ, nói rõ vì sao.
    TRANG_THAI["dang_nhap"] = False
    pg.reload()
    di("kho-giong", "Kho giọng AI")
    expect(pg.locator("main")).to_contain_text("Đăng nhập viettelkhuvuc.com")
    expect(pg.locator("#chips [data-k=may-chu]")).to_have_count(0)
    assert pg.evaluate("GIONG.filter(g=>g.loai==='sv').length") == 0
    di("engine", "Engine & Model")
    expect(pg.locator("main")).to_contain_text("Chưa dùng được")

    pg.set_viewport_size({"width": 360, "height": 780})
    TRANG_THAI["dang_nhap"] = True
    pg.reload()
    for ma, ten in [("kho-giong", "Kho giọng AI"), ("engine", "Engine & Model")]:
        di(ma, ten)
        pg.wait_for_timeout(300)
        tran = pg.evaluate("document.documentElement.scrollWidth - innerWidth")
        assert tran <= 0, (ma, tran)
    pg.screenshot(path=ANH + "/may-chu-360.png")
    b.close()

assert not loi, loi
print("DAT")
