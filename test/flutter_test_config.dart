import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tüm testlerden önce bir kez çalışır.
///
/// GoogleFonts fontları ilk kullanıldıkları anda arka planda yükler. Yükleme
/// test bittikten sonra tamamlanınca Flutter bekleyen bir ekran yenilemesi
/// bulur ve testi başarısız sayar. Fontları burada önceden yükleyip bu
/// zamanlamayı ortadan kaldırıyoruz.
///
/// İnternetten indirme kapalı: bir font `assets/google_fonts/` içinde
/// gömülü değilse testler hata verir. Böylece uygulamanın çevrimdışı da
/// doğru fontla açıldığı güvence altına alınır.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final int agirlik in [300, 400, 500, 600, 700]) {
    GoogleFonts.fredoka(fontWeight: FontWeight.values[agirlik ~/ 100 - 1]);
  }
  for (final int agirlik in [400, 500, 600, 700, 800, 900]) {
    GoogleFonts.nunito(fontWeight: FontWeight.values[agirlik ~/ 100 - 1]);
  }
  await GoogleFonts.pendingFonts();

  await testMain();
}
