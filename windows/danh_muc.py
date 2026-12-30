#!/usr/bin/env python3
"""Tạo danh-muc.json của Viettel Khu Vực cho Trung tâm phần mềm trên web.
Dùng: python3 danh_muc.py <phiên bản> <mã> <bộ cài Windows> [tệp APK]"""
import hashlib, json, sys, time
from pathlib import Path

GOC = 'https://github.com/tangngocthach-cyber/ViettelKhuVuc/releases/download'


def tep(p, he, chip, loai, the):
    p = Path(p)
    du_lieu = p.read_bytes()
    return {'os': he, 'arch': chip, 'kind': loai, 'name': p.name, 'url': f'{GOC}/{the}/{p.name}',
            'size': len(du_lieu), 'sha256': hashlib.sha256(du_lieu).hexdigest()}


def tao(ban, ma, windows, apk=None, ghi_chu=(), luc=None):
    tep_tai = [tep(windows, 'windows', 'amd64', 'setup', f'windows-v{ban}-build{ma}')]
    if apk:
        tep_tai.append(tep(apk, 'android', 'universal', 'apk', f'v{ban}-build{ma}'))
    ngay = time.strftime('%d/%m/%Y', time.gmtime((luc or time.time()) + 7 * 3600))
    return {'app': 'viettelkhuvuc', 'releases': [
        {'version': ban, 'channel': 'on-dinh', 'date': ngay, 'notes': list(ghi_chu), 'files': tep_tai}]}


if __name__ == '__main__':
    ghi_chu = [d.strip() for d in Path('ghi-chu-phien-ban.txt').read_text(encoding='utf-8').splitlines() if d.strip()]
    apk = sys.argv[4] if len(sys.argv) > 4 else None
    print(json.dumps(tao(sys.argv[1], sys.argv[2], sys.argv[3], apk, ghi_chu), ensure_ascii=False, indent=1))
