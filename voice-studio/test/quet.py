"""Công cụ soát (không nằm trong ba bộ kiểm thử chính). Đi qua mọi trang, bấm mọi nút, thử mọi mẫu giao diện ở màn hình máy tính và 360px. Ghi lại mọi điều bất thường."""
import functools, http.server, math, os, sys, threading, wave, re
from playwright.sync_api import sync_playwright

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANH = os.environ.get("SHOTS", "/tmp/tvas-quet")
THUVIEN = os.environ.get("THUVIEN", "")
os.makedirs(ANH, exist_ok=True)

class Im(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

may = http.server.ThreadingHTTPServer(("127.0.0.1", 8004), functools.partial(Im, directory=GOC))
threading.Thread(target=may.serve_forever, daemon=True).start()
URL = "http://127.0.0.1:8004/"
GIA = """window.goiTho = async (viec, t) => {
  if (viec !== 'doc') return {};
  const n = Math.round(22050 * Math.max(0.6, t.text.length / 18) * t.length);
  return { audio: Float32Array.from({ length: n }, (_, i) => Math.sin(i / 12) * 0.3), rate: 22050 };
};"""

van_de = []
def ghi(*a):
    s = " | ".join(str(x) for x in a)
    if s not in van_de: van_de.append(s); print("  !", s, flush=True)

def mang(route):
    u = route.request.url
    if u.startswith(URL + "api/"): return route.abort()
    if u.startswith(URL) or u.startswith("blob:"): return route.continue_()
    if THUVIEN:
        for khoa, tep in [("fflate@", "fflate/umd/index.js"), ("lamejs@", "lamejs/lame.min.js")]:
            if khoa in u: return route.fulfill(path=f"{THUVIEN}/{tep}", content_type="application/javascript", headers={"Access-Control-Allow-Origin": "*"})
    return route.abort()

DO = """() => {
  const ra = [], W = document.documentElement.clientWidth;
  if (document.documentElement.scrollWidth > W + 1) ra.push('trang tran ngang ' + document.documentElement.scrollWidth + '>' + W);
  const cuon = (e) => { for (let p = e.parentElement; p && p !== document.body; p = p.parentElement) { const o = getComputedStyle(p).overflowX; if (o !== 'visible') return true; } return false; };
  const ten = (e) => e.tagName.toLowerCase() + (e.id ? '#' + e.id : '') + ' "' + (e.textContent || e.getAttribute('aria-label') || '').trim().slice(0, 40) + '"';
  for (const e of document.querySelectorAll('button, a, .nut, select, input, textarea, h1, h2, h3, .the, label')) {
    const r = e.getBoundingClientRect();
    if (!r.width || !r.height || getComputedStyle(e).visibility === 'hidden' || e.closest('#nav:not(.mo_)') && W < 820) continue;
    if (r.right > W + 1 && !cuon(e)) ra.push('vuot mep phai: ' + ten(e));
    if (e.matches('button, .nut, h1, h2, h3') && e.scrollWidth > e.clientWidth + 2 && getComputedStyle(e).overflowX !== 'visible') ra.push('chu bi cat: ' + ten(e));
    if (e.matches('button, .nut') && !(e.textContent.trim() || e.getAttribute('aria-label') || e.title)) ra.push('nut khong ten: ' + e.outerHTML.slice(0, 80));
    if (e.matches('button, .nut') && e.scrollWidth > r.width + 2) ra.push('noi dung tran khoi nut: ' + ten(e));
  }
  const chu = document.body.innerText;
  for (const x of ['undefined', 'NaN', '[object ', 'null ']) if (chu.includes(x)) ra.push('chu la tren trang: ' + x + ' ... ' + chu.slice(Math.max(0, chu.indexOf(x) - 40), chu.indexOf(x) + 20).replace(/\\n/g, ' '));
  for (const i of document.images) if (i.complete && !i.naturalWidth && i.getAttribute('src')) ra.push('anh hong: ' + i.getAttribute('src'));
  return ra;
}"""
ANH_ANH = re.compile(r"Failed|Cannot|Invalid|invalid|undefined|TypeError|is not a|NaN|\[object")

with sync_playwright() as p:
    b = p.chromium.launch(args=["--autoplay-policy=no-user-gesture-required"])
    for rong, cao in [(1366, 850), (360, 740)]:
        ctx = b.new_context(viewport={"width": rong, "height": cao}, accept_downloads=True, service_workers="block")
        ctx.route("**/*", mang)
        pg = ctx.new_page()
        ngu_canh = ["?"]
        pg.on("pageerror", lambda e: ghi(rong, ngu_canh[0], "LOI JS", str(e)[:160]))
        pg.on("console", lambda m: m.type == "error" and "Failed to load resource" not in m.text and ghi(rong, ngu_canh[0], "console", m.text[:160]))
        pg.on("dialog", lambda d: d.dismiss())
        pg.on("filechooser", lambda f: None)

        def soat(cho):
            for v in pg.evaluate(DO): ghi(rong, cho, v)
            t = pg.evaluate("$('#bao') && $('#bao').style.display !== 'none' ? $('#bao').textContent : ''")
            if t and ANH_ANH.search(t): ghi(rong, cho, "thong bao la: " + t[:120])

        def bam_het(goc, vung, mo_lai, cho):
            n = pg.locator(f"{vung} button:visible").count()
            for i in range(min(n, 40)):
                mo_lai()
                nut = pg.locator(f"{vung} button:visible").nth(i)
                if not nut.count() or not nut.is_enabled(): continue
                ten = (nut.inner_text() or nut.get_attribute("aria-label") or nut.get_attribute("title") or "").strip().replace("\n", " ")[:30]
                ngu_canh[0] = f"{cho} > {ten}"
                pg.evaluate("$('#bao') && ($('#bao').style.display='none')")
                try:
                    nut.click(timeout=3000)
                except Exception as e:
                    ghi(rong, ngu_canh[0], "khong bam duoc", str(e).split("\n")[0][:100]); continue
                pg.wait_for_timeout(250)
                soat(ngu_canh[0])

        pg.goto(URL + "index.html"); pg.wait_for_selector("main h1"); pg.evaluate(GIA)
        trang = pg.evaluate("Object.keys(TRANG)")
        print(rong, "trang:", trang)
        def mo(ma):
            def f():
                if not pg.url.startswith(URL + "index.html"): pg.goto(URL + "index.html"); pg.wait_for_selector("main h1"); pg.evaluate(GIA)
                pg.evaluate("$('#bang')?.open && $('#bang').close(); typeof dungPhat === 'function' && dungPhat()")
                pg.evaluate(f"location.hash='#khac'; ve(); location.hash='#{ma}'"); pg.wait_for_timeout(250)
            return f
        for ma in trang:
            ngu_canh[0] = ma
            mo(ma)()
            soat(ma)
            pg.screenshot(path=f"{ANH}/{rong}-{ma}.png", full_page=True)
            bam_het("index", "main", mo(ma), ma)
        # đầu trang, thanh bên, bảng chọn giọng
        mo(trang[0])()
        bam_het("index", "header", mo(trang[0]), "dau-trang")
        mo("tao-audio")(); pg.click("[data-mo=giong]"); soat("bang-giong")
        for tab in pg.locator("#bang [data-tab]").all():
            tab.click(); pg.wait_for_timeout(150); soat("bang-giong tab")
        pg.evaluate("$('#bang').close()")
        # mọi mẫu giao diện
        mau, khoi = pg.evaluate("[Object.keys(MAU), Object.keys(KHOI)]")
        mo(trang[0])()
        for m in mau:
            for k in khoi:
                for toi in [False, True]:
                    pg.evaluate(f"CD.mau='{m}'; CD.kieu='{k}'; CD.toi={str(toi).lower()}; apGiaoDien()")
                    for x in pg.evaluate(DO): ghi(rong, f"mau {m}/{k}/{toi}", x)
        pg.evaluate("localStorage.clear()")
        # liên kết nội bộ
        for trang_html in ["index.html", "gioi-thieu.html", "dubbing/index.html", "dubbing/gioi-thieu.html"]:
            ngu_canh[0] = trang_html
            pg.goto(URL + trang_html); pg.wait_for_timeout(800)
            if trang_html.endswith("gioi-thieu.html"):
                for v in pg.evaluate(DO.replace("$('#bao')", "null")): ghi(rong, trang_html, v)
            for h in pg.evaluate("[...document.querySelectorAll('a[href], link[href], img[src], script[src]')].map(a => a.href || a.src)"):
                if h.startswith(URL):
                    tep = h[len(URL):].split("#")[0].split("?")[0]
                    if tep and not tep.startswith("phan-mem/") and not os.path.exists(os.path.join(GOC, tep)) and not tep.endswith(".zip"): ghi(rong, trang_html, "lien ket hong: " + tep)
        # Dubbing: trống và có dữ liệu
        SRT = "1\n00:00:00,500 --> 00:00:02,000\nCâu thứ nhất.\n\n2\n00:00:03,000 --> 00:00:04,500\nCâu thứ hai khá dài để xem chữ có xuống dòng đúng trên điện thoại hay không.\n"
        open(f"{ANH}/a.srt", "w").write(SRT)
        for co in [False, True]:
            def mo_dub(k):
                def f():
                    if "dubbing/index.html" not in pg.url or (co and not pg.evaluate("D.segs.length === 2")):
                        pg.goto(URL + "dubbing/index.html"); pg.wait_for_selector("body[data-san]"); pg.evaluate(GIA)
                        if co:
                            pg.click("[data-buoc=phude]"); pg.set_input_files("#fSub", f"{ANH}/a.srt"); pg.wait_for_function("D.segs.length === 2")
                    pg.evaluate("$('#bang')?.open && $('#bang').close(); dungPhat(); dungPhatVideo()")
                    pg.click(f"[data-buoc={k}]"); pg.wait_for_timeout(200)
                return f
            if "dubbing" in pg.url: pg.goto("about:blank")
            for k in ["video", "phude", "dich", "giong", "kieu", "xuat", "them"]:
                cho = f"dub{'-co' if co else ''}:{k}"
                ngu_canh[0] = cho
                mo_dub(k)(); soat(cho)
                pg.screenshot(path=f"{ANH}/{rong}-dub-{k}-{int(co)}.png", full_page=True)
                bam_het("dub", "#viec", mo_dub(k), cho)
            if co:
                bam_het("dub", "#dsCau", mo_dub("giong"), "dub:bang-cau")
                bam_het("dub", ".dieuKhien", mo_dub("video"), "dub:dieu-khien")
        ctx.close()
    b.close()
may.shutdown()
print("SO VAN DE:", len(van_de))
