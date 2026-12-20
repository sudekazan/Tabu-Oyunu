#!/usr/bin/env python3
"""Nunito değişken fontundan her kalınlık için sabit bir dosya üretir.

Nunito uygulamaya gömülü değilken google_fonts paketi onu ilk açılışta
internetten indiriyordu; internet yoksa metinler sistem fontuyla çıkıyordu.
Bu betiğin ürettiği dosyalar assets/google_fonts/ içine konunca paket
internete hiç gitmez.

Gerekenler: fontTools (pip install fonttools)
Kaynak font: https://github.com/google/fonts/tree/main/ofl/nunito
    (Nunito[wght].ttf, SIL Open Font License 1.1)

Çalıştırma (proje kökünden):
    python3 tool/nunito_sabit.py /yol/Nunito[wght].ttf

Çıktı: assets/google_fonts/Nunito-{Regular,Medium,SemiBold,Bold,ExtraBold,Black}.ttf
"""

import os
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

KALINLIKLAR = {
    400: "Regular",
    500: "Medium",
    600: "SemiBold",
    700: "Bold",
    800: "ExtraBold",
    900: "Black",
}

CIKTI_KLASORU = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "assets", "google_fonts"
)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    for agirlik, ad in KALINLIKLAR.items():
        font = instancer.instantiateVariableFont(
            TTFont(sys.argv[1]), {"wght": agirlik}, updateFontNames=True
        )
        cikti = os.path.join(CIKTI_KLASORU, f"Nunito-{ad}.ttf")
        font.save(cikti)
        print(f"{cikti} ({os.path.getsize(cikti) // 1024} KB)")


if __name__ == "__main__":
    main()
