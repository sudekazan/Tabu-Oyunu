#!/usr/bin/env python3
"""Gömülü Fredoka dosyalarına Türk lirası işaretini (₺, U+20BA) ekler.

Fredoka'da ₺ yok; telefon onu sistem fontundan çizdiği için fiyatlarda işaret
rakamlardan ince ve farklı görünüyor. Bu betik işareti Nunito'dan alır,
Fredoka'nın büyük harf yüksekliğine ölçekler ve çizgi kalınlığı Fredoka'nınkine
en yakın Nunito ağırlığını seçer.

fredoka_turkce.py'den sonra çalıştırılır; ₺ zaten varsa dosyaya dokunmaz.

Gerekenler: fontTools (pip install fonttools)
Kaynak font: https://github.com/google/fonts/tree/main/ofl/nunito
    (Nunito[wght].ttf, SIL Open Font License 1.1)

Çalıştırma (proje kökünden):
    python3 tool/fredoka_lira.py /yol/Nunito[wght].ttf
"""

import glob
import os
import sys

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

LIRA = 0x20BA
AD = "uni20BA"
KLASOR = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "assets", "google_fonts"
)


def sinirlar(font, ad):
    pen = BoundsPen(font.getGlyphSet())
    font.getGlyphSet()[ad].draw(pen)
    return pen.bounds


def cizgi(font):
    """Dikey çizgi kalınlığı: büyük I harfinin genişliği."""
    x_min, _, x_max, _ = sinirlar(font, font.getBestCmap()[ord("I")])
    return x_max - x_min


def buyuk_harf_boyu(font):
    return sinirlar(font, font.getBestCmap()[ord("H")])[3]


def nunito_sec(kaynak, hedef_cizgi, olcek_hesapla):
    """Ölçeklenince çizgisi hedefe en yakın Nunito ağırlığını bulur."""
    en_iyi = None
    for agirlik in range(200, 1001, 25):
        font = instancer.instantiateVariableFont(TTFont(kaynak), {"wght": agirlik})
        fark = abs(cizgi(font) * olcek_hesapla(font) - hedef_cizgi)
        if en_iyi is None or fark < en_iyi[0]:
            en_iyi = (fark, agirlik, font)
    return en_iyi[1], en_iyi[2]


def lira_ekle(hedef, kaynak):
    font = TTFont(hedef)
    if LIRA in font.getBestCmap():
        print(f"{os.path.basename(hedef)}: ₺ zaten var")
        return

    boy = buyuk_harf_boyu(font)
    olcek = lambda n: boy / buyuk_harf_boyu(n)
    agirlik, nunito = nunito_sec(kaynak, cizgi(font), olcek)
    s = olcek(nunito)

    kaynak_ad = nunito.getBestCmap()[LIRA]
    tt_pen = TTGlyphPen(None)
    nunito.getGlyphSet()[kaynak_ad].draw(TransformPen(tt_pen, (s, 0, 0, s, 0, 0)))
    glyph = tt_pen.glyph()

    glyf = font["glyf"]
    glyf[AD] = glyph  # glyf, yeni harfi glif sırasına kendisi ekler.
    order = font.getGlyphOrder()
    if AD not in order:
        font.setGlyphOrder(order + [AD])
    glyph.recalcBounds(glyf)
    genislik = round(nunito["hmtx"][kaynak_ad][0] * s)
    font["hmtx"][AD] = (genislik, glyph.xMin)
    for tablo in font["cmap"].tables:
        if tablo.isUnicode():
            tablo.cmap[LIRA] = AD
    if "GDEF" in font and font["GDEF"].table.GlyphClassDef:
        font["GDEF"].table.GlyphClassDef.classDefs[AD] = 1

    font.save(hedef)
    print(f"{os.path.basename(hedef)}: ₺ eklendi (Nunito {agirlik}, ölçek {s:.2f})")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    for hedef in sorted(glob.glob(os.path.join(KLASOR, "Fredoka-*.ttf"))):
        lira_ekle(hedef, sys.argv[1])


if __name__ == "__main__":
    main()
