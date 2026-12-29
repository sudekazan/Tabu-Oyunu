import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Reklam kimlikleri ayrı dosyalarda duruyor. Biri başka bir AdMob hesabında
/// kalırsa o platformun reklam geliri yanlış hesaba gider; bu test hepsinin
/// sitedeki app-ads.txt ile aynı hesapta olduğunu denetler.
void main() {
  const String dogruHesap = '7331912696640483';

  Set<String> hesaplar(String metin) => RegExp(r'ca-app-pub-(\d{16})')
      .allMatches(metin)
      .map((m) => m.group(1)!)
      .toSet();

  /// Gerçek reklam birimlerini tanımlayan satırlar (Google'ın test birimleri hariç).
  String reklamBirimleri(String platform) =>
      File('lib/core/reklam_servisi.dart')
          .readAsLinesSync()
          .where((s) => RegExp('_(banner|tamSayfa|odullu)$platform = ').hasMatch(s))
          .join('\n');

  test('iPhone doğru AdMob hesabını kullanır', () {
    expect(hesaplar(File('ios/Runner/Info.plist').readAsStringSync()), {dogruHesap});
    expect(hesaplar(reklamBirimleri('Ios')), {dogruHesap});
  });

  test('Android doğru AdMob hesabını kullanır', () {
    expect(
      hesaplar(File('android/app/src/main/AndroidManifest.xml').readAsStringSync()),
      {dogruHesap},
    );
    expect(hesaplar(reklamBirimleri('Android')), {dogruHesap});
  }, skip: 'Android yayınından önce kimlikler değişecek; o zaman bu skip kaldırılmalı.');
}
