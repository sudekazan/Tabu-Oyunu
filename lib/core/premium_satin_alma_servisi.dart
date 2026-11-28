import 'dart:async';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'plan_manager.dart';

/// Mağazadan gelen satın alma sonucunun ekrana iletilen özeti.
enum SatinAlmaSonucu { basarili, iptal, beklemede, hata }

/// [PremiumSatinAlmaServisi]'nin uyması gereken arayüz. Testlerde gerçek
/// mağaza SDK'sını yüklemeden sahte bir implementasyon enjekte edebilmek
/// için var.
abstract class PremiumSatinAlmaServisiBase {
  ProductDetails? get premiumLifetime;
  bool get isAvailable;

  /// Satın alma ve geri yükleme sonuçları. Mağaza sonucu ödeme penceresi
  /// kapandıktan sonra bildirir; ekranlar sonucu buradan dinler.
  Stream<SatinAlmaSonucu> get sonuclar;

  Future<void> initialize();
  Future<bool> purchasePremium(ProductDetails product);
  Future<void> restorePurchases();
  Future<bool> checkPremiumStatus();
  void dispose();
}

/// Gerçek `in_app_purchase` tabanlı implementasyon.
class InAppPurchasePremiumServisi implements PremiumSatinAlmaServisiBase {
  static const String _premiumProductId = 'tabu_premium_lifetime';

  final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  final StreamController<SatinAlmaSonucu> _sonuclar =
      StreamController<SatinAlmaSonucu>.broadcast();

  bool _isAvailable = false;
  List<ProductDetails> _products = [];

  @override
  Stream<SatinAlmaSonucu> get sonuclar => _sonuclar.stream;

  @override
  ProductDetails? get premiumLifetime {
    try {
      return _products.firstWhere((product) => product.id == _premiumProductId);
    } catch (e) {
      return null;
    }
  }

  @override
  bool get isAvailable => _isAvailable;

  @override
  Future<void> initialize() async {
    try {
      _isAvailable = await _inAppPurchase.isAvailable();
      if (!_isAvailable) return;

      // Dinleyici yalnızca bir kez kurulur; initialize birden çok kez
      // çağrılsa da aynı satın alma iki kez işlenmez.
      _subscription ??= _inAppPurchase.purchaseStream.listen(
        _onPurchaseUpdate,
        onError: (Object error) => _sonuclar.add(SatinAlmaSonucu.hata),
      );

      // Ürün daha önce yüklenemediyse (ör. internet yoktu) yeniden dene.
      if (premiumLifetime == null) await _loadProducts();
    } catch (e) {
      // Premium servis başlatma hatası
    }
  }

  Future<void> _loadProducts() async {
    try {
      final Set<String> productIds = {_premiumProductId};
      final ProductDetailsResponse response = await _inAppPurchase.queryProductDetails(productIds);
      _products = response.productDetails;
    } catch (e) {
      // Ürün yükleme hatası
    }
  }

  @override
  Future<bool> purchasePremium(ProductDetails product) async {
    try {
      if (!_isAvailable) return false;

      final PurchaseParam purchaseParam = PurchaseParam(productDetails: product);
      return await _inAppPurchase.buyNonConsumable(purchaseParam: purchaseParam);
    } catch (e) {
      return false;
    }
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) async {
    for (final PurchaseDetails purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.productID != _premiumProductId) continue;

      switch (purchaseDetails.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await PlanManager.setPlan(PlanType.premium);
          await PlanManager.setUnlimitedPass(true);
          _sonuclar.add(SatinAlmaSonucu.basarili);
        case PurchaseStatus.canceled:
          _sonuclar.add(SatinAlmaSonucu.iptal);
        case PurchaseStatus.pending:
          _sonuclar.add(SatinAlmaSonucu.beklemede);
        case PurchaseStatus.error:
          _sonuclar.add(SatinAlmaSonucu.hata);
      }

      if (purchaseDetails.pendingCompletePurchase) {
        await _inAppPurchase.completePurchase(purchaseDetails);
      }
    }
  }

  @override
  Future<void> restorePurchases() async {
    try {
      await _inAppPurchase.restorePurchases();
    } catch (e) {
      // Geri yükleme hatası
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }

  @override
  Future<bool> checkPremiumStatus() async {
    try {
      // Şimdilik sadece mevcut plan durumunu kontrol et
      // Gerçek uygulamada bu kısım Google Play/App Store API'leri ile entegre edilecek
      final PlanType currentPlan = await PlanManager.getPlan();
      return currentPlan == PlanType.premium;
    } catch (e) {
      return false;
    }
  }
}

/// Premium satın alma işlemleri için statik kolaylık cephesi (facade).
///
/// Çağrı noktaları önceden olduğu gibi `PremiumSatinAlmaServisi.initialize()`
/// gibi statik metotları kullanmaya devam eder. Testlerde gerçek mağaza
/// SDK'sını yüklemeden `PremiumSatinAlmaServisi.instance = SahteServis();`
/// ile tüm davranış değiştirilebilir.
class PremiumSatinAlmaServisi {
  PremiumSatinAlmaServisi._();

  static PremiumSatinAlmaServisiBase instance = InAppPurchasePremiumServisi();

  static ProductDetails? get premiumLifetime => instance.premiumLifetime;
  static Stream<SatinAlmaSonucu> get sonuclar => instance.sonuclar;
  static bool get isAvailable => instance.isAvailable;

  static Future<void> initialize() => instance.initialize();
  static Future<bool> purchasePremium(ProductDetails product) => instance.purchasePremium(product);
  static Future<void> restorePurchases() => instance.restorePurchases();
  static Future<bool> checkPremiumStatus() => instance.checkPremiumStatus();
  static void dispose() => instance.dispose();
}
