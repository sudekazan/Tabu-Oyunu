import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabu/core/ses_servisi.dart';
import 'package:tabu/data/kelime_karti.dart';
import 'package:tabu/l10n/app_localizations.dart';
import 'package:tabu/screens/oyun_sayfasi.dart';

void main() {
  final List<KelimeKarti> kartlar = List.generate(
    20,
    (i) => KelimeKarti(kelime: 'Kelime$i', yasakliKelimeler: ['a$i', 'b$i', 'c$i', 'd$i', 'e$i']),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SesServisi.oynaticiOverride = (ses) async {};
  });

  tearDown(() => SesServisi.oynaticiOverride = null);

  Future<void> oyunEkraniniAc(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: OyunSayfasi(
        takim1Adi: 'A',
        takim2Adi: 'B',
        oyunSuresi: 30,
        pasHakki: 3,
        bitisPuani: 50,
        testKartlari: kartlar,
      ),
    ));
    await tester.pump();
  }

  Future<void> turuBitir(WidgetTester tester) async {
    await tester.tap(find.text('OYUNU BAŞLAT'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 31));
    // Tur sonu ekranının açılış animasyonu
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Tur başlamadan kart gizli; başlatınca görünür', (tester) async {
    await oyunEkraniniAc(tester);
    expect(find.text('Kelime0'), findsNothing);
    expect(find.text('A hazır mı?'), findsOneWidget);

    await tester.tap(find.text('OYUNU BAŞLAT'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Kelime0'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Tur sonunda sıradaki takım hazır ekranında bekler, süre başlamaz', (tester) async {
    await oyunEkraniniAc(tester);
    await turuBitir(tester);
    expect(find.text('Tur Bitti'), findsOneWidget);

    await tester.tap(find.text('B Başlasın'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('B hazır mı?'), findsOneWidget);
    expect(find.text('TURU BAŞLAT'), findsOneWidget);

    // Beklerken süre işlemez, tur kendiliğinden bitmez.
    await tester.pump(const Duration(seconds: 40));
    expect(find.text('B hazır mı?'), findsOneWidget);
    expect(find.text('Tur Bitti'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Geri tuşu tur sonu ekranını kapatmaz', (tester) async {
    await oyunEkraniniAc(tester);
    await turuBitir(tester);
    expect(find.text('Tur Bitti'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tur Bitti'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
