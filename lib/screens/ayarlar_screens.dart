import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../core/app_routes.dart';
import 'oyun_sayfasi.dart';
import '../core/plan_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AyarlarEkrani extends StatefulWidget {
  /// Verilmeyen değerler için son oyunda kullanılan ayarlar, o da yoksa
  /// varsayılanlar (çeviri dosyasındaki takım adları, 60 sn, 3 pas, 30 puan)
  /// kullanılır.
  final String? initialTakim1Adi;
  final String? initialTakim2Adi;
  final int? initialOyunSuresi;
  final int? initialPasHakki;
  final int? initialBitisPuani;

  const AyarlarEkrani({
    super.key,
    this.initialTakim1Adi,
    this.initialTakim2Adi,
    this.initialOyunSuresi,
    this.initialPasHakki,
    this.initialBitisPuani,
  });

  @override
  State<AyarlarEkrani> createState() => _AyarlarEkraniState();
}

class _AyarlarEkraniState extends State<AyarlarEkrani> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _takim1Controller;
  late final TextEditingController _takim2Controller;
  
  late int _oyunSuresi;
  late int _pasHakki;
  late int _bitisPuani;
  
  final List<int> _sureSecenekleri = [30, 60, 90, 120];
  final List<int> _pasSecenekleri = [1, 2, 3, 5];
  final List<int> _puanSecenekleri = [20, 30, 50, 100];

  // Son oyunun ayarları burada saklanır; "Yeniden Oyna" aynı ayarlarla açılır.
  static const String _takim1Anahtari = 'ayar_takim1_adi';
  static const String _takim2Anahtari = 'ayar_takim2_adi';
  static const String _sureAnahtari = 'ayar_oyun_suresi';
  static const String _pasAnahtari = 'ayar_pas_hakki';
  static const String _puanAnahtari = 'ayar_bitis_puani';
  static const int _takimAdiEnFazla = 20;

  int _adim = 1;
  PlanType _plan = PlanType.free;
  bool _unlimitedPass = false;

  // Responsive yardımcıları
  Size get _screenSize => MediaQuery.of(context).size;
  double get _screenWidth => _screenSize.width;
  bool get _isSmall => _screenWidth < 360;
  bool get _isMedium => _screenWidth >= 360 && _screenWidth < 600;

  EdgeInsets get _padAll => EdgeInsets.all(_isSmall ? 8 : _isMedium ? 12 : 16);
  EdgeInsets get _padOuter => EdgeInsets.all(_isSmall ? 8 : _isMedium ? 10 : 12);
  double get _titleFs => _isSmall ? 20 : _isMedium ? 22 : 24;
  double get _sectionTitleFs => _isSmall ? 20 : _isMedium ? 22 : 22; // Başlıkları büyüt
  double get _labelFs => _isSmall ? 14 : _isMedium ? 16 : 16;
  double get _buttonFs => _isSmall ? 16 : _isMedium ? 17 : 18;
  EdgeInsets get _padAllReducedVertical {
    final base = _isSmall ? 12.0 : _isMedium ? 16.0 : 24.0;
    return EdgeInsets.fromLTRB(base, base * 0.8, base, base * 0.8); // Üst-alt %20 azalt
  }

  @override
  void initState() {
    super.initState();
    _takim1Controller = TextEditingController(text: widget.initialTakim1Adi);
    _takim2Controller = TextEditingController(text: widget.initialTakim2Adi);
    _oyunSuresi = widget.initialOyunSuresi ?? 60;
    _pasHakki = widget.initialPasHakki ?? 3;
    _bitisPuani = widget.initialBitisPuani ?? 30;
    _loadPlanPrefs();
    _sonAyarlariYukle();
  }

  /// Son oyunda kullanılan takım adlarını ve ayarları geri yükler. Ekrana
  /// parametreyle verilen değerler önceliklidir.
  Future<void> _sonAyarlariYukle() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    int? secenek(String anahtar, List<int> secenekler) {
      final int? deger = prefs.getInt(anahtar);
      return deger != null && secenekler.contains(deger) ? deger : null;
    }

    final String? takim1 = prefs.getString(_takim1Anahtari);
    final String? takim2 = prefs.getString(_takim2Anahtari);
    setState(() {
      if (widget.initialTakim1Adi == null && takim1 != null && takim1.trim().isNotEmpty) {
        _takim1Controller.text = takim1;
      }
      if (widget.initialTakim2Adi == null && takim2 != null && takim2.trim().isNotEmpty) {
        _takim2Controller.text = takim2;
      }
      if (widget.initialOyunSuresi == null) _oyunSuresi = secenek(_sureAnahtari, _sureSecenekleri) ?? _oyunSuresi;
      if (widget.initialPasHakki == null) _pasHakki = secenek(_pasAnahtari, _pasSecenekleri) ?? _pasHakki;
      if (widget.initialBitisPuani == null) _bitisPuani = secenek(_puanAnahtari, _puanSecenekleri) ?? _bitisPuani;
    });
  }

  Future<void> _ayarlariKaydet(String takim1, String takim2) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_takim1Anahtari, takim1);
    await prefs.setString(_takim2Anahtari, takim2);
    await prefs.setInt(_sureAnahtari, _oyunSuresi);
    await prefs.setInt(_pasAnahtari, _pasHakki);
    await prefs.setInt(_puanAnahtari, _bitisPuani);
  }

  Future<void> _loadPlanPrefs() async {
    final plan = await PlanManager.getPlan();
    final unlimited = await PlanManager.getUnlimitedPass();
    if (mounted) {
      setState(() {
        _plan = plan;
        // Free kullanıcılar için sınırsız pas otomatik olarak kapatılsın
        _unlimitedPass = plan == PlanType.premium ? unlimited : false;
      });
      
      // Free kullanıcılar için sınırsız pas ayarını güncelle
      if (plan == PlanType.free && unlimited) {
        await PlanManager.setUnlimitedPass(false);
      }
    }
  }

  bool _varsayilanAdlarYazildi = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Çeviriler initState'te okunamaz; varsayılan adlar burada bir kez yazılır.
    if (_varsayilanAdlarYazildi) return;
    _varsayilanAdlarYazildi = true;
    final l10n = AppLocalizations.of(context);
    if (widget.initialTakim1Adi == null) _takim1Controller.text = l10n.defaultTeam1;
    if (widget.initialTakim2Adi == null) _takim2Controller.text = l10n.defaultTeam2;
  }

  @override
  void dispose() {
    _takim1Controller.dispose();
    _takim2Controller.dispose();
    super.dispose();
  }

  Widget _adimGovdesi() {
    if (_adim == 1) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSectionTitle(AppLocalizations.of(context).settingsTeamNames, Icons.groups),
              const SizedBox(height: 6),
              FractionallySizedBox(
                widthFactor: 0.9,
                child: _buildInputCard(
                  controller: _takim1Controller,
                  label: AppLocalizations.of(context).settingsTeam1Label,
                  icon: Icons.emoji_events,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              FractionallySizedBox(
                widthFactor: 0.9,
                child: _buildInputCard(
                  controller: _takim2Controller,
                  label: AppLocalizations.of(context).settingsTeam2Label,
                  icon: Icons.emoji_events,
                  color: AppColors.secondary,
                  digerTakim: _takim1Controller,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(AppLocalizations.of(context).settingsGameSettings, Icons.tune),
        const SizedBox(height: 8),

        _buildDiscreteSliderCard(
          title: AppLocalizations.of(context).settingsDuration,
          subtitle: AppLocalizations.of(context).settingsSeconds,
          items: _sureSecenekleri,
          value: _oyunSuresi,
          color: AppColors.primary,
          onChanged: (v) => setState(() => _oyunSuresi = v),
        ),

        _buildDiscreteSliderCard(
          title: AppLocalizations.of(context).settingsPassCount,
          subtitle: _unlimitedPass ? AppLocalizations.of(context).commonUnlimited : AppLocalizations.of(context).settingsPieces,
          items: _pasSecenekleri,
          value: _pasHakki,
          color: AppColors.secondary,
          onChanged: (v) => setState(() => _pasHakki = v),
          showUnlimitedSwitch: true,
        ),

        _buildDiscreteSliderCard(
          title: AppLocalizations.of(context).settingsTargetScore,
          subtitle: AppLocalizations.of(context).settingsPoints,
          items: _puanSecenekleri,
          value: _bitisPuani,
          color: AppColors.primary,
          onChanged: (v) => setState(() => _bitisPuani = v),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: AppTheme.backgroundDecoration,
        child: SafeArea(
          child: Column(
            children: [
              // Üst Bar
              Container(
                padding: EdgeInsets.all(_isSmall ? 12 : _isMedium ? 14 : 16),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        if (_adim == 2) {
                          setState(() => _adim = 1);
                        } else {
                          Navigator.pop(context);
                        }
                      },
                      icon: Icon(Icons.arrow_back, color: Colors.white, size: _isSmall ? 22 : _isMedium ? 24 : 28),
                    ),
                    SizedBox(width: _isSmall ? 10 : 16),
                    Text(
                      _adim == 1 ? AppLocalizations.of(context).settingsTeamNames : AppLocalizations.of(context).settingsGameSettings,
                      style: AppTheme.heading(fontSize: _titleFs),
                    ),
                  ],
                ),
              ),
              
              Expanded(
                child: Container(
                  margin: _padOuter,
                  decoration: AppTheme.clayDecoration(
                    background: Colors.white,
                    borderColor: AppColors.primary,
                    shadowColor: AppColors.primaryDark,
                    radius: _isSmall ? 18 : 24,
                    borderWidth: 3,
                    shadowOffset: _isSmall ? 6 : 8,
                  ),
                  child: Stack(
                    children: [
                      // Dekoratif arka plan blob'ları
                      IgnorePointer(
                        child: Stack(
                          children: [
                            Positioned(
                              top: _isSmall ? 18 : 24,
                              left: _isSmall ? 18 : 24,
                              child: Container(
                                width: _isSmall ? 160 : 200,
                                height: _isSmall ? 160 : 200,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppColors.primary.withValues(alpha: 0.18),
                                      AppColors.primary.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: _isSmall ? 18 : 24,
                              right: _isSmall ? 18 : 24,
                              child: Container(
                                width: _isSmall ? 180 : 220,
                                height: _isSmall ? 180 : 220,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppColors.secondary.withValues(alpha: 0.18),
                                      AppColors.secondary.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // İçerik
                      Form(
                        key: _formKey,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                child: Padding(
                                  padding: _padAllReducedVertical,
                                  child: Center(child: _adimGovdesi()),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.all(_isSmall ? 12 : _isMedium ? 14 : 16),
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5)),
        ]),
        child: SizedBox(
          height: _isSmall ? 56 : 64,
          child: Container(
            // Ink yerine Container + Material/InkWell: Ink, dekorasyonunu en
            // yakın üst Material'ın katmanına çiziyor ve bottomNavigationBar
            // gibi kendi Material'ını sağlayan yerlerde yanlış konumda
            // (ekranın üstünde hayalet olarak) çizilmesine yol açıyordu.
            decoration: AppTheme.clayDecoration(
              background: AppColors.primary,
              borderColor: AppColors.primaryDark,
              shadowColor: AppColors.primaryDark,
              radius: _isSmall ? 14 : 16,
              shadowOffset: 5,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(_isSmall ? 14 : 16),
                onTap: () {
                  if (_adim == 1) {
                    if (_formKey.currentState!.validate()) {
                      setState(() => _adim = 2);
                    }
                    return;
                  }
                  _oyunuBaslat();
                },
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _adim == 1 ? Icons.navigate_next : Icons.play_circle_filled,
                        color: Colors.white,
                        size: _isSmall ? 26 : 30,
                      ),
                      SizedBox(width: _isSmall ? 8 : 12),
                      Text(
                        _adim == 1 ? AppLocalizations.of(context).commonContinue : AppLocalizations.of(context).startGameButton,
                        style: AppTheme.heading(fontSize: _buttonFs, letterSpacing: 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Oyunu başlat
  void _oyunuBaslat() {
    final String takim1 = _takim1Controller.text.trim();
    final String takim2 = _takim2Controller.text.trim();
    _ayarlariKaydet(takim1, takim2);
    Navigator.of(context).pushReplacement(
      AppRoutes.slide(
        OyunSayfasi(
          takim1Adi: takim1,
          takim2Adi: takim2,
          oyunSuresi: _oyunSuresi,
          pasHakki: (_unlimitedPass && _plan == PlanType.premium) ? 999999 : _pasHakki,
          bitisPuani: _bitisPuani,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: _isSmall ? 22 : 26),
        SizedBox(width: _isSmall ? 8 : 12),
        Text(title, style: AppTheme.heading(fontSize: _sectionTitleFs, color: AppColors.primary)),
      ],
    );
  }

  Widget _buildInputCard({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color color,
    TextEditingController? digerTakim,
  }) {
    return Container(
      decoration: AppTheme.clayDecoration(
        background: Colors.white,
        borderColor: color,
        shadowColor: color,
        radius: _isSmall ? 14 : 16,
        borderWidth: 2.5,
        shadowOffset: 3,
      ),
      child: TextFormField(
        controller: controller,
        textAlign: TextAlign.center,
        textAlignVertical: TextAlignVertical.center,
        maxLength: _takimAdiEnFazla,
        textCapitalization: TextCapitalization.words,
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return AppLocalizations.of(context).settingsTeamNameEmpty;
          }
          if (digerTakim != null &&
              value.trim().toLowerCase() == digerTakim.text.trim().toLowerCase()) {
            return AppLocalizations.of(context).settingsTeamNameSame;
          }
          return null;
        },
        style: AppTheme.body(fontSize: _isSmall ? 15 : 16, fontWeight: FontWeight.w700), // Ana takım adı 16px semi-bold
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: color, size: _isSmall ? 20 : 24),
          prefixIconConstraints: BoxConstraints(minWidth: _isSmall ? 36 : 40),
          // Simetrik boşluk için şeffaf bir suffix ikon ekleyerek metni gerçek ortada tutuyoruz
          suffixIcon: Opacity(
            opacity: 0,
            child: Icon(icon, color: color, size: _isSmall ? 20 : 24),
          ),
          floatingLabelAlignment: FloatingLabelAlignment.center,
          counterText: '',
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: _isSmall ? 8 : 10), // daha da azalt
          labelStyle: AppTheme.body(fontSize: 14, color: color.withValues(alpha: 0.9)),
        ),
      ),
    );
  }

  Widget _buildDiscreteSliderCard({
    required String title,
    required String subtitle,
    required List<int> items,
    required int value,
    required Color color,
    required ValueChanged<int> onChanged,
    bool showUnlimitedSwitch = false,
  }) {
    final int currentIndex = items.indexOf(value);
    final double currentValue = currentIndex.toDouble();

    return Container(
      margin: _padOuter,
      padding: _padAll,
      decoration: AppTheme.clayDecoration(
        background: Colors.white,
        borderColor: color.withValues(alpha: 0.5),
        shadowColor: color.withValues(alpha: 0.5),
        radius: _isSmall ? 14 : 16,
        borderWidth: 2,
        shadowOffset: 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(title, style: AppTheme.heading(fontSize: _labelFs, color: color)),
                  SizedBox(width: _isSmall ? 6 : 8),
                  Text(
                    '($subtitle)',
                    style: AppTheme.body(fontSize: _isSmall ? 12 : 14, color: Colors.grey[600]!),
                  ),
                ],
              ),
              // Free kullanıcılar bu satırı artık görür (kilitli halde); önceden
              // satır tamamen gizleniyordu ve kullanıcı premium'da böyle bir
              // özellik olduğunu hiç fark edemiyordu.
              if (showUnlimitedSwitch)
                Row(
                  children: [
                    Text(
                      AppLocalizations.of(context).commonUnlimited,
                      style: AppTheme.body(
                        fontSize: _isSmall ? 12 : 14,
                        color: _plan == PlanType.premium ? Colors.grey[700]! : Colors.grey[400]!,
                      )
                    ),
                    if (_plan == PlanType.premium)
                      Switch(
                        value: _unlimitedPass,
                        onChanged: (v) async {
                          setState(() => _unlimitedPass = v);
                          await PlanManager.setUnlimitedPass(v);
                        },
                        activeColor: color,
                      )
                    else
                      GestureDetector(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppLocalizations.of(context).unlimitedPassPremiumOnly),
                              backgroundColor: Colors.orange,
                              duration: Duration(seconds: 3),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Icon(Icons.lock, size: _isSmall ? 18 : 20, color: Colors.grey[400]),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          SizedBox(height: _isSmall ? 8 : 12),
          SizedBox(
            height: 50,
            child: Slider(
              value: currentValue,
              min: 0,
              max: (items.length - 1).toDouble(),
              divisions: items.length - 1,
              label: showUnlimitedSwitch && _unlimitedPass ? AppLocalizations.of(context).commonUnlimited : '${items[currentIndex]} $subtitle',
              onChanged: showUnlimitedSwitch && _unlimitedPass ? null : (newValue) {
                final int newIndex = newValue.round();
                onChanged(items[newIndex]);
              },
              activeColor: color,
              inactiveColor: color.withValues(alpha: 0.3),
            ),
          ),
          SizedBox(height: _isSmall ? 4 : 8),
        ],
      ),
    );
  }

}


