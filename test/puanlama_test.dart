import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabu/core/plan_manager.dart';
import 'package:tabu/core/puanlama_servisi.dart';
import 'package:tabu/l10n/app_localizations.dart';
import 'package:tabu/screens/giris_ekrani.dart';
import 'package:tabu/screens/sonuc_sayfasi.dart';

void main() {
  int istek = 0;

  setUp(() {
    istek = 0;
    // Premium: testte gerçek reklam istenmesin.
    SharedPreferences.setMockInitialValues({'plan_type': 'premium'});
    PuanlamaServisi.istekOverride = () async => istek++;
  });

  tearDown(() => PuanlamaServisi.istekOverride = null);

  Widget uygulama(Widget ekran) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ekran,
      );

  const sonuc = SonucSayfasi(takim1Adi: 'A', takim2Adi: 'B', takim1Skor: 5, takim2Skor: 5);

  test('Puan yalnızca 3. ve 10. oyunda istenir', () async {
    final List<int> istenenler = [];
    for (int oyun = 1; oyun <= 30; oyun++) {
      if (await PuanlamaServisi.oyunBitti()) {
        istenenler.add(oyun);
        await PuanlamaServisi.puanIste();
      }
    }
    expect(istenenler, [3, 10]);
    expect(istek, 2);
  });

  test('Kaçırılan istek sonraki oyunda yeniden denenir', () async {
    await PuanlamaServisi.oyunBitti();
    await PuanlamaServisi.oyunBitti();
    expect(await PuanlamaServisi.oyunBitti(), isTrue);
    expect(await PuanlamaServisi.oyunBitti(), isTrue);
  });

  Future<void> sonucuAc(WidgetTester tester, {required int oncekiOyun}) async {
    SharedPreferences.setMockInitialValues({
      'plan_type': 'premium',
      'puanlama_biten_oyun': oncekiOyun,
    });
    expect(await PlanManager.getPlan(), PlanType.premium);
    await tester.pumpWidget(uygulama(sonuc));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Sonuç ekranı 3. oyunda kısa bir beklemeden sonra puan ister', (tester) async {
    await sonucuAc(tester, oncekiOyun: 2);
    expect(istek, 0);
    await tester.pump(const Duration(seconds: 3));
    expect(istek, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('2. oyunda puan istenmez', (tester) async {
    await sonucuAc(tester, oncekiOyun: 1);
    await tester.pump(const Duration(seconds: 5));
    expect(istek, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Sonuç ekranından hemen çıkılırsa puan istenmez', (tester) async {
    await sonucuAc(tester, oncekiOyun: 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(istek, 0);
  });

  testWidgets('Küçük ekranda giriş ekranında puanlama bağlantısı görünür', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(uygulama(const GirisEkraniSayfasi()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Bizi puanla'), findsOneWidget);
    expect(find.text('Gizlilik politikası'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
