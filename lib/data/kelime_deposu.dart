import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'kelime_karti.dart';
import 'premium/kategoriler/index.dart';

/// Tüm kelime kartı verisini `assets/data/*.json` dosyalarından okuyup
/// önbellekleyen merkezi depo.
///
/// Önceden ~3900 kelime kartının tamamı derleme zamanında ayrıştırılan Dart
/// listeleri olarak 12 ayrı dosyada tutuluyordu. Artık veri koddan ayrı JSON
/// dosyalarında — bir kelime eklemek/düzeltmek için Dart dosyası değiştirip
/// yeniden derlemeye gerek yok, sadece ilgili JSON dosyası güncellenir.
class KelimeDeposu {
  KelimeDeposu._();

  static final Map<String, Future<List<KelimeKarti>>> _cache = {};

  static Future<List<KelimeKarti>> _yukle(String dosyaAdi) {
    return _cache.putIfAbsent(dosyaAdi, () async {
      final String raw = await rootBundle.loadString('assets/data/$dosyaAdi.json');
      final List<dynamic> liste = json.decode(raw) as List<dynamic>;
      return liste
          .map((e) => KelimeKarti.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    });
  }

  /// Birden fazla listeyi birleştirirken aynı kelimeyi taşıyan kartları
  /// ayıklar (küçük harf + baş/son boşluk temizlenmiş kelimeye göre); ilk
  /// görülen kart tutulur. Böylece bir kelime iki dosyada da olsa aynı oyunda
  /// iki kez çıkmaz.
  static List<KelimeKarti> tekillestir(Iterable<KelimeKarti> kartlar) {
    final gorulen = <String>{};
    final sonuc = <KelimeKarti>[];
    for (final kart in kartlar) {
      if (gorulen.add(kelimeAnahtari(kart.kelime))) sonuc.add(kart);
    }
    return sonuc;
  }

  /// Tekilleştirmede kullanılan karşılaştırma anahtarı. Türkçe büyük İ/I
  /// harfleri doğru küçültülür.
  static String kelimeAnahtari(String kelime) =>
      kelime.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  static Future<List<KelimeKarti>> anaHavuz() => _yukle('ana_havuz');
  static Future<List<KelimeKarti>> freeHavuz() => _yukle('free_havuz');
  static Future<List<KelimeKarti>> freeCocuklar() => _yukle('free_cocuklar');
  static Future<List<KelimeKarti>> premiumOrtaSeviye() => _yukle('premium_orta_seviye');
  static Future<List<KelimeKarti>> premiumMarkalar() => _yukle('premium_markalar');
  static Future<List<KelimeKarti>> premiumBilimTeknoloji() => _yukle('premium_bilim_teknoloji');
  static Future<List<KelimeKarti>> premiumTarihKultur() => _yukle('premium_tarih_kultur');
  static Future<List<KelimeKarti>> premiumSpor() => _yukle('premium_spor');
  static Future<List<KelimeKarti>> premiumFilmDiziler() => _yukle('premium_film_diziler');
  static Future<List<KelimeKarti>> premiumYemekMutfak() => _yukle('premium_yemek_mutfak');
  static Future<List<KelimeKarti>> premiumUlkelerKultur() => _yukle('premium_ulkeler_kultur');
  static Future<List<KelimeKarti>> _premiumCocuklarEk() => _yukle('premium_cocuklar_extra');

  /// Premium Çocuklar = Free Çocuklar havuzu + premium'a özel ek kelimeler.
  static Future<List<KelimeKarti>> premiumCocuklar() async {
    final free = await freeCocuklar();
    final ek = await _premiumCocuklarEk();
    return tekillestir([...free, ...ek]);
  }

  static Future<List<KelimeKarti>> kategoriListesi(PremiumKategori kategori) {
    switch (kategori) {
      case PremiumKategori.markalar:
        return premiumMarkalar();
      case PremiumKategori.cocuklar:
        return premiumCocuklar();
      case PremiumKategori.bilim_teknoloji:
        return premiumBilimTeknoloji();
      case PremiumKategori.tarih_kultur:
        return premiumTarihKultur();
      case PremiumKategori.spor:
        return premiumSpor();
      case PremiumKategori.film_diziler:
        return premiumFilmDiziler();
      case PremiumKategori.yemek_mutfak:
        return premiumYemekMutfak();
      case PremiumKategori.ulkeler_kultur:
        return premiumUlkelerKultur();
    }
  }

  /// 8 premium kategorinin tamamı birleşik.
  static Future<List<KelimeKarti>> tumPremiumKategoriler() async {
    final sonuc = <KelimeKarti>[];
    for (final k in PremiumKategori.values) {
      sonuc.addAll(await kategoriListesi(k));
    }
    return tekillestir(sonuc);
  }

  /// "Premium Havuz": ana havuz + tüm premium kategoriler + orta seviye kelimeler.
  static Future<List<KelimeKarti>> premiumHavuz() async {
    final ana = await anaHavuz();
    final kategoriler = await tumPremiumKategoriler();
    final orta = await premiumOrtaSeviye();
    return tekillestir([...ana, ...kategoriler, ...orta]);
  }
}

/// Karışık [liste]'yi, daha önceki oyunlarda gösterilmemiş kelimeler başa
/// gelecek şekilde sıralar (her iki grup kendi içinde karışık sırasını
/// korur). Böylece oyun sırayla ilerlerken önce görülmemiş kelimeler çıkar.
///
/// [kullanilanlar], [KelimeDeposu.kelimeAnahtari] ile üretilmiş anahtarlardır.
/// Listedeki bütün kelimeler kullanılmışsa havuz baştan başlar ve
/// `sifirlandi` true döner; çağıran kayıtlı listeyi temizlemelidir.
({List<KelimeKarti> liste, bool sifirlandi}) gorulmemisleriOneAl(
  List<KelimeKarti> liste,
  Set<String> kullanilanlar,
) {
  final gorulmemis = <KelimeKarti>[];
  final gorulmus = <KelimeKarti>[];
  for (final kart in liste) {
    if (kullanilanlar.contains(KelimeDeposu.kelimeAnahtari(kart.kelime))) {
      gorulmus.add(kart);
    } else {
      gorulmemis.add(kart);
    }
  }
  if (gorulmemis.isEmpty) return (liste: liste, sifirlandi: true);
  return (liste: [...gorulmemis, ...gorulmus], sifirlandi: false);
}

// ---- Eski dış API ile uyumlu yardımcı fonksiyonlar ----
// OyunSayfasi bu 4 fonksiyonu çağırıyordu; imzaları aynı, sadece artık
// Future dönüyorlar (JSON asset'i ilk kullanımda diskten okunduğu için).

Future<List<KelimeKarti>> karisikFreeKelimeler() async {
  final liste = KelimeDeposu.tekillestir(await KelimeDeposu.freeHavuz());
  liste.shuffle();
  return liste;
}

Future<List<KelimeKarti>> karisikFreeCocuklar() async {
  final liste = KelimeDeposu.tekillestir(await KelimeDeposu.freeCocuklar());
  liste.shuffle();
  return liste;
}

Future<List<KelimeKarti>> karisikPremiumHavuz() async {
  final liste = List<KelimeKarti>.from(await KelimeDeposu.premiumHavuz());
  liste.shuffle();
  return liste;
}

Future<List<KelimeKarti>> karisikPremiumKategorilerinden(Set<PremiumKategori> kategoriler) async {
  if (kategoriler.isEmpty) return karisikPremiumHavuz();
  final birlesik = <KelimeKarti>[];
  for (final k in kategoriler) {
    birlesik.addAll(await KelimeDeposu.kategoriListesi(k));
  }
  final liste = KelimeDeposu.tekillestir(birlesik);
  liste.shuffle();
  return liste;
}
