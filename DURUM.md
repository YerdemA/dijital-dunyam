# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 2 — Notlar + Listeler (plan onaylandı 2026-12-02; Adım 1–3/5 ✓, sıradaki Adım 4)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 2 / Adım 3: Notlar UI ✓.**
  - Kütüphane hub (`features/library/presentation/library_page.dart`): Notlar kartı canlı sayı gösterir; Listeler / Tablolar / Kişiler "Yakında". Kart en az 300 px (`AppSizes.hubCardMinWidth`), telefonda tek sütun.
  - Rotalar: `/library/notes` (sekme içinde), `/library/notes/:id` ve `/library/notes/new` (kök navigatörde, tam ekran). `AppRoutes.notes/newNote/note(id)`.
  - Notlar ekranı (`notes_page.dart`): Türkçe-duyarlı arama, etiket çipleriyle filtre, etiket düzenleme sayfası (yeniden adlandır / sil + geri al), sabitlenenler ayrı başlık altında, sırayı koruyan masonry ızgara (`AppSizes.noteCardMinWidth` 180), uzun bas → alt sayfa / sağ tık → bağlam menüsü (sabitle, renk, sil + geri al). "Yeni not" üst çubukta ikon (sayfada ikinci bir FAB yok).
  - Editör (`note_editor_page.dart` + `note_editor_session.dart`): kaydet düğmesi yok; metin 600 ms gecikmeyle, sabitle/renk/etiket/tür hemen kaydedilir. Boş yeni not hiç kaydedilmez; boşaltılan mevcut not kapanışta silinir + "Boş not silindi · Geri al". Checklist: Enter yeni satır açar ve odaklar, işaretli maddeler üstü çizili; düz metin ↔ yapılacaklar dönüşümü (`Note.toChecklist/toText`), boş nottan çevirince ilk satır açılır.
  - Renkler: 9 not rengi `AppPalette.noteHues` (stillerden bağımsız ton) + yüzeyle karıştırma (`noteTintLight/Dark`); `note_colors.dart`. Ortak `showUndoSnackBar` (`core/widgets/undo_snack_bar.dart`, 5 sn, `persist: false`). Hızlı ekle → Not editörü açar.
  - `renameTag` artık `TagNameTakenException` fırlatır (Error yakalamamak için).
  - Düzeltme: sekme içinden açılan alt sayfalar/menü alt çubuğun ve "+" düğmesinin arkasında kalıyordu → `useRootNavigator: true` (widget testi yakaladı).
  - Testler: 160 yeşil (oturum birim testleri, ekran akışları, 320/1280 px taşma yok, 3 stil × açık/koyu). `flutter analyze --fatal-infos` temiz.
  - Doğrulama: Android emülatörde hub → Notlar → yeni not → checklist → işaretle → sabitle → renk → ızgara, uzun basma menüsü ✓. Windows'ta uygulama ve Notlar ekranı açıldı ✓ (Windows'ta tıklama otomasyonu yapılmadı; etkileşimler 1280 px widget testleriyle kapsandı).
  - Not: geniş pencerede arama çubuğu tüm genişliğe yayılıyor; Adım 5'teki iki panel düzeninde ele alınacak.

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 2 planı (onaylı, 2026-12-02) — her adım ayrı commit:**
1. ~~Tema stilleri + Görünüm ayarları~~ ✓ (2026-12-02).
2. ~~Veri katmanı (DB konumu, şema v3, repository'ler)~~ ✓ (2026-12-02).
3. ~~Notlar UI~~ ✓ (2026-12-02).
4. Listeler UI + kapaklar: kapaklı ızgara, durum filtresi, şablona göre durum etiketleri, öğe formu; kapak `image_picker` + `path_provider` ile uygulama klasörüne kopyalanır (platform soyutlaması arkasında), yoksa baş harf + renk kapağı.
5. "+" sheet bağlantıları (Not bağlandı; Liste öğesi kaldı), geniş ekranda arama çubuğu genişliği, ≥1200 px iki panel, Ctrl+N / Ctrl+F / Esc, sağ tık; analyze + test + Windows + Android emülatör doğrulaması.

**Faz 2 dışı açık maddeler:**
- Mümkünse gerçek Android telefonda test bildirimi (üretici pil optimizasyonları).

## Bekleyen kararlar

- [ ] Mağaza adı ve paket adı: varsayılan `Dijital Dünyam` / `com.yerdema.dijitaldunyam` (kodda bu varsayılan uygulandı)
- [ ] Ders programından otomatik ders hatırlatıcısı MVP'de olacak mı? (Faz 4'ten önce)
- [ ] Doğum günlerini rehberden içe aktarma (yalnızca Android) olacak mı?
- [ ] Telefon takvimindeki etkinlikler gösterilecek mi?
- [ ] Flutter 3.50'ye ne zaman geçilecek? (window_manager 0.7.x ve very_good_analysis 11.1 bunu bekliyor; geçişte CI'daki `flutter-version` de güncellenmeli)
- [ ] `USE_EXACT_ALARM` kullanılsın mı? Takvim uygulaması olarak uygun olabilir ama Play incelemesine tabi. Şu an yalnızca `SCHEDULE_EXACT_ALARM` + izin yoksa yaklaşık saat. (Faz 6 / mağaza öncesi)
- [ ] Windows bildirim AUMID'i `Yerdema.DijitalDunyam` ve GUID `4a7699c2-…` olarak sabitlendi (tahmin). Değişirse Windows onu yeni uygulama sayar; MSIX'e geçerken (Faz 6) gözden geçir.
- [x] ~~Tahminle ilerlenenler~~ → **Onaylandı** (2026-12-02): liste puanı 1–5 (puansız = boş); varsayılan stil Sakin; fontlar Inter / Nunito / Manrope; Lüks seçilince mod Koyu; palet `app_palette.dart`.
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

- 2026-12-02 — Faz 2 / Adım 2: DB dosyası uygulama destek klasörüne taşındı, Türkçe arama anahtarı, şema v3 (notes/tags/collections), not + liste repository'leri; 127 test; GitHub remote + CI yeşil.
- 2026-12-02 — Faz 2 / Adım 1: seçilebilir tema stilleri (Sakin/Sıcak/Lüks × açık/koyu), Görünüm ayarları, `app_settings` + şema v2; 76 test, Android + Windows doğrulandı.
- 2026-12-02 — Faz 1 Android doğrulaması (Pixel_6 emülatör): izin akışı, test bildirimi, tam saatli alarm, yeniden başlatma sonrası bildirim, açık/koyu tema — hepsi ✓.
- 2026-12-02 — Faz 1 — Çekirdek: Drift (schemaVersion 1, SyncColumns), reminders repository, NotificationScheduler + kayan pencere planlayıcı/senkronizasyon, izin akışı, Ayarlar > Bildirimler, Android workmanager + boot; 47 test; Windows'ta gerçek bildirim doğrulandı.
- 2026-12-01 — Faz 0 — Temel kurulum: proje, paketler, tema tokenları, l10n, adaptif iskelet (bar/rail), Windows pencere ayarı (başlık çubuğu düzeltmesi dahil), CI, 17 test.
- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
