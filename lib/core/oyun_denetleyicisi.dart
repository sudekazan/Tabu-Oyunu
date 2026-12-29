import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/kelime_karti.dart';
import '../data/kelime_secici.dart';
import 'game_engine.dart';
import 'plan_manager.dart';
import 'reklam_servisi.dart';
import 'ses_servisi.dart';
import 'tur_sayaci.dart';

/// PAS düğmesine basılınca ne olduğu.
enum PasSonucu {
  gecildi,

  /// Sınırsız pas seçili ama kullanıcı premium değil.
  premiumGerekli,

  /// Hak bitti; reklam karşılığı ekstra pas için oyuncuya sorulmalı.
  reklamOnayiGerekli,
  gecilemez,
}

/// Oyun ekranının arkasındaki akış: tur süresi, kelime seçimi, reklam,
/// ses ve titreşim. Kuralları [GameEngine] uygular, ekran yalnızca çizer ve
/// [ChangeNotifier] bildirimleriyle yenilenir.
class OyunDenetleyicisi extends ChangeNotifier {
  OyunDenetleyicisi({
    required String takim1Adi,
    required String takim2Adi,
    required int oyunSuresi,
    required int bitisPuani,
    required this.secilenPasHakki,
    required this.turBitince,
    List<KelimeKarti>? testKartlari,
  }) : _kelimeSecici = testKartlari == null ? KelimeSecici() : null {
    motor = GameEngine(
      takim1Adi: takim1Adi,
      takim2Adi: takim2Adi,
      oyunSuresi: oyunSuresi,
      bitisPuani: bitisPuani,
      baslangicPasHakki: _turBasiPasHakki,
      kartlar: testKartlari ?? const [],
    );
    _sayac = TurSayaci(turSuresi: oyunSuresi, saniyeGecti: _saniyeGecti, sureBitti: _turBitir);
    _sesTercihiniYukle();
    _kelimeleriYukle();
    _planiYukle();
  }

  /// Ayarlarda "sınırsız pas" bu sayı ve üstüyle ifade edilir.
  static const int _sinirsizPas = 999999;
  static const int _ucretsizPasHakki = 3;

  final int secilenPasHakki;

  /// Tur bitip varsa ödüllü reklam da gösterildikten sonra çağrılır.
  final VoidCallback turBitince;

  /// Testte hazır kart verilince null: kelime yüklenmez ve kaydedilmez.
  final KelimeSecici? _kelimeSecici;

  late final GameEngine motor;
  late final TurSayaci _sayac;
  bool _kapandi = false;

  bool _premium = false;
  bool get premium => _premium;

  bool _oyunAktif = false;
  bool get oyunAktif => _oyunAktif;

  bool _duraklatildi = false;

  /// Duraklatılınca süre durur ve kart gizlenir (rakip takım kelimeyi
  /// görmesin). Tur ancak "Devam Et"e basınca sürer.
  bool get duraklatildi => _duraklatildi;

  bool _hazirBekleniyor = true;

  /// Tur başlamadan önceki "hazır mısınız" aşaması: kart gizli, anlatıcı
  /// telefonu alıp turu kendisi başlatır.
  bool get hazirBekleniyor => _hazirBekleniyor;

  bool _ilkTurBasladi = false;

  /// En az bir tur başladı mı? (Çıkarken onay sormak ve buton metni için.)
  bool get ilkTurBasladi => _ilkTurBasladi;

  bool _reklamYukleniyor = false;

  /// Tur ya da oyun sonunda reklam yüklenirken bekleme göstergesi çıkar.
  bool get reklamYukleniyor => _reklamYukleniyor;

  // Ekstra pas kullanıldı; karşılığındaki reklam tur sonunda gösterilecek.
  bool _reklamBorcu = false;

  bool _sesAcik = SesServisi.sesAcik;
  bool get sesAcik => _sesAcik;

