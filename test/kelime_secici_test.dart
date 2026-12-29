import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabu/data/kelime_deposu.dart';
import 'package:tabu/data/kelime_karti.dart';
import 'package:tabu/data/kelime_secici.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Set<String> anahtarlar(Iterable<KelimeKarti> kartlar) =>
      {for (final k in kartlar) KelimeDeposu.kelimeAnahtari(k.kelime)};

  /// Seçilen kelimeleri ve kaydın yazıldığı kategoriyi döndürür.
  Future<(Set<String>, String)> sec(Map<String, Object> ayarlar) async {
    SharedPreferences.setMockInitialValues(ayarlar);
    final secici = KelimeSecici();
    final liste = await secici.yukle();
    await secici.kaydet(liste.take(1));
    final prefs = await SharedPreferences.getInstance();
    final kayit = prefs.getKeys().singleWhere((k) => k.startsWith('kullanilan_kelimeler:'));
    return (anahtarlar(liste), kayit.split(':').last);
  }

  Future<void> bekle(Map<String, Object> ayarlar, String kategori, List<KelimeKarti> kartlar) async {
    final (kelimeler, kayitKategorisi) = await sec(ayarlar);
    expect(kayitKategorisi, kategori);
    expect(kelimeler, anahtarlar(kartlar));
  }

  test('Ücretsiz planda seçili ücretsiz kategori gelir', () async {
    await bekle({}, 'free_havuz', await KelimeDeposu.freeHavuz());
    await bekle(
      {'free_selected_category': 'cocuklar'},
      'free_cocuklar',
      await KelimeDeposu.freeCocuklar(),
    );
  });

  test('Ücretsiz plan, kayıtlı premium seçimini kullanamaz', () async {
    final (_, kategori) = await sec({'premium_selected_categories': ['spor']});
    expect(kategori, 'free_havuz');
  });

  test('Premium planda seçilen kategoriler, seçim yoksa tüm havuz gelir', () async {
    await bekle({'plan_type': 'premium'}, 'premium_havuz', await KelimeDeposu.premiumHavuz());
    await bekle(
      {'plan_type': 'premium', 'premium_selected_categories': ['spor', 'markalar']},
      'premium_PremiumKategori.markalar_PremiumKategori.spor',
      [...await KelimeDeposu.premiumSpor(), ...await KelimeDeposu.premiumMarkalar()],
    );
  });

  test('Premium kullanıcı ücretsiz kategori seçebilir', () async {
    final (_, kategori) = await sec({
      'plan_type': 'premium',
      'use_free_selection': true,
      'premium_selected_categories': ['spor'],
    });
    expect(kategori, 'free_havuz');
  });

  test('Gösterilen kelimeler sonraki oyunda en sona kalır', () async {
    SharedPreferences.setMockInitialValues({});
    final ilk = KelimeSecici();
    final gosterilen = (await ilk.yukle()).take(10).toList();
    await ilk.kaydet(gosterilen);

    final sonraki = await KelimeSecici().yukle();
    expect(anahtarlar(sonraki.skip(sonraki.length - 10)), anahtarlar(gosterilen));
  });

  test('Bütün kelimeler gösterildiyse kayıt sıfırlanır', () async {
    SharedPreferences.setMockInitialValues({});
    final ilk = KelimeSecici();
    await ilk.kaydet(await ilk.yukle());

    await KelimeSecici().yukle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('kullanilan_kelimeler:free_havuz'), isNull);
  });
}
