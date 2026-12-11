import 'package:flutter_test/flutter_test.dart';
import 'package:tabu/data/kelime_deposu.dart';
import 'package:tabu/data/kelime_karti.dart';
import 'package:tabu/data/premium/kategoriler/index.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KelimeDeposu (assets/data/*.json)', () {
    test('ana havuz JSON dosyasından yüklenebiliyor ve boş değil', () async {
      final liste = await KelimeDeposu.anaHavuz();
      expect(liste, isNotEmpty);
      expect(liste.first.yasakliKelimeler.length, 5);
    });

    test('free havuz JSON dosyasından yüklenebiliyor', () async {
      final liste = await KelimeDeposu.freeHavuz();
      expect(liste, isNotEmpty);
    });

    test('premium çocuklar = free çocuklar + premium ek kelimeler', () async {
      final free = await KelimeDeposu.freeCocuklar();
      final premium = await KelimeDeposu.premiumCocuklar();
      expect(premium.length, greaterThan(free.length));
    });

    test('premium havuz = ana havuz + tüm kategoriler + orta seviye', () async {
      final ana = await KelimeDeposu.anaHavuz();
      final havuz = await KelimeDeposu.premiumHavuz();
      expect(havuz.length, greaterThan(ana.length));
    });

    test('karisikPremiumKategorilerinden tek kategori için doğru listeyi döner', () async {
      final spor = await KelimeDeposu.premiumSpor();
      final sonuc = await karisikPremiumKategorilerinden({PremiumKategori.spor});
      expect(sonuc.length, spor.length);
    });

    test('gorulmemisleriOneAl, önceki oyunlarda çıkmamış kelimeleri başa alır', () {
      final liste = ['Elma', 'Armut', 'Kiraz', 'İncir']
          .map((k) => KelimeKarti(kelime: k, yasakliKelimeler: const []))
          .toList();
      final sonuc = gorulmemisleriOneAl(liste, {'elma', 'incir'});
      expect(sonuc.sifirlandi, isFalse);
      expect(sonuc.liste.map((e) => e.kelime), ['Armut', 'Kiraz', 'Elma', 'İncir']);
    });

    test('gorulmemisleriOneAl, hepsi görülmüşse havuzu sıfırlar', () {
      final liste = ['Elma', 'Armut']
          .map((k) => KelimeKarti(kelime: k, yasakliKelimeler: const []))
          .toList();
      final sonuc = gorulmemisleriOneAl(liste, {'elma', 'armut'});
      expect(sonuc.sifirlandi, isTrue);
      expect(sonuc.liste.length, 2);
    });

    test('karisikFreeKelimeler karışık ama aynı kelimeleri içerir', () async {
      final orijinal = await KelimeDeposu.freeHavuz();
      final karisik = await karisikFreeKelimeler();
      expect(karisik.length, orijinal.length);
      expect(
        karisik.map((e) => e.kelime).toSet(),
        orijinal.map((e) => e.kelime).toSet(),
      );
    });
  });
}
