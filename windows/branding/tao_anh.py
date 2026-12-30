#!/usr/bin/env python3
"""Vẽ ảnh trang trí của bộ cài Windows. Chạy lại khi đổi logo: python3 windows/branding/tao_anh.py"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

GOC = Path(__file__).resolve().parents[2]
RA = Path(__file__).resolve().parent
LOGO = Image.open(GOC / 'assets/images/logo-vinhhung.png').convert('RGBA')
FONT = Path('/usr/share/fonts/opentype/inter')


def chu(ten, co):
    return ImageFont.truetype(str(FONT / f'Inter-{ten}.otf'), co)


def ben():
    """Ảnh dọc trang chào mừng và trang hoàn tất, vẽ ở 4x rồi thu nhỏ cho mịn."""
    k = 4
    w, h = 164 * k * 2, 314 * k * 2
    s = w / 328
    anh = Image.new('RGB', (w, h))
    ve = ImageDraw.Draw(anh)
    tren, duoi = (214, 0, 38), (78, 0, 14)
    for y in range(h):
        t = y / (h - 1)
        ve.line([(0, y), (w, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(tren, duoi)))

    lop = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    v = ImageDraw.Draw(lop)
    for i, (r, mo) in enumerate([(250, 34), (310, 24), (370, 16)]):
        v.arc([(-90 - i * 30) * s, (470 - r) * s, (-90 - i * 30 + 2 * r) * s, (470 + r) * s], 190, 350,
              fill=(255, 255, 255, mo), width=round(14 * s))
    v.polygon([(0, 560 * s), (328 * s, 455 * s), (328 * s, 490 * s), (0, 600 * s)], fill=(255, 150, 90, 38))
    anh = Image.alpha_composite(anh.convert('RGBA'), lop)

    canh = round(188 * s)
    logo = LOGO.resize((canh, canh), Image.LANCZOS)
    x, y = (w - canh) // 2, round(96 * s)
    bong = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    bong.paste((30, 0, 6, 150), (x, y + round(14 * s)), logo)
    anh = Image.alpha_composite(anh, bong.filter(ImageFilter.GaussianBlur(14 * s)))
    anh.alpha_composite(logo, (x, y))

    v = ImageDraw.Draw(anh)

    def giua(text, f, cy, mau):
        v.text((w / 2, cy * s), text, font=f, fill=mau, anchor='mm')

    giua('Viettel Khu Vực', chu('ExtraBold', round(32 * s)), 344, (255, 255, 255, 255))
    giua('Vĩnh Hưng', chu('SemiBold', round(22 * s)), 382, (255, 214, 214, 255))
    v.line([(134 * s, 410 * s), (194 * s, 410 * s)], fill=(255, 190, 120, 255), width=round(3 * s))
    for i, dong in enumerate(['Điều hành địa bàn', 'ngay trên máy tính']):
        giua(dong, chu('Regular', round(18 * s)), 440 + i * 27, (255, 232, 232, 255))
    giua('viettelkhuvuc.com', chu('Medium', round(15 * s)), 596, (255, 205, 205, 255))

    anh = anh.convert('RGB')
    for rong, cao in [(164, 314), (328, 628)]:
        anh.resize((rong, cao), Image.LANCZOS).save(RA / f'ben-{rong}.bmp')


def dau():
    """Biểu tượng góc phải phía trên các trang còn lại (nền trắng)."""
    for co in (55, 110):
        nen = Image.new('RGBA', (co, co), (255, 255, 255, 255))
        nen.alpha_composite(LOGO.resize((co, co), Image.LANCZOS))
        nen.convert('RGB').save(RA / f'dau-{co}.bmp')


if __name__ == '__main__':
    ben()
    dau()