  int get kalanSure => _sayac.kalan;

  /// Tur aktif ve duraklatılmamışsa DOĞRU/PAS/TABU basılabilir.
  bool get turSuruyor => _oyunAktif && !_duraklatildi;

  bool get _sinirsizPasSecili => secilenPasHakki >= _sinirsizPas;
  bool get sinirsizPas => _sinirsizPasSecili && _premium;

  /// Sınırsız pas yalnızca premium'da geçerlidir.
  int get _turBasiPasHakki =>
      _sinirsizPasSecili && !_premium ? _ucretsizPasHakki : secilenPasHakki;

  /// Reklamla ekstra pas ("PAS +1") yalnızca ücretsiz kullanıcıya, turda bir
  /// kez sunulur. Premium'da seçilen pas sınırı kesindir.
  bool get ekstraPasSunulur => !_premium && motor.kalanPasHakki <= 0 && !_reklamBorcu;

  /// Bu turda artık hiç pas geçilemez; düğme pasif "PAS" olarak görünür.
  bool get pasBitti => _reklamBorcu || (motor.kalanPasHakki <= 0 && !ekstraPasSunulur);

  // ---- Açılış ----

  Future<void> _sesTercihiniYukle() async {
    _sesAcik = await SesServisi.yukle();
    _bildir();
  }

  Future<void> _kelimeleriYukle() async {
    final secici = _kelimeSecici;
    if (secici == null) return;
    final kartlar = await secici.yukle();
    if (_kapandi) return;
    motor.kartlariDegistir(kartlar);
    motor.kullanilanIndeksler.clear();
    _bildir();
  }

  Future<void> _planiYukle() async {
    final plan = await PlanManager.getPlan();
    if (_kapandi) return;
    _premium = plan == PlanType.premium;
    if (_sinirsizPasSecili && !_premium) motor.kalanPasHakki = _ucretsizPasHakki;
    _bildir();
  }

  // ---- Tur akışı ----

  void turuBaslat() {
    if (motor.kartlar.isEmpty || _oyunAktif) return;
    _oyunAktif = true;
    _hazirBekleniyor = false;
    _ilkTurBasladi = true;
    _duraklatildi = false;
    motor.turDogruKelimeler.clear();
    motor.turPasKelimeler.clear();
    motor.turTabuKelimeler.clear();
    motor.ilkKelimeyiIsaretle();
    _kelimeDegisti();
    _sayac.baslat();
  }

  /// Tur sürüyorsa süreyi durdurur ve kartı gizler. Tur aktif değilse (tur
  /// sonu ekranı, reklam, oyun başlamadı) hiçbir şey yapmaz. Duraklatma
  /// yapıldıysa `true` döner.
  bool duraklat() {
    if (!turSuruyor) return false;
    _sayac.durdur();
    _duraklatildi = true;
    _bildir();
    return true;
  }

  void devamEt() {
    if (!_oyunAktif || !_duraklatildi) return;
    _duraklatildi = false;
    _bildir();
    _sayac.baslat();
  }

  void _saniyeGecti(int kalan) {
    _bildir();
    // Son 5 saniyede her saniye tık sesi ve hafif titreşim.
    if (kalan > 0 && kalan <= 5) {
      HapticFeedback.lightImpact();
      SesServisi.cal(OyunSesi.tik);
    }
  }

  Future<void> _turBitir() async {
    HapticFeedback.heavyImpact();
    SesServisi.cal(OyunSesi.sureBitti);
    _oyunAktif = false;
    _duraklatildi = false;

    if (_reklamBorcu && !_premium) {
      _reklamYukleniyor = true;
      _bildir();
      await ReklamServisi.pasIcinOdulluReklamGoster();
      if (_kapandi) return;
      _reklamYukleniyor = false;
    }
    _reklamBorcu = false;
    _bildir();
    turBitince();
  }

