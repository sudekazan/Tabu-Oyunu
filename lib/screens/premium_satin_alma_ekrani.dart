import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../core/app_theme.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/premium_satin_alma_servisi.dart';
import '../core/plan_manager.dart';

class PremiumSatinAlmaEkrani extends StatefulWidget {
  const PremiumSatinAlmaEkrani({super.key});

  @override
  State<PremiumSatinAlmaEkrani> createState() => _PremiumSatinAlmaEkraniState();
}

class _PremiumSatinAlmaEkraniState extends State<PremiumSatinAlmaEkrani> {
  /// Geri yükleme sonucunun mağazadan gelmesi için beklenen en uzun süre.
  /// Geri yüklenecek bir şey yoksa mağaza hiçbir şey bildirmez.
  static const Duration _geriYuklemeSuresi = Duration(seconds: 10);

  bool _isLoading = false;
  bool _isPurchasing = false;
  bool _isRestoring = false;
  StreamSubscription<SatinAlmaSonucu>? _sonucAboneligi;

  @override
  void initState() {
    super.initState();
    _sonucAboneligi = PremiumSatinAlmaServisi.sonuclar.listen(_sonucGeldi);
    _initializePremiumService();
  }

  @override
  void dispose() {
    _sonucAboneligi?.cancel();
    super.dispose();
  }

