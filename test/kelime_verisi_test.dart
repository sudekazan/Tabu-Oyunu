import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tabu/data/kelime_deposu.dart';
import 'package:tabu/data/kelime_karti.dart';
import 'package:tabu/data/premium/kategoriler/index.dart';

/// Türkçe İ/I harflerini doğru küçültür.
String _kucuk(String s) =>
    s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

final _ayrac = RegExp(r"[^a-z0-9çğıöşüâîû]+");

List<String> _sozcukler(String s) =>
    _kucuk(s).split(_ayrac).where((t) => t.isNotEmpty).toList();

/// Sözcük sonundaki sert ünsüzün yumuşamış hâli (kitap → kitab-ı).
const _yumusama = {'k': 'ğ', 'p': 'b', 't': 'd', 'ç': 'c'};

/// İki sözcük aynıysa ya da biri diğerinin kökü gibi duruyorsa true
/// (ör. "ayak" / "ayakkabı", "müzik" / "müziği"). Üç harften kısa
/// sözcüklerde yalnızca tam eşleşmeye bakılır.
bool _ortakKok(String a, String b) {
  if (a == b) return true;
  if (a.length < 3 || b.length < 3) return false;
  for (final (uzun, kisa) in [(a, b), (b, a)]) {
    if (uzun.startsWith(kisa)) return true;
    final son = kisa[kisa.length - 1];
    final yumusak = _yumusama[son];
    if (yumusak != null &&
        uzun.startsWith(kisa.substring(0, kisa.length - 1) + yumusak)) {
      return true;
    }
  }
  return false;
}

bool _cakisiyor(String kelime, String yasakli) {
  final ks = _sozcukler(kelime);
  final ys = _sozcukler(yasakli);
  return ks.any((k) => ys.any((y) => _ortakKok(k, y)));
}

KelimeKarti _kart(String kelime) =>
    KelimeKarti(kelime: kelime, yasakliKelimeler: const []);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dosyalar = Directory('assets/data')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  group('Kelime verisi (assets/data/*.json)', () {
    test('veri dosyaları bulunuyor', () {
      expect(dosyalar, isNotEmpty);
    });

    for (final dosya in dosyalar) {
      final ad = dosya.uri.pathSegments.last;
      final kartlar = (json.decode(dosya.readAsStringSync()) as List)
          .cast<Map<String, dynamic>>();

      test('$ad: her kartta 5 farklı yasaklı kelime var', () {
        final hatalar = <String>[];
        for (final k in kartlar) {
          final yasakli = (k['yasakliKelimeler'] as List).cast<String>();
          final farkli = yasakli.map((y) => _kucuk(y.trim())).toSet();
          if (yasakli.length != 5 || farkli.length != 5) {
            hatalar.add('${k['kelime']}: $yasakli');
          }
        }
        expect(hatalar, isEmpty);
      });

      test('$ad: yasaklı kelimeler ana kelimeyle sözcük/kök paylaşmıyor', () {
        final hatalar = <String>[];
        for (final k in kartlar) {
          final kelime = k['kelime'] as String;
          for (final y in (k['yasakliKelimeler'] as List).cast<String>()) {
            if (_cakisiyor(kelime, y)) hatalar.add('$kelime → $y');
          }
        }
        expect(hatalar, isEmpty);
      });
    }
  });

  group('Çakışma kontrolünün kendisi', () {
    test('ortak sözcük ve kökü yakalıyor', () {
      expect(_cakisiyor('Film Seti', 'Film'), isTrue);
      expect(_cakisiyor('Ayakkabı', 'Ayak'), isTrue);
      expect(_cakisiyor('Film Müziği', 'Müzik'), isTrue);
      expect(_cakisiyor('İşçi Bayramı', 'işçi'), isTrue);
      expect(_cakisiyor('Film Seti', 'Kamera'), isFalse);
    });
  });

  group('Tekilleştirme', () {
    test('aynı kelimeyi büyük/küçük harf ve boşluk farkına bakmadan ayıklar',
        () {
      final sonuc = KelimeDeposu.tekillestir([
        _kart('Doktor'),
        _kart(' doktor '),
        _kart('İnek'),
        _kart('inek'),
        _kart('Kedi'),
      ]);
      expect(sonuc.map((k) => k.kelime), ['Doktor', 'İnek', 'Kedi']);
    });

    Future<void> tekrarsiz(Future<List<KelimeKarti>> liste) async {
      final anahtarlar =
          (await liste).map((k) => KelimeDeposu.kelimeAnahtari(k.kelime));
      expect(anahtarlar.length, anahtarlar.toSet().length);
    }

    test('premium havuzda tekrar eden kelime yok', () async {
      await tekrarsiz(KelimeDeposu.premiumHavuz());
    });

    test('tüm premium kategorilerde tekrar eden kelime yok', () async {
      await tekrarsiz(KelimeDeposu.tumPremiumKategoriler());
    });

    test('premium çocuklarda tekrar eden kelime yok', () async {
      await tekrarsiz(KelimeDeposu.premiumCocuklar());
    });

    test('seçili premium kategorilerin karışımında tekrar yok', () async {
      await tekrarsiz(
          karisikPremiumKategorilerinden(PremiumKategori.values.toSet()));
    });

    test('free listelerde tekrar yok', () async {
      await tekrarsiz(karisikFreeKelimeler());
      await tekrarsiz(karisikFreeCocuklar());
    });
  });
}
