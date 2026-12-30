import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/oyun_denetleyicisi.dart';
import '../../l10n/app_localizations.dart';
import 'oyun_olculeri.dart';

/// Alttaki TABU, PAS ve DOĞRU düğmeleri.
class OyunAltButonlari extends StatelessWidget {
  const OyunAltButonlari({super.key, required this.oyun, required this.onPas});

  final OyunDenetleyicisi oyun;
  final VoidCallback onPas;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    final l10n = AppLocalizations.of(context);
    final double bosluk = olcu.yatayBosluk;
    final bool basilabilir = oyun.turSuruyor;
    return Container(
      padding: EdgeInsets.fromLTRB(bosluk, olcu.sec(8, 12, 16), bosluk, bosluk),
      child: Row(
        children: [
          Expanded(
            child: _AksiyonButonu(
              metin: l10n.gameTaboo,
              ikon: Icons.block,
              renk: const Color(0xFF8E24AA),
              kenarRengi: AppColors.primary,
              onTap: basilabilir ? oyun.tabu : null,
            ),
          ),
          SizedBox(width: olcu.sec(8, 12, 16)),
          Expanded(child: _pasButonu(l10n, basilabilir)),
          SizedBox(width: olcu.sec(8, 12, 16)),
          Expanded(
            child: _AksiyonButonu(
              metin: l10n.gameCorrect,
              ikon: Icons.check_circle,
              renk: const Color(0xFF34D399),
              kenarRengi: const Color(0xFF059669),
              onTap: basilabilir ? oyun.dogru : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pasButonu(AppLocalizations l10n, bool basilabilir) {
    if (oyun.ekstraPasSunulur) {
      return _AksiyonButonu(
        metin: l10n.gamePassPlusOne,
        ikon: Icons.play_circle,
        renk: const Color(0xFF4CAF50),
        kenarRengi: const Color(0xFF2E7D32),
        onTap: basilabilir ? onPas : null,
      );
    }
    return _AksiyonButonu(
      metin: l10n.gamePass,
      ikon: Icons.skip_next,
      renk: oyun.pasBitti ? Colors.grey.shade300 : const Color(0xFFFFA726),
      kenarRengi: oyun.pasBitti ? Colors.grey.shade500 : const Color(0xFFF57C00),
      onTap: basilabilir && !oyun.pasBitti ? onPas : null,
    );
  }
}

class _AksiyonButonu extends StatelessWidget {
  const _AksiyonButonu({
    required this.metin,
    required this.ikon,
    required this.renk,
    required this.kenarRengi,
    required this.onTap,
  });

  final String metin;
  final IconData ikon;
  final Color renk;
  final Color kenarRengi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final olcu = OyunOlculeri.of(context);
    final double radius = olcu.sec(14, 15, 16);
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: Container(
        height: olcu.sec(56, 60, 64),
        decoration: AppTheme.clayDecoration(
          background: renk,
          borderColor: kenarRengi,
          radius: radius,
          shadowOffset: olcu.sec(4, 5, 5),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap,
            child: Center(
              // Büyük yazı ayarında ve dar ekranda düğmeden taşmasın.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(ikon, color: Colors.white, size: olcu.sec(20, 22, 24)),
                    SizedBox(width: olcu.sec(6, 7, 8)),
                    Text(
                      metin,
                      style: AppTheme.heading(fontSize: olcu.sec(14, 15, 16), letterSpacing: 0.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
