import 'package:flutter/widgets.dart';

/// Oyun ekranındaki boyutları ekran genişliğine göre seçer.
class OyunOlculeri {
  OyunOlculeri.of(BuildContext context) : _ekran = MediaQuery.sizeOf(context);

  final Size _ekran;

  bool get kucuk => _ekran.width < 360;
  bool get orta => !kucuk && _ekran.width < 600;

  /// Küçük, orta ve büyük ekran için verilen değerlerden uygun olanı.
  T sec<T>(T kucukte, T ortada, T buyukte) => kucuk ? kucukte : (orta ? ortada : buyukte);

  double get yatayBosluk => sec(12, 16, 20);

  /// Ana kelimenin, kelime uzunluğundan bağımsız başlangıç yazı boyutu.
  double get kelimeYaziBoyutu => (_ekran.height * sec(0.11, 0.12, 0.13)).clamp(36.0, 76.0);
}
