import 'dart:async';

/// Tur süresini saniye saniye geri sayar.
///
/// Yalnızca süreyi bilir; ses, titreşim ve tur bitince ne olacağı
/// [OyunDenetleyicisi]'nin işidir.
class TurSayaci {
  TurSayaci({required this.turSuresi, required this.saniyeGecti, required this.sureBitti})
      : kalan = turSuresi;

  /// Bir turun toplam süresi (saniye).
  final int turSuresi;

  /// Her saniye, [kalan] azaldıktan sonra çağrılır.
  final void Function(int kalan) saniyeGecti;

  /// Süre sıfırlanınca bir kez çağrılır; sayaç o sırada durmuştur.
  final void Function() sureBitti;

  /// Turun bitmesine kalan saniye.
  int kalan;

  Timer? _zamanlayici;

  /// Saymaya kaldığı yerden başlar.
  void baslat() {
    durdur();
    _zamanlayici = Timer.periodic(const Duration(seconds: 1), (_) {
      if (kalan > 0) {
        kalan--;
        saniyeGecti(kalan);
      }
      if (kalan <= 0) {
        durdur();
        sureBitti();
      }
    });
  }

  /// Saymayı durdurur; [kalan] korunur.
  void durdur() {
    _zamanlayici?.cancel();
    _zamanlayici = null;
  }

  /// Süreyi yeni tur için başa alır; saymaya başlamaz.
  void sifirla() => kalan = turSuresi;
}