  Future<void> _initializePremiumService() async {
    setState(() => _isLoading = true);
    try {
      await PremiumSatinAlmaServisi.initialize();
      final bool isPremium = await PremiumSatinAlmaServisi.checkPremiumStatus();
      if (isPremium && mounted) {
        Navigator.of(context).pop(true);
        return;
      }
    } catch (e) {
      debugPrint('Premium servis başlatma hatası: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Mağazanın bildirdiği satın alma sonucunu ekrana yansıtır.
  void _sonucGeldi(SatinAlmaSonucu sonuc) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);

    if (sonuc == SatinAlmaSonucu.basarili) {
      Navigator.of(context).pop(true);
      return;
    }

    // Geri yükleme sırasında gelen iptal/hata, geri yükleme bitince
    // gösterilecek "bulunamadı" mesajıyla zaten karşılanıyor.
    if (_isRestoring) return;

    setState(() => _isPurchasing = false);
    final String? mesaj = switch (sonuc) {
      SatinAlmaSonucu.hata => l10n.premiumPurchaseFailed,
      SatinAlmaSonucu.beklemede => l10n.premiumPurchasePending,
      _ => null, // İptalde kullanıcı zaten vazgeçti, mesaj gerekmez.
    };
    if (mesaj != null) _mesajGoster(mesaj);
  }

  void _mesajGoster(String mesaj) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj)));
  }

  Future<void> _purchasePremium(ProductDetails product) async {
    setState(() => _isPurchasing = true);
    // true dönmesi yalnızca ödeme penceresinin açıldığı anlamına gelir;
    // asıl sonuç _sonucGeldi'ye mağazadan gelir.
    final bool baslatildi = await PremiumSatinAlmaServisi.purchasePremium(product);
    if (!baslatildi && mounted) {
      setState(() => _isPurchasing = false);
      _mesajGoster(AppLocalizations.of(context).premiumPurchaseFailed);
    }
  }

  Future<void> _restorePurchases() async {
    setState(() {
      _isLoading = true;
      _isRestoring = true;
    });

    final Future<SatinAlmaSonucu?> basariBekle = PremiumSatinAlmaServisi.sonuclar
        .where((s) => s == SatinAlmaSonucu.basarili)
        .cast<SatinAlmaSonucu?>()
        .first
        .timeout(_geriYuklemeSuresi, onTimeout: () => null);

    await PremiumSatinAlmaServisi.restorePurchases();
    final SatinAlmaSonucu? sonuc = await basariBekle;

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isRestoring = false;
    });
    // Başarılıysa ekran _sonucGeldi tarafından zaten kapatıldı.
    if (sonuc == null) {
      _mesajGoster(AppLocalizations.of(context).premiumRestoreNotFound);
    }
  }

  /// Ürün mağazadan yüklenemediğinde satın al butonuna basılırsa çalışır.
  Future<void> _urunYokken() async {
    if (kDebugMode) {
      await _showTestModeWarning();
      return;
    }
    await _initializePremiumService();
    if (mounted && PremiumSatinAlmaServisi.premiumLifetime == null) {
      _mesajGoster(AppLocalizations.of(context).premiumProductUnavailable);
    }
  }

  /// Yalnızca debug derlemede: mağaza ürünü yokken premium'u elle açar.
  Future<void> _showTestModeWarning() async {
    final l10n = AppLocalizations.of(context);
    final bool? onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.premiumTestDialogTitle),
        content: Text(l10n.premiumTestDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.premiumTestDialogCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.premiumTestDialogConfirm),
          ),
        ],
      ),
    );
    if (onay != true) return;

    await PlanManager.setPlan(PlanType.premium);
    await PlanManager.setUnlimitedPass(true);
    if (!mounted) return;
    _mesajGoster(l10n.premiumTestActivated);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Container(
        decoration: AppTheme.backgroundDecoration,
        child: Column(
          children: [
            AppBar(
              title: Text(l10n.premiumScreenTitle, style: AppTheme.heading(fontSize: 20)),
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
              centerTitle: true,
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Premium başlık
                          Center(
                            child: Column(
                              children: [
                                Text(l10n.premiumHeadline, style: AppTheme.heading(fontSize: 32, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 8),
                                Text(
                                  l10n.premiumTagline,
                                  style: AppTheme.body(fontSize: 16, color: Colors.white.withValues(alpha: 0.9)),
                                ),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 20),
                          
                          // Premium özellikleri
                          _buildFeatureItem(Icons.category, l10n.premiumFeatureCategoriesTitle, l10n.premiumFeatureCategoriesDesc),
                          _buildFeatureItem(Icons.all_inclusive, l10n.premiumFeaturePassTitle, l10n.premiumFeaturePassDesc),
                          _buildFeatureItem(Icons.extension, l10n.premiumFeatureWordsTitle, l10n.premiumFeatureWordsDesc),
                          _buildFeatureItem(Icons.block, l10n.premiumFeatureNoAdsTitle, l10n.premiumFeatureNoAdsDesc),
                          _buildFeatureItem(Icons.verified, l10n.premiumFeatureLifetimeTitle, l10n.premiumFeatureLifetimeDesc),
                          
                          const SizedBox(height: 20),
                          
                          // Satın alma seçenekleri
                          _buildPurchaseOption(
                            PremiumSatinAlmaServisi.premiumLifetime,
                            l10n.premiumLifetimeTitle,
                            l10n.premiumLifetimeSubtitle,
                            isRecommended: true,
                          ),

                          
                          const SizedBox(height: 20),
                          
                          // Geri yükleme butonu
                          Center(
                            child: TextButton(
                              onPressed: _isLoading ? null : _restorePurchases,
                              child: Text(
                                l10n.premiumRestore,
                                style: AppTheme.body(color: Colors.white, fontWeight: FontWeight.w700).copyWith(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 15),
                          
                          // Bilgilendirme metni
                          Text(
                            l10n.premiumStoreInfo,
                            style: AppTheme.body(fontSize: 12, color: Colors.white.withValues(alpha: 0.7)),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.clayDecoration(
              background: Colors.white,
              borderColor: Colors.white,
              shadowColor: Colors.white.withValues(alpha: 0.4),
              radius: 12,
              borderWidth: 2,
              shadowOffset: 2,
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.heading(fontSize: 16)),
                Text(
                  description,
                  style: AppTheme.body(fontSize: 14, color: Colors.white.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseOption(
    ProductDetails? product,
    String title,
    String subtitle, {
    bool isRecommended = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final bool hasRealProduct = product != null;
    // Fiyat yalnızca mağazadan gelir; ürün yüklenemediyse fiyat gösterilmez.
    final String? price = hasRealProduct ? product.price : null;
    final String productTitle = hasRealProduct ? product.title : title;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.clayDecoration(
        background: Colors.white,
        borderColor: isRecommended ? AppColors.secondaryDark : AppColors.primaryDark,
        shadowColor: isRecommended ? AppColors.secondaryDark : AppColors.primaryDark,
        radius: 20,
        borderWidth: isRecommended ? 3.5 : 2.5,
        shadowOffset: isRecommended ? 6 : 4,
      ),
      child: Column(
        children: [
          if (isRecommended)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: AppTheme.clayDecoration(
                background: AppColors.secondary,
                borderColor: AppColors.secondaryDark,
                shadowColor: AppColors.secondaryDark,
                radius: 20,
                borderWidth: 2,
                shadowOffset: 2,
              ),
              child: Text(l10n.premiumRecommended, style: AppTheme.heading(fontSize: 12)),
            ),

          if (isRecommended) const SizedBox(height: 12),

          Text(productTitle, style: AppTheme.heading(fontSize: 18, color: AppColors.primary)),

          const SizedBox(height: 8),

          Text(subtitle, style: AppTheme.body(fontSize: 14, color: Colors.grey[600]!)),

          const SizedBox(height: 16),

          if (price != null) ...[
            Text(price, style: AppTheme.heading(fontSize: 26, color: AppColors.primary)),
            Text(l10n.premiumOneTimePayment, style: AppTheme.body(fontSize: 12, color: Colors.grey[600]!)),
          ],

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: Container(
              // Ink yerine Container + Material/InkWell (ghost render
              // sorunu için bkz. yukarıdaki açıklama).
              decoration: AppTheme.clayDecoration(
                background: AppColors.secondary,
                borderColor: AppColors.secondaryDark,
                shadowColor: AppColors.secondaryDark,
                radius: 14,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _isPurchasing ? null : () => hasRealProduct ? _purchasePremium(product) : _urunYokken(),
                  child: Center(
                    child: _isPurchasing
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                          )
                        : Text(hasRealProduct ? l10n.premiumBuy : l10n.premiumRetry, style: AppTheme.heading(fontSize: 16)),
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
