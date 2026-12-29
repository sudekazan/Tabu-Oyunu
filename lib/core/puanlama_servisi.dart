import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Biten oyunları sayar; 3. ve 10. oyundan sonra birer kez mağaza puanı ister.
///
/// Pencerenin gerçekten çıkıp çıkmayacağına işletim sistemi karar verir (iOS
/// yılda en fazla 3 kez gösterir) ve puan verilip verilmediğini bildirmez.
/// Puanlama hatası oyunu asla durdurmamalı; bu yüzden hatalar yutulur.
class PuanlamaServisi {
  PuanlamaServisi._();

  /// Sırasıyla birinci ve ikinci isteğin yapılacağı biten oyun sayıları.
  static const List<int> istekOyunlari = [3, 10];

  static const String _appStoreId = '6835619150';
  static const String _bitenOyunKey = 'puanlama_biten_oyun';
  static const String _istekSayisiKey = 'puanlama_istek_sayisi';

  /// Testlerde gerçek mağaza penceresi yerine çağrılır.
  @visibleForTesting
  static Future<void> Function()? istekOverride;

  /// Biten oyunu sayar. Puan isteme zamanı geldiyse true döner; istek
  /// kaçırılırsa (ör. ekrandan hemen çıkıldı) sonraki oyunda yine true olur.
  static Future<bool> oyunBitti() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int biten = (prefs.getInt(_bitenOyunKey) ?? 0) + 1;
      await prefs.setInt(_bitenOyunKey, biten);
      final int istek = prefs.getInt(_istekSayisiKey) ?? 0;
      return istek < istekOyunlari.length && biten >= istekOyunlari[istek];
    } catch (e) {
      debugPrint('PuanlamaServisi: oyun sayılamadı: $e');
      return false;
    }
  }

  /// Mağazanın uygulama içi puanlama penceresini ister.
  static Future<void> puanIste() async {
    try {
      final override = istekOverride;
      if (override == null && !await InAppReview.instance.isAvailable()) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_istekSayisiKey, (prefs.getInt(_istekSayisiKey) ?? 0) + 1);
      await (override ?? InAppReview.instance.requestReview)();
    } catch (e) {
      debugPrint('PuanlamaServisi: puan istenemedi: $e');
    }
  }

  /// Mağazanın yorum sayfasını açar; açılamazsa false döner.
  static Future<bool> yorumSayfasiniAc() async {
    try {
      await InAppReview.instance.openStoreListing(appStoreId: _appStoreId);
      return true;
    } catch (e) {
      debugPrint('PuanlamaServisi: mağaza açılamadı: $e');
      return false;
    }
  }
}
