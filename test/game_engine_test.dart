import 'package:flutter_test/flutter_test.dart';
import 'package:tabu/core/game_engine.dart';
import 'package:tabu/data/kelimeler.dart';

GameEngine _buildEngine({
  int bitisPuani = 30,
  int baslangicPasHakki = 3,
  int kelimeSayisi = 5,
}) {
  final kartlar = List<KelimeKarti>.generate(
    kelimeSayisi,
    (i) => KelimeKarti(kelime: 'Kelime$i', yasakliKelimeler: const ['a', 'b', 'c', 'd', 'e']),
  );
  return GameEngine(
    takim1Adi: 'Takım 1',
    takim2Adi: 'Takım 2',
    oyunSuresi: 60,
    bitisPuani: bitisPuani,
    baslangicPasHakki: baslangicPasHakki,
    kartlar: kartlar,
  );
}

void main() {
  group('GameEngine', () {
    test('doğru cevap, aktif takımın tur ve toplam skorunu artırır', () {
      final engine = _buildEngine();
      engine.dogruCevapVer();
      expect(engine.takim1Skor, 1);
      expect(engine.takim1ToplamSkor, 1);
      expect(engine.takim2Skor, 0);
    });

    test('tabu cezası, aktif takımın skorunu 1 düşürür', () {
      final engine = _buildEngine();
      engine.dogruCevapVer(); // skor 1 olsun
      engine.tabuCezasiUygula();
      expect(engine.takim1Skor, 0);
      expect(engine.takim1ToplamSkor, 0);
    });

    test('tur sonu özeti için doğru, tabu ve pas kelimeleri ayrı tutulur', () {
      final engine = _buildEngine();
      final dogru = engine.mevcutKelime!.kelime;
      engine.dogruCevapVer();
      final tabu = engine.mevcutKelime!.kelime;
      engine.tabuCezasiUygula();
      final pas = engine.mevcutKelime!.kelime;
      engine.pasKullan();
      expect(engine.turDogruKelimeler, [dogru]);
      expect(engine.turTabuKelimeler, [tabu]);
      expect(engine.turPasKelimeler, [pas]);

      engine.yeniTurAyarlariniUygula(pasHakki: 3, sirayiDegistir: true);
      expect(engine.turTabuKelimeler, isEmpty);
    });

    test('oyun, bir takımın TOPLAM skoru bitiş puanına ulaşınca biter', () {
      final engine = _buildEngine(bitisPuani: 3);
      engine.dogruCevapVer();
      engine.dogruCevapVer();
      expect(engine.oyunBittiMi, isFalse);
      // 3. doğru cevapta toplam skor bitiş puanına ulaşır -> oyun bitti
      engine.dogruCevapVer();
      expect(engine.oyunBittiMi, isTrue);
    });

    test('bitiş puanına ulaşınca tur kesilmez, sıradaki kelimeye geçilir', () {
      final engine = _buildEngine(bitisPuani: 1);
      final ilkKelime = engine.mevcutKelime;
      engine.dogruCevapVer();
      expect(engine.oyunBittiMi, isTrue);
      expect(engine.mevcutKelime, isNot(same(ilkKelime)));
      // Tur sürerken oynamaya devam edilebilir
      engine.dogruCevapVer();
      expect(engine.takim1ToplamSkor, 2);
    });

    test('tek bir turda yüksek skor yapmak oyunu bitirmez (regresyon testi)', () {
      // Bu test, eski bug'ı (tur skoruna göre bitirme) tekrar gelirse yakalar.
      final engine = _buildEngine(bitisPuani: 100);
      for (var i = 0; i < 10; i++) {
        engine.dogruCevapVer();
      }
      expect(engine.takim1Skor, 10);
      expect(engine.oyunBittiMi, isFalse);
    });

    test('pas hakkı tükenince pasHakkiVarMi false döner', () {
      final engine = _buildEngine(baslangicPasHakki: 1);
      expect(engine.pasHakkiVarMi, isTrue);
      engine.pasKullan();
      expect(engine.kalanPasHakki, 0);
      expect(engine.pasHakkiVarMi, isFalse);
    });

    test('ekstraPasHakkiVer, kazanılan pası hemen kullanır; sayaçta fazladan hak kalmaz', () {
      final engine = _buildEngine(baslangicPasHakki: 0);
      final kelime = engine.mevcutKelime!.kelime;
      engine.ekstraPasHakkiVer();
      expect(engine.kalanPasHakki, 0);
      expect(engine.turPasKelimeler, [kelime]);
    });

    test('sonrakiKelime, tüm kelimeler tükenince seti sıfırlayıp devam eder', () {
      final engine = _buildEngine(kelimeSayisi: 3);
      // 3 kelimelik havuzda hepsini tüket.
      engine.ilkKelimeyiIsaretle();
      engine.sonrakiKelime();
      engine.sonrakiKelime();
      expect(engine.kullanilanIndeksler.length, 3);
      // Bir adım daha: havuz tükendiği için set sıfırlanıp sıradaki kelimeye geçmeli.
      engine.sonrakiKelime();
      expect(engine.kullanilanIndeksler, isNotEmpty);
    });

    test('turSkorunuSifirla, sadece aktif takımın TUR skorunu sıfırlar', () {
      final engine = _buildEngine();
      engine.dogruCevapVer(); // takim1Skor = 1, takim1ToplamSkor = 1
      engine.turSkorunuSifirla();
      expect(engine.takim1Skor, 0);
      expect(engine.takim1ToplamSkor, 1); // toplam skor korunur
    });

    test('yeniTurAyarlariniUygula, sirayiDegistir true ise aktif takımı değiştirir', () {
      final engine = _buildEngine();
      expect(engine.aktifTakimIndex, 0);
      engine.yeniTurAyarlariniUygula(pasHakki: 3, sirayiDegistir: true);
      expect(engine.aktifTakimIndex, 1);
    });
  });
}
