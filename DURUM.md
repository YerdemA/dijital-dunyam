# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 2 — Notlar + Listeler (plan onaylandı 2026-12-02; Adım 1/5 ✓, sıradaki Adım 2)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 2 / Adım 1: seçilebilir tema stilleri ✓.**
  - Tema: `AppThemeStyle` (calm/warm/luxe, `core/theme/app_theme_style.dart`); stil başına palet `AppPalette.calm/warm/luxe` (`StylePalette`, `ModuleAccents`); `AppShapes` ThemeExtension (stil başına sm/md/lg radius, `context.shapes`; `AppRadius` artık yalnızca `full`); `AppTheme.of(style, brightness)` (önbellekli); fontlar gömülü değişken TTF: Inter / Nunito / Manrope (`assets/fonts/*`, OFL lisansları `LicenseRegistry`'e kayıtlı, `font_licenses.dart`). Türkçe karakterler (₺ dahil) üç fontta da var.
  - Ayarlar: `features/settings/` — `AppearanceSettings` (freezed; `AppThemeMode` system/light/dark), `SettingsRepository` + `DriftSettingsRepository` (anahtar-değer, bilinmeyen değer → varsayılan), `AppearanceController` (Lüks seçilince mod Koyu, diğerleri Sistem; kayıt hatası uygulamayı bozmaz), `AppearanceSection` (önizleme kartları + SegmentedButton). `main()` tercihi `runApp` öncesi okur (`UncontrolledProviderScope`).
  - DB: `app_settings` tablosu (SyncColumns yok, cihaza özel), `schemaVersion` 2, `stepByStep` migration; `drift_schema_v2.json`, `app_database.steps.dart`, `test/drift/app_database/{migration_test.dart,generated/}` (veri bütünlüğü testi dolduruldu). CLAUDE.md istisna satırı güncellendi (make-migrations çıktıları commit'lenir).
  - Testler: 76 yeşil (stil × parlaklık tema testleri, repository, controller, Görünüm widget testleri: 320 px, 1280 px, 1.6× yazı boyutu). `flutter analyze --fatal-infos` temiz.
  - Doğrulama: Android emülatörde üç stil, Lüks → koyu, yeniden kurulumdan sonra tercih korunuyor ✓. Windows'ta uygulama açıldı; gerçek v1 DB v2'ye geçti (`user_version 2`, mevcut hatırlatıcı korundu, `app_settings` oluştu) ✓.
  - Ölçüm notu: değişken fontlarda `fontWeight` `wght` eksenini sürüyor (test motoru, Android emülatör ve Windows'ta genişlik ölçümüyle doğrulandı); açık `fontVariations` gerekmiyor.
  - Gözlemler: (1) Soğuk açılıştan hemen sonra ilk dokunuş yine tepki vermedi (emülatörde 2. kez görüldü, debug). Release'te ölçülmeli; tekrarlarsa incelenmeli. (2) Lüks koyu temada seçili SegmentedButton etiketinin kontrastı düşük görünüyor; Adım 5 cilasında bakılacak.

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 2 planı (onaylı, 2026-12-02) — her adım ayrı commit:**
1. ~~Tema stilleri + Görünüm ayarları~~ ✓ (2026-12-02).
2. **Önce:** Windows'ta DB dosyası `Belgeler\dijital_dunyam.sqlite` içinde (drift_flutter varsayılanı = documents klasörü). Gerçek veri gelmeden uygulama destek klasörüne taşı (`DriftNativeOptions(databaseDirectory: getApplicationSupportDirectory)`, `path_provider`), eski dosya varsa bir kez taşı + test. Sonra veri katmanı, `schemaVersion` 3 (tek migration + test): `notes` (başlık, içerik, tür metin/checklist, checklist JSON, renk, sabit, `searchText`), `tags`, `note_tags`, `collections` (ad, şablon), `collection_items` (başlık, alt başlık, durum, puan 0–5, not, kapak yolu, bitirme tarihi). Türkçe-duyarlı `searchText`. Repository'ler + testler.
3. Notlar UI: Kütüphane hub kartları (Notlar, Listeler, Tablolar/Kişiler "Yakında"); liste/ızgara, sabitlenenler üstte, etiket filtresi, arama; otomatik kaydeden editör (boş yeni not atılır), renk, etiket, checklist; geri al snackbar'lı silme.
4. Listeler UI + kapaklar: kapaklı ızgara, durum filtresi, şablona göre durum etiketleri, öğe formu; kapak `image_picker` + `path_provider` ile uygulama klasörüne kopyalanır (platform soyutlaması arkasında), yoksa baş harf + renk kapağı.
5. "+" sheet bağlantıları, ≥1200 px iki panel, Ctrl+N / Ctrl+F / Esc, sağ tık; analyze + test + Windows + Android emülatör doğrulaması.

**Faz 2 dışı açık maddeler:**
- Repo'ya GitHub remote eklenip push edilince CI'ın yeşil olduğunu doğrula. Şu an remote yok.
- Mümkünse gerçek Android telefonda test bildirimi (üretici pil optimizasyonları).

## Bekleyen kararlar

- [ ] Mağaza adı ve paket adı: varsayılan `Dijital Dünyam` / `com.yerdema.dijitaldunyam` (kodda bu varsayılan uygulandı)
- [ ] Ders programından otomatik ders hatırlatıcısı MVP'de olacak mı? (Faz 4'ten önce)
- [ ] Doğum günlerini rehberden içe aktarma (yalnızca Android) olacak mı?
- [ ] Telefon takvimindeki etkinlikler gösterilecek mi?
- [ ] Flutter 3.50'ye ne zaman geçilecek? (window_manager 0.7.x ve very_good_analysis 11.1 bunu bekliyor; geçişte CI'daki `flutter-version` de güncellenmeli)
- [ ] `USE_EXACT_ALARM` kullanılsın mı? Takvim uygulaması olarak uygun olabilir ama Play incelemesine tabi. Şu an yalnızca `SCHEDULE_EXACT_ALARM` + izin yoksa yaklaşık saat. (Faz 6 / mağaza öncesi)
- [ ] Windows bildirim AUMID'i `Yerdema.DijitalDunyam` ve GUID `4a7699c2-…` olarak sabitlendi (tahmin). Değişirse Windows onu yeni uygulama sayar; MSIX'e geçerken (Faz 6) gözden geçir.
- [ ] Tahminle ilerlenen (onay bekliyor): varsayılan stil **Sakin**; fontlar Inter / Nunito / Manrope; Lüks seçilince mod Koyu'ya geçer (sonra değiştirilebilir); palet renkleri `app_palette.dart`'ta.
- [x] ~~Görsel yön~~ → **Üçü de seçilebilir tema stili** (Sakin / Sıcak / Lüks), her biri açık + koyu (2026-12-02).
- [x] ~~Notlarda Markdown?~~ → **Düz metin** + checklist not türü; zengin metin sonra (2026-12-02).
- [x] ~~Liste kapakları?~~ → **Kullanıcı cihazdan seçer**, seçmezse baş harf + renk kapağı; API'den otomatik kapak sonra (2026-12-02).
- [x] ~~Üretilen dosyalar commit'lenecek mi?~~ → **Hayır** (2026-12-01). İstisna: `drift_schemas/`. Ayrıntı CLAUDE.md "Kod kuralları".

## Bilinen sorunlar / riskler

- **Windows bildirimleri:** Paketlenmemiş (MSIX'siz) uygulamada zamanlanmış toast'lar iptal edilebiliyor ama *gösterilmiş* toast'lar silinemiyor. Bekleyen listesi yalnızca id döndürüyor (payload yok); bu yüzden scheduler süreç içinde fingerprint önbelleği tutuyor ve uygulama her açıldığında ilk senkronizasyon hepsini bir kez yeniden planlıyor (≤400, sorun değil).
- **Windows ilk çalıştırma:** AUMID'in kaydedildiği ilk çalıştırmada uygulama hemen kapatılınca zamanlanmış bir test toast'ı gelmedi; sonraki denemelerde kapalıyken geldi. İlk kurulum anına özgü görünüyor; MSIX'te tekrar kontrol et.
- **Windows:** Uygulama 14 günden uzun açılmazsa pencere ötesindeki hatırlatmalar planlanmamış olur (arka plan görevi yok). Ayarlar'da kullanıcıya açıklanıyor.
- **Android derleme (bu makine):** Proje `D:`, pub önbelleği `C:` olduğundan Kotlin artımlı derleme "Could not close incremental caches" hatası veriyordu → `android/gradle.properties`: `kotlin.incremental=false`. İlk `flutter build apk` ~1 saat sürdü (bağımlılık indirme); `compileSdk 37` platformu (`android-37.0`) ilk derlemede otomatik indirildi, ikinci derlemede bulundu.
- **workmanager 0.10.10** `executeTask` içinde sistem temp klasörüne `wm_execute_task_marker` dosyası yazıyor (paketteki debug kalıntısı); zararsız ama sürüm güncellemesinde kontrol et.
- **Yeni kurucu sözdizimi:** very_good_analysis 11 + Dart 3.13 `const new(...)` ve özel adlandırılmış parametre (`required this._x`) biçimini istiyor; `dart fix --apply` dönüştürüyor.
- window_manager 0.6 yeni nativeapi tabanlı; boyutlar mantıksal px (125%'te doğrulandı). Çoklu monitör / DPI değişiminde davranış ileride gözlenmeli.
- Ortam: `flutter doctor` Android lisanslarının kabul edilmediğini ve 3 ayrı `adb` bulunduğunu bildiriyor; Android'de cihaz algılama sorunu olursa ilk buraya bak.
- Pencere açılışta ortalanmıyor (runner sol üstte açar). Ortalama/son boyutu hatırlama istenirse çalışma alanına göre sınırlandırarak yapılmalı (Faz 5 cilası).

## Geçmiş

- 2026-12-02 — Faz 1 Android doğrulaması (Pixel_6 emülatör): izin akışı, test bildirimi, tam saatli alarm, yeniden başlatma sonrası bildirim, açık/koyu tema — hepsi ✓.
- 2026-12-02 — Faz 1 — Çekirdek: Drift (schemaVersion 1, SyncColumns), reminders repository, NotificationScheduler + kayan pencere planlayıcı/senkronizasyon, izin akışı, Ayarlar > Bildirimler, Android workmanager + boot; 47 test; Windows'ta gerçek bildirim doğrulandı.
- 2026-12-01 — Faz 0 — Temel kurulum: proje, paketler, tema tokenları, l10n, adaptif iskelet (bar/rail), Windows pencere ayarı (başlık çubuğu düzeltmesi dahil), CI, 17 test.
- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
