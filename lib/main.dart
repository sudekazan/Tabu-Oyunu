import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'l10n/app_localizations.dart';
import 'screens/giris_ekrani.dart';
import 'screens/kategoriler_sayfasi.dart';
import 'screens/ayarlar_screens.dart';
import 'screens/premium_satin_alma_ekrani.dart';
import 'core/app_routes.dart';
import 'screens/nasil_oynanir_ekrani.dart';
import 'core/reklam_servisi.dart';
import 'core/premium_satin_alma_servisi.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Uygulamaya gömülü Fredoka fontunun lisansı (SIL OFL 1.1).
  LicenseRegistry.addLicense(() async* {
    final lisans = await rootBundle.loadString('assets/google_fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['google_fonts'], lisans);
  });

  runApp(const TabuUygulamasi());

  if (!kIsWeb) {
    // Satın alma servisi (yarım kalmış satın almaları dinleyen akış ve
    // ürün bilgisi) arka planda başlar; mağazaya bağlanmak yavaşsa açılış
    // beklemez. Premium ekranı bu işlemi kendisi de çağırır.
    unawaited(PremiumSatinAlmaServisi.initialize());
  }

  if (!kIsWeb) {
    // Reklam izni formu (gerekiyorsa) ve AdMob, uygulama açıldıktan sonra
    // başlar; ağ yavaşsa açılış ekranı beklemez. Reklam yükleyen ekranlar
    // bu işlemin bitmesini kendileri bekler.
    unawaited(ReklamServisi.initialize());
  }
}

class TabuUygulamasi extends StatelessWidget {
  const TabuUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.purple,
        fontFamily: GoogleFonts.nunito().fontFamily,
        useMaterial3: true,
      ),
      // Şu an sadece Türkçe destekleniyor, ama metinler artık sabit string
      // olarak dosyalara serpilmek yerine lib/l10n/app_tr.arb'den geliyor;
      // yeni bir dil eklemek tek bir .arb dosyası + çeviri kadar iş.
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const GirisEkraniSayfasi(),
      // Argüman almayan ekranlar için isimli route tablosu. Hangi
      // ekranların doğrudan erişilebilir olduğu burada tek bakışta görülüyor.
      routes: {
        AppRoutes.kategoriler: (context) => const KategorilerSayfasi(),
        AppRoutes.ayarlar: (context) => const AyarlarEkrani(),
        AppRoutes.premium: (context) => const PremiumSatinAlmaEkrani(),
        AppRoutes.nasilOynanir: (context) => const NasilOynanirEkrani(),
      },
    );
  }
}


