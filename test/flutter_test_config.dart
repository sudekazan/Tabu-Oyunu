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
/// Yalnızca `assets/google_fonts/` içine gömülü Fredoka önceden yüklenir.
/// Nunito gömülü olmadığı için internetten indirilmeye çalışılır; bu da test
/// bölgesi dışında hata verir.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<FontWeight> agirliklar = [
    FontWeight.w300,
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
  ];
  for (final FontWeight agirlik in agirliklar) {
    GoogleFonts.fredoka(fontWeight: agirlik);
  }
  await GoogleFonts.pendingFonts();

  await testMain();
}
