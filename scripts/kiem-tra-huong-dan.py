from pathlib import Path
import hashlib,json,re,sys
root=Path(__file__).resolve().parent.parent
spec=json.loads((root/'docs/huong-dan-kiem-tra.json').read_text())
hashes=json.loads((root/'docs/huong-dan-sha256.json').read_text())
errors=[]
for name,expected in hashes.items():
 p=root/name
 if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=expected: errors.append('Tệp sai hoặc thiếu: '+name)
for name,pattern in spec['checks']:
 if not (root/name).is_file() or not re.search(pattern,(root/name).read_text(),re.M): errors.append('Phiên bản thay đổi; cần rà lại sách: '+name)
d=root/spec['root']; ms=json.loads((d/'manifest.json').read_text())['documents']
if set(spec['docs'])!={m['slug'] for m in ms}:errors.append('Thiếu tài liệu')
for m in ms:
 for k,h in [('pdf','sha256'),('html','html_sha256')]:
  p=d/m[k]
  if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=m[h]:errors.append('Sai hash '+m[k])
 if (d/m['pdf']).is_file() and not (d/m['pdf']).read_bytes().startswith(b'%PDF-'):errors.append('PDF không hợp lệ '+m['slug'])
if errors:print('\n'.join(errors));sys.exit(1)
print('Đạt: phiên bản, danh mục và '+str(len(hashes))+' mã SHA-256')
