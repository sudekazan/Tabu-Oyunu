import 'package:flutter/material.dart';

import '../core/app_routes.dart';
import '../core/app_theme.dart';
import '../core/oyun_denetleyicisi.dart';
import '../data/kelime_karti.dart';
import '../l10n/app_localizations.dart';
import 'ayarlar_screens.dart';
import 'oyun/bilgi_paneli.dart';
import 'oyun/kelime_karti_gorunumu.dart';
import 'oyun/oyun_alt_butonlari.dart';
import 'oyun/oyun_olculeri.dart';
import 'oyun/oyun_onay_diyalogu.dart';
import 'oyun/oyun_ust_cubugu.dart';
import 'oyun/takim_bilgisi.dart';
import 'oyun/tur_sonu_ekrani.dart';
import 'sonuc_sayfasi.dart';

/// Oyun ekranı. Yalnızca çizer ve pencere/sayfa açar; süre, kelime seçimi ve
/// reklam akışı [OyunDenetleyicisi]'ndedir.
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

class _OyunSayfasiState extends State<OyunSayfasi> with WidgetsBindingObserver {
  late final OyunDenetleyicisi _oyun;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _oyun = OyunDenetleyicisi(
      takim1Adi: widget.takim1Adi,
      takim2Adi: widget.takim2Adi,
      oyunSuresi: widget.oyunSuresi,
      bitisPuani: widget.bitisPuani,
      secilenPasHakki: widget.pasHakki,
      turBitince: _turSonunuGoster,
      testKartlari: widget.testKartlari,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _oyun.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Arka plana geçince (veya bildirim merkezi/çağrı gibi bir şey öne
    // gelince) tur kendiliğinden duraklar. Geri gelince otomatik başlamaz;
    // oyuncular hazır olunca "Devam Et"e basar.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _oyun.duraklat();
    }
  }

  Future<void> _turSonunuGoster() async {
    if (!mounted) return;
    // Bitiş puanına bu turda ulaşıldıysa oyun burada, tur bittikten sonra
    // biter.
    final bool oyunBitti = _oyun.motor.oyunBittiMi;
    await TurSonuEkrani.goster(context, _oyun.motor);
    if (!mounted) return;
    if (oyunBitti) {
      _oyun.oyunuBitir(_sonucuGoster);
    } else {
      _oyun.siradakiTakimaGec();
    }
  }

  void _sonucuGoster() {
    Navigator.of(context).pushReplacement(
      AppRoutes.slide(
        SonucSayfasi(
          takim1Adi: widget.takim1Adi,
          takim2Adi: widget.takim2Adi,
          takim1Skor: _oyun.motor.takim1ToplamSkor,
          takim2Skor: _oyun.motor.takim2ToplamSkor,
        ),
      ),
    );
  }

  Future<void> _pasaBasildi() async {
    switch (_oyun.pasGec()) {
      case PasSonucu.gecildi || PasSonucu.gecilemez:
        break;
      case PasSonucu.premiumGerekli:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).unlimitedPassPremiumOnly),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      case PasSonucu.reklamOnayiGerekli:
        if (await ekstraPasOnayiIste(context) && mounted) _oyun.reklamliPasGec();
    }
  }

  Future<void> _geriDon() async {
    // Oyun başladıysa (turlar arasında da) skorlar kaybolmasın diye onay
    // istenir. Diyalog açıkken süre durur; "Vazgeç" denirse tur, diyalogdan
    // önce sürüyorsa kaldığı yerden devam eder.
    if (_oyun.oyunAktif || _oyun.ilkTurBasladi) {
      final bool diyalogIcinDuraklatildi = _oyun.duraklat();
      final bool cikilsin = await cikisOnayiIste(context);
      if (!mounted) return;
      if (!cikilsin) {
        if (diyalogIcinDuraklatildi) _oyun.devamEt();
        return;
      }
      _oyun.sureyiDurdur();
    }

    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        AppRoutes.slide(const AyarlarEkrani(), begin: AppRoutes.fromLeft),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _geriDon();
      },
      child: Scaffold(
        body: Container(
          decoration: AppTheme.backgroundDecoration,
          child: SafeArea(
            child: ListenableBuilder(
              listenable: _oyun,
              builder: (context, _) {
                final olcu = OyunOlculeri.of(context);
                return Column(
                  children: [
                    OyunUstCubugu(oyun: _oyun, onGeri: _geriDon),
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.fromLTRB(olcu.yatayBosluk, 4, olcu.yatayBosluk, 8),
                        child: Column(
                          children: [
                            TakimBilgisi(oyun: _oyun),
                            SizedBox(height: olcu.sec(6, 8, 8)),
                            Expanded(child: _anaAlan(context)),
                          ],
                        ),
                      ),
                    ),
                    OyunAltButonlari(oyun: _oyun, onPas: _pasaBasildi),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Kartın durduğu yer: yükleniyor, hazır, duraklatıldı ya da kelime kartı.
  Widget _anaAlan(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final motor = _oyun.motor;
    final kart = motor.mevcutKelime;
    if (kart == null || _oyun.reklamYukleniyor) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (_oyun.hazirBekleniyor) return BilgiPaneli.hazir(_oyun, l10n);
    if (_oyun.duraklatildi) return BilgiPaneli.duraklatildi(_oyun, l10n);
    // Tur bitti, tur sonu ekranı açılıyor: kart gösterilmez.
    if (!_oyun.oyunAktif) return const SizedBox.shrink();
    return KelimeKartiGorunumu(kart: kart, sira: motor.mevcutKelimeIndex);
  }
}
