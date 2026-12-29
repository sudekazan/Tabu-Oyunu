import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/game_engine.dart';
import '../../l10n/app_localizations.dart';

/// Tur bitince alttan açılan özet: tur puanı, toplam skorlar, turun
/// kelimeleri ve sıradaki adım.
class TurSonuEkrani extends StatelessWidget {
  const TurSonuEkrani._({required this.motor});

  final GameEngine motor;

  /// Özeti açar; oyuncu alttaki düğmeye basınca tamamlanır.
  static Future<void> goster(BuildContext context, GameEngine motor) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => TurSonuEkrani._(motor: motor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Geri tuşu bu ekranı kapatıp oyunu yarım bırakmasın; devam etmenin tek
    // yolu alttaki buton.
    return PopScope(
      canPop: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ..._baslik(l10n),
                        const SizedBox(height: 16),
                        _TurOzeti(motor: motor),
                        const SizedBox(height: 20),
                        ..._toplamSkorlar(l10n),
                        const SizedBox(height: 20),
                        ..._turunKelimeleri(l10n),
                      ],
                    ),
                  ),
                ),
                _SiradakiAdim(motor: motor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _baslik(AppLocalizations l10n) => [
        Row(
          children: [
            const Icon(Icons.timer_off, color: AppColors.secondary, size: 28),
            const SizedBox(width: 8),
            Text(l10n.gameRoundOver, style: AppTheme.heading(fontSize: 24, color: AppColors.primary)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.gameRoundOverScores(motor.aktifTakimAdi),
          style: AppTheme.body(fontSize: 15, color: Colors.grey[700]!),
        ),
      ];

  List<Widget> _toplamSkorlar(AppLocalizations l10n) => [
        Row(
          children: [
            Text(l10n.gameTotalScore, style: AppTheme.heading(fontSize: 17, color: AppColors.primary)),
            const Spacer(),
            Text(
              l10n.gameTargetScore(motor.bitisPuani),
              style: AppTheme.body(fontSize: 14, color: Colors.grey[600]!),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _TakimSatiri(
          takimAdi: motor.takim1Adi,
          toplamSkor: motor.takim1ToplamSkor,
          hedef: motor.bitisPuani,
          oynayan: motor.aktifTakimIndex == 0,
        ),
        const SizedBox(height: 8),
        _TakimSatiri(
          takimAdi: motor.takim2Adi,
          toplamSkor: motor.takim2ToplamSkor,
          hedef: motor.bitisPuani,
          oynayan: motor.aktifTakimIndex == 1,
        ),
      ];

  List<Widget> _turunKelimeleri(AppLocalizations l10n) {
    final gruplar = [
      (l10n.gameCorrectWords, motor.turDogruKelimeler, Icons.check_circle, Colors.green),
      (l10n.gameTabooWords, motor.turTabuKelimeler, Icons.block, Colors.red),
      (l10n.gamePassedWords, motor.turPasKelimeler, Icons.skip_next, Colors.orange),
    ];
    if (gruplar.every((g) => g.$2.isEmpty)) {
      return [
        Text(l10n.gameNoWordsThisRound, style: AppTheme.body(fontSize: 14, color: Colors.grey[600]!)),
      ];
    }
    return [
      for (final (baslik, kelimeler, ikon, renk) in gruplar)
        if (kelimeler.isNotEmpty)
          _KelimeGrubu(baslik: baslik, kelimeler: kelimeler, ikon: ikon, renk: renk),
    ];
  }
}

/// Büyük tur puanı ve doğru/tabu/pas sayıları, altında puanın nasıl
/// hesaplandığı.
class _TurOzeti extends StatelessWidget {
  const _TurOzeti({required this.motor});

  final GameEngine motor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final int puan = motor.aktifTakimSkor;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.clayDecoration(
        background: AppColors.primarySoft,
        borderColor: AppColors.primary,
        radius: 18,
        borderWidth: 2,
        shadowOffset: 3,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.gameRoundPointsLabel,
                      style: AppTheme.body(fontSize: 14, color: AppColors.primaryDark),
                    ),
                    Text(
                      puan > 0 ? '+$puan' : '$puan',
                      style: AppTheme.heading(fontSize: 40, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
              _sayac(l10n.gameStatCorrect, motor.turDogruKelimeler.length, Colors.green.shade700),
              const SizedBox(width: 8),
              _sayac(l10n.gameStatTaboo, motor.turTabuKelimeler.length, Colors.red.shade700),
              const SizedBox(width: 8),
              _sayac(l10n.gameStatPass, motor.turPasKelimeler.length, Colors.orange.shade800),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.gameRoundPointsHint,
            style: AppTheme.body(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.primaryDark.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sayac(String etiket, int adet, Color renk) {
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: renk.withValues(alpha: 0.5), width: 2),
      ),
      child: Column(
        children: [
          Text('$adet', style: AppTheme.heading(fontSize: 20, color: renk)),
          Text(etiket, style: AppTheme.body(fontSize: 12, color: renk)),
        ],
      ),
    );
  }
}

/// Bir takımın toplam skoru ve hedefe ilerlemesi.
class _TakimSatiri extends StatelessWidget {
  const _TakimSatiri({
    required this.takimAdi,
    required this.toplamSkor,
    required this.hedef,
    required this.oynayan,
  });

  final String takimAdi;
  final int toplamSkor;
  final int hedef;
  final bool oynayan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bool ulasti = toplamSkor >= hedef;
    final double oran = hedef <= 0 ? 0 : (toplamSkor / hedef).clamp(0.0, 1.0);
    final Color renk = oynayan ? AppColors.primary : Colors.grey.shade800;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: oynayan
          ? AppTheme.clayDecoration(
              borderColor: AppColors.primary,
              radius: 16,
              borderWidth: 2,
              shadowOffset: 3,
            )
          : BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade300, width: 2),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  takimAdi,
                  style: AppTheme.heading(fontSize: 16, color: renk),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text('$toplamSkor', style: AppTheme.heading(fontSize: 24, color: renk)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: oran,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation(ulasti ? AppColors.secondary : AppColors.primary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ulasti ? l10n.gameTargetReached : l10n.gamePointsLeft(hedef - toplamSkor),
            style: AppTheme.body(
              fontSize: 12,
              color: ulasti ? AppColors.secondaryDark : Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}

class _KelimeGrubu extends StatelessWidget {
  const _KelimeGrubu({
    required this.baslik,
    required this.kelimeler,
    required this.ikon,
    required this.renk,
  });

  final String baslik;
  final List<String> kelimeler;
  final IconData ikon;
  final MaterialColor renk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 18, color: renk.shade700),
              const SizedBox(width: 6),
              Text(
                '$baslik (${kelimeler.length})',
                style: AppTheme.heading(fontSize: 15, color: renk.shade800),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final kelime in kelimeler)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: renk.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: renk.shade300, width: 1.5),
                  ),
                  child: Text(kelime, style: AppTheme.body(fontSize: 14, color: renk.shade800)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Alttaki açıklama ve düğme: sıradaki takım başlıyor ya da oyun bitti.
class _SiradakiAdim extends StatelessWidget {
  const _SiradakiAdim({required this.motor});

  final GameEngine motor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bool oyunBitti = motor.oyunBittiMi;
    final String siradaki = motor.aktifTakimIndex == 0 ? motor.takim2Adi : motor.takim1Adi;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            oyunBitti
                ? l10n.gameOverHint(motor.aktifTakimAdi, motor.aktifTakimToplamSkor)
                : l10n.gameNextTeamHint(siradaki),
            style: AppTheme.body(fontSize: 14, color: Colors.grey[800]!),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Container(
            height: 54,
            decoration: AppTheme.clayDecoration(
              background: oyunBitti ? AppColors.secondary : AppColors.primary,
              borderColor: oyunBitti ? AppColors.secondaryDark : AppColors.primaryDark,
              radius: 16,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).pop(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        oyunBitti ? Icons.emoji_events : Icons.play_arrow_rounded,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          oyunBitti ? l10n.gameSeeResults : l10n.gameTeamStarts(siradaki),
                          style: AppTheme.heading(fontSize: 17),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
