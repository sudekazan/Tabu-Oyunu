import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'plan_manager.dart';

/// [ReklamServisi]'nin uyması gereken arayüz. Testlerde gerçek AdMob SDK'sını
/// hiç yüklemeden sahte bir implementasyon enjekte edebilmek için var.
abstract class ReklamServisiBase {
  Future<void> initialize();

  /// Google'ın izin kuralları (ör. Avrupa'da GDPR) kullanıcının reklam
  /// iznini sonradan değiştirebileceği bir giriş noktası istiyorsa true.
  Future<bool> gizlilikSecenekleriGerekliMi();
  Future<void> gizlilikSecenekleriniGoster();
  Future<BannerAd?> createBannerAd();
  Future<InterstitialAd?> createTamSayfaReklam();
  Future<RewardedAd?> createOdulluReklam();
  Future<bool> pasHakkiReklamKullanildiMi();
  Future<void> pasHakkiReklamKullanildi();
  Future<void> pasHakkiReklamSifirla();
  Future<void> tamSayfaReklamGosterVeDevamEt(Future<void> Function() devamEt);
  Future<bool> pasIcinOdulluReklamGoster();
}

/// Gerçek AdMob tabanlı reklam servisi implementasyonu.
class AdMobReklamServisi implements ReklamServisiBase {
  // Google'ın herkese açık test reklam birimleri. Debug derlemede bunlar
  // kullanılır; kendi cihazında gerçek reklama tıklamak AdMob hesabını
  // askıya aldırabilir.
  static const String _testBannerAndroid = 'ca-app-pub-3940256099942544/6300978111';
  static const String _testTamSayfaAndroid = 'ca-app-pub-3940256099942544/1033173712';
  static const String _testOdulluAndroid = 'ca-app-pub-3940256099942544/5224354917';
  static const String _testBannerIos = 'ca-app-pub-3940256099942544/2934735716';
  static const String _testTamSayfaIos = 'ca-app-pub-3940256099942544/4411468910';
  static const String _testOdulluIos = 'ca-app-pub-3940256099942544/1712485313';

  // Gerçek AdMob reklam birimleri (bkz. ADMOB_KURULUM.md).
  static const String _bannerAndroid = 'ca-app-pub-2127302088980655/9402912295';
  static const String _tamSayfaAndroid = 'ca-app-pub-2127302088980655/6385581301';
  static const String _odulluAndroid = 'ca-app-pub-2127302088980655/9298970512';
  static const String _bannerIos = 'ca-app-pub-2127302088980655/6326975209';
  static const String _tamSayfaIos = 'ca-app-pub-2127302088980655/7104052011';
  static const String _odulluIos = 'ca-app-pub-2127302088980655/5264071324';

  /// Debug derlemede test reklamları, release derlemede gerçek reklamlar.
  static bool get _testReklamlari => kDebugMode;
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  String get bannerReklamId => _testReklamlari
      ? (_ios ? _testBannerIos : _testBannerAndroid)
      : (_ios ? _bannerIos : _bannerAndroid);
  String get tamSayfaReklamId => _testReklamlari
      ? (_ios ? _testTamSayfaIos : _testTamSayfaAndroid)
      : (_ios ? _tamSayfaIos : _tamSayfaAndroid);
  String get odulluReklamId => _testReklamlari
      ? (_ios ? _testOdulluIos : _testOdulluAndroid)
      : (_ios ? _odulluIos : _odulluAndroid);

  /// Reklam bu sürede yüklenmezse oyun beklemeden devam eder.
  static const Duration _yuklemeSuresi = Duration(seconds: 8);

  static const String _pasHakkiKullanildiKey = 'pas_hakki_reklam_kullanildi';

  Future<void>? _baslatma;
  bool _reklamIzni = false;

  /// Birden çok kez çağrılabilir; izin akışı ve SDK başlatma yalnızca bir
  /// kez çalışır. Reklam oluşturan her metot önce bunu bekler.
  @override
  Future<void> initialize() => _baslatma ??= _baslat();

  Future<void> _baslat() async {
    try {
      await _izinBilgisiniGuncelle();
      await _gerekirseIzinFormunuGoster();
    } catch (_) {
      // İzin akışı başarısız olsa da önceki oturumdan kalan izin geçerli
      // olabilir; aşağıda canRequestAds ile kontrol ediliyor.
    }

    try {
      _reklamIzni = await ConsentInformation.instance.canRequestAds();
      if (_reklamIzni) await MobileAds.instance.initialize();
    } catch (_) {
      _reklamIzni = false;
    }
  }

