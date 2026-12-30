#!/usr/bin/env python3
"""Build the public guide from the versioned catalog. Requires reportlab."""
import argparse, json, html, re, hashlib
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_CENTER
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, PageBreak, KeepTogether
from reportlab.pdfgen import canvas
from functools import partial

ROOT = Path(__file__).resolve().parent
def esc(x): return html.escape(str(x), quote=True)
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--font-dir', type=Path, default=Path('/usr/share/fonts/truetype/dejavu'))
    args=ap.parse_args()
    out=args.out
    out.mkdir(parents=True,exist_ok=True)
    data=json.loads((ROOT/'catalog.json').read_text())
    assert re.fullmatch(r'\d+\.\d+\.\d+',data['version'])
    entries=data['entries']
    assert len({x['id'] for x in entries})==len(entries)
    for e in entries:
        assert e['url'].startswith('https://viettelkhuvuc.com/')
        assert re.fullmatch(r'[a-z0-9-]+',e['id'])
        assert len(e['steps'])>=2
    for name,file in [('Guide','DejaVuSans.ttf'),('GuideBold','DejaVuSans-Bold.ttf')]:
        pdfmetrics.registerFont(TTFont(name,str(args.font_dir/file)))
    red='#b9002b'; dark='#202637'; muted='#566277'
    body=ParagraphStyle('body',fontName='Guide',fontSize=10,leading=15,textColor=colors.HexColor(dark),spaceAfter=5)
    title=ParagraphStyle('title',fontName='GuideBold',fontSize=23,leading=29,textColor=colors.HexColor(red),spaceAfter=12)
    sub=ParagraphStyle('sub',fontName='GuideBold',fontSize=13,leading=19,textColor=colors.HexColor(dark),spaceBefore=8,spaceAfter=5)
    small=ParagraphStyle('small',parent=body,fontSize=8,leading=12,textColor=colors.HexColor(muted))
    p=lambda s,sty=body: Paragraph(esc(s),sty)
    story=[Spacer(1,70),p('VIETTEL KHU VỰC',title),p('Sách hướng dẫn sử dụng',title),
           p('Web · Quản trị · Ứng dụng di động · Bộ công cụ'),Spacer(1,20),
           p('Phiên bản tài liệu '+data['version']+'  |  '+data['date'],small),
           p('Tài liệu tra cứu thao tác theo từng chức năng. Một số mục phụ thuộc quyền và phiên bản đang triển khai. Hãy kiểm tra giao diện thực tế trước khi xác nhận thao tác.'),
           PageBreak(),p('Mục lục',title)]
    groups=list(dict.fromkeys(e['group'] for e in entries))
    for group in groups:
        story.append(p(group,sub))
        story.append(p(' · '.join(e['title'] for e in entries if e['group']==group),small))
    story.append(PageBreak())
    for group in groups:
        story.append(p(group,title))
        for e in (x for x in entries if x['group']==group):
            card=[p(e['title'],sub)]
            for i,s in enumerate(e['steps'],1): card.append(p(str(i)+'. '+s))
            card.append(Paragraph('<link href="'+esc(e['url'])+'" color="'+red+'">Mở chức năng trên website</link>',small))
            card.append(Spacer(1,8))
            story.append(KeepTogether(card))
        story.append(PageBreak())
    story.extend([p('Kiểm tra và xử lý sự cố',title),
        p('Android Thạch trên Windows',sub),
        p('Nếu cửa sổ máy ảo đen, kiểm tra trạng thái khởi động. Trong trình quản lý, mở menu của máy và chọn Mở tương thích nếu phiên bản hỗ trợ. Ghi lại phiên bản, cấu hình đồ họa và thời điểm lỗi.'),
        p('Ảnh chấm tủ trên điện thoại',sub),
        p('Chọn đúng tủ và kiểm tra ảnh xem trước ở chế độ dọc và ngang. Mở lại ảnh sau khi lưu. Nếu ảnh không tải, ghi nhận loại máy, phiên bản app và trạng thái kết nối. Tránh đưa dữ liệu khách hàng vào báo cáo công khai.'),
        p('In A5',sub),
        p('Chọn giấy A5 148 × 210 mm trong trình điều khiển máy in. Kiểm tra hướng giấy, lề và tỷ lệ 100%. In một trang thử và đo kích thước trước khi in hàng loạt.'),
        p('Xác minh bộ cài',sub),
        p('Đối chiếu SHA-256 với giá trị do nhà phát hành cung cấp. Kiểm tra chữ ký bằng công cụ hệ điều hành. Bản chưa ký có thể bị hệ điều hành chặn. Giữ nguyên các thiết lập bảo vệ và liên hệ quản trị viên nếu cần.'),
        p('Các bước trên là hướng dẫn kiểm tra. Kết quả nghiệm thu thiết bị thực tế cần được ghi riêng.',small)])
    def footer(canvas,doc):
        w,h=A4
        canvas.setStrokeColor(colors.HexColor(red)); canvas.line(42,h-36,w-42,h-36)
        canvas.setFont('Guide',8); canvas.setFillColor(colors.HexColor(muted))
        canvas.drawString(42,25,'Viettel Khu Vực · Hướng dẫn '+data['version'])
        canvas.drawRightString(w-42,25,str(doc.page))
    doc=SimpleDocTemplate(str(out/'huong-dan-viettel-khu-vuc.pdf'),pagesize=A4,
        rightMargin=44,leftMargin=44,topMargin=50,bottomMargin=45,
        title='Sách hướng dẫn Viettel Khu Vực',author='Viettel Khu Vực')
    doc.build(story,onFirstPage=footer,onLaterPages=footer,canvasmaker=partial(canvas.Canvas,invariant=1))
    # ReportLab includes the output path in its document identifier.
    pdf=out/'huong-dan-viettel-khu-vuc.pdf'
    raw=pdf.read_bytes()
    pattern=rb'/ID\s*\[<([0-9a-fA-F]{32})><([0-9a-fA-F]{32})>\]'
    normalized=re.sub(pattern,b'/ID [<00000000000000000000000000000000><00000000000000000000000000000000>]',raw)
    digest=hashlib.sha256(normalized).hexdigest()[:32].encode()
    pdf.write_bytes(re.sub(rb'/ID \[<0{32}><0{32}>\]', lambda _: b'/ID [<'+digest+b'><'+digest+b'>]', normalized))
    cards=[]
    for group in groups:
        cards.append('<h2>'+esc(group)+'</h2><div class="grid">')
        for e in (x for x in entries if x['group']==group):
            cards.append('<article id="'+esc(e['id'])+'"><h3>'+esc(e['title'])+'</h3><ol>'+''.join('<li>'+esc(s)+'</li>' for s in e['steps'])+'</ol><a href="'+esc(e['url'])+'">Mở chức năng</a></article>')
        cards.append('</div>')
    page='''<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Trung tâm Hướng dẫn · Viettel Khu Vực</title>
<style>body{margin:0;background:#f4f5f8;color:#202637;font:16px/1.55 system-ui,sans-serif}header{background:#a80029;color:white;padding:2rem max(5vw,1rem)}main{max-width:1180px;margin:auto;padding:1.5rem}h1,h2,h3{line-height:1.25}a{color:#a80029}header a{color:white}input{box-sizing:border-box;width:100%;padding:12px;border:1px solid #aab1c0;border-radius:8px;font:inherit}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(290px,100%),1fr));gap:12px}article{background:white;padding:18px;border:1px solid #dce0e8;border-radius:12px}article h3{margin-top:0}li{margin:.35em 0}[hidden]{display:none!important}a:focus,input:focus{outline:3px solid #e88c00}</style>
<header><p>VIETTEL KHU VỰC</p><h1>Trung tâm Hướng dẫn</h1><p>Phiên bản tài liệu VERSION</p><a href="huong-dan-viettel-khu-vuc.pdf">Tải sách hướng dẫn PDF</a> · <a href="phan-mem.html">Trung tâm phần mềm</a></header>
<main><label for="search">Tìm chức năng</label><input id="search" type="search" placeholder="Ví dụ: chấm tủ, KPI, PDF"><p id="count" role="status"></p>CARDS</main>
<script>const fold=s=>s.normalize('NFD').replace(/[\\u0300-\\u036f]/g,'').toLowerCase().replace(/đ/g,'d');const cards=[...document.querySelectorAll('article')];function filter(){let q=fold(document.querySelector('#search').value.trim()),n=0;for(const c of cards){c.hidden=!fold(c.textContent).includes(q);if(!c.hidden)n++;}document.querySelector('#count').textContent=n+' chức năng';}document.querySelector('#search').addEventListener('input',filter);filter();</script></html>'''
    (out/'index.html').write_text(page.replace('VERSION',esc(data['version'])).replace('CARDS',''.join(cards)),encoding='utf-8')
    installers=json.loads((ROOT/'installers.json').read_text())
    software=['<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Trung tâm phần mềm</title><style>body{font:16px/1.55 system-ui,sans-serif;background:#f4f5f8;color:#202637;margin:0}header{background:#a80029;color:white;padding:24px}main{max-width:900px;margin:auto;padding:20px}section{background:white;border:1px solid #dce0e8;border-radius:12px;padding:20px;margin:12px 0}a{color:#a80029}header a{color:white}li{margin:.6em 0}code{overflow-wrap:anywhere;font-size:.8em}</style><header><h1>Trung tâm phần mềm</h1><a href="./">Về Trung tâm Hướng dẫn</a></header><main>']
    software.append('<section><h2>Android Thạch</h2><p>Bản thử nghiệm. Kiểm tra SHA-256 trước khi cài. Windows và macOS có thể chưa được xác thực nhà phát hành.</p><ul>')
    for f in installers['android_thach']:
        assert re.fullmatch('[0-9a-f]{64}',f['sha256'])
        software.append('<li><a href="'+esc(f['url'])+'">'+esc(f['file'])+'</a><br><code>SHA-256 '+esc(f['sha256'])+'</code></li>')
    software.append('</ul></section><section><h2>Thạch Link Pro và Thạch Media Pro</h2><p>Các bộ dưới đây là bản beta. Chữ ký nhà phát hành chưa được xác minh.</p><ul>')
    for f in installers['pro']:
        software.append('<li><a href="'+esc(f['url'])+'">'+esc(f['name'])+'</a> · Beta 2</li>')
    software.append('</ul><h3>Nền tảng đang chờ bộ cài</h3><ul>')
    for m in installers['missing']: software.append('<li>'+esc(m)+'</li>')
    software.append('</ul><p>Không cài từ nguồn không xác định. Giữ nguyên các thiết lập bảo vệ của hệ điều hành.</p></section></main></html>')
    (out/'phan-mem.html').write_text(''.join(software),encoding='utf-8')
    (out/'version.json').write_text(json.dumps({'version':data['version'],'date':data['date'],'entries':len(entries)},ensure_ascii=False,indent=2)+'\n')
if __name__=='__main__': main()
