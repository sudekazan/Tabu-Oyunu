import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Reklam kimlikleri üç ayrı dosyada duruyor. Biri başka bir AdMob hesabında
/// kalırsa o platformun reklam geliri yanlış hesaba gider; bu test hepsinin
/// sitedeki app-ads.txt ile aynı hesapta olduğunu denetler.
void main() {
  const String dogruHesap = '7331912696640483';
  const String googleTestHesabi = '3940256099942544';

  Set<String> hesaplar(String dosya) =>
      RegExp(r'ca-app-pub-(\d{16})')
          .allMatches(File(dosya).readAsStringSync())
          .map((m) => m.group(1)!)
          .where((hesap) => hesap != googleTestHesabi)
          .toSet();

  for (final String dosya in [
    'lib/core/reklam_servisi.dart',
    'android/app/src/main/AndroidManifest.xml',
    'ios/Runner/Info.plist',
  ]) {
    test('$dosya doğru AdMob hesabını kullanır', () {
      expect(hesaplar(dosya), {dogruHesap});
    });
  }
}
