import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../data/kelime_karti.dart';
import 'oyun_olculeri.dart';

/// Anlatılacak kelime ve altında yasaklı kelimeler.
class KelimeKartiGorunumu extends StatelessWidget {
  const KelimeKartiGorunumu({super.key, required this.kart, required this.sira});

  final KelimeKarti kart;

  /// Kartın listedeki sırası; kart değişince yazının yenilenmesi için.
  final int sira;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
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
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.only(top: olcu.sec(2, 3, 4)),
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) => _AnaKelime(
                  kelime: kart.kelime,
                  sira: sira,
                  genislik: constraints.maxWidth,
                  enBuyukFont: olcu.kelimeYaziBoyutu,
                ),
              ),
            ),
          ),
          SizedBox(height: olcu.sec(2, 3, 4)),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final kelime in kart.yasakliKelimeler) _YasakliKelime(kelime)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ana kelimeyi kartın genişliğine sığdırır. Önce tek satırda küçültmeyi
/// dener ("Sırt Çantası" gibi iki kelimeler bölünmesin); çok uzun ifadelerde
/// kelime aralarından 2 satıra bölünür. Her durumda en uzun tek kelime bir
/// satıra sığacak kadar küçültülür, böylece "Kütüphane"nin son harfi gibi
/// kelime ortasından alta kayma olmaz.
class _AnaKelime extends StatelessWidget {
  const _AnaKelime({
    required this.kelime,
    required this.sira,
    required this.genislik,
    required this.enBuyukFont,
  });

  final String kelime;
  final int sira;
  final double genislik;
  final double enBuyukFont;

  // Ölçümde ufak yuvarlama farklarına karşı küçük bir pay bırak.
  double get _kullanilabilir => genislik * 0.96;

  static TextStyle _stil(double font) => AppTheme.heading(fontSize: font, color: AppColors.primary);

  /// [metin]'in tek satıra sığdığı en büyük font.
  double _sigdiranFont(String metin) {
    final olcum = TextPainter(
      text: TextSpan(text: metin, style: _stil(enBuyukFont)),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return olcum.width <= _kullanilabilir
        ? enBuyukFont
        : enBuyukFont * _kullanilabilir / olcum.width;
  }

  bool _ikiSatiraSigar(double font) {
    final olcum = TextPainter(
      text: TextSpan(text: kelime, style: _stil(font)),
      maxLines: 2,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: _kullanilabilir);
    return !olcum.didExceedMaxLines;
  }

  @override
  Widget build(BuildContext context) {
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

    return SizedBox(
      width: genislik,
      child: Text(
        kelime,
        key: ValueKey(sira),
        textAlign: TextAlign.center,
        maxLines: tekSatir ? 1 : 2,
        softWrap: !tekSatir,
        overflow: TextOverflow.ellipsis,
        style: _stil(font),
      ),
    );
  }
}

class _YasakliKelime extends StatelessWidget {
  const _YasakliKelime(this.kelime);

  final String kelime;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: olcu.sec(3, 4, 5)),
      padding: EdgeInsets.symmetric(horizontal: olcu.sec(12, 14, 16), vertical: olcu.sec(5, 6, 8)),
      decoration: AppTheme.clayDecoration(
        background: Colors.red.shade400,
        borderColor: Colors.red.shade700,
        radius: 12,
        borderWidth: 2.5,
        shadowOffset: 3,
      ),
      alignment: Alignment.center,
      child: Text(
        kelime,
        style: AppTheme.heading(fontSize: olcu.sec(24, 26, 28)),
        textAlign: TextAlign.center,
      ),
    );
  }
}
