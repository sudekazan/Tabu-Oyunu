#!/usr/bin/env python3
"""Oyun ekranının kısa ses efektlerini üretir (yalnızca standart kütüphane).

Çalıştırma (proje kökünden):
    python3 tool/ses_uret.py

Çıktı: assets/sounds/{dogru,tabu,pas,tik,sure_bitti}.wav
16 bit mono 44.1 kHz WAV. Tonlar yumuşak saldırı/sönme zarfıyla ve birkaç
harmonikle üretilir, böylece "bip" gibi sert duyulmaz.
"""

import math
import os
import struct
import wave

ORNEK_HIZI = 44100
KLASOR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds")


def nota(frekans, sure, ses=0.5, harmonikler=(1.0, 0.35, 0.12), saldiri=0.008, sonme=None):
    """Tek bir notayı örnek listesi olarak döndürür."""
    n = int(ORNEK_HIZI * sure)
    sonme = sure * 0.9 if sonme is None else sonme
    ornekler = []
    for i in range(n):
        t = i / ORNEK_HIZI
        deger = sum(g * math.sin(2 * math.pi * frekans * (k + 1) * t) for k, g in enumerate(harmonikler))
        deger /= sum(harmonikler)
        # Zarf: kısa doğrusal saldırı, ardından üstel sönme.
        zarf = min(1.0, t / saldiri) if saldiri > 0 else 1.0
        zarf *= math.exp(-4.0 * t / sonme)
        ornekler.append(deger * zarf * ses)
    return ornekler


def kayma(f1, f2, sure, ses=0.5):
    """Frekansı f1'den f2'ye kaydıran (glissando) yumuşak ton."""
    n = int(ORNEK_HIZI * sure)
    ornekler = []
    faz = 0.0
    for i in range(n):
        t = i / ORNEK_HIZI
        f = f1 + (f2 - f1) * (i / n)
        faz += 2 * math.pi * f / ORNEK_HIZI
        deger = math.sin(faz) * 0.8 + math.sin(2 * faz) * 0.2
        zarf = min(1.0, t / 0.01) * math.exp(-3.0 * t / sure)
        ornekler.append(deger * zarf * ses)
    return ornekler


def birlestir(*parcalar, aralik=0.0):
    sonuc = []
    bosluk = [0.0] * int(ORNEK_HIZI * aralik)
    for p in parcalar:
        if sonuc:
            sonuc.extend(bosluk)
        sonuc.extend(p)
    return sonuc


def ust_uste(baslangic_ve_parca):
    """(başlangıç_saniyesi, örnekler) çiftlerini tek kanala karıştırır."""
    uzunluk = max(int(b * ORNEK_HIZI) + len(p) for b, p in baslangic_ve_parca)
    sonuc = [0.0] * uzunluk
    for b, p in baslangic_ve_parca:
        ofset = int(b * ORNEK_HIZI)
        for i, d in enumerate(p):
            sonuc[ofset + i] += d
    return sonuc


def yaz(ad, ornekler):
    tepe = max(1e-9, max(abs(x) for x in ornekler))
    olcek = 0.85 / tepe if tepe > 0.85 else 1.0
    # Tıkırtı olmasın diye sona 10 ms sessizlik.
    ornekler = ornekler + [0.0] * int(ORNEK_HIZI * 0.01)
    yol = os.path.join(KLASOR, ad)
    with wave.open(yol, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(ORNEK_HIZI)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x * olcek)) * 32767)) for x in ornekler))
    print(f"{ad}: {len(ornekler) / ORNEK_HIZI:.2f} sn")


def main():
    os.makedirs(KLASOR, exist_ok=True)

    # DOĞRU: yükselen iki nota (Do6 -> Mi6), neşeli "ding-ding".
    yaz("dogru.wav", ust_uste([
        (0.0, nota(1046.5, 0.18, ses=0.45)),
        (0.09, nota(1318.5, 0.30, ses=0.5)),
    ]))

    # TABU: alçalan, kalın "bonk" (tok bir hata sesi).
    yaz("tabu.wav", ust_uste([
        (0.0, kayma(330, 180, 0.32, ses=0.55)),
        (0.0, nota(110, 0.32, ses=0.25, harmonikler=(1.0, 0.5))),
    ]))

    # PAS: kısa, hafif yukarı kayan "fıııt".
    yaz("pas.wav", kayma(520, 880, 0.14, ses=0.4))

    # SON SANİYE: çok kısa tahta tıkırtısı benzeri tık.
    yaz("tik.wav", nota(1760, 0.06, ses=0.35, harmonikler=(1.0, 0.2), saldiri=0.002, sonme=0.05))

    # SÜRE BİTTİ: alçalan üç notalı akor (Sol5 - Mi5 - Do5) ve uzun kuyruk.
    yaz("sure_bitti.wav", ust_uste([
        (0.0, nota(784.0, 0.22, ses=0.45)),
        (0.16, nota(659.3, 0.22, ses=0.45)),
        (0.32, nota(523.3, 0.55, ses=0.5)),
        (0.32, nota(261.6, 0.55, ses=0.2)),
    ]))


if __name__ == "__main__":
    main()
