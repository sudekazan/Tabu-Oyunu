import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/oyun_denetleyicisi.dart';
import '../../l10n/app_localizations.dart';
import 'oyun_olculeri.dart';

/// Sırası gelen takım, tur puanı ve kalan pas hakkı.
class TakimBilgisi extends StatelessWidget {
  const TakimBilgisi({super.key, required this.oyun});

  final OyunDenetleyicisi oyun;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    final l10n = AppLocalizations.of(context);
    final motor = oyun.motor;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: olcu.yatayBosluk, vertical: olcu.sec(6, 8, 10)),
      decoration: AppTheme.clayDecoration(
        borderColor: AppColors.primaryDark,
        radius: olcu.sec(16, 20, 20),
        borderWidth: 2.5,
        shadowOffset: 4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.gameTurn(motor.aktifTakimAdi),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.heading(fontSize: olcu.sec(14, 16, 17), color: AppColors.primary),
            ),
          ),
          _BilgiHapi(ikon: Icons.emoji_events, metin: l10n.roundScore(motor.aktifTakimSkor)),
          SizedBox(width: olcu.sec(6, 8, 8)),
          _BilgiHapi(
            ikon: Icons.skip_next,
            metin: l10n.gamePassCount(oyun.sinirsizPas ? l10n.commonUnlimited : '${motor.kalanPasHakki}'),
          ),
        ],
      ),
    );
  }
}

class _BilgiHapi extends StatelessWidget {
  const _BilgiHapi({required this.ikon, required this.metin});

  final IconData ikon;
  final String metin;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: olcu.sec(7, 8, 9), vertical: olcu.sec(4, 4.5, 5)),
      decoration: AppTheme.clayDecoration(
        borderColor: AppColors.primarySoft,
        radius: olcu.sec(12, 13, 14),
        borderWidth: 2,
        shadowOffset: 2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, color: AppColors.primary, size: olcu.sec(12, 13, 14)),
          SizedBox(width: olcu.sec(4, 4.5, 5)),
          Text(
            metin,
            style: AppTheme.body(
              color: AppColors.primary,
              fontSize: olcu.sec(10, 10.5, 11),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
