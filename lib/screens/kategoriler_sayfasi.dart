import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../core/app_routes.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/plan_manager.dart';
import '../data/premium/kategoriler/index.dart';
import 'premium_satin_alma_ekrani.dart';
import '../core/reklam_servisi.dart';

class KategorilerSayfasi extends StatefulWidget {
  const KategorilerSayfasi({super.key});

  @override
  State<KategorilerSayfasi> createState() => _KategorilerSayfasiState();
}

class _KategorilerSayfasiState extends State<KategorilerSayfasi> {
  PlanType _plan = PlanType.free;
  Set<PremiumKategori> _seciliPremiumKategoriler = {};
  FreeKategori? _seciliFreeKategori;
  bool _premiumTum = false;
  BannerAd? _bannerAd;
  bool _bannerAdLoaded = false;

  @override
  void initState() {
    super.initState();
    _yukle();
    _loadBannerAd();
  }

  Future<void> _loadBannerAd() async {
    // Only load ads for non-premium users
    if (_plan != PlanType.premium) {
      _bannerAd = await ReklamServisi.createBannerAd();
      if (_bannerAd != null) {
        _bannerAd!.load().then((_) {
          if (mounted) {
            setState(() {
              _bannerAdLoaded = true;
            });
          }
        });
      }
    } else {
      // Ensure banner is hidden for premium users
      if (mounted) {
        setState(() {
          _bannerAdLoaded = false;
          _bannerAd?.dispose();
          _bannerAd = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    final plan = await PlanManager.getPlan();
    final secili = await PlanCategories.getSelectedPremiumCategories();
    final freeSel = await PlanCategories.getSelectedFreeCategory();
    if (mounted) {
      final bool wasPremium = _plan == PlanType.premium;
      setState(() {
        _plan = plan;
        _seciliPremiumKategoriler = secili;
        _seciliFreeKategori = freeSel;
        _premiumTum = plan == PlanType.premium && secili.isEmpty;
      });

      // Eğer premium durumu değiştiyse banner durumunu güncelle
      // (not: setState içinde _plan zaten güncellendiği için karşılaştırma
      // güncellemeden önce alınan wasPremium ile yapılmalı, yoksa bu koşul
      // hiçbir zaman tetiklenmezdi).
      if (wasPremium != (plan == PlanType.premium)) {
        _loadBannerAd();
      }
    }
  }

  Future<void> _togglePremiumKategori(PremiumKategori k) async {
    setState(() {
      _premiumTum = false;
      _seciliPremiumKategoriler.clear();
      _seciliPremiumKategoriler.add(k);
      // Premium kullanıcılar için free kategorileri temizleme zorunluluğunu kaldırıyoruz
      if (_plan != PlanType.premium) {
        _seciliFreeKategori = null; // Free kullanıcılar için tek seçim kuralını koru
      }
    });
    await PlanCategories.setSelectedPremiumCategories(_seciliPremiumKategoriler);
    await PlanCategories.setUseFreeSelection(false);
  }

  Future<void> _navigateToPremiumPage() async {
    // Aşağıdan kayarak gelen animasyon ile premium satın alma ekranına yönlendir
    final bool? purchased = await Navigator.of(context).push<bool>(
      AppRoutes.slide<bool>(const PremiumSatinAlmaEkrani(), begin: AppRoutes.fromBottom),
    );

    if (purchased == true) {
      // Premium satın alındı, planı güncelle
      setState(() => _plan = PlanType.premium);
      await PlanManager.setPlan(PlanType.premium);
    }
  }

  bool get _secimYapildiMi {
    if (_plan == PlanType.premium) {
      // Premium kullanıcılar için hem free hem premium seçimlerini kontrol et
      return _premiumTum || _seciliPremiumKategoriler.isNotEmpty || _seciliFreeKategori != null;
    } else {
      return _seciliFreeKategori != null;
    }
  }

  bool get _devamAktif => _secimYapildiMi;

  // --- Seçim işlemleri (davranış öncekiyle aynı) ---

  Future<void> _freeKategoriSec(FreeKategori k) async {
    setState(() {
      _seciliFreeKategori = k;
      _premiumTum = false;
      // Premium kullanıcılar premium seçimlerini koruyabilir
      if (_plan != PlanType.premium) {
        _seciliPremiumKategoriler.clear();
      }
    });
    await PlanCategories.setSelectedFreeCategory(k);
    await PlanCategories.setUseFreeSelection(true);
    await PlanCategories.setSelectedPremiumCategories(_seciliPremiumKategoriler);
  }

  Future<void> _premiumTumuSec() async {
    setState(() {
      _seciliFreeKategori = null;
      _premiumTum = !_premiumTum;
      if (_premiumTum) {
        _seciliPremiumKategoriler.clear();
      }
    });
    await PlanCategories.setSelectedPremiumCategories(_seciliPremiumKategoriler);
    await PlanCategories.setUseFreeSelection(false);
  }

  Future<void> _premiumCocuklarSec() async {
    setState(() {
      _premiumTum = false;
      if (_seciliPremiumKategoriler.contains(PremiumKategori.cocuklar)) {
        _seciliPremiumKategoriler.remove(PremiumKategori.cocuklar);
      } else {
        _seciliPremiumKategoriler.add(PremiumKategori.cocuklar);
      }
    });
    await PlanCategories.setSelectedPremiumCategories(_seciliPremiumKategoriler);
    await PlanCategories.setUseFreeSelection(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final Size size = MediaQuery.of(context).size;
    final bool isSmall = size.width < 360;
    final bool isMedium = size.width >= 360 && size.width < 600;

    final double pad = isSmall ? 12 : isMedium ? 16 : 24;
    final double titleFs = isSmall ? 20 : isMedium ? 22 : 24;
    final double gap = isSmall ? 10 : 12;
    final bool kilitli = _plan == PlanType.free;

    final List<_KategoriOge> premiumOgeler = [
      _KategoriOge(
        icon: premiumKategoriIconlari[PremiumKategori.cocuklar]!,
        title: l10n.categoryPremiumKids,
        secili: _seciliPremiumKategoriler.contains(PremiumKategori.cocuklar),
        onTap: _premiumCocuklarSec,
      ),
      ...PremiumKategori.values.where((k) => k != PremiumKategori.cocuklar).map(
            (k) => _KategoriOge(
              icon: premiumKategoriIconlari[k]!,
              title: premiumKategoriAdi(l10n, k),
              secili: _seciliPremiumKategoriler.contains(k),
              onTap: () => _togglePremiumKategori(k),
            ),
          ),
    ];

    return Scaffold(
      body: Container(
        decoration: AppTheme.backgroundDecoration,
        child: SafeArea(
          child: Column(
            children: [
              // Üst Bar
              Padding(
                padding: EdgeInsets.fromLTRB(pad - 8, 4, pad, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back, color: Colors.white, size: isSmall ? 22 : isMedium ? 24 : 28),
                    ),
                    SizedBox(width: isSmall ? 6 : 10),
                    Text(l10n.categoriesTitle, style: AppTheme.heading(fontSize: titleFs)),
                  ],
                ),
              ),

              // Banner reklam - sadece premium olmayan kullanıcılar için.
              // Başlığın altında durur; üstte olunca başlığı aşağı itiyordu.
              if (_plan != PlanType.premium && _bannerAdLoaded && _bannerAd != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: SizedBox(
                    width: _bannerAd!.size.width.toDouble(),
                    height: _bannerAd!.size.height.toDouble(),
                    child: AdWidget(ad: _bannerAd!),
                  ),
                ),

              // Gövde kartı
              Expanded(
                child: Container(
                  margin: EdgeInsets.fromLTRB(pad, 4, pad, pad),
                  decoration: AppTheme.clayDecoration(
                    background: Colors.white,
                    borderColor: AppColors.primary,
                    shadowColor: AppColors.primaryDark,
                    radius: isSmall ? 20 : 26,
                    borderWidth: 3,
                    shadowOffset: 7,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(isSmall ? 17 : 23),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(isSmall ? 12 : 16, isSmall ? 14 : 18, isSmall ? 12 : 16, isSmall ? 16 : 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // --- Ücretsiz ---
                          _bolumBasligi(l10n.planFreeOption, Icons.star_rounded, isSmall: isSmall),
                          SizedBox(height: gap),
                          _izgara(
                            isSmall: isSmall,
                            gap: gap,
                            kilitli: false,
                            ogeler: [
                              _KategoriOge(
                                icon: freeKategoriIconlari[FreeKategori.freeHavuz]!,
                                title: l10n.categoryFreePool,
                                secili: _seciliFreeKategori == FreeKategori.freeHavuz,
                                onTap: () => _freeKategoriSec(FreeKategori.freeHavuz),
                              ),
                              _KategoriOge(
                                icon: freeKategoriIconlari[FreeKategori.cocuklar]!,
                                title: l10n.categoryFreeKids,
                                secili: _seciliFreeKategori == FreeKategori.cocuklar,
                                onTap: () => _freeKategoriSec(FreeKategori.cocuklar),
                              ),
                            ],
                          ),

                          SizedBox(height: isSmall ? 20 : 26),

                          // --- Premium ---
                          _bolumBasligi(
                            l10n.planPremiumOption,
                            Icons.workspace_premium_rounded,
                            isSmall: isSmall,
                            trailing: kilitli ? _kilidiAcButonu(l10n, isSmall) : null,
                          ),
                          SizedBox(height: gap),
                          _genisKart(
                            icon: Icons.all_inclusive,
                            title: l10n.categoryPremiumPool,
                            secili: _premiumTum,
                            kilitli: kilitli,
                            isSmall: isSmall,
                            onTap: kilitli ? _navigateToPremiumPage : _premiumTumuSec,
                          ),
                          SizedBox(height: gap),
                          _izgara(
                            isSmall: isSmall,
                            gap: gap,
                            kilitli: kilitli,
                            ogeler: premiumOgeler,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 12),
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5)),
        ]),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: isSmall ? 56 : 64,
            child: Opacity(
              // Buton gerçekten disable edilirse (onPressed: null) kullanıcı
              // neden tıklayamadığını anlayamıyordu; bunun yerine görsel olarak
              // soluklaştırıp tıklanabilir bırakıyoruz ki açıklayıcı bir uyarı
              // verebilelim.
              opacity: _devamAktif ? 1 : 0.5,
              child: Container(
                // Ink yerine Container + Material/InkWell (bkz. ayarlar_screens.dart
                // ile aynı düzeltme): Ink, bottomNavigationBar gibi kendi
                // Material'ını sağlayan yerlerde yanlış konumda çiziliyordu.
                decoration: AppTheme.clayDecoration(
                  background: AppColors.primary,
                  borderColor: AppColors.primaryDark,
                  shadowColor: AppColors.primaryDark,
                  radius: isSmall ? 14 : 16,
                  shadowOffset: 5,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(isSmall ? 14 : 16),
                    onTap: () {
                      if (!_devamAktif) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.categorySelectFirst),
                            backgroundColor: Colors.orange,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                        return;
                      }
                      Navigator.pushNamed(context, AppRoutes.ayarlar);
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.navigate_next, color: Colors.white, size: isSmall ? 26 : 30),
                        SizedBox(width: isSmall ? 8 : 12),
                        Text(
                          l10n.commonContinue,
                          style: AppTheme.heading(fontSize: isSmall ? 18 : 20, letterSpacing: 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- Görsel parçalar ---

  Widget _bolumBasligi(String title, IconData icon, {required bool isSmall, Widget? trailing}) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: isSmall ? 22 : 26),
        SizedBox(width: isSmall ? 6 : 8),
        Expanded(
          child: Text(title, style: AppTheme.heading(fontSize: isSmall ? 19 : 21, color: AppColors.primary)),
        ),
        ?trailing,
      ],
    );
  }

  Widget _kilidiAcButonu(AppLocalizations l10n, bool isSmall) {
    return GestureDetector(
      onTap: _navigateToPremiumPage,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isSmall ? 10 : 12, vertical: 5),
        decoration: AppTheme.clayDecoration(
          background: AppColors.secondary,
          borderColor: AppColors.secondaryDark,
          shadowColor: AppColors.secondaryDark,
          radius: 12,
          borderWidth: 2,
          shadowOffset: 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_open_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 4),
            Text(l10n.categoryUnlockPremium, style: AppTheme.heading(fontSize: isSmall ? 13 : 14)),
          ],
        ),
      ),
    );
  }

  /// İki sütunlu kategori ızgarası. Satırlar IntrinsicHeight ile eşitlenir,
  /// böylece iki satıra taşan isimler kartları farklı boylarda bırakmaz.
  Widget _izgara({
    required bool isSmall,
    required double gap,
    required bool kilitli,
    required List<_KategoriOge> ogeler,
  }) {
    final List<Widget> satirlar = [];
    for (int i = 0; i < ogeler.length; i += 2) {
      final a = ogeler[i];
      final b = i + 1 < ogeler.length ? ogeler[i + 1] : null;
      if (i > 0) satirlar.add(SizedBox(height: gap));
      satirlar.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _kare(a, kilitli: kilitli, isSmall: isSmall)),
              SizedBox(width: gap),
              Expanded(child: b == null ? const SizedBox() : _kare(b, kilitli: kilitli, isSmall: isSmall)),
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: satirlar);
  }

  Widget _ikonCipi(IconData icon, {required bool secili, required bool kilitli, required double size}) {
    final Color bg = kilitli
        ? const Color(0xFFF1EEF4)
        : secili
            ? AppColors.primary
            : AppColors.primarySoft;
    final Color fg = kilitli
        ? const Color(0xFFA79BB3)
        : secili
            ? Colors.white
            : AppColors.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: fg, size: size * 0.56),
    );
  }

