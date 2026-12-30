import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/oyun_denetleyicisi.dart';
import '../../l10n/app_localizations.dart';
import 'oyun_olculeri.dart';

/// Üst çubuk: geri, iki takımın skoru, süre, duraklat ve ses.
class OyunUstCubugu extends StatelessWidget {
  const OyunUstCubugu({super.key, required this.oyun, required this.onGeri});

  final OyunDenetleyicisi oyun;
  final VoidCallback onGeri;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    final l10n = AppLocalizations.of(context);
    final motor = oyun.motor;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: olcu.yatayBosluk, vertical: olcu.sec(8, 12, 16)),
      child: Row(
        children: [
          IconButton(
            onPressed: onGeri,
            icon: Icon(Icons.arrow_back, color: Colors.white, size: olcu.sec(20, 22, 24)),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          SizedBox(width: olcu.sec(2, 4, 4)),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: _SkorKarti(
                    takimAdi: motor.takim1Adi,
                    turSkoru: motor.takim1Skor,
                    toplamSkor: motor.takim1ToplamSkor,
                    aktif: motor.aktifTakimIndex == 0,
                  ),
                ),
                SizedBox(width: olcu.sec(6, 8, 8)),
                Expanded(
                  child: _SkorKarti(
                    takimAdi: motor.takim2Adi,
                    turSkoru: motor.takim2Skor,
                    toplamSkor: motor.takim2ToplamSkor,
                    aktif: motor.aktifTakimIndex == 1,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: olcu.sec(2, 4, 4)),
          _SureKarti(kalanSure: oyun.kalanSure),
          SizedBox(width: olcu.sec(4, 6, 6)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _IkonButonu(
                anahtar: const ValueKey('duraklatButonu'),
                ikon: oyun.duraklatildi ? Icons.play_arrow_rounded : Icons.pause_rounded,
                aciklama: oyun.duraklatildi ? l10n.gameResume : l10n.gamePause,
                onTap: !oyun.oyunAktif
                    ? null
                    : oyun.duraklatildi
                        ? oyun.devamEt
                        : oyun.duraklat,
              ),
              SizedBox(height: olcu.sec(4, 6, 6)),
              _IkonButonu(
                anahtar: const ValueKey('sesButonu'),
                ikon: oyun.sesAcik ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                aciklama: oyun.sesAcik ? l10n.gameSoundOff : l10n.gameSoundOn,
                onTap: oyun.sesiDegistir,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkorKarti extends StatelessWidget {
  const _SkorKarti({
    required this.takimAdi,
    required this.turSkoru,
    required this.toplamSkor,
    required this.aktif,
  });

  final String takimAdi;
  final int turSkoru;
  final int toplamSkor;
  final bool aktif;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    final double radius = olcu.sec(18, 20, 22);
    final Color renk = aktif ? AppColors.primary : Colors.white;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: olcu.sec(10, 12, 14), vertical: olcu.sec(5, 6, 8)),
      decoration: aktif
          ? AppTheme.clayDecoration(
              borderColor: AppColors.primaryDark,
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.body(
              fontSize: olcu.sec(10, 11, 12),
              fontWeight: FontWeight.w700,
              color: renk,
            ),
          ),
          // Büyük rakam toplam puan, altındaki küçük yazı tur puanı.
          Text('$toplamSkor', style: AppTheme.heading(fontSize: olcu.sec(18, 20, 22), color: renk)),
          Text(
            AppLocalizations.of(context).roundScore(turSkoru),
            style: AppTheme.body(
              fontSize: olcu.sec(8, 9, 10),
              color: renk.withValues(alpha: aktif ? 0.7 : 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

class _SureKarti extends StatelessWidget {
  const _SureKarti({required this.kalanSure});

  final int kalanSure;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: olcu.sec(14, 16, 18), vertical: olcu.sec(10, 11, 12)),
      decoration: AppTheme.clayDecoration(
        background: AppColors.secondary,
        borderColor: AppColors.secondaryDark,
        radius: olcu.sec(18, 20, 22),
        shadowOffset: 4,
      ),
      child: Column(
        children: [
          Icon(Icons.timer, color: Colors.white, size: olcu.sec(20, 22, 24)),
          SizedBox(height: olcu.sec(3, 4, 4)),
          Text('$kalanSure', style: AppTheme.heading(fontSize: olcu.sec(20, 22, 24))),
        ],
      ),
    );
  }
}

/// Küçük kare ikon butonu (duraklat, ses). Pasif skor kartlarıyla aynı yarı
/// saydam beyaz kil görünümü.
class _IkonButonu extends StatelessWidget {
  const _IkonButonu({
    required this.anahtar,
    required this.ikon,
    required this.aciklama,
    required this.onTap,
  });

  final Key anahtar;
  final IconData ikon;
  final String aciklama;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final double boyut = OyunOlculeri.of(context).sec(32, 34, 36);
    return Tooltip(
      message: aciklama,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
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
              key: anahtar,
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Semantics(
                button: true,
                label: aciklama,
                child: Icon(ikon, color: Colors.white, size: boyut * 0.6),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
