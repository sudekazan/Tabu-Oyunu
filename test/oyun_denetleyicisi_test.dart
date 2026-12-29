import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabu/core/oyun_denetleyicisi.dart';
import 'package:tabu/core/reklam_servisi.dart';
import 'package:tabu/core/ses_servisi.dart';
import 'package:tabu/data/kelime_karti.dart';

/// Reklamları göstermek yerine sayar; [odulluReklam] tamamlanana kadar
/// ödüllü reklam "ekranda" kalır.
class SahteReklamServisi extends Fake implements ReklamServisiBase {
  int odullu = 0;
  int tamSayfa = 0;
  // Test bölgesinde oluşsun diye ilk kullanımda yaratılır; setUp'ta yaratılan
  // Completer'ı tester.pump() ilerletmez.
  late final Completer<bool> odulluReklam = Completer<bool>();

  @override
  Future<bool> pasIcinOdulluReklamGoster() {
    odullu++;
    return odulluReklam.future;
  }

  @override
  Future<void> tamSayfaReklamGosterVeDevamEt(Future<void> Function() devamEt) async {
    tamSayfa++;
    await devamEt();
  }
}

void main() {
  final kartlar = List.generate(
    20,
    (i) => KelimeKarti(kelime: 'Kelime$i', yasakliKelimeler: ['a$i', 'b$i', 'c$i', 'd$i', 'e$i']),
  );
  late ReklamServisiBase gercekServis;
  late SahteReklamServisi reklam;
  late int biten;

  setUp(() {
    gercekServis = ReklamServisi.instance;
    reklam = SahteReklamServisi();
    ReklamServisi.instance = reklam;
    SesServisi.oynaticiOverride = (_) async {};
    biten = 0;
  });

  tearDown(() {
    ReklamServisi.instance = gercekServis;
    SesServisi.oynaticiOverride = null;
  });

  Future<OyunDenetleyicisi> oyunAc(WidgetTester tester, {bool premium = false, int pas = 1}) async {
    SharedPreferences.setMockInitialValues({if (premium) 'plan_type': 'premium'});
    final oyun = OyunDenetleyicisi(
      takim1Adi: 'A',
      takim2Adi: 'B',
      oyunSuresi: 30,
      bitisPuani: 50,
      secilenPasHakki: pas,
      turBitince: () => biten++,
      testKartlari: kartlar,
    );
    await tester.pump();
    expect(oyun.premium, premium);
    return oyun;
  }

  testWidgets('Ekstra pasın reklamı tur sonunda gösterilir, bitince tur sonu açılır', (tester) async {
    final oyun = await oyunAc(tester);
    oyun.turuBaslat();
    expect(oyun.pasGec(), PasSonucu.gecildi);
    expect(oyun.pasGec(), PasSonucu.reklamOnayiGerekli);

    oyun.reklamliPasGec();
    expect(oyun.motor.turPasKelimeler, ['Kelime0', 'Kelime1']);
    expect(oyun.pasGec(), PasSonucu.gecilemez);
    expect(reklam.odullu, 0);

    await tester.pump(const Duration(seconds: 31));
    expect(reklam.odullu, 1);
    expect(oyun.reklamYukleniyor, isTrue);
    expect(biten, 0);

    reklam.odulluReklam.complete(true);
    await tester.pump();
    expect(oyun.reklamYukleniyor, isFalse);
    expect(biten, 1);
    oyun.dispose();
  });

  testWidgets('Ekstra pas kullanılmadıysa tur sonunda reklam çıkmaz', (tester) async {
    final oyun = await oyunAc(tester);
    oyun.turuBaslat();
    await tester.pump(const Duration(seconds: 31));
    expect(reklam.odullu, 0);
    expect(biten, 1);
    oyun.dispose();
  });

  testWidgets('Reklam sürerken ekrandan çıkılırsa tur sonu açılmaz', (tester) async {
    final oyun = await oyunAc(tester, pas: 0);
    oyun.turuBaslat();
    oyun.reklamliPasGec();
    await tester.pump(const Duration(seconds: 31));
    expect(reklam.odullu, 1);

    oyun.dispose();
    reklam.odulluReklam.complete(true);
    await tester.pump();
    expect(biten, 0);
  });

  testWidgets('Sınırsız pas yalnızca premium kullanıcıda çalışır', (tester) async {
    final ucretsiz = await oyunAc(tester, pas: 999999);
    ucretsiz.turuBaslat();
    expect(ucretsiz.motor.kalanPasHakki, 3);
    expect(ucretsiz.pasGec(), PasSonucu.premiumGerekli);
    ucretsiz.dispose();

    final premium = await oyunAc(tester, premium: true, pas: 999999);
    premium.turuBaslat();
    for (int i = 0; i < 10; i++) {
      expect(premium.pasGec(), PasSonucu.gecildi);
    }
    expect(premium.motor.turPasKelimeler, hasLength(10));
    premium.dispose();
  });

  testWidgets('Yeni turda sıra, süre ve pas hakkı yenilenir; toplam skor kalır', (tester) async {
    final oyun = await oyunAc(tester, premium: true, pas: 2);
    oyun.turuBaslat();
    oyun.dogru();
    oyun.pasGec();
    await tester.pump(const Duration(seconds: 31));

    oyun.siradakiTakimaGec();
    expect(oyun.motor.aktifTakimAdi, 'B');
    expect(oyun.kalanSure, 30);
    expect(oyun.motor.kalanPasHakki, 2);
    expect(oyun.motor.takim1Skor, 0);
    expect(oyun.motor.takim1ToplamSkor, 1);
    expect(oyun.hazirBekleniyor, isTrue);
    oyun.dispose();
  });

  testWidgets('Oyun sonunda önce tam ekran reklam, sonra sonuç gelir', (tester) async {
    final oyun = await oyunAc(tester);
    int sonuc = 0;
    await oyun.oyunuBitir(() => sonuc++);
    expect(reklam.tamSayfa, 1);
    expect(sonuc, 1);
    oyun.dispose();
  });
}
