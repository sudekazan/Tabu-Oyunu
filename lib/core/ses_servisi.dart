import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Oyun ekranındaki kısa ses efektleri.
enum OyunSesi {
  dogru('sounds/dogru.wav'),
  tabu('sounds/tabu.wav'),
  pas('sounds/pas.wav'),
  tik('sounds/tik.wav'),
  sureBitti('sounds/sure_bitti.wav');

  const OyunSesi(this.dosya);

  /// `assets/` klasörüne göre yol (audioplayers AssetSource bu öneki ekler).
  final String dosya;
}

/// Ses efektlerini çalan küçük servis.
///
/// Ses hatası (eksik eklenti, bozuk dosya, ses oturumu açılamaması vb.)
/// oyunu asla durdurmamalı; bu yüzden tüm çağrılar hatayı yutar.
/// Ses açık/kapalı tercihi SharedPreferences'ta tutulur, varsayılan açık.
class SesServisi {
  SesServisi._();

  static const String _sesAcikKey = 'oyun_ses_acik';

  static bool _sesAcik = true;
  static bool get sesAcik => _sesAcik;

  static bool _hazir = false;
  static final Map<OyunSesi, AudioPlayer> _oynaticilar = {};

  /// Testlerde gerçek ses eklentisine gitmemek için çalma işlemini değiştirir.
  @visibleForTesting
  static Future<void> Function(OyunSesi ses)? oynaticiOverride;

  /// Kayıtlı tercihi okur ve ses oturumunu hazırlar. Oyun ekranı açılırken
  /// bir kez çağrılır; tekrar çağrılması zararsızdır.
  static Future<bool> yukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _sesAcik = prefs.getBool(_sesAcikKey) ?? true;
    } catch (e) {
      debugPrint('SesServisi: tercih okunamadı: $e');
    }
    if (oynaticiOverride == null && !_hazir) {
      _hazir = true;
      try {
        // iOS'ta "ambient": sessiz anahtarına uyar, arka plandaki müziği
        // kesmez. Android'de oyun sesi olarak çalar, müziği durdurmaz.
        await AudioPlayer.global.setAudioContext(AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.game,
            contentType: AndroidContentType.sonification,
            audioFocus: AndroidAudioFocus.none,
          ),
        ));
      } catch (e) {
        debugPrint('SesServisi: ses oturumu ayarlanamadı: $e');
      }
    }
    return _sesAcik;
  }

  static Future<void> sesAcikAyarla(bool acik) async {
    _sesAcik = acik;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_sesAcikKey, acik);
    } catch (e) {
      debugPrint('SesServisi: tercih kaydedilemedi: $e');
    }
  }

  /// Ses açıksa verilen efekti çalar. Hata fırlatmaz, beklenmesi gerekmez.
  static Future<void> cal(OyunSesi ses) async {
    if (!_sesAcik) return;
    try {
      final override = oynaticiOverride;
      if (override != null) {
        await override(ses);
        return;
      }
      final oynatici = _oynaticilar.putIfAbsent(ses, () {
        final p = AudioPlayer();
        p.setReleaseMode(ReleaseMode.stop).catchError((_) {});
        return p;
      });
      // Aynı ses art arda çalınırsa (hızlı DOĞRU'lar) baştan başlasın.
      await oynatici.stop();
      await oynatici.play(AssetSource(ses.dosya), mode: PlayerMode.lowLatency);
    } catch (e) {
      debugPrint('SesServisi: ${ses.name} çalınamadı: $e');
    }
  }

  /// Oyun ekranı kapanırken oynatıcıları serbest bırakır.
  static Future<void> kapat() async {
    final liste = _oynaticilar.values.toList();
    _oynaticilar.clear();
    for (final p in liste) {
      try {
        await p.dispose();
      } catch (_) {}
    }
  }
}
