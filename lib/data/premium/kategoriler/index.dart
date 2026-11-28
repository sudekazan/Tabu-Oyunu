import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

// Premium kategori verisi artık assets/data/*.json dosyalarında (bkz.
// lib/data/kelime_deposu.dart). Bu dosyada sadece kategori enum'ı ve
// UI için isim/ikon eşlemeleri kalıyor — bunlar kod, veri değil.

/// Premium kategori tanımları (ileride yeni kategoriler eklendikçe genişletilir)
enum PremiumKategori {
  markalar,
  cocuklar,
  bilim_teknoloji,
  tarih_kultur,
  spor,
  film_diziler,
  yemek_mutfak,
  ulkeler_kultur,
}

/// Kategorinin arayüzde görünen adı (metinler app_tr.arb dosyasında).
String premiumKategoriAdi(AppLocalizations l10n, PremiumKategori kategori) {
  switch (kategori) {
    case PremiumKategori.markalar:
      return l10n.premiumCategoryBrands;
    case PremiumKategori.cocuklar:
      return l10n.premiumCategoryKids;
    case PremiumKategori.bilim_teknoloji:
      return l10n.premiumCategoryScienceTech;
    case PremiumKategori.tarih_kultur:
      return l10n.premiumCategoryHistoryCulture;
    case PremiumKategori.spor:
      return l10n.premiumCategorySports;
    case PremiumKategori.film_diziler:
      return l10n.premiumCategoryFilmSeries;
    case PremiumKategori.yemek_mutfak:
      return l10n.premiumCategoryFoodKitchen;
    case PremiumKategori.ulkeler_kultur:
      return l10n.premiumCategoryCountriesCulture;
  }
}

const Map<PremiumKategori, IconData> premiumKategoriIconlari = {
  PremiumKategori.markalar: Icons.business,
  PremiumKategori.cocuklar: Icons.child_care,
  PremiumKategori.bilim_teknoloji: Icons.science,
  PremiumKategori.tarih_kultur: Icons.history,
  PremiumKategori.spor: Icons.sports_soccer,
  PremiumKategori.film_diziler: Icons.movie,
  PremiumKategori.yemek_mutfak: Icons.restaurant,
  PremiumKategori.ulkeler_kultur: Icons.public,
};
