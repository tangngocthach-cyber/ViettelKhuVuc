"""Kiểm thử giao diện. REAL=1: đọc thật bằng Piper (cần mạng); mặc định: giả máy đọc."""
import functools, http.server, os, struct, sys, threading, zipfile, io, time
from playwright.sync_api import sync_playwright, expect

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
THAT = os.environ.get("REAL") == "1"
ANH = os.environ.get("SHOTS", "/tmp/tvas-shots")
os.makedirs(ANH, exist_ok=True)

class Im(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

may = http.server.ThreadingHTTPServer(("127.0.0.1", 8000), functools.partial(Im, directory=GOC))
threading.Thread(target=may.serve_forever, daemon=True).start()

GIA = """window.goiTho = async (viec, t) => {
  if (viec !== 'doc') return {};
  const n = Math.round(22050 * Math.min(3, t.text.length / 30) * t.length) + 200;
  return { audio: Float32Array.from({ length: n }, (_, i) => Math.sin(i / 12) * 0.3), rate: 22050 };
};"""

loi = []
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROME") or None)
    ctx = b.new_context(viewport={"width": 1366, "height": 850}, accept_downloads=True, service_workers="block")
    pg = ctx.new_page()
    pg.on("pageerror", lambda e: loi.append("pageerror: " + str(e)))
    if not THAT:
        pg.route(lambda u: not u.startswith("http://127.0.0.1:8000") and not u.startswith("blob:"), lambda r: r.abort())
    pg.goto("http://127.0.0.1:8000/index.html")
    expect(pg.locator("h1")).to_have_text("Tổng quan")
    if not THAT:
        pg.evaluate(GIA)
    so = pg.evaluate("GIONG.filter(g=>g.loai==='piper').length")
    viet = pg.evaluate("GIONG.filter(g=>g.lang==='vi_VN').length")
    print("giong trinh duyet:", so, "| tieng Viet:", viet, "| ngon ngu:", pg.evaluate("new Set(GIONG.map(g=>g.lang)).size"))
    if THAT:
        assert so > 700, so
    assert pg.evaluate("tenNgan('Kiểm  thử ngày 01-01-2027: doanh thu đạt 82,5% kế hoạch năm')") == "Kiểm thử ngày 01-01-2027: doanh thu đạt 82,5% kế"
    def chup(ten):
        pg.evaluate("document.getElementById('bao').style.display='none'")
        pg.wait_for_timeout(350)
        pg.screenshot(path=ANH + "/" + ten + ".png")

    chup("tong-quan")

    def di(ma, tieu_de):
        pg.evaluate(f"location.hash='#{ma}'")
        expect(pg.locator("main h1")).to_have_text(tieu_de)

    def cho_xong(loai, so_bai=1):
        het = time.time() + 300
        while not pg.evaluate(f"DB.viec().then(v=>v.filter(x=>x.loai==='{loai}'&&x.trangThai==='xong').length>={so_bai}||v.some(x=>x.trangThai==='loi'&&x.loai==='{loai}'))"):
            assert time.time() < het, "qua thoi gian " + loai
            pg.wait_for_timeout(300)
        hong = pg.evaluate("DB.viec().then(v=>v.filter(x=>x.trangThai==='loi').map(x=>x.loi))")
        assert not hong, hong

    di("kho-giong", "Kho giọng AI")
    assert pg.locator("#ds [data-g]").count() >= 20
    pg.click("#ds [data-g] [data-a=ct] >> nth=0")
    expect(pg.locator("#ct h3")).to_be_visible()
    pg.click("#ds [data-a=thich] >> nth=0")
    pg.click("#chips [data-k=yeu-thich]")
    assert pg.locator("#ds [data-g]").count() == 1
    pg.click("#chips [data-k=tat-ca]")
    chup("kho-giong")

    di("tao-audio", "Tạo Audio")
    pg.fill("#van", "Xin chào Quý khách. Toàn khu vực đạt 82,5% kế hoạch FTTH ngày 05/01/2027.\nMời bà con đăng ký 5G tại cửa hàng Viettel.")
    pg.click("#tao")
    cho_xong("Một giọng")
    nut = pg.locator("#ds [data-v=wav]").first
    with pg.expect_download() as dl:
        nut.click()
    du = open(dl.value.path(), "rb").read()
    mau = struct.unpack("<%dh" % ((len(du) - 44) // 2), du[44:])
    print("wav:", len(du), "byte, dinh", max(map(abs, mau)), "giay", round(len(mau) / 22050, 1))
    assert du[:4] == b"RIFF" and struct.unpack("<I", du[40:44])[0] == len(du) - 44
    assert max(map(abs, mau)) > 1000 and len(mau) > 22050
    open(ANH + "/mau-vais1000.wav", "wb").write(du)
    with pg.expect_download() as dl:
        pg.locator("#ds [data-v=ten]").first.evaluate("e=>e.click()")
        pg.locator("#ds [data-v=srt]").first.evaluate("e=>e.click()")
    assert "-->" in open(dl.value.path(), encoding="utf-8").read()
    if THAT:
        with pg.expect_download() as dl:
            pg.locator("#ds [data-v=mp3]").first.click()
        assert os.path.getsize(dl.value.path()) > 5000
    pg.locator("#ds [data-v=nghe]").first.click()
    expect(pg.locator("#ds audio")).to_be_visible()
    chup("tao-audio")
    pg.locator("#ds [data-v=studio]").first.click()
    expect(pg.locator("main h1")).to_have_text("Audio Studio")
    expect(pg.locator("#tt")).to_contain_text("Hz")
    cv = pg.locator("#song").bounding_box()
    truoc = pg.evaluate("STUDIO.a.length")
    pg.mouse.move(cv["x"] + 20, cv["y"] + 60); pg.mouse.down(); pg.mouse.move(cv["x"] + 200, cv["y"] + 60); pg.mouse.up()
    pg.click("[data-s=cat]")
    assert pg.evaluate("STUDIO.a.length") < truoc
    pg.click("[data-s=lui]")
    assert pg.evaluate("STUDIO.a.length") == truoc
    for k in ("lang", "chuan", "nhieu", "vao", "ra"):
        pg.click(f"[data-s={k}]")
    chup("studio")

    di("hoi-thoai", "Hội thoại AI")
    assert pg.locator("#vai input[id^=vai]").count() == 2
    assert len(set(pg.evaluate("Object.values(NHAP.vai)"))) == 2, "hai vai phai khac giong"
    pg.click("#tao")
    cho_xong("Hội thoại")

    di("sach-noi", "Sách nói AI")
    pg.set_input_files("#tep", files=[{"name": "sach.txt", "mimeType": "text/plain", "buffer": "Chương 1\nMột ngày mới bắt đầu.\nChương 2\nCâu chuyện kết thúc.".encode()}])
    expect(pg.locator("#chuong tr")).to_have_count(2)
    pg.click("#tao")
    cho_xong("Sách nói", 2)

    di("long-tieng", "Lồng tiếng Video")
    pg.set_input_files("#srt", files=[{"name": "p.srt", "mimeType": "text/plain", "buffer": "1\n00:00:01,000 --> 00:00:04,000\nXin chào.\n\n2\n00:00:06,000 --> 00:00:09,000\nHẹn gặp lại.\n".encode()}])
    pg.click("#tao")
    cho_xong("Lồng tiếng")
    dai = pg.evaluate("DB.viec().then(v=>{const x=v.find(y=>y.loai==='Lồng tiếng');return x.mau.reduce((a,b)=>a+b,0)/x.rate})")
    print("long tieng dai", round(dai, 2), "giay")
    assert dai > 6.3

    # Tệp DOCX tối giản (chỉ chạy khi tải được thư viện).
    if THAT:
        z = io.BytesIO()
        with zipfile.ZipFile(z, "w") as f:
            f.writestr("word/document.xml", '<w:document xmlns:w="x"><w:body><w:p><w:r><w:t>Nội dung trong Word</w:t></w:r></w:p></w:body></w:document>')
        di("tao-audio", "Tạo Audio")
        pg.set_input_files("#tep", files=[{"name": "a.docx", "mimeType": "application/octet-stream", "buffer": z.getvalue()}])
        expect(pg.locator("#van")).to_have_value("Nội dung trong Word")

    # Bảng chọn giọng: mở, nghe thử, chọn.
    di("tao-audio", "Tạo Audio")
    pg.click("[data-mo=giong]")
    expect(pg.locator("#bang")).to_be_visible()
    assert pg.locator("#bds [data-g]").count() >= 20
    assert pg.evaluate("[...document.querySelectorAll('#bds [data-g]')].every(e=>!e.dataset.g.startsWith('may:'))") or os.environ.get("MAY") == "1"
    pg.locator("#bds [data-b=nghe]").nth(1).click()
    expect(pg.locator("#bds [data-b=nghe]").nth(1)).to_have_class("tron dang", timeout=240000)
    chup("chon-giong")
    gid = pg.locator("#bds [data-g]").nth(1).get_attribute("data-g")
    pg.locator("#bds [data-b=chon]").nth(1).click()
    assert pg.locator("#giong").input_value() == gid and pg.evaluate("CD.giong") == gid
    pg.click("[data-nghe=giong]")
    expect(pg.locator("[data-nghe=giong]")).to_have_class("tron dang", timeout=240000)
    pg.click("#ngheKieu")
    expect(pg.locator("#ngheKieu")).to_contain_text("Dừng", timeout=240000)
    pg.click("#ngheKieu")
    expect(pg.locator("#ngheKieu")).to_contain_text("Nghe thử")

    # Trong app Android: tệp phải đi qua kênh FlutterLuuFile, ghép lại đúng nguyên vẹn.
    kq = pg.evaluate("""async () => {
      const nhan = []; window.FlutterLuuFile = { postMessage: (s) => nhan.push(JSON.parse(s)) };
      const goc = new Uint8Array(600001).map((_, i) => i % 251);
      taiVe(new Blob([goc], { type: 'audio/wav' }), 'Bài thử: số 1.wav');
      await new Promise((r) => setTimeout(r, 500));
      delete window.FlutterLuuFile;
      const ra = nhan.flatMap((m) => [...atob(m.data)].map((c) => c.charCodeAt(0)));
      return { so: nhan.length, dung: ra.length === goc.length && ra.every((x, i) => x === goc[i]), ten: nhan[0].ten, i: nhan.map((m) => m.i) };
    }""")
    assert kq["dung"] and kq["so"] == 3 and kq["i"] == [0, 1, 2] and kq["ten"] == "Bài thử số 1.wav", kq

    # Soạn lời thoại khi máy chủ chưa nối AI: có nút chép lời nhắc, dán kết quả rồi đọc thành hội thoại.
    di("tro-ly-ai", "Trợ lý AI")
    chup("tro-ly-ai")
    pg.click("[data-tab=thoai]")
    expect(pg.locator("#chep")).to_be_visible()
    assert pg.locator("#soan").count() == 0
    pg.fill("#kqs", "**MC:** Xin chào bà con.\nKhách: Chào anh.")
    pg.click("[data-k=hoi-thoai]")
    expect(pg.locator("main h1")).to_have_text("Hội thoại AI")
    expect(pg.locator("#vai input[id^=vai]")).to_have_count(2)
    chup("hoi-thoai")

    for ma, td in [("thanh-pham", "Thành phẩm"), ("hang-doi", "Hàng đợi xử lý"), ("podcast", "Podcast AI"), ("voice-clone", "Voice Clone"), ("engine", "Engine & Model"), ("du-lieu", "Quản lý dữ liệu"), ("cai-dat", "Cài đặt & giao diện"), ("huong-dan", "Hướng dẫn sử dụng"), ("tro-ly-ai", "Trợ lý AI")]:
        di(ma, td)
    di("cai-dat", "Cài đặt & giao diện")
    pg.click("[data-mau=cong-nghe]"); pg.click("#sangToi")
    chup("cai-dat")
    pg.reload()
    expect(pg.locator("main h1")).to_have_text("Cài đặt & giao diện")
    assert pg.evaluate("document.documentElement.dataset.toi") == "1"
    for mau in ["ung-dung", "studio", "phong-thu", "aurora", "van-phong", "sang-trong", "ngoc-bich", "toi-gian"]:
        pg.evaluate("location.hash='#cai-dat'")
        pg.click(f"[data-gd={mau}]")
        di("tong-quan", "Tổng quan")
        chup("mau-" + mau)
    pg.evaluate("apMau('ung-dung'); apGiaoDien()")
    pg.set_viewport_size({"width": 390, "height": 800})
    for ma in ["tong-quan", "kho-giong", "tao-audio", "hoi-thoai", "tro-ly-ai", "long-tieng", "sach-noi", "studio", "cai-dat", "engine"]:
        pg.evaluate(f"location.hash='#{ma}'")
        pg.wait_for_timeout(500)
        chup("dt-" + ma)
        assert pg.evaluate("document.documentElement.scrollWidth <= 392"), (ma, pg.evaluate("document.documentElement.scrollWidth"))
    expect(pg.locator("#duoi")).to_be_visible()
    di("tao-audio", "Tạo Audio")
    rong = pg.evaluate("[...document.querySelectorAll('main *')].filter(e=>e.getBoundingClientRect().right>395).slice(0,6).map(e=>[e.tagName,e.id,e.className,Math.round(e.getBoundingClientRect().width)])")
    assert pg.evaluate("document.documentElement.scrollWidth <= 392"), (pg.evaluate("document.documentElement.scrollWidth"), rong)
    chup("dien-thoai")
    if THAT:
        # Đọc thêm giọng tiếng Anh nhiều người và giọng VIVOS.
        pg.set_viewport_size({"width": 1366, "height": 850})
        for gid, cau in [("piper:en_US-libritts_r-medium#5", "Hello from the studio."), ("piper:vi_VN-vivos-x_low#3", "Xin chào bà con."), ("piper:vi_VN-25hours_single-low#0", "Xin chào bà con.")]:
            kq = pg.evaluate("async ([g,c]) => { const k = await docMotDoan(g, chuanCho(g,c), {}); return [k.audio.length / k.rate, AudioTool.dinh(k.audio)]; }", [gid, cau])
            print("doc", gid, "-> %.1f giay, dinh %.2f" % tuple(kq))
            assert kq[0] > 0.5 and kq[1] > 0.05
        # Lưu mẫu từng giọng Việt để cho máy nghe lại.
        luu_mau = "async ([g]) => { const t = 'Xin chào quý khách, mời bà con đến cửa hàng trong khu vực để đăng ký.'; const k = await docMotDoan(g, chuanCho(g,t), {}); const b = new Blob(AudioTool.wavParts([AudioTool.pcm16(k.audio)], k.rate)); return Array.from(new Uint8Array(await b.arrayBuffer())); }"
        CAKE = "piper:vi_VN-csa-voice-piper-v3-medium#"
        for i in range(5):
            open(f"{ANH}/giong-cake{i}.wav", "wb").write(bytes(pg.evaluate(luu_mau, [CAKE + str(i)])))
        # Làm phụ đề từ tệp ghi âm thật (Whisper chạy trong trình duyệt).
        pg.evaluate("location.hash='#tro-ly-ai'")
        pg.evaluate("AI.tab='phude'; ve()")
        pg.set_input_files("#media", f"{ANH}/giong-vais1000.wav") if os.path.exists(f"{ANH}/giong-vais1000.wav") else pg.set_input_files("#media", f"{ANH}/mau-vais1000.wav")
        pg.click("#chay")
        pg.wait_for_function("document.querySelector('#td') && (document.querySelector('#td').textContent.startsWith('Xong') || (!document.querySelector('#chay').disabled))", timeout=600000)
        srt = pg.locator("#srtra").input_value()
        print("PHU DE:", srt.replace("\n", " | "), "| thong bao:", pg.locator("#bao").text_content())
        assert "-->" in srt, "khong tao duoc phu de"
        chup("phu-de")
        for ten, gid in [("vais1000", "piper:vi_VN-vais1000-medium#0"), ("25hours", "piper:vi_VN-25hours_single-low#0"), ("vivos", "piper:vi_VN-vivos-x_low#3")]:
            open(f"{ANH}/giong-{ten}.wav", "wb").write(bytes(pg.evaluate(luu_mau, [gid])))
        if os.environ.get("MAY") == "1":
            for ten in ["Ngọc Huyền", "Thái Sơn"]:
                open(f"{ANH}/giong-vieneu-{len(ten)}.wav", "wb").write(bytes(pg.evaluate(luu_mau, ["may:" + ten])))
    if os.environ.get("MAY") == "1":
        ten = pg.evaluate("hoiMayDoc()")
        print("may doc VieNeu:", len(ten), ten)
        for t in ["Thiện Minh", "Ngọc Huyền", "Thái Sơn"]:
            kq = pg.evaluate("async t => { const k = await docMotDoan('may:'+t, 'Xin chào, mời bà con đăng ký dịch vụ.', {}); return [k.audio.length / k.rate, AudioTool.dinh(k.audio), k.rate]; }", t)
            print("VieNeu", t, "-> %.1f giay, dinh %.2f, %d Hz" % tuple(kq))
            assert kq[0] > 1 and kq[1] > 0.05
    if THAT:
        # Dùng khi mất mạng: mở lại và đọc giọng đã tải.
        c2 = b.new_context()
        p2 = c2.new_page()
        p2.goto("http://127.0.0.1:8000/index.html")
        expect(p2.locator("h1")).to_have_text("Tổng quan")
        p2.evaluate("navigator.serviceWorker.ready")
        p2.reload()
        expect(p2.locator("h1")).to_have_text("Tổng quan")
        doc = "async () => { const k = await docMotDoan('piper:vi_VN-vais1000-medium#0', 'Xin chào.', {}); return k.audio.length; }"
        assert p2.evaluate(doc) > 1000
        c2.set_offline(True)
        p2.reload()
        expect(p2.locator("h1")).to_have_text("Tổng quan")
        assert p2.evaluate(doc) > 1000
        print("ngoai tuyen: doc duoc")
        c2.close()
    b.close()
may.shutdown()
assert not loi, loi
print("DAT")
