import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../l10n/app_localizations.dart';

/// Oyunun kurallarını kısa ve sade anlatan ekran.
class NasilOynanirEkrani extends StatelessWidget {
  const NasilOynanirEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: AppTheme.backgroundDecoration,
        child: SafeArea(
          child: Column(
            children: [
              // Üst bar
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.howToPlay,
                        style: AppTheme.heading(fontSize: 24),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    _kuralKarti(
                      icon: Icons.groups_rounded,
                      title: l10n.howToPlayTeamsTitle,
                      body: l10n.howToPlayTeamsBody,
                    ),
                    _kuralKarti(
                      icon: Icons.visibility_rounded,
                      title: l10n.howToPlayCardTitle,
                      body: l10n.howToPlayCardBody,
                    ),
                    _kuralKarti(
                      icon: Icons.block_rounded,
                      title: l10n.howToPlayForbiddenTitle,
                      body: l10n.howToPlayForbiddenBody,
                    ),
                    _kuralKarti(
                      icon: Icons.check_circle_rounded,
                      title: l10n.gameCorrect,
                      body: l10n.howToPlayCorrectBody,
                      color: Colors.green.shade700,
                    ),
                    _kuralKarti(
                      icon: Icons.remove_circle_rounded,
                      title: l10n.gameTaboo,
                      body: l10n.howToPlayTabooBody,
                      color: Colors.red.shade700,
                    ),
                    _kuralKarti(
                      icon: Icons.skip_next_rounded,
                      title: l10n.gamePass,
                      body: l10n.howToPlayPassBody,
                      color: AppColors.secondaryDark,
                    ),
                    _kuralKarti(
                      icon: Icons.timer_rounded,
                      title: l10n.howToPlayTurnTitle,
                      body: l10n.howToPlayTurnBody,
                    ),
                    _kuralKarti(
                      icon: Icons.emoji_events_rounded,
                      title: l10n.howToPlayWinTitle,
                      body: l10n.howToPlayWinBody,
                      color: AppColors.secondaryDark,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Kil stilinde tek bir kural kartı: ikon + başlık + kısa açıklama.
  Widget _kuralKarti({
    required IconData icon,
    required String title,
    required String body,
    Color color = AppColors.primary,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.clayDecoration(
        background: Colors.white,
        borderColor: AppColors.primary,
        shadowColor: AppColors.primaryDark,
        radius: 20,
        borderWidth: 2.5,
        shadowOffset: 4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.heading(fontSize: 18, color: color)),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: AppTheme.body(fontSize: 15, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
