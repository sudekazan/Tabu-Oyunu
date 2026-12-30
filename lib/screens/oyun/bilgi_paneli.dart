import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/oyun_denetleyicisi.dart';
import '../../l10n/app_localizations.dart';
import 'oyun_olculeri.dart';

/// Kartın yerine geçen, tek düğmeli panel. Kelime ve yasaklı kelimeler
/// görünmez.
class BilgiPaneli extends StatelessWidget {
  const BilgiPaneli._({
    required this.ikon,
    required this.baslik,
    required this.aciklama,
    required this.butonAnahtari,
    required this.butonMetni,
    required this.onTap,
  });

  /// Tur başlamadan önce: sıradaki takımın anlatıcısı telefonu alıp turu
  /// kendisi başlatır.
  factory BilgiPaneli.hazir(OyunDenetleyicisi oyun, AppLocalizations l10n) => BilgiPaneli._(
        ikon: Icons.record_voice_over_rounded,
        baslik: l10n.gameReadyTitle(oyun.motor.aktifTakimAdi),
        aciklama: l10n.gameReadyBody,
        butonAnahtari: const ValueKey('baslatButonu'),
        butonMetni: oyun.ilkTurBasladi ? l10n.gameStartRound : l10n.startGameButton,
        onTap: oyun.turuBaslat,
      );

  factory BilgiPaneli.duraklatildi(OyunDenetleyicisi oyun, AppLocalizations l10n) => BilgiPaneli._(
        ikon: Icons.pause_rounded,
        baslik: l10n.gamePausedTitle,
        aciklama: l10n.gamePausedBody,
        butonAnahtari: const ValueKey('devamEtButonu'),
        butonMetni: l10n.gameResume,
        onTap: oyun.devamEt,
      );

  final IconData ikon;
  final String baslik;
  final String aciklama;
  final Key butonAnahtari;
  final String butonMetni;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(olcu.sec(16, 24, 24)),
      decoration: AppTheme.clayDecoration(
        borderColor: AppColors.primaryDark,
        radius: olcu.sec(20, 24, 28),
        borderWidth: 4,
        shadowOffset: olcu.sec(8, 9, 10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Kısa ekranda ya da uzun takım adında yazılar küçülür; düğme hep
          // görünür kalır.
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(width: constraints.maxWidth, child: _yazilar(olcu)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            height: 56,
            decoration: AppTheme.clayDecoration(
              background: AppColors.primary,
              borderColor: AppColors.primaryDark,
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
                      child: Text(
                        butonMetni,
                        style: AppTheme.heading(fontSize: 17),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _yazilar(OyunOlculeri olcu) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(ikon, color: AppColors.primary, size: olcu.sec(40, 48, 48)),
        ),
        const SizedBox(height: 16),
        Text(
          baslik,
          style: AppTheme.heading(fontSize: olcu.sec(22, 26, 26), color: AppColors.primary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          aciklama,
          style: AppTheme.body(fontSize: 15, color: Colors.grey[700]!),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
