import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../data/kelime_karti.dart';
import 'oyun_olculeri.dart';

/// Anlatılacak kelime ve altında yasaklı kelimeler.
///
/// Kart kısa ekrana sığmazsa (ör. iPhone SE'de iki satırlık kelime) ana kelime
/// ve yasaklı kelimeler birlikte küçülür; hiçbiri ekranın dışında kalmaz.
class KelimeKartiGorunumu extends StatelessWidget {
  const KelimeKartiGorunumu({super.key, required this.kart, required this.sira});

  final KelimeKarti kart;

  /// Kartın listedeki sırası; kart değişince yazının yenilenmesi için.
  final int sira;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    final olcer = _YaziOlcer(context);
    final double ustBosluk = olcu.sec(2, 3, 4);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        olcu.sec(8, 12, 16),
        olcu.sec(6, 8, 10),
        olcu.sec(8, 12, 16),
        olcu.sec(4, 6, 8),
      ),
      decoration: AppTheme.clayDecoration(
        borderColor: AppColors.primaryDark,
        radius: olcu.sec(20, 24, 28),
        borderWidth: 4,
        shadowOffset: olcu.sec(8, 9, 10),
      ),
      child: LayoutBuilder(
        builder: (context, alan) {
          final kelime = _KelimeOlcumu(
            kelime: kart.kelime,
            genislik: alan.maxWidth,
            enBuyukFont: olcu.kelimeYaziBoyutu,
            olcer: olcer,
          );
          final satir = _YasakliSatirOlcusu(olcu, olcer);

          bool sigar(double oran) =>
              kelime.yukseklik(oran) + 2 * ustBosluk + kart.yasakliKelimeler.length * satir.yukseklik(oran) <=
              alan.maxHeight;

          double oran = 1;
          while (oran > 0.4 && !sigar(oran)) {
            oran -= 0.02;
          }

          return Column(
            children: [
              SizedBox(height: ustBosluk),
              SizedBox(
                width: alan.maxWidth,
                child: Text(
                  kart.kelime,
                  key: ValueKey(sira),
                  textAlign: TextAlign.center,
                  maxLines: kelime.satirSayisi,
                  softWrap: kelime.satirSayisi > 1,
                  overflow: TextOverflow.ellipsis,
                  style: kelime.stil(oran),
                ),
              ),
              SizedBox(height: ustBosluk),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final yasakli in kart.yasakliKelimeler)
                      _YasakliKelime(yasakli, satir: satir, oran: oran),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Yazının ekranda kaplayacağı yüksekliği, [Text]'in yaptığı gibi temadan
/// gelen satır yüksekliğini ve kullanıcının yazı boyutu ayarını katarak ölçer.
class _YaziOlcer {
  _YaziOlcer(BuildContext context)
      : olcek = MediaQuery.textScalerOf(context),
        _temaStili = DefaultTextStyle.of(context).style;

  final TextScaler olcek;
  final TextStyle _temaStili;

  double yukseklik(String metin, TextStyle stil, {double genislik = double.infinity}) {
    final olcum = TextPainter(
      text: TextSpan(text: metin, style: _temaStili.merge(stil)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: olcek,
    )..layout(maxWidth: genislik);
    final double sonuc = olcum.height;
    olcum.dispose();
    return sonuc;
  }
}

/// Ana kelimenin kartın genişliğine sığan fontunu bulur. Önce tek satırda
/// küçültmeyi dener ("Sırt Çantası" gibi iki kelimeler bölünmesin); çok uzun
/// ifadelerde kelime aralarından 2 satıra bölünür. Her durumda en uzun tek
/// kelime bir satıra sığacak kadar küçültülür, böylece "Kütüphane"nin son
/// harfi gibi kelime ortasından alta kayma olmaz.
class _KelimeOlcumu {
  _KelimeOlcumu({
    required this.kelime,
    required this.genislik,
    required this.enBuyukFont,
    required this.olcer,
  }) {
    final List<String> parcalar = kelime.split(' ');
    double font = _sigdiranFont(kelime);
    final bool tekSatir = parcalar.length == 1 || font >= enBuyukFont * 0.6;

    if (!tekSatir) {
      font = parcalar.map(_sigdiranFont).reduce((a, b) => a < b ? a : b);
      // Üç ve daha fazla kelimeli ifadeler 2 satıra sığana kadar küçült.
      for (int i = 0; i < 10 && !_ikiSatiraSigar(font); i++) {
        font *= 0.9;
      }
    }
    _font = font;
    satirSayisi = tekSatir ? 1 : 2;
  }

  final String kelime;
  final double genislik;
  final double enBuyukFont;
  final _YaziOlcer olcer;

  late final double _font;
  late final int satirSayisi;

  TextStyle stil(double oran) => _stil(_font * oran);

  double yukseklik(double oran) => olcer.yukseklik(kelime, stil(oran), genislik: genislik);

  // Ölçümde ufak yuvarlama farklarına karşı küçük bir pay bırak.
  double get _kullanilabilir => genislik * 0.96;

  static TextStyle _stil(double font) => AppTheme.heading(fontSize: font, color: AppColors.primary);

  TextPainter _olc(String metin, double font, {required int satir, double enFazla = double.infinity}) =>
      TextPainter(
        text: TextSpan(text: metin, style: _stil(font)),
        maxLines: satir,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: olcer.olcek,
      )..layout(maxWidth: enFazla);

  /// [metin]'in tek satıra sığdığı en büyük font.
  double _sigdiranFont(String metin) {
    final olcum = _olc(metin, enBuyukFont, satir: 1);
    final double en = olcum.width;
    olcum.dispose();
    return en <= _kullanilabilir ? enBuyukFont : enBuyukFont * _kullanilabilir / en;
  }

  bool _ikiSatiraSigar(double font) {
    final olcum = _olc(kelime, font, satir: 2, enFazla: _kullanilabilir);
    final bool sigar = !olcum.didExceedMaxLines;
    olcum.dispose();
    return sigar;
  }
}

/// Yasaklı kelime satırının, kartın küçülme oranına göre ölçüleri.
class _YasakliSatirOlcusu {
  _YasakliSatirOlcusu(this._olcu, this._olcer);

  static const double kenarlik = 2.5;

  final OyunOlculeri _olcu;
  final _YaziOlcer _olcer;

  double disBosluk(double oran) => _olcu.sec(3, 4, 5) * oran;
  double icBosluk(double oran) => _olcu.sec(5, 6, 8) * oran;
  double get yatayBosluk => _olcu.sec(12, 14, 16);
  TextStyle stil(double oran) => AppTheme.heading(fontSize: _olcu.sec(24, 26, 28) * oran);

  double yukseklik(double oran) =>
      _olcer.yukseklik('Ş', stil(oran)) + 2 * (disBosluk(oran) + icBosluk(oran) + kenarlik);
}

class _YasakliKelime extends StatelessWidget {
  const _YasakliKelime(this.kelime, {required this.satir, required this.oran});

  final String kelime;
  final _YasakliSatirOlcusu satir;
  final double oran;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: satir.disBosluk(oran)),
      padding: EdgeInsets.symmetric(horizontal: satir.yatayBosluk, vertical: satir.icBosluk(oran)),
      decoration: AppTheme.clayDecoration(
        background: Colors.red.shade400,
        borderColor: Colors.red.shade700,
        radius: 12,
        borderWidth: _YasakliSatirOlcusu.kenarlik,
        shadowOffset: 3,
      ),
      alignment: Alignment.center,
      // Uzun ifade ikinci satıra taşmak yerine küçülür.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(kelime, maxLines: 1, style: satir.stil(oran)),
      ),
    );
  }
}
