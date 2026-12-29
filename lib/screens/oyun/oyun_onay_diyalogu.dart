import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// Pas hakkı bitince ekstra pas için reklam izlemeyi onaylatır. Reklam turun
/// sonunda gösterilir; oyuncu burada yalnızca önceden bilgilendirilir.
Future<bool> ekstraPasOnayiIste(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (_) => _OnayDiyalogu(
          ikon: Icons.play_circle,
          baslik: l10n.gameNoPassTitle,
          aciklama: l10n.gameNoPassBody,
          onayMetni: l10n.gameWatchAd,
          onayYaziBoyutu: 14,
          vazgecKenarligi: 2,
        ),
      ) ??
      false;
}

/// Süren oyundan çıkmadan önce onay ister; skorlar yanlışlıkla kaybolmasın.
Future<bool> cikisOnayiIste(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _OnayDiyalogu(
          ikon: Icons.exit_to_app,
          baslik: l10n.gameExitTitle,
          aciklama: l10n.gameExitBody,
          onayMetni: l10n.gameExit,
          onayYaziBoyutu: 15,
          vazgecKenarligi: 1.5,
        ),
      ) ??
      false;
}

class _OnayDiyalogu extends StatelessWidget {
  const _OnayDiyalogu({
    required this.ikon,
    required this.baslik,
    required this.aciklama,
    required this.onayMetni,
    required this.onayYaziBoyutu,
    required this.vazgecKenarligi,
  });

  final IconData ikon;
  final String baslik;
  final String aciklama;
  final String onayMetni;
  final double onayYaziBoyutu;
  final double vazgecKenarligi;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: AppTheme.clayDecoration(
          background: AppColors.primary,
          borderColor: AppColors.primaryDark,
          radius: 24,
          borderWidth: 4,
          shadowOffset: 8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(ikon, color: Colors.white, size: 32),
            ),
            const SizedBox(height: 16),
            Text(baslik, style: AppTheme.heading(fontSize: 20), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text(
              aciklama,
              style: AppTheme.body(fontSize: 15, color: Colors.white.withValues(alpha: 0.9)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: _vazgecButonu(context)),
                const SizedBox(width: 12),
                Expanded(child: _onayButonu(context)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _vazgecButonu(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.pop(context, false),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.white, width: vazgecKenarligi),
        ),
      ),
      child: Text(AppLocalizations.of(context).commonCancel, style: AppTheme.heading(fontSize: 15)),
    );
  }

  Widget _onayButonu(BuildContext context) {
    // Ink yerine Container + Material/InkWell: Ink en yakın üst Material'a
    // çizdiği için dialog gibi kendi Material katmanı olan yerlerde yanlış
    // konumda çizilebiliyordu.
    return Container(
      decoration: AppTheme.clayDecoration(
        borderColor: AppColors.primaryDark,
        radius: 12,
        borderWidth: 2.5,
        shadowOffset: 3,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.pop(context, true),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Text(
                onayMetni,
                style: AppTheme.heading(fontSize: onayYaziBoyutu, color: AppColors.primary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
