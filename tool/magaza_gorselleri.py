#!/usr/bin/env python3
"""App Store görsellerini üretir: iPhone ekran görüntüleri (1290x2796),
"header" (3840x1646) ve "search result" (3840x2560) afişleri.

Uygulamanın kil (clay) dili: kalın koyu mor kenarlık, düz ofset gölge,
mor/turuncu marka renkleri, Fredoka/Nunito fontları (assets/google_fonts).

Girdi: store_listing/tr/ham/*.png (telefondan alınmış ham ekran görüntüleri)
Çıktı: store_listing/tr/screenshots/iphone_6.9/ ve store_listing/tr/banners/

Gerekenler: Pillow (pip install pillow)
Çalıştırma (proje kökünden):
    python3 tool/magaza_gorselleri.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT_DIR = ROOT / "assets" / "google_fonts"
LOGO = ROOT / "assets" / "logo.png"
HAM = ROOT / "store_listing" / "tr" / "ham"
OUT_SHOTS = ROOT / "store_listing" / "tr" / "screenshots" / "iphone_6.9"
OUT_BANNERS = ROOT / "store_listing" / "tr" / "banners"

PRIMARY = (106, 27, 154)       # 0xFF6A1B9A
PRIMARY_DARK = (74, 17, 114)   # 0xFF4A1172
PRIMARY_SOFT = (237, 225, 247)
SECONDARY = (255, 112, 67)     # 0xFFFF7043
CREAM_TOP = (255, 255, 255)
CREAM_BOTTOM = (255, 243, 236)  # 0xFFFFF3EC
GRAY = (98, 84, 112)
RED = (229, 92, 80)

# (dosya, 1. satır, 2. satır (turuncu), alt yazı)
SHOTS = [
    ("oyun", "Yasaklıları söyleme,", "takımın bilsin!",
     "Süre bitmeden kelimeyi anlat."),
    ("kategoriler", "Her ekibe göre", "kategoriler",
     "Markalar, bilim, tarih, spor\nve daha fazlası."),
    ("tur_sonu", "Her tur sonunda", "skoru gör",
     "Doğru bilinen ve pas geçilen\nkelimeler bir bakışta."),
    ("oyun_sonu", "Bitiş puanına", "ilk ulaşan kazanır",
     "Süreyi, pas hakkını ve bitiş\npuanını siz belirleyin."),
    ("premium", "Premium ile", "sınırsız pas",
     "3.400'ü aşkın kelime, reklamsız oyun.\nTek seferlik satın alma."),
]


def fredoka(size, weight="Bold"):
    return ImageFont.truetype(str(FONT_DIR / f"Fredoka-{weight}.ttf"), size)


def nunito(size, weight="Bold"):
    return ImageFont.truetype(str(FONT_DIR / f"Nunito-{weight}.ttf"), size)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def gradient(w, h, top, bottom, diagonal=False):
    if diagonal:
        # sol üstten sağ alta çapraz geçiş (uygulama ikonundaki gibi)
        small = Image.new("RGB", (64, 64))
        px = small.load()
        for y in range(64):
            for x in range(64):
                px[x, y] = lerp(top, bottom, (x + y) / 126)
        return small.resize((w, h), Image.BICUBIC)
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / (h - 1)))
    return img


def glow(img, cx, cy, r, color, alpha):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=alpha)
    m = m.filter(ImageFilter.GaussianBlur(r * 0.5))
    return Image.composite(Image.new(img.mode, img.size, color), img, m)


def clay_box(d, box, radius, fill, border, bw, shadow, off):
    """Kil kutusu: önce düz ofset gölge, sonra kalın kenarlıklı yüz."""
    x0, y0, x1, y1 = box
    d.rounded_rectangle([x0 + off, y0 + off, x1 + off, y1 + off],
                        radius=radius, fill=shadow)
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=border, width=bw)


def tabu_card(w, word, banned):
    """Dekor için küçük bir Tabu kartı (RGBA, gölgesi dahil)."""
    h = round(w * 1.4)
    bw = max(4, round(w * 0.035))
    off = round(w * 0.05)
    pad = round(w * 0.2)
    img = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x0, y0 = pad, pad
    clay_box(d, [x0, y0, x0 + w, y0 + h], round(w * 0.1), (255, 255, 255, 255),
             PRIMARY_DARK + (255,), bw, PRIMARY_DARK + (255,), off)
    # üst şerit
    band_h = round(h * 0.24)
    d.rounded_rectangle([x0 + bw, y0 + bw, x0 + w - bw, y0 + band_h],
                        radius=round(w * 0.08), fill=PRIMARY + (255,))
    d.rectangle([x0 + bw, y0 + band_h - round(w * 0.08), x0 + w - bw, y0 + band_h],
                fill=PRIMARY + (255,))
    fs = round(w * 0.17)
    f = fredoka(fs)
    while d.textlength(word, font=f) > w * 0.84 and fs > 10:
        fs -= 2
        f = fredoka(fs)
    d.text((x0 + w / 2, y0 + bw + (band_h - bw) / 2), word, font=f,
           fill=(255, 255, 255, 255), anchor="mm")
    # yasaklı kelimeler: kırmızı yuvarlak şeritler
    top = y0 + band_h + round(h * 0.06)
    row = (h - band_h - round(h * 0.1)) / len(banned)
    fb = nunito(round(w * 0.095), "ExtraBold")
    for i, b in enumerate(banned):
        yy = top + i * row
        d.rounded_rectangle([x0 + w * 0.1, yy, x0 + w * 0.9, yy + row * 0.78],
                            radius=row * 0.39, fill=RED + (255,))
        d.text((x0 + w / 2, yy + row * 0.39), b, font=fb,
               fill=(255, 255, 255, 255), anchor="mm")
    return img


def place(canvas, card, cx, cy, angle):
    r = card.rotate(angle, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(r, (round(cx - r.width / 2), round(cy - r.height / 2)))


def headline(canvas, cx, y, line1, line2, size, gap, color1=PRIMARY):
    """İki satır başlık; ikinci satır turuncu ve altında hafif vurgu."""
    d = ImageDraw.Draw(canvas)
    f = fredoka(size)
    d.text((cx, y), line1, font=f, fill=color1, anchor="mt")
    y2 = y + gap
    l, t, r, b = d.textbbox((cx, y2), line2, font=f, anchor="mt")
    hl = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(hl).rounded_rectangle(
        [l - size * 0.06, b - size * 0.26, r + size * 0.06, b + size * 0.04],
        radius=size * 0.1, fill=SECONDARY + (60,))
    canvas.alpha_composite(hl)
    d.text((cx, y2), line2, font=f, fill=SECONDARY, anchor="mt")


def pill(canvas, cx, cy, text, size, fill, fg, border=None, shadow=None):
    d = ImageDraw.Draw(canvas)
    f = nunito(size, "ExtraBold")
    tw = d.textlength(text, font=f)
    h = round(size * 2.1)
    w = tw + round(size * 2.4)
    box = [cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2]
    bw = round(size * 0.09)
    if shadow:
        clay_box(d, box, h / 2, fill, border, bw, shadow, round(size * 0.14))
    else:
        d.rounded_rectangle(box, radius=h / 2, fill=fill, outline=border,
                            width=bw if border else 0)
    d.text((cx, cy), text, font=f, fill=fg, anchor="mm")


def phone(screen_path, screen_w):
    """Ham ekran görüntüsünü kil tarzı telefon çerçevesine koyar (RGBA)."""
    shot = Image.open(screen_path).convert("RGB")
    sh = round(screen_w * shot.height / shot.width)
    shot = shot.resize((screen_w, sh), Image.LANCZOS)
    bezel = round(screen_w * 0.035)
    border = round(screen_w * 0.012)
    off = round(screen_w * 0.025)
    pw, ph = screen_w + bezel * 2, sh + bezel * 2
    r_out = round(screen_w * 0.14)
    r_in = r_out - bezel
    img = Image.new("RGBA", (pw + off + 2, ph + off + 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    clay_box(d, [0, 0, pw, ph], r_out, (34, 18, 48, 255), PRIMARY_DARK + (255,),
             border, PRIMARY_DARK + (255,), off)
    m = Image.new("L", shot.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, screen_w - 1, sh - 1], radius=r_in, fill=255)
    img.paste(shot, (bezel, bezel), m)
    return img


def make_screenshot(i, name, l1, l2, sub):
    W, H = 1290, 2796
    c = gradient(W, H, CREAM_TOP, CREAM_BOTTOM)
    c = glow(c, W * 0.9, H * 0.08, 520, PRIMARY_SOFT, 170)
    c = glow(c, W * 0.05, H * 0.55, 480, (255, 226, 212), 140).convert("RGBA")
    cx = W // 2
    headline(c, cx, 150, l1, l2, 118, 140)
    d = ImageDraw.Draw(c)
    d.multiline_text((cx, 470), sub, font=nunito(50, "SemiBold"), fill=GRAY,
                     anchor="ma", align="center", spacing=14)
    p = phone(HAM / f"{name}.png", 940)
    c.alpha_composite(p, (round(cx - (p.width - 30) / 2), 680))
    OUT_SHOTS.mkdir(parents=True, exist_ok=True)
    c.convert("RGB").save(OUT_SHOTS / f"{i}_{name}.png", optimize=True)


def logo(size):
    return Image.open(LOGO).convert("RGBA").resize((size, size), Image.LANCZOS)


def spaced(d, cx, cy, text, f, spacing, fill):
    widths = [d.textlength(ch, font=f) for ch in text]
    total = sum(widths) + spacing * (len(text) - 1)
    x = cx - total / 2
    for ch, wch in zip(text, widths):
        d.text((x, cy), ch, font=f, fill=fill, anchor="lm")
        x += wch + spacing


CARDS = [
    ("Kamera", ["Fotoğraf", "Video", "Lens"]),
    ("Deniz", ["Su", "Mavi", "Dalga"]),
    ("Futbol", ["Top", "Gol", "Maç"]),
    ("Pizza", ["Peynir", "Hamur", "İtalya"]),
    ("Gitar", ["Müzik", "Tel", "Çalmak"]),
    ("Uçak", ["Pilot", "Kanat", "Uçmak"]),
]


def make_header():
    W, H = 3840, 1646
    c = gradient(W, H, CREAM_TOP, CREAM_BOTTOM)
    c = glow(c, W * 0.82, H * 0.1, 900, PRIMARY_SOFT, 190)
    c = glow(c, W * 0.15, H * 0.9, 800, (255, 226, 212), 150).convert("RGBA")
    # kartlar kenarlarda; orta alan kırpmaya dayanıklı kalsın
    spots = [(300, 430, 470, -14), (240, 560, 1000, 10), (210, 250, 1360, 16),
             (300, 3420, 470, 12), (240, 3280, 1000, -10), (210, 3600, 1360, -16)]
    for (w, x, y, a), (word, banned) in zip(spots, CARDS):
        place(c, tabu_card(w, word, banned), x, y, a)
    cx = W // 2
    d = ImageDraw.Draw(c)
    lg = logo(250)
    c.alpha_composite(lg, (round(cx - 520), 205))
    spaced(d, cx + 140, 330, "KELİMEBAZ", fredoka(110), 14, PRIMARY)
    headline(c, cx, 540, "Yasaklıları söyleme,", "takımın bilsin!", 220, 260)
    d.text((cx, 1150), "Arkadaşlarla ve ailecek oynanan kelime anlatma oyunu.",
           font=nunito(80, "SemiBold"), fill=GRAY, anchor="mm")
    pill(c, cx, 1360, "2–8 oyuncu  ·  3.400+ kelime", 66, (255, 255, 255),
         PRIMARY, border=PRIMARY_DARK, shadow=PRIMARY_DARK)
    OUT_BANNERS.mkdir(parents=True, exist_ok=True)
    c.convert("RGB").save(OUT_BANNERS / "kelimebaz_header_TR_3840x1646.png", optimize=True)


def make_search():
    W, H = 3840, 2560
    c = gradient(W, H, (122, 34, 168), (255, 128, 80), diagonal=True)
    c = glow(c, W * 0.5, H * 0.4, 1000, (150, 60, 170), 120).convert("RGBA")
    spots = [(320, 640, 600, -14), (270, 1060, 1880, 10), (230, 400, 1700, 16),
             (320, 3220, 620, 12), (270, 2800, 1900, -10), (230, 3460, 1640, -16)]
    for (w, x, y, a), (word, banned) in zip(spots, CARDS):
        place(c, tabu_card(w, word, banned), x, y, a)
    cx = W // 2
    lg = logo(640)
    # logonun arkasına hafif koyu gölge, zeminde kaybolmasın
    sh = Image.new("RGBA", c.size, (0, 0, 0, 0))
    sh.paste((40, 10, 60, 255), (cx - 320, 420 + 30), lg.split()[3].point(lambda v: v * 90 // 255))
    c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(40)))
    c.alpha_composite(lg, (cx - 320, 420))
    d = ImageDraw.Draw(c)
    d.text((cx, 1370), "Kelimebaz", font=fredoka(300), fill=(255, 255, 255), anchor="mm")
    d.text((cx, 1640), "Yasaklıları söyleme, takımın bilsin!", font=nunito(120, "Bold"),
           fill=(255, 238, 230), anchor="mm")
    pill(c, cx, 1900, "2–8 oyuncu  ·  3.400+ kelime", 80, (255, 255, 255),
         PRIMARY, border=PRIMARY_DARK, shadow=PRIMARY_DARK)
    OUT_BANNERS.mkdir(parents=True, exist_ok=True)
    c.convert("RGB").save(OUT_BANNERS / "kelimebaz_search_TR_3840x2560.png", optimize=True)


def main():
    for i, (name, l1, l2, sub) in enumerate(SHOTS, start=1):
        make_screenshot(i, name, l1, l2, sub)
    make_header()
    make_search()
    print("tamam:", OUT_SHOTS, OUT_BANNERS)


if __name__ == "__main__":
    main()