  /// Sırayı diğer takıma verir. Tur hemen başlamaz; sıradaki anlatıcı hazır
  /// olunca [turuBaslat] çağrılır.
  void siradakiTakimaGec() {
    // Toplam skor tur içinde anlık güncellendiği için, takım henüz
    // değişmeden yalnızca biten takımın tur skoru sıfırlanır.
    motor.turSkorunuSifirla();
    _sayac.sifirla();
    motor.yeniTurAyarlariniUygula(pasHakki: _turBasiPasHakki, sirayiDegistir: true);
    motor.sonrakiKelime();
    _hazirBekleniyor = true;
    _kelimeDegisti();
  }

  /// Ücretsiz kullanıcıya oyun sonu reklamını gösterir, sonra
  /// [sonucuGoster]'i çağırır.
  Future<void> oyunuBitir(VoidCallback sonucuGoster) async {
    _sayac.durdur();
    _oyunAktif = false;
    _duraklatildi = false;
    _reklamYukleniyor = true;
    _bildir();
    await ReklamServisi.tamSayfaReklamGosterVeDevamEt(() async {
      if (!_kapandi) sonucuGoster();
    });
  }

  /// Oyundan çıkılırken süreyi durdurur.
  void sureyiDurdur() => _sayac.durdur();

  // ---- Düğmeler ----

  /// Bitiş puanına ulaşılsa bile tur süre dolana kadar sürer; oyunun bitip
  /// bitmediğine tur sonunda bakılır.
  void dogru() {
    if (!turSuruyor) return;
    HapticFeedback.lightImpact();
    SesServisi.cal(OyunSesi.dogru);
    motor.dogruCevapVer();
    _kelimeDegisti();
  }

  void tabu() {
    if (!turSuruyor) return;
    HapticFeedback.heavyImpact();
    SesServisi.cal(OyunSesi.tabu);
    motor.tabuCezasiUygula();
    _kelimeDegisti();
  }

  PasSonucu pasGec() {
    if (!turSuruyor) return PasSonucu.gecilemez;
    if (_sinirsizPasSecili && !_premium) return PasSonucu.premiumGerekli;

    if (sinirsizPas) {
      motor.sinirsizPasKullan();
    } else if (motor.pasHakkiVarMi) {
      motor.pasKullan();
    } else {
      return ekstraPasSunulur ? PasSonucu.reklamOnayiGerekli : PasSonucu.gecilemez;
    }
    _pasGeriBildirimi();
    _kelimeDegisti();
    return PasSonucu.gecildi;
  }

  /// Oyuncu reklamı kabul edince ekstra pası hemen kullanır; reklamın kendisi
  /// turu bölmemek için tur sonunda gösterilir.
  void reklamliPasGec() {
    // Diyalog açıkken süre biterse tur sonlanmış olabilir.
    if (!turSuruyor) return;
    _reklamBorcu = true;
    motor.ekstraPasHakkiVer();
    _pasGeriBildirimi();
    _kelimeDegisti();
  }

  void _pasGeriBildirimi() {
    HapticFeedback.selectionClick();
    SesServisi.cal(OyunSesi.pas);
  }

  void sesiDegistir() {
    _sesAcik = !_sesAcik;
    _bildir();
    SesServisi.sesAcikAyarla(_sesAcik);
  }

  // ---- Ortak ----

  void _kelimeDegisti() {
    _bildir();
    _kelimeSecici?.kaydet([
      for (final int i in motor.kullanilanIndeksler)
        if (i < motor.kartlar.length) motor.kartlar[i],
    ]);
  }

  /// Kapandıktan sonra biten bekleyen işler (reklam, kelime yükleme) ekranı
  /// yenilemeye çalışmasın.
  void _bildir() {
    if (!_kapandi) notifyListeners();
  }

  @override
  void dispose() {
    _kapandi = true;
    _sayac.durdur();
    SesServisi.kapat();
    super.dispose();
  }
}
