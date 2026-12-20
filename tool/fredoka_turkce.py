#!/usr/bin/env python3
"""Fredoka fontuna eksik Türkçe harfleri (ş Ş ğ Ğ İ) ekler.

Google Fonts'taki Fredoka bu beş harfi içermiyor; Flutter da onları sistem
fontundan çizdiği için harf yana kayıyor. Bu betik değişken fonttan her
kalınlık için sabit bir dosya üretir ve eksik harfleri fontun kendi
parçalarıyla (çengel U+0327, breve U+0306, nokta U+0307) oluşturur.
Kerning sınıfları s, S, g, G ve I'dan kopyalanır.

Gerekenler: fontTools (pip install fonttools)
Kaynak font: https://github.com/google/fonts/tree/main/ofl/fredoka
    (Fredoka[wdth,wght].ttf, SIL Open Font License 1.1)

Çalıştırma (proje kökünden):
    python3 tool/fredoka_turkce.py /yol/Fredoka[wdth,wght].ttf

Çıktı: assets/google_fonts/Fredoka-{Light,Regular,Medium,SemiBold,Bold}.ttf
google_fonts paketi bu adlardaki dosyaları bulunca internetten indirmez.

Sonra ₺ işareti için tool/fredoka_lira.py çalıştırılır.
"""

import os
import sys

from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphComponent
from fontTools.varLib import instancer

KALINLIKLAR = {
    300: "Light",
    400: "Regular",
    500: "Medium",
    600: "SemiBold",
    700: "Bold",
}

CIKTI_KLASORU = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "assets", "google_fonts"
)


def sinirlar(font, ad):
    pen = BoundsPen(font.getGlyphSet())
    font.getGlyphSet()[ad].draw(pen)
    return pen.bounds


def orta(font, ad):
    x_min, _, x_max, _ = sinirlar(font, ad)
    return (x_min + x_max) / 2


def bilesen_konumu(font, bilesik, isaret):
    """Var olan bir bileşik harfteki (ör. ccedilla) işaretin konumu."""
    for c in font["glyf"][bilesik].components:
        if c.glyphName == isaret:
            return c.x, c.y
    raise ValueError(f"{bilesik} içinde {isaret} yok")


def isaret_kaymasi(font, bilesik, taban, isaret):
    """İşaretin, tabanın ortasına göre ne kadar sağa konduğu (ör. ç'de)."""
    x, y = bilesen_konumu(font, bilesik, isaret)
    return x - (orta(font, taban) - orta(font, isaret)), y


def harf_ekle(font, ad, kod, taban, isaret, x, y):
    glyf = font["glyf"]
    glyph = Glyph()
    glyph.numberOfContours = -1
    glyph.components = []
    for g_ad, gx, gy in ((taban, 0, 0), (isaret, round(x), round(y))):
        c = GlyphComponent()
        c.glyphName, c.x, c.y, c.flags = g_ad, gx, gy, 0
        glyph.components.append(c)
    glyph.components[0].flags = 0x0200  # USE_MY_METRICS: tabanın genişliği
    glyf[ad] = glyph
    order = font.getGlyphOrder()
    if ad not in order:
        font.setGlyphOrder(order + [ad])
    glyph.recalcBounds(glyf)
    font["hmtx"][ad] = (font["hmtx"][taban][0], glyph.xMin)
    for tablo in font["cmap"].tables:
        if tablo.isUnicode():
            tablo.cmap[kod] = ad
    if "GDEF" in font and font["GDEF"].table.GlyphClassDef:
        sinif = font["GDEF"].table.GlyphClassDef.classDefs
        sinif[ad] = sinif.get(taban, 1)


def kerning_kopyala(font, yeni, taban):
    """GPOS çift ayarlarında yeni harfi tabanla aynı sınıfa koy."""
    if "GPOS" not in font:
        return
    for lookup in font["GPOS"].table.LookupList.Lookup:
        for st in lookup.SubTable:
            if lookup.LookupType == 9:
                st = st.ExtSubTable
            if getattr(st, "LookupType", lookup.LookupType) != 2:
                continue
            if st.Format == 2:
                if taban in st.Coverage.glyphs and yeni not in st.Coverage.glyphs:
                    st.Coverage.glyphs.append(yeni)
                for cd in (st.ClassDef1, st.ClassDef2):
                    if cd and taban in cd.classDefs:
                        cd.classDefs[yeni] = cd.classDefs[taban]
            elif st.Format == 1:
                glyphs = st.Coverage.glyphs
                if taban in glyphs and yeni not in glyphs:
                    glyphs.append(yeni)
                    st.PairSet.append(st.PairSet[glyphs.index(taban)])
                    st.PairSetCount = len(st.PairSet)
                for ps in st.PairSet:
                    for pvr in list(ps.PairValueRecord):
                        if pvr.SecondGlyph == taban:
                            kopya = type(pvr)()
                            kopya.__dict__.update(pvr.__dict__)
                            kopya.SecondGlyph = yeni
                            ps.PairValueRecord.append(kopya)
                    ps.PairValueCount = len(ps.PairValueRecord)


def turkce_ekle(font):
    # ş Ş: çengel, ç/Ç'deki gibi tabanın ortasına göre aynı kaymayla.
    dx, y = isaret_kaymasi(font, "ccedilla", "c", "uni0327")
    harf_ekle(font, "scedilla", 0x015F, "s", "uni0327",
              orta(font, "s") - orta(font, "uni0327") + dx, y)
    dx, y = isaret_kaymasi(font, "Ccedilla", "C", "uni0327")
    harf_ekle(font, "Scedilla", 0x015E, "S", "uni0327",
              orta(font, "S") - orta(font, "uni0327") + dx, y)

    # ğ Ğ: breve ortalı; yükseklik š/Š'deki caron ile aynı.
    _, y_kucuk = bilesen_konumu(font, "scaron", "uni030C")
    _, y_buyuk = bilesen_konumu(font, "Scaron", "uni030C")
    harf_ekle(font, "gbreve", 0x011F, "g", "uni0306",
              orta(font, "g") - orta(font, "uni0306"), y_kucuk)
    harf_ekle(font, "Gbreve", 0x011E, "G", "uni0306",
              orta(font, "G") - orta(font, "uni0306"), y_buyuk)

    # İ: nokta, büyük harf yüksekliğine caron kadar yükseltilir.
    harf_ekle(font, "Idotaccent", 0x0130, "I", "uni0307",
              orta(font, "I") - orta(font, "uni0307"), y_buyuk - y_kucuk)

    for yeni, taban in (("scedilla", "s"), ("Scedilla", "S"),
                        ("gbreve", "g"), ("Gbreve", "G"), ("Idotaccent", "I")):
        kerning_kopyala(font, yeni, taban)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    os.makedirs(CIKTI_KLASORU, exist_ok=True)
    for agirlik, ad in KALINLIKLAR.items():
        font = instancer.instantiateVariableFont(
            TTFont(sys.argv[1]), {"wght": agirlik, "wdth": 100}
        )
        turkce_ekle(font)
        yol = os.path.join(CIKTI_KLASORU, f"Fredoka-{ad}.ttf")
        font.save(yol)
        print(yol)


if __name__ == "__main__":
    main()
