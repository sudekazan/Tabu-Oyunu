import 'package:shared_preferences/shared_preferences.dart';

import '../core/plan_manager.dart';
import 'kelime_deposu.dart';
import 'kelime_karti.dart';
import 'premium/kategoriler/index.dart';

/// Oyunda çıkacak kelimeleri plana ve seçili kategoriye göre hazırlar,
/// gösterilen kelimeleri sonraki oyunlar için saklar.
class KelimeSecici {
  // Eski sürümlerin sıra numarasıyla tuttuğu kayıt; açılışta silinir.
  static const String _eskiIndeksAnahtari = 'kullanilan_indeksler';
  // "Gösterilmiş kelime" takibi kategoriye özel tutulur.
  static const String _kullanilanKelimelerAnahtari = 'kullanilan_kelimeler';

  String _kategori = 'free_havuz';
  String get _kayitAnahtari => '$_kullanilanKelimelerAnahtari:$_kategori';

  /// Önceki oyunlarda gösterilmiş kelimelerin anahtarları.
  final Set<String> _oncekiler = {};

  /// Karışık kelime listesini döndürür; daha önce görülmemiş kelimeler
  /// başta gelir.
  ///
  /// Gösterilen kelimeler kelimenin kendisiyle saklanır: liste her oyunda
  /// yeniden karıştırıldığı için sıra numarası işe yaramaz.
  Future<List<KelimeKarti>> yukle() async {
    final (:kategori, :liste) = await _seciliListe();
    _kategori = kategori;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_eskiIndeksAnahtari:$kategori');
    _oncekiler
      ..clear()
      ..addAll(prefs.getStringList(_kayitAnahtari) ?? const []);

    final sirali = gorulmemisleriOneAl(liste, _oncekiler);
    if (sirali.sifirlandi) {
      _oncekiler.clear();
      await prefs.remove(_kayitAnahtari);
    }
    return sirali.liste;
  }

  /// Bu oyunda [gosterilenler]i, önceki oyunlardan kalanlarla birlikte
  /// kaydeder.
  Future<void> kaydet(Iterable<KelimeKarti> gosterilenler) async {
    final Set<String> kullanilanlar = {
      ..._oncekiler,
      for (final kart in gosterilenler) KelimeDeposu.kelimeAnahtari(kart.kelime),
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kayitAnahtari, kullanilanlar.toList());
  }

  Future<({String kategori, List<KelimeKarti> liste})> _seciliListe() async {
    final bool premium = await PlanManager.getPlan() == PlanType.premium;

    // Premium kullanıcı da ücretsiz bir kategori seçmiş olabilir.
    if (!premium || await PlanCategories.getUseFreeSelection()) {
      return switch (await PlanCategories.getSelectedFreeCategory()) {
        FreeKategori.cocuklar => (kategori: 'free_cocuklar', liste: await karisikFreeCocuklar()),
        FreeKategori.freeHavuz => (kategori: 'free_havuz', liste: await karisikFreeKelimeler()),
      };
    }

    final Set<PremiumKategori> secilen = await PlanCategories.getSelectedPremiumCategories();
    if (secilen.isEmpty) {
      return (kategori: 'premium_havuz', liste: await karisikPremiumHavuz());
    }
    final List<String> adlar = secilen.map((k) => k.toString()).toList()..sort();
    return (
      kategori: 'premium_${adlar.join('_')}',
      liste: await karisikPremiumKategorilerinden(secilen),
    );
  }
}