  Widget _durumRozeti({required bool secili, required bool kilitli}) {
    if (kilitli) {
      return const Icon(Icons.lock_rounded, color: Color(0xFFB9AEC4), size: 20);
    }
    return Icon(
      secili ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
      color: secili ? AppColors.primary : const Color(0xFFD9CCE6),
      size: 22,
    );
  }

  BoxDecoration _kartDekoru({required bool secili, required double radius}) {
    return AppTheme.clayDecoration(
      background: secili ? AppColors.primarySoft : Colors.white,
      borderColor: secili ? AppColors.primary : const Color(0xFFE6DAF2),
      shadowColor: secili ? AppColors.primaryDark : const Color(0xFFE6DAF2),
      radius: radius,
      borderWidth: secili ? 2.5 : 2,
      shadowOffset: secili ? 4 : 3,
    );
  }

  /// Izgaradaki kare kart: üstte ikon, altta isim, sağ üstte durum rozeti.
  Widget _kare(_KategoriOge oge, {required bool kilitli, required bool isSmall}) {
    final double radius = isSmall ? 16 : 18;
    final bool secili = oge.secili && !kilitli;
    return Container(
      decoration: _kartDekoru(secili: secili, radius: radius),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: kilitli ? _navigateToPremiumPage : oge.onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 12, 10, isSmall ? 12 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ikonCipi(oge.icon, secili: secili, kilitli: kilitli, size: isSmall ? 40 : 46),
                    const Spacer(),
                    _durumRozeti(secili: secili, kilitli: kilitli),
                  ],
                ),
                SizedBox(height: isSmall ? 10 : 12),
                Text(
                  oge.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body(
                    fontSize: isSmall ? 14 : 15,
                    fontWeight: FontWeight.w800,
                    color: kilitli
                        ? Colors.black38
                        : secili
                            ? AppColors.primary
                            : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Tam genişlikte yatay kart (Premium Havuz için).
  Widget _genisKart({
    required IconData icon,
    required String title,
    required bool secili,
    required bool kilitli,
    required bool isSmall,
    required VoidCallback onTap,
  }) {
    final double radius = isSmall ? 16 : 18;
    final bool aktif = secili && !kilitli;
    return Container(
      decoration: _kartDekoru(secili: aktif, radius: radius),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(
              children: [
                _ikonCipi(icon, secili: aktif, kilitli: kilitli, size: isSmall ? 40 : 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: AppTheme.body(
                      fontSize: isSmall ? 15 : 16,
                      fontWeight: FontWeight.w800,
                      color: kilitli
                          ? Colors.black38
                          : aktif
                              ? AppColors.primary
                              : Colors.black87,
                    ),
                  ),
                ),
                _durumRozeti(secili: aktif, kilitli: kilitli),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KategoriOge {
  const _KategoriOge({
    required this.icon,
    required this.title,
    required this.secili,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool secili;
  final VoidCallback onTap;
}
