#!/usr/bin/env python3
"""Thử Thạch Key trên máy ảo Android: bấm đúng vị trí phím trên màn hình rồi đọc lại chữ trong ô nhập."""
import os, re, subprocess, sys, time
import xml.etree.ElementTree as ET
API = sys.argv[1]; RA = f'thu/ra/{API}'; os.makedirs(RA, exist_ok=True)
PKG = 'vn.thach.thachkey'; KQ = []

def adb(*a, out=True):
    r = subprocess.run(['adb', *a], capture_output=True, timeout=120)
    return r.stdout.decode('utf-8', 'replace') if out else r.stdout

def sh(c): return adb('shell', c)
def ghi(s): print(s, flush=True); KQ.append(s)
def anh(ten):
    open(f'{RA}/{ten}.png', 'wb').write(adb('exec-out', 'screencap', '-p', out=False))

def phim_hien():
    """Toạ độ các phím lần vẽ mới nhất."""
    d = {}
    for ln in adb('logcat', '-d', '-s', 'ThachKeyVT:D').splitlines():
        m = re.search(r'ThachKeyVT: (.+) (\d+) (\d+)$', ln)
        if m: d[m[1]] = (int(m[2]), int(m[3]))
    return d

VT = {}
def bam(ten, cho=0.12):
    global VT
    if ten not in VT: VT.update(phim_hien())
    x, y = VT[ten]
    sh(f'input tap {x} {y}'); time.sleep(cho)

def go(s):
    for c in s:
        bam('CACH' if c == ' ' else c)

def cay():
    for _ in range(4):
        sh('uiautomator dump /sdcard/u.xml >/dev/null')
        t = adb('exec-out', 'cat', '/sdcard/u.xml')
        if t.startswith('<?xml'): return ET.fromstring(t)
        time.sleep(1.5)
    raise RuntimeError('không đọc được màn hình')

def o_thu():
    for n in cay().iter('node'):
        if n.get('content-desc') == 'thu-go': return n
    return None

def chu():
    time.sleep(0.6)
    n = o_thu(); t = n.get('text') or ''
    return '' if t.startswith('Ví dụ') else t

def mo():
    """Mở lại màn hình cài đặt với ô thử trống và bàn phím đang hiện."""
    global VT
    sh(f'am force-stop {PKG}'); time.sleep(1); adb('logcat', '-c'); VT = {}
    sh(f'am start -W -n {PKG}/.CaiDat'); time.sleep(3)
    sh(f'ime set {PKG}/.ThachKeyService')
    b = None
    for _ in range(8):
        n = o_thu()
        if n is not None:
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
            sh(f'input tap {(x1 + x2) // 2} {(y1 + y2) // 2}'); time.sleep(2.5)
            VT = phim_hien()
            if 'CACH' in VT:
                if not os.path.exists(f'{RA}/0-ban-phim.png'):
                    anh('0-ban-phim'); ghi('Lề dưới, cao bàn phím: ' + str(VT.get('LE_DUOI')))
                return
        time.sleep(1.5)
    anh('khong-hien-ban-phim'); raise RuntimeError('bàn phím không hiện')

def kt(ten, mong, viec):
    try:
        mo(); viec(); co = chu()
        ghi(f'{"OK  " if co == mong else "HONG"} {ten}: {co!r}' + ('' if co == mong else f' (mong {mong!r})'))
    except Exception as e:
        ghi(f'HONG {ten}: lỗi {type(e).__name__} {e}')

sh('settings put secure show_ime_with_hard_keyboard 1')
ghi(adb('install', '-r', 'thu/ThachKey.apk').strip().splitlines()[-1])
sh(f'ime enable {PKG}/.ThachKeyService'); sh(f'ime set {PKG}/.ThachKeyService'); sh('setprop log.tag.ThachKeyVT DEBUG')
ghi('Bàn phím đang dùng: ' + sh('settings get secure default_input_method').strip())

def cau():
    go('vieetj nam ddaatj giair'); bam('.'); go(' '); time.sleep(0.5); anh('1-go-telex')
kt('Telex và tự viết hoa', 'Việt nam đật giải. ', cau)
kt('Enter xuống dòng', 'Xin chào\n', lambda: (go('xin chaof'), bam('ENTER')))
kt('Xoá khi đang gõ', 'Toá', lambda: (go('toans'), bam('XOA')))
kt('Xoá sau dấu cách', 'A', lambda: (go('a '), bam('XOA')))
kt('Từ tiếng Anh giữ nguyên', 'Window text ', lambda: go('window text '))
kt('Hai dấu cách thành chấm', 'Xin. ', lambda: go('xin  '))
kt('Trả phím', 'As', lambda: (go('as'), bam('TRA_PHIM')))
kt('Đổi sang English', 'Vieetj ', lambda: (bam('VIET', 1), go('vieetj ')))
def ve_viet():
    bam('VIET', 1); go('vieetj ')
kt('Đổi lại tiếng Việt', 'Việt ', ve_viet)
def so():
    bam('SO', 1.5); VT.update(phim_hien()); go('2027'); anh('3-trang-so'); bam('CHU', 1.5)
kt('Trang số', '2027', so)
def vni():
    bam('KIEU', 1.5); go('vie'); bam('SO', 1.5); VT.update(phim_hien()); go('65'); bam('CHU', 1.5); VT.update(phim_hien()); go('t ')
kt('Đổi kiểu gõ VNI', 'Việt ', vni)
try:
    mo(); bam('KIEU', 1.2); bam('KIEU', 1.2)       # VNI -> VIQR -> Telex
    go('nguwowif vieetj'); anh('2-dang-go'); bam('MAT', 1.5); VT.update(phim_hien()); bam('😀'); anh('4-bieu-cam')
    t = chu(); ghi(f'{"OK  " if t == "Người việt😀" else "HONG"} Biểu cảm chốt chữ đang gõ: {t!r}')
    sh('cmd uimode night yes'); time.sleep(3); mo(); go('xin chaof '); anh('5-nen-toi'); sh('cmd uimode night no'); time.sleep(2)
    sh(f'am force-stop {PKG}'); time.sleep(1); sh(f'am start -W -n {PKG}/.CaiDat'); time.sleep(3); anh('6-cai-dat')
    sh('input swipe 500 1700 500 300 400'); time.sleep(1.5); anh('7-cai-dat-duoi')
except Exception as e:
    ghi(f'HONG phần chụp ảnh: {type(e).__name__} {e}')
log = adb('logcat', '-d')
loi = [l for l in log.splitlines() if re.search(r'FATAL EXCEPTION|UnsatisfiedLinkError|ANR in ' + PKG + r'|AndroidRuntime.*' + PKG, l)]
crash = adb('logcat', '-b', 'crash', '-d')
ghi(f'Dòng lỗi nghiêm trọng của app: {len(loi)}; bộ đệm crash có Thạch Key: {PKG in crash}')
open(f'{RA}/loi.txt', 'w').write('\n'.join(loi) + '\n' + crash[-4000:])
ghi(f'TỔNG: {sum(l.startswith("OK") for l in KQ)} đạt, {sum(l.startswith("HONG") for l in KQ)} hỏng')
open(f'{RA}/ketqua.txt', 'w').write('\n'.join(KQ) + '\n')