  Future<void> _izinBilgisiniGuncelle() {
    final tamam = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => tamam.complete(),
      (FormError hata) => tamam.complete(),
    );
    return tamam.future;
  }

  Future<void> _gerekirseIzinFormunuGoster() {
    final tamam = Completer<void>();
    ConsentForm.loadAndShowConsentFormIfRequired((FormError? hata) => tamam.complete());
    return tamam.future;
  }

  @override
  Future<bool> gizlilikSecenekleriGerekliMi() async {
    try {
      await initialize();
      final durum = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      return durum == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> gizlilikSecenekleriniGoster() async {
    final tamam = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((FormError? hata) => tamam.complete());
    await tamam.future;
    // Kullanıcı izni geri çekmiş ya da yeni vermiş olabilir.
    try {
      final oncekiIzin = _reklamIzni;
      _reklamIzni = await ConsentInformation.instance.canRequestAds();
      if (_reklamIzni && !oncekiIzin) await MobileAds.instance.initialize();
    } catch (_) {}
  }

  /// Reklam isteği yapılabilir mi: izin akışı bitti ve izin var.
  Future<bool> _reklamIstenebilir() async {
    await initialize();
    return _reklamIzni;
  }

  @override
  Future<BannerAd?> createBannerAd() async {
    final plan = await PlanManager.getPlan();
    if (plan == PlanType.premium) {
      return null; // Premium kullanıcılar için reklam yok
    }
    if (!await _reklamIstenebilir()) return null;

    return BannerAd(
      adUnitId: bannerReklamId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
        },
      ),
    );
  }

  @override
  Future<InterstitialAd?> createTamSayfaReklam() async {
    final plan = await PlanManager.getPlan();
    if (plan == PlanType.premium) {
      return null; // Premium kullanıcılar için reklam yok
    }
    if (!await _reklamIstenebilir()) return null;

    try {
      // load() yalnızca isteği başlatır; reklam callback ile gelir.
      // Sonucu beklemezsek reklam hiç gösterilmez.
      final yuklendi = Completer<InterstitialAd?>();
      await InterstitialAd.load(
        adUnitId: tamSayfaReklamId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (!yuklendi.isCompleted) yuklendi.complete(ad);
          },
          onAdFailedToLoad: (error) {
            if (!yuklendi.isCompleted) yuklendi.complete(null);
          },
        ),
      );
      return await yuklendi.future.timeout(_yuklemeSuresi, onTimeout: () => null);
    } catch (e) {
      return null;
    }
  }

  @override
  Future<RewardedAd?> createOdulluReklam() async {
    final plan = await PlanManager.getPlan();
    if (plan == PlanType.premium) {
      return null; // Premium kullanıcılar için reklam yok
    }
    if (!await _reklamIstenebilir()) return null;

    try {
      final yuklendi = Completer<RewardedAd?>();
      await RewardedAd.load(
        adUnitId: odulluReklamId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (!yuklendi.isCompleted) yuklendi.complete(ad);
          },
          onAdFailedToLoad: (error) {
            if (!yuklendi.isCompleted) yuklendi.complete(null);
          },
        ),
      );
      return await yuklendi.future.timeout(_yuklemeSuresi, onTimeout: () => null);
    } catch (e) {
      return null;
    }
  }

  @override
  Future<bool> pasHakkiReklamKullanildiMi() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_pasHakkiKullanildiKey) ?? false;
  }

  @override
  Future<void> pasHakkiReklamKullanildi() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pasHakkiKullanildiKey, true);
  }

  @override
  Future<void> pasHakkiReklamSifirla() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pasHakkiKullanildiKey, false);
  }

  @override
  Future<void> tamSayfaReklamGosterVeDevamEt(Future<void> Function() devamEt) async {
    final plan = await PlanManager.getPlan();
    if (plan == PlanType.premium) {
      await devamEt();
      return;
    }

    final InterstitialAd? ad = await createTamSayfaReklam();
    if (ad == null) {
      await devamEt();
      return;
    }

    final Completer<void> tamamlandi = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        if (!tamamlandi.isCompleted) tamamlandi.complete();
      },
      onAdFailedToShowFullScreenContent: (a, error) {
        a.dispose();
        if (!tamamlandi.isCompleted) tamamlandi.complete();
      },
    );
    await ad.show();
    await tamamlandi.future;
    await devamEt();
  }

  @override
  Future<bool> pasIcinOdulluReklamGoster() async {
    final plan = await PlanManager.getPlan();
    if (plan == PlanType.premium) return false;

    final bool kullanildi = await pasHakkiReklamKullanildiMi();
    if (kullanildi) return false;

    final RewardedAd? rewardedAd = await createOdulluReklam();
    if (rewardedAd == null) return false;

    bool odulKazanildi = false;
    final Completer<void> tamamlandi = Completer<void>();

    rewardedAd.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!tamamlandi.isCompleted) tamamlandi.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!tamamlandi.isCompleted) tamamlandi.complete();
      },
    );

    await rewardedAd.show(
      onUserEarnedReward: (ad, reward) {
        odulKazanildi = true;
        pasHakkiReklamKullanildi();
      },
    );

    await tamamlandi.future;
    return odulKazanildi;
  }
}

/// Reklam işlemleri için statik kolaylık cephesi (facade).
///
/// Çağrı noktaları önceden olduğu gibi `ReklamServisi.createBannerAd()` gibi
/// statik metotları kullanmaya devam eder. Testlerde gerçek AdMob SDK'sını
/// yüklemeden `ReklamServisi.instance = SahteReklamServisi();` ile tüm
/// davranış değiştirilebilir.
class ReklamServisi {
  ReklamServisi._();

  static ReklamServisiBase instance = AdMobReklamServisi();

  static Future<void> initialize() => instance.initialize();
  static Future<bool> gizlilikSecenekleriGerekliMi() => instance.gizlilikSecenekleriGerekliMi();
  static Future<void> gizlilikSecenekleriniGoster() => instance.gizlilikSecenekleriniGoster();
  static Future<BannerAd?> createBannerAd() => instance.createBannerAd();
  static Future<InterstitialAd?> createTamSayfaReklam() => instance.createTamSayfaReklam();
  static Future<RewardedAd?> createOdulluReklam() => instance.createOdulluReklam();
  static Future<bool> pasHakkiReklamKullanildiMi() => instance.pasHakkiReklamKullanildiMi();
  static Future<void> pasHakkiReklamKullanildi() => instance.pasHakkiReklamKullanildi();
  static Future<void> pasHakkiReklamSifirla() => instance.pasHakkiReklamSifirla();

  static Future<void> tamSayfaReklamGosterVeDevamEt(Future<void> Function() devamEt) =>
      instance.tamSayfaReklamGosterVeDevamEt(devamEt);

  static Future<bool> pasIcinOdulluReklamGoster() => instance.pasIcinOdulluReklamGoster();
}
