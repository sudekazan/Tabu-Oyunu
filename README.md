# Kelimebaz

Kelimebaz, iki takımın yasaklı kelimeleri söylemeden kelime anlatmaya çalıştığı Türkçe bir parti oyunudur.

**Durum:** iPhone sürümü yayında: [App Store'da Kelimebaz](https://apps.apple.com/tr/app/kelimebaz-tabu-oyunu/id6835619150). Android sürümü henüz yayınlanmadı. Oyun ücretsiz ve reklamlı; tek seferlik Premium reklamları kaldırır, sekiz kategori ve sınırsız pas seçeneği ekler.

<p>
  <img src="store_listing/tr/screenshots/iphone_6.9/1_oyun.png" width="140" alt="Oyun ekranı: anlatılacak kelime ve beş yasaklı kelime">
  <img src="store_listing/tr/screenshots/iphone_6.9/2_kategoriler.png" width="140" alt="Kategori seçme ekranı">
  <img src="store_listing/tr/screenshots/iphone_6.9/4_oyun_sonu.png" width="140" alt="Oyun sonu ekranı">
</p>

## Mimari

```mermaid
flowchart TD
    E["Ekranlar<br/>lib/screens"] --> M["Oyun kuralları<br/>GameEngine"]
    E --> K["Kelimeler<br/>KelimeDeposu"]
    E --> R["Reklam<br/>ReklamServisi"]
    E --> S["Satın alma<br/>PremiumSatinAlmaServisi"]
    K --> J[("assets/data/*.json")]
    R --> P["Plan bilgisi<br/>PlanManager"]
    S --> P
    P --> C[("Cihaz kaydı<br/>shared_preferences")]
```

Uygulama Flutter ile yazıldı. Kendi sunucusu yok, kelimeler uygulamanın içinde gelir.

## Üç zor karar

1. **Oyun kurallarını ekrandan ayırmak.** Puan, pas ve sıra kuralları önceden ekran kodunun içindeydi ve tek başına test edilemiyordu. Şimdi `GameEngine` içinde ve testli.
2. **Görülen kelimeleri sıra numarasıyla değil, kelimenin kendisiyle saklamak.** Liste her oyunda karıştırıldığı için sıra numarası sonraki oyunda başka bir kelimeyi gösterirdi.
3. **Reklam yüzünden oyunu bekletmemek.** Araya giren tam ekran reklam yalnızca oyun sonunda çıkar. Reklam 8 saniyede yüklenmezse oyun reklamsız devam eder.

## Kurulum ve testler

Dart 3.8.1 veya üstünü içeren bir Flutter sürümü gerekir. Geliştirme sırasında Google'ın test reklamları gösterilir.

```bash
flutter pub get
flutter run
flutter test
```

Testler oyun kurallarını, kelime verisini, oyun akışını, duraklatmayı ve reklam hesabını denetler. Android reklam hesabı testi, Android yayınına kadar atlanır. GitHub Actions, testleri her PR'da ve `main` dalında otomatik çalıştırır.

## Bilinen sınırlar

- `oyun_sayfasi.dart` çok büyük; süre, kelime yükleme ve reklam akışı aynı dosyada.
- Android reklam kimlikleri yayından önce yenilenecek.
- Arayüz ve kelimeler yalnızca Türkçe.
- Premium bilgisi cihazda saklanır; yeni cihazda satın almayı geri yüklemek gerekir.

## Yapay zekâ kullanımı

Bu projenin kodu Claude Code yardımıyla yazıldı. Claude'un ortak yazar olduğu commit'ler, git geçmişinde `Co-Authored-By` satırıyla görülebilir.

[Gizlilik politikası](https://sudekazan.github.io/Tabu-Oyunu/privacy.html) · [Destek](https://sudekazan.github.io/Tabu-Oyunu/support.html)
