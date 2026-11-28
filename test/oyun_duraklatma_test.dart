import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabu/core/ses_servisi.dart';
import 'package:tabu/data/kelime_karti.dart';
import 'package:tabu/l10n/app_localizations.dart';
import 'package:tabu/screens/oyun_sayfasi.dart';

void main() {
  final List<OyunSesi> calinanSesler = [];

  final List<KelimeKarti> kartlar = List.generate(
    20,
    (i) => KelimeKarti(kelime: 'Kelime$i', yasakliKelimeler: ['a$i', 'b$i', 'c$i', 'd$i', 'e$i']),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calinanSesler.clear();
    SesServisi.oynaticiOverride = (ses) async => calinanSesler.add(ses);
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
    expect(find.byType(CircularProgressIndicator), findsNothing);
  }

  Future<void> turuBaslat(WidgetTester tester) async {
    await tester.tap(find.text('OYUNU BAŞLAT'));
    // Başlat butonunun kaybolma animasyonu bitsin (yarım saniye).
    await tester.pump(const Duration(milliseconds: 500));
  }

  Text sureYazisi(WidgetTester tester) => tester.widget<Text>(find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^\d+$').hasMatch(w.data ?? '') && int.parse(w.data!) <= 30 && int.parse(w.data!) >= 20,
      ).last);

  testWidgets('Duraklatınca süre durur, kart gizlenir; Devam Et ile sürer', (tester) async {
    await oyunEkraniniAc(tester);
    await turuBaslat(tester);

    await tester.pump(const Duration(milliseconds: 1500));
    expect(sureYazisi(tester).data, '28');

    await tester.tap(find.byKey(const ValueKey('duraklatButonu')));
    await tester.pump();
    expect(find.text('Oyun Duraklatıldı'), findsOneWidget);

    // Süre durmuş olmalı.
    await tester.pump(const Duration(seconds: 5));
    expect(sureYazisi(tester).data, '28');

    await tester.tap(find.byKey(const ValueKey('devamEtButonu')));
    await tester.pump();
    expect(find.text('Oyun Duraklatıldı'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    expect(sureYazisi(tester).data, '27');

    // Ekranı kapatıp zamanlayıcıyı temizle.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Arka plana geçince tur duraklar, dönünce kendiliğinden başlamaz', (tester) async {
    await oyunEkraniniAc(tester);
    await turuBaslat(tester);
    await tester.pump(const Duration(seconds: 1));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.text('Oyun Duraklatıldı'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Oyun Duraklatıldı'), findsOneWidget);
    expect(sureYazisi(tester).data, '29');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('DOĞRU sesi çalar, ses kapatılınca çalmaz', (tester) async {
    await oyunEkraniniAc(tester);
    await turuBaslat(tester);
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.ancestor(of: find.text('DOĞRU'), matching: find.byType(InkWell)));
    await tester.pump();
    expect(calinanSesler, [OyunSesi.dogru]);

    await tester.tap(find.byKey(const ValueKey('sesButonu')));
    await tester.pump();
    await tester.tap(find.ancestor(of: find.text('DOĞRU'), matching: find.byType(InkWell)));
    await tester.pump();
    expect(calinanSesler, [OyunSesi.dogru]);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('oyun_ses_acik'), isFalse);

    await tester.pumpWidget(const SizedBox());
  });
}
