import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../core/app_routes.dart';
import '../core/game_engine.dart';

import 'sonuc_sayfasi.dart';
import 'dart:async';
import 'ayarlar_screens.dart';
import '../data/kelimeler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/plan_manager.dart';
import '../core/reklam_servisi.dart';
import '../core/ses_servisi.dart';
import '../data/kelime_deposu.dart';
import '../data/premium/kategoriler/index.dart';

class OyunSayfasi extends StatefulWidget {
  final String takim1Adi;
  final String takim2Adi;
  final int oyunSuresi;
  final int pasHakki;
  final int bitisPuani;

  /// Yalnızca testler için: verilirse kelimeler asset'ten yüklenmez, bu
  /// liste kullanılır.
  @visibleForTesting
  final List<KelimeKarti>? testKartlari;

  const OyunSayfasi({
    super.key,
    required this.takim1Adi,
    required this.takim2Adi,
    required this.oyunSuresi,
    required this.pasHakki,
    required this.bitisPuani,
    this.testKartlari,
  });

  @override
  State<OyunSayfasi> createState() => _OyunSayfasiState();
}

class _OyunSayfasiState extends State<OyunSayfasi>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  Timer? _timer;
  late int _kalanSure;
  late bool _oyunAktif;

  // Tur sürerken duraklatıldı mı? Duraklatılınca süre durur, kart gizlenir
  // (rakip takım kelimeyi görmesin) ve aksiyon butonları kapanır. Tur ancak
  // kullanıcı "Devam Et"e basınca sürer.
  bool _duraklatildi = false;
  bool _sesAcik = SesServisi.sesAcik;

  // Tur başlamadan önceki "hazır mısınız" aşaması: kart gizli, anlatıcı
  // telefonu alıp kendisi başlatır.
  bool _hazirBekleniyor = true;
  // En az bir tur başladı mı? (Çıkarken onay sormak ve buton metni için.)
  bool _ilkTurBasladi = false;
  // Tur/oyun sonunda reklam yüklenirken bekleme göstergesi çıkar.
  bool _reklamYukleniyor = false;

  /// Tur aktif ve duraklatılmamışsa DOĞRU/PAS/TABU basılabilir.
  bool get _turSuruyor => _oyunAktif && !_duraklatildi;

  // Skor, kelime döngüsü ve pas hakkı mantığı artık GameEngine'de; bu sınıf
  // sadece UI, zamanlayıcı, animasyon ve reklam/dialog orkestrasyonundan
  // sorumlu. Aşağıdaki getter'lar build() ve diğer UI kodu hiç değişmeden
  // çalışabilsin diye engine'e yönlendirme yapıyor.
  late GameEngine _engine;
  List<KelimeKarti> get _kartlar => _engine.kartlar;
  int get _mevcutKelimeIndex => _engine.mevcutKelimeIndex;
  int get _aktifTakimIndex => _engine.aktifTakimIndex;
  int get _takim1Skor => _engine.takim1Skor;
  int get _takim2Skor => _engine.takim2Skor;
  int get _takim1ToplamSkor => _engine.takim1ToplamSkor;
  int get _takim2ToplamSkor => _engine.takim2ToplamSkor;
  int get _kalanPasHakki => _engine.kalanPasHakki;
  List<String> get _turDogruKelimeler => _engine.turDogruKelimeler;
  List<String> get _turPasKelimeler => _engine.turPasKelimeler;
  List<String> get _turTabuKelimeler => _engine.turTabuKelimeler;
  Set<int> get _kullanilanIndeksler => _engine.kullanilanIndeksler;

  // Eski sürümlerin sıra numarasıyla tuttuğu kayıt; açılışta silinir.
  static const String _eskiIndeksAnahtari = 'kullanilan_indeksler';
  // "Gösterilmiş kelime" takibi kategoriye özel tutulur.
  static const String _kullanilanKelimelerAnahtari = 'kullanilan_kelimeler';
  String _kelimeKategoriKey = 'free_havuz';
  String get _kullanilanKelimelerPrefsKey => '$_kullanilanKelimelerAnahtari:$_kelimeKategoriKey';

  /// Önceki oyunlarda gösterilmiş kelimelerin anahtarları.
  final Set<String> _oncekiKullanilanlar = {};

  late AnimationController _pulseController;
  late AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SesServisi.yukle().then((acik) {
      if (mounted) setState(() => _sesAcik = acik);
    });
    // Free kullanıcılar için sınırsız pas hakkı verilmesin
    final int baslangicPasHakki = (widget.pasHakki >= 999999 && !_isPremiumUser) ? 3 : widget.pasHakki;
    _engine = GameEngine(
      takim1Adi: widget.takim1Adi,
      takim2Adi: widget.takim2Adi,
      oyunSuresi: widget.oyunSuresi,
      bitisPuani: widget.bitisPuani,
      baslangicPasHakki: baslangicPasHakki,
    );

    // Kelimeleri plan tipine göre yükle
    final testKartlari = widget.testKartlari;
    if (testKartlari != null) {
      _engine.kartlariDegistir(testKartlari);
    } else {
      _yukleKelimeler();
    }

    _kalanSure = widget.oyunSuresi;
    _oyunAktif = false;

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    // Animasyon performansını optimize et
    _pulseController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _pulseController.reset();
      }
    });
    
    _shakeController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _shakeController.reset();
      }
    });
    
    // Plan kontrolü yap
    _checkPlan();
  }

  Future<void> _yukleKelimeler() async {
    final PlanType plan = await PlanManager.getPlan();
    List<KelimeKarti> liste;
    String kategoriKey;
    if (plan == PlanType.premium) {
      final bool useFree = await PlanCategories.getUseFreeSelection();
      if (useFree) {
        final FreeKategori freeCat = await PlanCategories.getSelectedFreeCategory();
        if (freeCat == FreeKategori.cocuklar) {
          liste = await karisikFreeCocuklar();
          kategoriKey = 'free_cocuklar';
        } else {
          liste = await karisikFreeKelimeler();
          kategoriKey = 'free_havuz';
        }
      } else {
        final Set<PremiumKategori> selected = await PlanCategories.getSelectedPremiumCategories();
        if (selected.isNotEmpty) {
          liste = await karisikPremiumKategorilerinden(selected);
          final List<String> adlar = selected.map((k) => k.toString()).toList()..sort();
          kategoriKey = 'premium_${adlar.join('_')}';
        } else {
          liste = await karisikPremiumHavuz(); // Premium havuz için sadece premium kelimeler
          kategoriKey = 'premium_havuz';
        }
      }
    } else {
      final FreeKategori freeCat = await PlanCategories.getSelectedFreeCategory();
      if (freeCat == FreeKategori.cocuklar) {
        liste = await karisikFreeCocuklar();
        kategoriKey = 'free_cocuklar';
      } else {
        liste = await karisikFreeKelimeler();
        kategoriKey = 'free_havuz';
      }
    }
    _kelimeKategoriKey = kategoriKey;
    // Önceki oyunlarda gösterilen kelimeler kelimenin kendisiyle saklanır
    // (liste her oyunda yeniden karıştırıldığı için sıra numarası işe
    // yaramaz). Görülmemiş kelimeler listenin başına alınır.
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_eskiIndeksAnahtari:$kategoriKey');
    _oncekiKullanilanlar
      ..clear()
      ..addAll(prefs.getStringList(_kullanilanKelimelerPrefsKey) ?? const []);
    final sirali = gorulmemisleriOneAl(liste, _oncekiKullanilanlar);
    if (sirali.sifirlandi) {
      _oncekiKullanilanlar.clear();
      await prefs.remove(_kullanilanKelimelerPrefsKey);
    }
    if (mounted) {
      setState(() {
        _engine.kartlariDegistir(sirali.liste);
        _engine.kullanilanIndeksler.clear();
      });
    }
  }

  /// Bu oyunda gösterilen kelimeleri, önceki oyunlardan kalanlarla birlikte
  /// kaydeder.
  Future<void> _kaydetKullanilanIndeksler() async {
    if (widget.testKartlari != null) return;
    final Set<String> kullanilanlar = {
      ..._oncekiKullanilanlar,
      for (final int i in _kullanilanIndeksler)
        if (i < _kartlar.length) KelimeDeposu.kelimeAnahtari(_kartlar[i].kelime),
    };
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kullanilanKelimelerPrefsKey, kullanilanlar.toList());
  }
  
  // Responsive tasarım için ekran boyutlarını al
  Size get _screenSize => MediaQuery.of(context).size;
  double get _screenWidth => _screenSize.width;
  double get _screenHeight => _screenSize.height;
  bool get _isSmallScreen => _screenWidth < 360;
  bool get _isMediumScreen => _screenWidth >= 360 && _screenWidth < 600;

  // Responsive padding ve margin değerleri
  EdgeInsets get _responsivePadding => EdgeInsets.symmetric(
    horizontal: _isSmallScreen ? 12.0 : _isMediumScreen ? 16.0 : 20.0,
    vertical: _isSmallScreen ? 8.0 : _isMediumScreen ? 12.0 : 16.0,
  );
  bool get _isUnlimitedPass => widget.pasHakki >= 999999;
  
  // Plan kontrolü için ayrı bir değişken
  bool _isPremiumUser = false;
  
  // Reklam izleme durumu için değişken
  bool _reklamIzlenmeyiBekliyor = false;

  /// Reklamla ekstra pas ("PAS +1") yalnızca ücretsiz kullanıcıya, turda bir
  /// kez sunulur. Premium'da seçilen pas sınırı kesindir.
  bool get _ekstraPasSunulur =>
      !_isPremiumUser && _kalanPasHakki <= 0 && !_reklamIzlenmeyiBekliyor;

  /// Bu turda artık hiç pas geçilemez; düğme pasif "PAS" olarak görünür.
  bool get _pasBitti =>
      _reklamIzlenmeyiBekliyor || (_kalanPasHakki <= 0 && !_ekstraPasSunulur);
  
  // Plan kontrolü yap
  Future<void> _checkPlan() async {
    final PlanType plan = await PlanManager.getPlan();
    if (mounted) {
      setState(() {
        _isPremiumUser = plan == PlanType.premium;

        // Free kullanıcılar için sınırsız pas hakkı verilmesin
        if (widget.pasHakki >= 999999 && plan == PlanType.free) {
          _engine.kalanPasHakki = 3; // Varsayılan pas hakkı
        }
      });
    }
  }
  
  // Cihaz boyutuna orantılı sabit font (kelime uzunluğundan bağımsız)
  double _getKelimeFontSize(String kelime) {
    final double baseFactor = _isSmallScreen ? 0.11 : _isMediumScreen ? 0.12 : 0.13;
    double baseSize = _screenHeight * baseFactor;
    return baseSize.clamp(36.0, 76.0);
  }

  /// Ana kelimeyi kartın genişliğine sığdırır. Önce tek satırda küçültmeyi
  /// dener ("Sırt Çantası" gibi iki kelimeler bölünmesin); çok uzun ifadelerde
  /// kelime aralarından 2 satıra bölünür. Her durumda en uzun tek kelime bir
  /// satıra sığacak kadar küçültülür, böylece "Kütüphane"nin son harfi gibi
  /// kelime ortasından alta kayma olmaz.
  Widget _kelimeYazisi(String kelime, double maxWidth) {
    final double tabanFont = _getKelimeFontSize(kelime);
    TextStyle stil(double fs) => AppTheme.heading(fontSize: fs, color: AppColors.primary);
    double genislik(String metin, double fs) {
      final tp = TextPainter(
        text: TextSpan(text: metin, style: stil(fs)),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      return tp.width;
    }

    // Ölçümde ufak yuvarlama farklarına karşı küçük bir pay bırak.
    final double kullanilabilir = maxWidth * 0.96;
    final double tekSatirGenislik = genislik(kelime, tabanFont);
    final double tekSatirFont = tekSatirGenislik <= kullanilabilir
        ? tabanFont
        : tabanFont * kullanilabilir / tekSatirGenislik;

    final List<String> parcalar = kelime.split(' ');
    final bool tekSatir = parcalar.length == 1 || tekSatirFont >= tabanFont * 0.6;

    double font;
    if (tekSatir) {
      font = tekSatirFont;
    } else {
      final double enUzun = parcalar
          .map((p) => genislik(p, tabanFont))
          .reduce((a, b) => a > b ? a : b);
      font = enUzun <= kullanilabilir ? tabanFont : tabanFont * kullanilabilir / enUzun;
      // Üç ve daha fazla kelimeli ifadeler 2 satıra sığana kadar küçült.
      for (int i = 0; i < 10; i++) {
        final tp = TextPainter(
          text: TextSpan(text: kelime, style: stil(font)),
          maxLines: 2,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: kullanilabilir);
        if (!tp.didExceedMaxLines) break;
        font *= 0.9;
      }
    }

    return SizedBox(
      width: maxWidth,
      child: Text(
        kelime,
        key: ValueKey(_mevcutKelimeIndex),
        textAlign: TextAlign.center,
        maxLines: tekSatir ? 1 : 2,
        softWrap: !tekSatir,
        overflow: TextOverflow.ellipsis,
        style: stil(font),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    SesServisi.kapat();
    
    // Animasyon controller'ları güvenli şekilde dispose et
    if (_pulseController.isAnimating) {
      _pulseController.stop();
    }
    _pulseController.dispose();
    
    if (_shakeController.isAnimating) {
      _shakeController.stop();
    }
    _shakeController.dispose();
    
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Arka plana geçince (veya bildirim merkezi/çağrı gibi bir şey öne
    // gelince) tur kendiliğinden duraklar. Geri gelince otomatik başlamaz;
    // oyuncular hazır olunca "Devam Et"e basar.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _duraklat();
    }
  }

  /// Tur sürüyorsa süreyi durdurur ve kartı gizler. Tur aktif değilse (tur
  /// sonu ekranı, reklam, oyun başlamadı) hiçbir şey yapmaz. Duraklatma
  /// yapıldıysa `true` döner.
  bool _duraklat() {
    if (!_turSuruyor) return false;
    _timer?.cancel();
    setState(() => _duraklatildi = true);
    return true;
  }

  void _devamEt() {
    if (!_oyunAktif || !_duraklatildi) return;
    setState(() => _duraklatildi = false);
    _baslatTimer();
  }

  void _sesiDegistir() {
    final bool yeni = !_sesAcik;
    setState(() => _sesAcik = yeni);
    SesServisi.sesAcikAyarla(yeni);
  }

  void _oyunuBaslat() {
    if (_kartlar.isEmpty || _oyunAktif) return;
    setState(() {
      _oyunAktif = true;
      _hazirBekleniyor = false;
      _ilkTurBasladi = true;
      _duraklatildi = false;
      _turDogruKelimeler.clear();
      _turPasKelimeler.clear();
      _turTabuKelimeler.clear();
      // İlk kelimeyi kullanılmış olarak işaretle
      _engine.ilkKelimeyiIsaretle();
    });
    _kaydetKullanilanIndeksler();
    _baslatTimer();
  }

  void _baslatTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_kalanSure > 0) {
        setState(() => _kalanSure--);
        // Son 5 saniyede her saniye tık sesi ve hafif titreşim.
        if (_kalanSure > 0 && _kalanSure <= 5) {
          HapticFeedback.lightImpact();
          SesServisi.cal(OyunSesi.tik);
        }
      }
      if (_kalanSure <= 0) {
        _turBitir();
      }
    });
  }

  void _turBitir() {
    _timer?.cancel();
    HapticFeedback.heavyImpact();
    SesServisi.cal(OyunSesi.sureBitti);
    setState(() {
      _oyunAktif = false;
      _duraklatildi = false;
    });
    
    // Premium kullanıcılar için ödüllü reklam yok
    if (_isPremiumUser) {
      setState(() {
        _reklamIzlenmeyiBekliyor = false;
      });
      _gosterTurSonuSheet();
      return;
    }
    
    // Eğer reklam izleme bekleniyorsa, önce reklamı göster
    if (_reklamIzlenmeyiBekliyor) {
      setState(() => _reklamYukleniyor = true);
      _showOdulluReklam().then((_) {
        if (!mounted) return;
        setState(() => _reklamYukleniyor = false);
        _gosterTurSonuSheet();
      });
    } else {
      _gosterTurSonuSheet();
    }
  }

  void _oyunuBitir() async {
    _timer?.cancel();
    setState(() {
      _oyunAktif = false;
      _duraklatildi = false;
      _reklamYukleniyor = true;
    });
    // Toplam skorlar tur içinde anlık güncellendiği için burada ekleme yapılmıyor

    // Free kullanıcılar için oyun bitiminde interstitial reklam göster, sonra sonuç ekranına geç
    await ReklamServisi.tamSayfaReklamGosterVeDevamEt(() async {
      if (mounted) _navigateToResult();
    });
  }

  void _navigateToResult() {
    Navigator.of(context).pushReplacement(
      AppRoutes.slide(
        SonucSayfasi(
          takim1Adi: widget.takim1Adi,
          takim2Adi: widget.takim2Adi,
          takim1Skor: _takim1ToplamSkor,
          takim2Skor: _takim2ToplamSkor,
        ),
      ),
    );
  }

  void _dogruCevap() {
    // Bitiş puanına ulaşılsa bile tur süre dolana kadar sürer; oyunun bitip
    // bitmediğine tur sonu ekranında bakılır (bkz. _gosterTurSonuSheet).
    if (!_turSuruyor) return;
    HapticFeedback.lightImpact();
    SesServisi.cal(OyunSesi.dogru);
    setState(() {
      _engine.dogruCevapVer();
    });
    _kaydetKullanilanIndeksler();
    _pulseController.forward().then((_) => _pulseController.reset());
  }

  void _pasGeriBildirimi() {
    HapticFeedback.selectionClick();
    SesServisi.cal(OyunSesi.pas);
  }

  void _pas() async {
    if (!_turSuruyor) return;
    // Free kullanıcılar için sınırsız pas kontrolü
    if (_isUnlimitedPass && !_isPremiumUser) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).unlimitedPassPremiumOnly),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    // Premium kullanıcılar için sınırsız pas
    if (_isPremiumUser && _isUnlimitedPass) {
      _pasGeriBildirimi();
      setState(() {
        _engine.sinirsizPasKullan();
      });
      _kaydetKullanilanIndeksler();
      return;
    }

    if (_engine.pasHakkiVarMi) {
      // Normal pas hakkı kullan
      _pasGeriBildirimi();
      setState(() {
        _engine.pasKullan();
      });
      _kaydetKullanilanIndeksler();
      return;
    }

    // Premium kullanıcılar için ödüllü reklam yok
    if (_isPremiumUser) {
      return;
    }

    // Pas hakkı bitti, reklam izleme durumunu kontrol et
    if (_reklamIzlenmeyiBekliyor) {
      // Zaten reklam izleme bekleniyor, hiçbir şey yapma
      return;
    }

    // İlk kez ekstra pas hakkı isteniyor: butona basınca sürpriz bir şekilde
    // reklam moduna geçmek yerine önce kullanıcıya ne olacağını açıklayalım.
    final bool? reklamIzlemekIstiyor = await _showEkstraPasOnayi();
    if (reklamIzlemekIstiyor != true || !mounted) return;
    // Diyalog açıkken süre biterse tur sonlanmış olabilir.
    if (!_turSuruyor) return;

    _pasGeriBildirimi();
    setState(() {
      _reklamIzlenmeyiBekliyor = true; // Reklam izleme durumunu işaretle
      _engine.ekstraPasHakkiVer(); // 1 ekstra pas hakkı ver
    });
    _kaydetKullanilanIndeksler();
  }

  // Pas hakkı bittiğinde ekstra pas için reklam izlemeyi onaylatan diyalog.
  // Reklamın kendisi turun sonunda gösterilir; burada sadece kullanıcıyı
  // önceden bilgilendiriyoruz ("PAS +1" butonuna basınca aniden reklam
  // moduna geçilmesi kafa karıştırıcıydı).
  Future<bool?> _showEkstraPasOnayi() {
    return showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: AppTheme.clayDecoration(
            background: AppColors.primary,
            borderColor: AppColors.primaryDark,
            shadowColor: AppColors.primaryDark,
            radius: 24,
            borderWidth: 4,
            shadowOffset: 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.play_circle, color: Colors.white, size: 32),
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).gameNoPassTitle,
                style: AppTheme.heading(fontSize: 20),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context).gameNoPassBody,
                style: AppTheme.body(fontSize: 15, color: Colors.white.withValues(alpha: 0.9)),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Colors.white, width: 2),
                        ),
                      ),
                      child: Text(AppLocalizations.of(context).commonCancel, style: AppTheme.heading(fontSize: 15)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      // Ink yerine Container + Material/InkWell: Ink en yakın
                      // üst Material'a çizdiği için dialog gibi kendi
                      // Material katmanı olan yerlerde yanlış konumda
                      // çizilebiliyordu.
                      decoration: AppTheme.clayDecoration(
                        background: Colors.white,
                        borderColor: AppColors.primaryDark,
                        shadowColor: AppColors.primaryDark,
                        radius: 12,
                        borderWidth: 2.5,
                        shadowOffset: 3,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pop(context, true),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: Text(AppLocalizations.of(context).gameWatchAd, style: AppTheme.heading(fontSize: 14, color: AppColors.primary)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // Ödüllü reklam göster
  Future<void> _showOdulluReklam() async {
    // Ekstra pas hakkı zaten _pas() içinde verilmişti; burada sadece reklamı
    // gösterip "reklam izleme bekleniyor" bayrağını kapatıyoruz.
    await ReklamServisi.pasIcinOdulluReklamGoster();
    if (mounted) {
      setState(() {
        _reklamIzlenmeyiBekliyor = false;
      });
    }
  }

  void _tabu() {
    if (!_turSuruyor) return;
    HapticFeedback.heavyImpact();
    SesServisi.cal(OyunSesi.tabu);
    setState(() {
      _engine.tabuCezasiUygula();
    });
    _kaydetKullanilanIndeksler();
    _shakeController.forward().then((_) => _shakeController.reset());
  }

  void _gosterTurSonuSheet() {
    if (!mounted) return;
    // Bitiş puanına bu turda ulaşıldıysa oyun burada, tur bittikten sonra
    // biter.
    final bool oyunBitti = _engine.oyunBittiMi;
    final String oynayanTakim = _aktifTakimIndex == 0 ? widget.takim1Adi : widget.takim2Adi;
    final String siradakiTakim = _aktifTakimIndex == 0 ? widget.takim2Adi : widget.takim1Adi;
    final int turPuani = _aktifTakimIndex == 0 ? _takim1Skor : _takim2Skor;
    final int oynayanToplam = _aktifTakimIndex == 0 ? _takim1ToplamSkor : _takim2ToplamSkor;
    final bool kelimeYok =
        _turDogruKelimeler.isEmpty && _turTabuKelimeler.isEmpty && _turPasKelimeler.isEmpty;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        // Geri tuşu bu ekranı kapatıp oyunu yarım bırakmasın; devam etmenin
        // tek yolu alttaki buton.
        return PopScope(
          canPop: false,
          child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Başlık: hangi takımın turu bitti
                          Row(
                            children: [
                              Icon(Icons.timer_off, color: AppColors.secondary, size: 28),
                              const SizedBox(width: 8),
                              Text(l10n.gameRoundOver, style: AppTheme.heading(fontSize: 24, color: AppColors.primary)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(l10n.gameRoundOverScores(oynayanTakim), style: AppTheme.body(fontSize: 15, color: Colors.grey[700]!)),
                          const SizedBox(height: 16),
                          _buildTurOzetiKarti(l10n, turPuani),
                          const SizedBox(height: 20),
                          // Toplam skor ve hedefe ne kadar kaldığı
                          Row(
                            children: [
                              Text(l10n.gameTotalScore, style: AppTheme.heading(fontSize: 17, color: AppColors.primary)),
                              const Spacer(),
                              Text(l10n.gameTargetScore(widget.bitisPuani), style: AppTheme.body(fontSize: 14, color: Colors.grey[600]!)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildTurSonuTakimSatiri(widget.takim1Adi, _takim1ToplamSkor, _aktifTakimIndex == 0),
                          const SizedBox(height: 8),
                          _buildTurSonuTakimSatiri(widget.takim2Adi, _takim2ToplamSkor, _aktifTakimIndex == 1),
                          const SizedBox(height: 20),
                          // Bu turun kelimeleri
                          if (kelimeYok)
                            Text(l10n.gameNoWordsThisRound, style: AppTheme.body(fontSize: 14, color: Colors.grey[600]!))
                          else ...[
                            _buildKelimeGrubu(l10n.gameCorrectWords, _turDogruKelimeler, Icons.check_circle, Colors.green),
                            _buildKelimeGrubu(l10n.gameTabooWords, _turTabuKelimeler, Icons.block, Colors.red),
                            _buildKelimeGrubu(l10n.gamePassedWords, _turPasKelimeler, Icons.skip_next, Colors.orange),
                          ],
                        ],
                      ),
                    ),
                  ),
                  // Sıradaki adım: kim başlıyor ya da oyun bitti
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          oyunBitti
                              ? l10n.gameOverHint(oynayanTakim, oynayanToplam)
                              : l10n.gameNextTeamHint(siradakiTakim),
                          style: AppTheme.body(fontSize: 14, color: Colors.grey[800]!),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 54,
                          child: Container(
                            // Ink yerine Container + Material/InkWell (ghost render
                            // sorunu için bkz. yukarıdaki açıklama).
                            decoration: AppTheme.clayDecoration(
                              background: oyunBitti ? AppColors.secondary : AppColors.primary,
                              borderColor: oyunBitti ? AppColors.secondaryDark : AppColors.primaryDark,
                              shadowColor: oyunBitti ? AppColors.secondaryDark : AppColors.primaryDark,
                              radius: 16,
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  if (oyunBitti) {
                                    _oyunuBitir();
                                  } else {
                                    _sirayiDigerTakimaBaslat();
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(oyunBitti ? Icons.emoji_events : Icons.play_arrow_rounded, color: Colors.white),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          oyunBitti ? l10n.gameSeeResults : l10n.gameTeamStarts(siradakiTakim),
                                          style: AppTheme.heading(fontSize: 17),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  /// Tur sonu ekranındaki "bu turun puanı" kartı: büyük puan ve
  /// doğru/tabu/pas sayıları, altında puanın nasıl hesaplandığı.
  Widget _buildTurOzetiKarti(AppLocalizations l10n, int turPuani) {
    final String puanYazisi = turPuani > 0 ? '+$turPuani' : '$turPuani';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.clayDecoration(
        background: AppColors.primarySoft,
        borderColor: AppColors.primary,
        shadowColor: AppColors.primary,
        radius: 18,
        borderWidth: 2,
        shadowOffset: 3,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.gameRoundPointsLabel, style: AppTheme.body(fontSize: 14, color: AppColors.primaryDark)),
                    Text(puanYazisi, style: AppTheme.heading(fontSize: 40, color: AppColors.primary)),
                  ],
                ),
              ),
              _buildTurSayaci(l10n.gameStatCorrect, _turDogruKelimeler.length, Colors.green.shade700),
              const SizedBox(width: 8),
              _buildTurSayaci(l10n.gameStatTaboo, _turTabuKelimeler.length, Colors.red.shade700),
              const SizedBox(width: 8),
              _buildTurSayaci(l10n.gameStatPass, _turPasKelimeler.length, Colors.orange.shade800),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.gameRoundPointsHint,
            style: AppTheme.body(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.primaryDark.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }

  Widget _buildTurSayaci(String etiket, int adet, Color renk) {
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: renk.withValues(alpha: 0.5), width: 2),
      ),
      child: Column(
        children: [
          Text('$adet', style: AppTheme.heading(fontSize: 20, color: renk)),
          Text(etiket, style: AppTheme.body(fontSize: 12, color: renk)),
        ],
      ),
    );
  }

  /// Tur sonu ekranında bir takımın toplam skoru ve hedefe ilerlemesi.
  Widget _buildTurSonuTakimSatiri(String takimAdi, int toplamSkor, bool oynayan) {
    final l10n = AppLocalizations.of(context);
    final int hedef = widget.bitisPuani;
    final bool ulasti = toplamSkor >= hedef;
    final double oran = hedef <= 0 ? 0 : (toplamSkor / hedef).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: oynayan
          ? AppTheme.clayDecoration(
              background: Colors.white,
              borderColor: AppColors.primary,
              shadowColor: AppColors.primary,
              radius: 16,
              borderWidth: 2,
              shadowOffset: 3,
            )
          : BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade300, width: 2),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  takimAdi,
                  style: AppTheme.heading(fontSize: 16, color: oynayan ? AppColors.primary : Colors.grey.shade800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text('$toplamSkor', style: AppTheme.heading(fontSize: 24, color: oynayan ? AppColors.primary : Colors.grey.shade800)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: oran,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation(ulasti ? AppColors.secondary : AppColors.primary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ulasti ? l10n.gameTargetReached : l10n.gamePointsLeft(hedef - toplamSkor),
            style: AppTheme.body(fontSize: 12, color: ulasti ? AppColors.secondaryDark : Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildKelimeGrubu(String baslik, List<String> kelimeler, IconData ikon, MaterialColor renk) {
    if (kelimeler.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 18, color: renk.shade700),
              const SizedBox(width: 6),
              Text('$baslik (${kelimeler.length})', style: AppTheme.heading(fontSize: 15, color: renk.shade800)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: kelimeler.map((k) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: renk.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: renk.shade300, width: 1.5),
              ),
              child: Text(k, style: AppTheme.body(fontSize: 14, color: renk.shade800)),
            )).toList(),
          ),
        ],
      ),
    );
  }

  void _sirayiDigerTakimaBaslat() {
    setState(() {
      // Toplam skor tur içinde anlık güncellendiği için biten turun sadece
      // tur skorunu sıfırla (aktif takım henüz değişmeden, yani biten takım
      // için).
      _engine.turSkorunuSifirla();

      // Yeni turun ayarlarını sıfırla; sırayı diğer takıma ver.
      _kalanSure = widget.oyunSuresi;
      // Free kullanıcılar için sınırsız pas hakkı verilmesin
      final int yeniPasHakki = (widget.pasHakki >= 999999 && !_isPremiumUser) ? 3 : widget.pasHakki;
      _engine.yeniTurAyarlariniUygula(pasHakki: yeniPasHakki, sirayiDegistir: true);

      // Sonraki kelimeyle başla
      _engine.sonrakiKelime();

      // Tur hemen başlamaz: kart gizli bekler, sıradaki anlatıcı telefonu
      // alınca kendisi başlatır.
      _hazirBekleniyor = true;
    });
    _kaydetKullanilanIndeksler();
  }

  @override
  Widget build(BuildContext context) {
    Future<bool> _onWillPop() async {
      // Hiç tur oynanmadıysa: varsa geri git; yoksa ayarlara yönlendir.
      // Oyun başladıysa (turlar arasında da) skorlar kaybolmasın diye onay
      // istenir.
      if (!_oyunAktif && !_ilkTurBasladi) {
        if (Navigator.of(context).canPop()) return true;
        Navigator.of(context).pushReplacement(
          AppRoutes.slide(const AyarlarEkrani(), begin: AppRoutes.fromLeft),
        );
        return false;
      }
      // Oyun devam ediyorsa onay iste. Diyalog açıkken süre dursun; "İptal"
      // denirse tur, diyalogdan önce sürüyorsa kaldığı yerden devam eder.
      final bool diyalogIcinDuraklatildi = _duraklat();
      final bool? confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: AppTheme.clayDecoration(
              background: AppColors.primary,
              borderColor: AppColors.primaryDark,
              shadowColor: AppColors.primaryDark,
              radius: 24,
              borderWidth: 4,
              shadowOffset: 8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // İkon
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.exit_to_app,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),

                // Başlık
                Text(
                  AppLocalizations.of(context).gameExitTitle,
                  style: AppTheme.heading(fontSize: 20),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),

                // İçerik
                Text(
                  AppLocalizations.of(context).gameExitBody,
                  style: AppTheme.body(fontSize: 15, color: Colors.white.withValues(alpha: 0.9)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Butonlar
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: Colors.white, width: 1.5),
                          ),
                        ),
                        child: Text(AppLocalizations.of(context).commonCancel, style: AppTheme.heading(fontSize: 15)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        // Ink yerine Container + Material/InkWell (ghost
                        // render sorunu için bkz. yukarıdaki açıklama).
                        decoration: AppTheme.clayDecoration(
                          background: Colors.white,
                          borderColor: AppColors.primaryDark,
                          shadowColor: AppColors.primaryDark,
                          radius: 12,
                          borderWidth: 2.5,
                          shadowOffset: 3,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.pop(context, true),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(AppLocalizations.of(context).gameExit, style: AppTheme.heading(fontSize: 15, color: AppColors.primary)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      if (confirm == true) {
        _timer?.cancel();
        if (!context.mounted) return false;
        if (Navigator.of(context).canPop()) return true;
        Navigator.of(context).pushReplacement(
          AppRoutes.slide(const AyarlarEkrani(), begin: AppRoutes.fromLeft),
        );
        return false;
      }
      // İptal: diyalog açılırken biz duraklattıysak devam ettir. Bu arada
      // uygulama arka plana gidip geldiyse de devam ettiriyoruz; çünkü kart
      // diyalog boyunca zaten gizliydi ve oyuncu "İptal" ile oyuna dönmek
      // istediğini söyledi.
      if (diyalogIcinDuraklatildi && mounted) _devamEt();
      return false;
    }

    Future<void> _onBackPressed() async {
      final shouldPop = await _onWillPop();
      if (!context.mounted) return;
      if (shouldPop && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }

    final aktifTakimAdi = _aktifTakimIndex == 0 ? widget.takim1Adi : widget.takim2Adi;
    final aktifTakimSkor = _aktifTakimIndex == 0 ? _takim1Skor : _takim2Skor;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          final shouldPop = await _onWillPop();
          if (shouldPop && context.mounted) {
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
      body: Container(
        decoration: AppTheme.backgroundDecoration,
        child: SafeArea(
          child: Column(
            children: [
              // Üst Bar - Skorlar ve sağ üstte süre
              Container(
                padding: _responsivePadding,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _onBackPressed,
                      icon: Icon(Icons.arrow_back, 
                        color: Colors.white, 
                        size: _isSmallScreen ? 20 : _isMediumScreen ? 22 : 24
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    SizedBox(width: _isSmallScreen ? 2 : 4),
                    Expanded(
                       child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: _buildSkorKarti(
                              widget.takim1Adi,
                              _takim1Skor,
                              _takim1ToplamSkor,
                              _aktifTakimIndex == 0,
                            ),
                          ),
                          SizedBox(width: _isSmallScreen ? 6 : 8),
                          Expanded(
                            child: _buildSkorKarti(
                              widget.takim2Adi,
                              _takim2Skor,
                              _takim2ToplamSkor,
                              _aktifTakimIndex == 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: _isSmallScreen ? 2 : 4),
                    _buildSureKarti(),
                    SizedBox(width: _isSmallScreen ? 4 : 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildUstIkonButonu(
                          key: const ValueKey('duraklatButonu'),
                          icon: _duraklatildi ? Icons.play_arrow_rounded : Icons.pause_rounded,
                          tooltip: _duraklatildi
                              ? AppLocalizations.of(context).gameResume
                              : AppLocalizations.of(context).gamePause,
                          onPressed: !_oyunAktif
                              ? null
                              : _duraklatildi
                                  ? _devamEt
                                  : () => _duraklat(),
                        ),
                        SizedBox(height: _isSmallScreen ? 4 : 6),
                        _buildUstIkonButonu(
                          key: const ValueKey('sesButonu'),
                          icon: _sesAcik ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                          tooltip: _sesAcik
                              ? AppLocalizations.of(context).gameSoundOff
                              : AppLocalizations.of(context).gameSoundOn,
                          onPressed: _sesiDegistir,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Ana Oyun Alanı
              Expanded(
                child: Container(
                  margin: EdgeInsets.fromLTRB(
                    _isSmallScreen ? 12 : _isMediumScreen ? 16 : 20, 
                    4, 
                    _isSmallScreen ? 12 : _isMediumScreen ? 16 : 20, 
                    8
                  ),
                  child: Column(
                    children: [
                      // Aktif Takım Bilgisi
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: _isSmallScreen ? 12 : _isMediumScreen ? 16 : 20, 
                          vertical: _isSmallScreen ? 6 : _isMediumScreen ? 8 : 10
                        ),
                        decoration: AppTheme.clayDecoration(
                          background: Colors.white,
                          borderColor: AppColors.primaryDark,
                          shadowColor: AppColors.primaryDark,
                          radius: _isSmallScreen ? 16 : 20,
                          borderWidth: 2.5,
                          shadowOffset: 4,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                AppLocalizations.of(context).gameTurn(aktifTakimAdi),
                                style: AppTheme.heading(
                                  fontSize: _isSmallScreen ? 14 : _isMediumScreen ? 16 : 17,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            _buildInfoPill(
                              icon: Icons.emoji_events,
                              text: AppLocalizations.of(context).roundScore(aktifTakimSkor),
                            ),
                            SizedBox(width: _isSmallScreen ? 6 : 8),
                            _buildInfoPill(
                              icon: Icons.skip_next,
                              text: AppLocalizations.of(context).gamePassCount(_isUnlimitedPass && _isPremiumUser ? AppLocalizations.of(context).commonUnlimited : '$_kalanPasHakki'),
                            ),
                          ],
                        ),
                      ),
                        
                      SizedBox(height: _isSmallScreen ? 6 : 8),
                        
                      // Ana Kelime
                      if (_kartlar.isEmpty || _reklamYukleniyor)
                        const Expanded(
                          child: Center(child: CircularProgressIndicator(color: Colors.white)),
                        )
                      else if (_hazirBekleniyor)
                        Expanded(child: _buildHazirPaneli())
                      else if (_duraklatildi)
                        Expanded(child: _buildDuraklatmaPaneli())
                      else if (!_oyunAktif)
                        // Tur bitti, tur sonu ekranı açılıyor: kart gösterilmez.
                        const Expanded(child: SizedBox.shrink())
                      else
                      Flexible(
                        fit: FlexFit.loose,
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.fromLTRB(
                            _isSmallScreen ? 8 : _isMediumScreen ? 12 : 16, // yatay padding azaltıldı (sol)
                            _isSmallScreen ? 6 : _isMediumScreen ? 8 : 10,
                            _isSmallScreen ? 8 : _isMediumScreen ? 12 : 16, // yatay padding azaltıldı (sağ)
                            _isSmallScreen ? 4 : _isMediumScreen ? 6 : 8, // alttan biraz kısalt
                          ),
                          decoration: AppTheme.clayDecoration(
                            background: Colors.white,
                            borderColor: AppColors.primaryDark,
                            shadowColor: AppColors.primaryDark,
                            radius: _isSmallScreen ? 20 : _isMediumScreen ? 24 : 28,
                            borderWidth: 4,
                            shadowOffset: _isSmallScreen ? 8 : _isMediumScreen ? 9 : 10,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Ana kelime alanı
                              Padding(
                                padding: EdgeInsets.only(top: _isSmallScreen ? 2 : _isMediumScreen ? 3 : 4),
                                child: Center(
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      // Uzun kelimeler (örn. "Beyin Omurilik Sıvısı") tek satıra
                                      // sıkıştırılınca FittedBox fontu aşırı küçültüyordu. Metni
                                      // önce mevcut genişlikte 2 satıra sarmasına izin veriyoruz,
                                      // FittedBox da ortaya çıkan bloğu gerektiği kadar ölçekliyor.
                                      return _kelimeYazisi(
                                        _kartlar[_mevcutKelimeIndex].kelime,
                                        constraints.maxWidth,
                                      );
                                    },
                                  ),
                                ),
                              ),
                              SizedBox(height: _isSmallScreen ? 2 : _isMediumScreen ? 3 : 4),
                              // Tabu kelimeler
                              Expanded(
                                flex: 5, // toplam yüksekliği biraz azalt
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: _kartlar[_mevcutKelimeIndex].yasakliKelimeler
                                      .map<Widget>((kelime) => Container(
                                            width: double.infinity,
                                            margin: EdgeInsets.symmetric(
                                              vertical: _isSmallScreen ? 3 : _isMediumScreen ? 4 : 5, // büyük font için margin artırıldı
                                            ),
                                            padding: EdgeInsets.symmetric(
                                              horizontal: _isSmallScreen ? 12 : _isMediumScreen ? 14 : 16,
                                              vertical: _isSmallScreen ? 5 : _isMediumScreen ? 6 : 8, // büyük font için padding artırıldı
                                            ),
                                            decoration: AppTheme.clayDecoration(
                                              background: Colors.red.shade400,
                                              borderColor: Colors.red.shade700,
                                              shadowColor: Colors.red.shade700,
                                              radius: 12,
                                              borderWidth: 2.5,
                                              shadowOffset: 3,
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              kelime,
                                              style: AppTheme.heading(
                                                fontSize: _isSmallScreen ? 24 : _isMediumScreen ? 26 : 28,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ))
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              // Alt Butonlar
              Container(
                padding: EdgeInsets.fromLTRB(
                  _isSmallScreen ? 12 : _isMediumScreen ? 16 : 20,
                  _isSmallScreen ? 8 : _isMediumScreen ? 12 : 16,
                  _isSmallScreen ? 12 : _isMediumScreen ? 16 : 20,
                  _isSmallScreen ? 12 : _isMediumScreen ? 16 : 20
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildClayActionButton(
                        text: AppLocalizations.of(context).gameTaboo,
                        icon: Icons.block,
                        background: const Color(0xFF8E24AA),
                        borderColor: AppColors.primary,
                        onPressed: _turSuruyor ? _tabu : null,
                      ),
                    ),
                    SizedBox(width: _isSmallScreen ? 8 : _isMediumScreen ? 12 : 16),
                    Expanded(
                      child: Column(
                        children: [
                          _buildClayActionButton(
                            text: _ekstraPasSunulur ? AppLocalizations.of(context).gamePassPlusOne : AppLocalizations.of(context).gamePass,
                            icon: _ekstraPasSunulur ? Icons.play_circle : Icons.skip_next,
                            background: _ekstraPasSunulur
                              ? const Color(0xFF4CAF50)
                              : _pasBitti
                                ? Colors.grey.shade300
                                : const Color(0xFFFFA726),
                            borderColor: _ekstraPasSunulur
                              ? const Color(0xFF2E7D32)
                              : _pasBitti
                                ? Colors.grey.shade500
                                : const Color(0xFFF57C00),
                            onPressed: (_turSuruyor && !_pasBitti) ? _pas : null,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: _isSmallScreen ? 8 : _isMediumScreen ? 12 : 16),
                    Expanded(
                      child: _buildClayActionButton(
                        text: AppLocalizations.of(context).gameCorrect,
                        icon: Icons.check_circle,
                        background: const Color(0xFF34D399),
                        borderColor: const Color(0xFF059669),
                        onPressed: _turSuruyor ? _dogruCevap : null,
                      ),
                    ),
                  ],
                ),
              ),
        
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buildSkorKarti(String takimAdi, int skor, int toplamSkor, bool aktif) {
    final double radius = _isSmallScreen ? 18 : _isMediumScreen ? 20 : 22;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: _isSmallScreen ? 10 : _isMediumScreen ? 12 : 14,
        vertical: _isSmallScreen ? 5 : _isMediumScreen ? 6 : 8
      ),
      decoration: aktif
          ? AppTheme.clayDecoration(
              background: Colors.white,
              borderColor: AppColors.primaryDark,
              shadowColor: AppColors.primaryDark,
              radius: radius,
              borderWidth: 2,
              shadowOffset: 3,
            )
          : BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 2),
            ),
      child: Column(
        children: [
          Text(
            takimAdi,
            style: AppTheme.body(
              fontSize: _isSmallScreen ? 10 : _isMediumScreen ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: aktif ? AppColors.primary : Colors.white,
            ),
          ),
          // Üstte büyük rakam toplam puan olsun
          Text(
            '$toplamSkor',
            style: AppTheme.heading(
              fontSize: _isSmallScreen ? 18 : _isMediumScreen ? 20 : 22,
              color: aktif ? AppColors.primary : Colors.white,
            ),
          ),
          // Altta tur puanını küçük göster
          Text(
            AppLocalizations.of(context).roundScore(skor),
            style: AppTheme.body(
              fontSize: _isSmallScreen ? 8 : _isMediumScreen ? 9 : 10,
              fontWeight: FontWeight.w600,
              color: aktif ? AppColors.primary.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSureKarti() {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: _isSmallScreen ? 14 : _isMediumScreen ? 16 : 18,
        vertical: _isSmallScreen ? 10 : _isMediumScreen ? 11 : 12
      ),
      decoration: AppTheme.clayDecoration(
        background: AppColors.secondary,
        borderColor: AppColors.secondaryDark,
        shadowColor: AppColors.secondaryDark,
        radius: _isSmallScreen ? 18 : _isMediumScreen ? 20 : 22,
        shadowOffset: 4,
      ),
      child: Column(
        children: [
          Icon(
            Icons.timer,
            color: Colors.white,
            size: _isSmallScreen ? 20 : _isMediumScreen ? 22 : 24,
          ),
          SizedBox(height: _isSmallScreen ? 3 : 4),
          Text(
            '$_kalanSure',
            style: AppTheme.heading(fontSize: _isSmallScreen ? 20 : _isMediumScreen ? 22 : 24),
          ),
        ],
      ),
    );
  }

  // Üst çubuktaki küçük kare ikon butonu (duraklat, ses). Pasif skor
  // kartlarıyla aynı yarı saydam beyaz kil görünümü.
  Widget _buildUstIkonButonu({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    final double boyut = _isSmallScreen ? 32 : _isMediumScreen ? 34 : 36;
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Container(
          width: boyut,
          height: boyut,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 2),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(12),
              onTap: onPressed,
              child: Semantics(
                button: true,
                label: tooltip,
                child: Icon(icon, color: Colors.white, size: boyut * 0.6),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Duraklatılınca kartın yerine gösterilen panel: kelime ve yasaklı
  // kelimeler görünmez, sadece "Devam Et" butonu var.
  Widget _buildDuraklatmaPaneli() {
    final l = AppLocalizations.of(context);
    return _buildBilgiPaneli(
      ikon: Icons.pause_rounded,
      baslik: l.gamePausedTitle,
      aciklama: l.gamePausedBody,
      butonAnahtari: const ValueKey('devamEtButonu'),
      butonMetni: l.gameResume,
      onTap: _devamEt,
    );
  }

  /// Tur başlamadan önce: kart gizli, sıradaki takımın anlatıcısı telefonu
  /// alıp turu kendisi başlatır.
  Widget _buildHazirPaneli() {
    final l = AppLocalizations.of(context);
    return _buildBilgiPaneli(
      ikon: Icons.record_voice_over_rounded,
      baslik: l.gameReadyTitle(_engine.aktifTakimAdi),
      aciklama: l.gameReadyBody,
      butonAnahtari: const ValueKey('baslatButonu'),
      butonMetni: _ilkTurBasladi ? l.gameStartRound : l.startGameButton,
      onTap: _oyunuBaslat,
    );
  }

  Widget _buildBilgiPaneli({
    required IconData ikon,
    required String baslik,
    required String aciklama,
    required Key butonAnahtari,
    required String butonMetni,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_isSmallScreen ? 16 : 24),
      decoration: AppTheme.clayDecoration(
        background: Colors.white,
        borderColor: AppColors.primaryDark,
        shadowColor: AppColors.primaryDark,
        radius: _isSmallScreen ? 20 : _isMediumScreen ? 24 : 28,
        borderWidth: 4,
        shadowOffset: _isSmallScreen ? 8 : _isMediumScreen ? 9 : 10,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(ikon, color: AppColors.primary, size: _isSmallScreen ? 40 : 48),
          ),
          const SizedBox(height: 16),
          Text(
            baslik,
            style: AppTheme.heading(fontSize: _isSmallScreen ? 22 : 26, color: AppColors.primary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            aciklama,
            style: AppTheme.body(fontSize: 15, color: Colors.grey[700]!),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: Container(
              height: 56,
              decoration: AppTheme.clayDecoration(
                background: AppColors.primary,
                borderColor: AppColors.primaryDark,
                shadowColor: AppColors.primaryDark,
                radius: 16,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: butonAnahtari,
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_arrow_rounded, color: Colors.white),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(butonMetni, style: AppTheme.heading(fontSize: 17), overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoPill({required IconData icon, required String text}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: _isSmallScreen ? 7 : _isMediumScreen ? 8 : 9,
        vertical: _isSmallScreen ? 4 : _isMediumScreen ? 4.5 : 5
      ),
      decoration: AppTheme.clayDecoration(
        background: Colors.white,
        borderColor: AppColors.primarySoft,
        shadowColor: AppColors.primarySoft,
        radius: _isSmallScreen ? 12 : _isMediumScreen ? 13 : 14,
        borderWidth: 2,
        shadowOffset: 2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
            color: AppColors.primary,
            size: _isSmallScreen ? 12 : _isMediumScreen ? 13 : 14
          ),
          SizedBox(width: _isSmallScreen ? 4 : _isMediumScreen ? 4.5 : 5),
          Text(
            text,
            style: AppTheme.body(
              color: AppColors.primary,
              fontSize: _isSmallScreen ? 10 : _isMediumScreen ? 10.5 : 11,
              fontWeight: FontWeight.w700
            ),
          ),
        ],
      ),
    );
  }

  // Kil (clay) stilinde ana aksiyon butonu: düz dolgu rengi + kalın koyu
  // kenarlık + düz ofset gölge (önceden gradient + bulanık gölgeydi).
  Widget _buildClayActionButton({
    required String text,
    required IconData icon,
    required Color background,
    required Color borderColor,
    required VoidCallback? onPressed,
  }) {
    final double radius = _isSmallScreen ? 14 : _isMediumScreen ? 15 : 16;
    return Opacity(
      opacity: onPressed == null ? 0.6 : 1,
      child: Container(
        height: _isSmallScreen ? 56 : _isMediumScreen ? 60 : 64,
        decoration: AppTheme.clayDecoration(
          background: background,
          borderColor: borderColor,
          shadowColor: borderColor,
          radius: radius,
          shadowOffset: _isSmallScreen ? 4 : 5,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onPressed,
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                    color: Colors.white,
                    size: _isSmallScreen ? 20 : _isMediumScreen ? 22 : 24
                  ),
                  SizedBox(width: _isSmallScreen ? 6 : _isMediumScreen ? 7 : 8),
                  Text(
                    text,
                    style: AppTheme.heading(
                      fontSize: _isSmallScreen ? 14 : _isMediumScreen ? 15 : 16,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


