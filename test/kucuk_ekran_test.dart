import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabu/core/ses_servisi.dart';
import 'package:tabu/data/kelime_karti.dart';
import 'package:tabu/l10n/app_localizations.dart';
import 'package:tabu/screens/oyun_sayfasi.dart';

/// Oyunun her durumu küçük telefonlarda taşmadan sığmalı. Uygulama iOS 15'i
/// desteklediği için en küçük ekran ilk iPhone SE'dir (320x568).
void main() {
  const kelimeler = ['Beyin Omurilik Sıvısı', 'Kütüphane', 'Elektroensefalografi', 'Kedi'];
  final kartlar = [
    for (int i = 0; i < 20; i++)
      KelimeKarti(
        kelime: kelimeler[i % kelimeler.length],
        yasakliKelimeler: ['Amerikan Bağımsızlığı', 'Şişe', 'Çekim', 'Fotoğraf Makinesi', 'İğne'],
      ),
  ];

  setUp(() => SesServisi.oynaticiOverride = (_) async {});
  tearDown(() => SesServisi.oynaticiOverride = null);

  for (final boyut in const [Size(320, 568), Size(350, 700), Size(360, 640), Size(375, 667)]) {
    for (final (premium, yazi) in [(false, 1.0), (true, 1.0), (false, 1.35)]) {
      testWidgets(
          '${boyut.width.toInt()}x${boyut.height.toInt()} ${premium ? 'premium' : 'ücretsiz'} yazı x$yazi: oyun ekranı taşmaz',
          (tester) async {
        SharedPreferences.setMockInitialValues({if (premium) 'plan_type': 'premium'});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = boyut;
        // Üstteki durum çubuğu
        tester.view.padding = const FakeViewPadding(top: 20);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = yazi;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final List<String> tasmalar = [];
        Future<void> gec(String durum, [Finder? dokun]) async {
          if (dokun != null) await tester.tap(dokun);
          await tester.pump(const Duration(milliseconds: 600));
          final hata = tester.takeException();
          if (hata != null) tasmalar.add('$durum: ${'$hata'.split('\n').first}');
        }

        Finder dugme(String metin) =>
            find.ancestor(of: find.text(metin), matching: find.byType(InkWell));

        await tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OyunSayfasi(
            takim1Adi: 'Fırtına Takımı Ankara',
            takim2Adi: 'B',
            oyunSuresi: 120,
            pasHakki: premium ? 999999 : 1,
            bitisPuani: 100,
            testKartlari: kartlar,
          ),
        ));
        await gec('hazır');
        await gec('kart', find.byKey(const ValueKey('baslatButonu')));
        for (int i = 0; i < 12; i++) {
          await gec('doğru $i', dugme('DOĞRU'));
        }
        await gec('tabu', dugme('TABU'));
        await gec('pas', dugme('PAS'));
        if (!premium) {
          await gec('ekstra pas', dugme('PAS +1'));
          await gec('ekstra pas vazgeç', find.text('Vazgeç').last);
        }
        await gec('duraklatıldı', find.byKey(const ValueKey('duraklatButonu')));
        await gec('devam', find.byKey(const ValueKey('devamEtButonu')));
        await tester.binding.handlePopRoute();
        await gec('çıkış');
        await gec('çıkış vazgeç', find.text('Vazgeç').last);
        await tester.pump(const Duration(seconds: 121));
        await gec('tur sonu');
        await tester.pumpWidget(const SizedBox());

        expect(tasmalar, isEmpty);
      });
    }
  }
}
