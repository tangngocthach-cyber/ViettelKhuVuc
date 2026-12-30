from pathlib import Path
import html,json,re,hashlib,subprocess,sys,zipfile
from reportlab.pdfgen import canvas
from reportlab.lib.pagesizes import A4
from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics as fm
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.utils import simpleSplit
src=Path(__file__).resolve().parent
out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
version=re.search(r'^version: (\d+\.\d+\.\d+\+\d+)$',Path('pubspec.yaml').read_text(),re.M)[1]
books=json.loads((src/'books.json').read_text().replace('@VERSION@',version))
assert list(books)==['viettel-khu-vuc','android-thach','thachlink-pro','thachmedia-pro','studio-chinh-anh','studio-chuyen-doi']
for key,suf in [('r',''),('b','-Bold')]:
 fm.registerFont(TTFont(key,'/usr/share/fonts/truetype/dejavu/DejaVuSans'+suf+'.ttf'))
ink='#112743';red='#B60D37';gray='#445D74';teal='#00685D';white='#FFFFFF'
W,H=A4
def box(x,y,w,h,color,r=0):
 c.setFillColor(HexColor(color));c.roundRect(x,H-y-h,w,h,r,fill=1,stroke=0)
def t(x,y,v,size=11,color=ink,font='r',width=482,lh=None):
 c.setFillColor(HexColor(color));c.setFont(font,size)
 for a in simpleSplit(str(v),font,size,width):
  assert fm.stringWidth(a,font,size)<=width+.5,(slug,a)
  c.drawString(x,H-y,a);y+=lh or size*1.48
 return y
def footer(i):
 box(46,782,502,1,'#D6DFE8')
 t(46,804,'VIETTEL KHU VỰC     /     '+ver,9,gray,'b')
 t(490,804,f'{i:02d}   /   {len(chaps)+1:02d}',9,gray,'b',57)
 c.showPage()
manifest={'app':version,'books':{}}
for num,(slug,(title,ver,sub,chaps)) in enumerate(books.items(),1):
 f=out/(slug+'.pdf')
 c=canvas.Canvas(str(f),pagesize=A4,pageCompression=1,invariant=1)
 c.setTitle(title+' • '+ver);c.setAuthor('Viettel Khu Vực')
 c.bookmarkPage('toc');c.addOutlineEntry('Mục lục','toc')
 box(0,0,W,302,ink);box(0,0,W,7,red)
 t(46,55,'VIETTEL KHU VỰC     /     SỔ TAY SỬ DỤNG',11,'#C1DCEB','b')
 box(466,34,80,30,red,8);t(484,54,f'TẬP  {num:02d}',10,white,'b',58)
 y=t(46,128,title,29,white,'b',504,40)
 y=t(46,y+2,sub,14,'#D3E8F2','r',503)
 assert y<255
 t(46,270,'Phiên bản   '+ver,11,white,'b')
 t(46,349,'Mục lục',21,ink,'b');t(337,347,'Chọn tên bài để mở trang',10,gray,'r',210)
 for i,(name,*_) in enumerate(chaps):
  y=385+i*44
  box(46,y-22,502,38,'#F0F4F8',6);t(59,y+2,f'{i+1:02d}',11,red,'b')
  assert t(99,y+2,name,11,ink,'b',397)<y+23
  t(513,y+2,f'{i+2:02d}',11,gray,'b',35)
  c.linkRect('',str(i),(46,H-y-16,548,H-y+22),relative=0,thickness=0)
 c.linkURL('https://viettelkhuvuc.com/huong-dan/',(46,H-762,438,H-722),relative=0)
 t(46,744,'Các sổ tay khác    →    viettelkhuvuc.com/huong-dan/',11,teal,'b')
 footer(1)
 for i,(name,goal,steps,tip,exercise) in enumerate(chaps):
  c.bookmarkPage(str(i));c.addOutlineEntry(name,str(i))
  box(46,44,8,17,red);t(65,57,f'BÀI {i+1:02d}   /   '+title,10,red,'b',405)
  t(478,57,'‹ Mục lục',10,teal,'b',72);c.linkRect('','toc',(460,H-78,553,H-31),relative=0,thickness=0)
  y=t(46,117,name,23,ink,'b',505,32)
  y=t(46,y,goal,13,gray,'r',495,19)+25
  for j,v in enumerate(steps):
   box(46,y-15,26,26,ink,8);t(55,y+2,j+1,11,white,'b',18)
   y=t(86,y+1,v,11.4,ink,'r',456,17)+18
  assert y<572,(slug,i,y)
  for cap,body,bg,fg,top in [('LƯU Ý',tip,'#FFF0F3',red,580),('THỰC HÀNH',exercise,'#E6F6F2',teal,676)]:
   box(46,top,502,88,bg,9);t(61,top+21,cap,9,fg,'b')
   assert t(61,top+41,body,10.4,ink,'r',470,14)<top+86,(slug,i,body)
  footer(i+2)
 c.save()
 from pypdf import PdfReader
 rendered=''.join(page.extract_text()+'\f' for page in PdfReader(str(f)).pages)
 assert rendered.count('\f')==len(chaps)+1
 assert all(' '.join(ch[0].split()) in ' '.join(rendered.split()) for ch in chaps)
 manifest['books'][slug]={'version':ver,'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'pages':len(chaps)+1}
 print(slug,ver,len(chaps)+1,f.stat().st_size)
(out/'so-tay.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
