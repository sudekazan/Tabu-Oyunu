# Tabu (TabuOyunu)
Arkadaşlarla oynanan kelime tahmin oyunu: 2–8 oyuncu, kategoriler, süreli turlar. Premium: reklamsız, sınırsız pas, premium kategoriler. README'ye göre mağaza yayını adımları henüz tamamlanmadı.

# Teknoloji
- Flutter, sunucu ve Firebase yok. Kayıt: shared_preferences.
- Reklam: AdMob (`ADMOB_KURULUM.md`). Satın alma: `in_app_purchase` (RevenueCat değil), ürün `tabu_premium_lifetime`.
- Dil: gen-l10n, şimdilik yalnızca `lib/l10n/app_tr.arb`.

# Yapı
- Oyun mantığı: `lib/core/game_engine.dart`. Saf Dart, testli.
- Oyun akışı (süre, kelime seçimi, reklam, ses): `lib/core/oyun_denetleyicisi.dart`; yardımcıları `lib/core/tur_sayaci.dart`, `lib/data/kelime_secici.dart`. `lib/screens/oyun_sayfasi.dart` yalnızca çizer, parçaları `lib/screens/oyun/` içinde.
- Kelimeler: `assets/data/*.json` (`free_*`, `premium_*`, `ana_havuz.json`); yükleme `lib/data/kelime_deposu.dart`.
- Reklam: `lib/core/reklam_servisi.dart`. Satın alma: `lib/core/premium_satin_alma_servisi.dart`.
- Ekranlar: `lib/screens/`. Yollar ve tema: `lib/core/app_routes.dart`, `app_theme.dart`.

# Komutlar
```bash
flutter analyze
flutter test
flutter gen-l10n   # ARB dosyası değişince
```

# Kurallar
- Kelime eklerken: tekrar yok, kelimenin kendisi yasaklı kelimeler arasında geçmez, uygunsuz ya da aşırı teknik kelime yok.
- Yeni metni `app_tr.arb` dosyasına ekle, koda yazma.
- Oyun kuralı değişirse `test/game_engine_test.dart` testlerini güncelle.
- Commit mesajları Türkçe, kısa ve anlaşılır olsun. Başına `fix:`, `feat:`, `düzeltme:` gibi ön ek konmaz. Emir kipinde yaz, örnek: `Oyun mantığını GameEngine'e ayır`

# Son kararlar
- 2026-10-31: Kelime verisi Dart dosyalarından `assets/data/*.json` dosyalarına taşındı.
- 2026-10-31: Oyun mantığı GameEngine'e ayrıldı; lokalizasyon altyapısı (gen-l10n) kuruldu.
- 2026-11-05: Arayüz kil (clay) tasarım diline geçirildi (kalın kenarlık, düz ofset gölge, Fredoka/Nunito fontları), mevcut mor/turuncu marka renkleri korundu.
- 2026-11-05: iOS minimum sürümü 15.0'a yükseltildi (Flutter'ın sahne tabanlı iOS altyapısı bunu gerektiriyor).
- 2026-11-17: Mağaza adı "Kelimebaz: Tabu Oyunu"; telefonda ikon altındaki ad "Tabu" kalıyor.
- 2026-11-17: Uygulama ikonu kil tarzı kart logosu oldu (mor-turuncu çapraz geçişli zemin). Giriş ekranında logonun zeminsiz hâli `assets/logo.png` kullanılıyor.
- 2026-11-28: Oyun başındaki tam ekran reklam kaldırıldı; tam ekran reklam yalnızca oyun sonunda çıkıyor.
- 2026-11-28: Ses için `audioplayers` paketi eklendi; sesler `tool/ses_uret.py` ile üretiliyor (`assets/sounds/`).
- 2026-11-28: Giriş ekranı başlığı "Kelimebaz" oldu.
- 2026-12-11: Fredoka'ya eksik Türkçe harfler (ş Ş ğ Ğ İ) eklenip uygulamaya gömüldü (`assets/google_fonts/`, `tool/fredoka_turkce.py`).
- 2026-12-19: App Store: kategori Oyunlar › Kelime + Aile; uygulama ücretsiz, tüm ülkelerde; yaş sınırı 4+.
- 2026-12-19: Premium (`tabu_premium_lifetime`, "Ömür Boyu Premium") fiyatı ₺149,99, temel ülke Türkiye; rakiplerin tam sürüm fiyatına göre seçildi.
- 2026-12-20: Nunito da uygulamaya gömüldü (`assets/google_fonts/`, `tool/nunito_sabit.py`); testlerde internetten font indirme kapalı, gömülü olmayan font testleri bozar.
- 2026-12-22: Çin anakarası satış ülkelerinden çıkarıldı (orada yayın için güvenlik değerlendirmesi, yapay zekâ içerik beyanı ve oyun lisansı gerekiyor).
- 2026-12-29: Doğru AdMob hesabı `pub-7331912696640483`; iPhone buna geçti. Android şimdilik yayınlanmıyor ve kimlikleri eski hesapta (`2127…`): Android yayınından önce yeni hesapta 4 kimlik oluşturulup `reklam_servisi.dart` ve `AndroidManifest.xml` güncellenecek, `test/reklam_hesabi_test.dart` içindeki `skip` kaldırılacak.
