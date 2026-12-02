# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 2 — Notlar + Listeler ✓ (2026-12-02; 5/5 adım bitti). Sıradaki: Faz 3 planı
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 2 / Adım 5: bağlantılar + masaüstü cilası ✓ (Faz 2 tamam).**
  - Hızlı ekle → **Liste öğesi** (`features/lists/presentation/new_list_item_flow.dart`):
    - Liste yoksa önce liste oluşturma penceresi açılır, ardından yeni öğe formu.
    - Tek liste varsa doğrudan o listenin formu açılır.
    - Birden fazla liste varsa "Hangi listeye eklensin?" sayfası açılır.
    - `showQuickAddSheet` artık seçilen `QuickAddOption`'ı döndürüyor ve seçenek, sayfayı açan context'te çalışıyor. Böylece liste seçici hızlı ekle sayfasının üstüne binmiyor.
  - **Klavye kısayolları:** ortak `PageShortcuts` bileşeni (`core/widgets/page_shortcuts.dart`).
    - Ctrl+N: sekmelerde hızlı ekle, Notlar'da yeni not, Listeler'de yeni liste, liste içinde yeni öğe.
    - Ctrl+F: Notlar ve liste içinde aramaya odaklanır.
    - Esc: önce aramayı temizler, sonra geri gider. Not editörü ve öğe formunda kapatır (geçerliyse kaydeder). Diyalog ve menüleri Flutter zaten kapatıyor.
    - Yeni not ve yeni öğede otomatik odak metin alanında kalır (`autofocus: false`).
  - **İki panel (pencere ≥1200 px):**
    - Listeler sayfasında solda listeler (`AppSizes.listPaneWidth` 360), sağda seçili listenin içeriği gösterilir (`CollectionPage(embedded: true)`: geri düğmesi ve otomatik odak yok).
    - Varsayılan seçim ilk liste. Yeni oluşturulan liste seçilir; seçili liste silinirse seçim ilk listeye döner.
    - Daha dar pencerede eskisi gibi tam sayfa açılır.
  - **Arama çubuğu:** geniş pencerede en fazla `AppSizes.searchBarMaxWidth` 560 px, sola hizalı (Notlar + liste içeriği).
  - Repository'ye `getCollections()` eklendi (tek seferlik okuma).
  - Sağ tık menüleri Adım 3–4'te zaten vardı: not kartı, liste kartı, öğe kartı.
  - **Testler:**
    - 200 test yeşil.
    - Yeni `test/features/desktop_polish_test.dart` (13 test): hızlı ekle için 4 senaryo, iki panel için 3, kısayollar için 5, arama genişliği için 1.
    - `flutter analyze --fatal-infos` temiz.
  - **Doğrulama:**
    - Android emülatörde hızlı ekle → Liste öğesi, tek liste olduğu için doğrudan "Yeni öğe" formunu açtı ✓.
    - Windows'ta Listeler sayfası geniş pencerede açıldı ✓. Bunun için başlangıç rotası geçici olarak değiştirildi ve sonra geri alındı.
    - Windows'taki yerel DB'de liste yok; iki panel görünümü yalnızca 1400 px widget testleriyle doğrulandı. Kullanıcının yerel verisine test verisi yazılmadı.
  - **Karar (tahminle):** iki panel yalnızca Listeler'de. Notlar masonry ızgara olduğu için editör tam sayfa kalıyor (en fazla 760 px). İstenirse Notlar için de sağ panel editörü sonra eklenebilir; "Bekleyen kararlar"a yazıldı.

## Şu an yapılan

- (boş)

## Sonraki adım

- **Faz 3 planı:** `docs/PLAN.md`'deki sıradaki modül için plan çıkar ve onay al.
- Faz 2 sonrası küçük işler (istenirse):
  - Lüks koyu temada SegmentedButton seçili etiket kontrastı.
  - Soğuk açılıştan sonraki ilk dokunuşun yutulması (debug'da görüldü).
  - Kalıcı silmede yetim kapak dosyalarının temizliği (Faz 6).

**Faz 2 dışı açık maddeler:**
- Mümkünse gerçek Android telefonda test bildirimi (üretici pil optimizasyonları).

## Bekleyen kararlar

- [ ] Geniş pencerede Notlar için de iki panel (ızgara | editör) istenir mi? Şu an yalnızca Listeler iki panelli (tahminle karar, 2026-12-02).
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

- 2026-12-02 — Faz 2 / Adım 4: Listeler UI + kapaklar (kapaklı ızgara, durum filtresi, öğe formu, `CoverStore` + image_picker, baş harf kapağı); 187 test; Android + Windows doğrulandı.
- 2026-12-02 — Faz 2 / Adım 3: Notlar UI (hub, masonry ızgara, etiketler, otomatik kaydeden editör, checklist, renkler, geri al); 160 test; Android + Windows doğrulandı.
- 2026-12-02 — Faz 2 / Adım 2: DB dosyası uygulama destek klasörüne taşındı, Türkçe arama anahtarı, şema v3 (notes/tags/collections), not + liste repository'leri; 127 test; GitHub remote + CI yeşil.
- 2026-12-02 — Faz 2 / Adım 1: seçilebilir tema stilleri (Sakin/Sıcak/Lüks × açık/koyu), Görünüm ayarları, `app_settings` + şema v2; 76 test, Android + Windows doğrulandı.
- 2026-12-02 — Faz 1 Android doğrulaması (Pixel_6 emülatör): izin akışı, test bildirimi, tam saatli alarm, yeniden başlatma sonrası bildirim, açık/koyu tema — hepsi ✓.
- 2026-12-02 — Faz 1 — Çekirdek: Drift (schemaVersion 1, SyncColumns), reminders repository, NotificationScheduler + kayan pencere planlayıcı/senkronizasyon, izin akışı, Ayarlar > Bildirimler, Android workmanager + boot; 47 test; Windows'ta gerçek bildirim doğrulandı.
- 2026-12-01 — Faz 0 — Temel kurulum: proje, paketler, tema tokenları, l10n, adaptif iskelet (bar/rail), Windows pencere ayarı (başlık çubuğu düzeltmesi dahil), CI, 17 test.
- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
