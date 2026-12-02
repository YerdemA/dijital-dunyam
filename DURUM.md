# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 2 — Notlar + Listeler (plan onaylandı 2026-12-02; Adım 1–4/5 ✓, sıradaki Adım 5)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 2 / Adım 4: Listeler UI + kapaklar ✓.**
  - Hub'daki Listeler kartı canlı liste sayısını gösteriyor ve `/library/lists` adresini açıyor.
  - `lists_page.dart`: liste kartlarında şablon ikonu, "x / y tamamlandı" ilerlemesi ve ilerleme çubuğu var. Oluşturma `collection_dialog.dart` ile yapılıyor: ad + tür (Kitap/Film/Dizi/Oyun/Özel). Uzun basınca alt sayfa, sağ tıklayınca menü açılıyor: düzenle veya sil + geri al.
  - `collection_page.dart` (`/library/lists/:id`):
    - Türkçe-duyarlı arama.
    - Şablona göre durum çipleri (ör. Okunacak/Okuyorum/Okudum/Yarım bıraktım).
    - Kapaklı ızgara (`AppSizes.coverCardMinWidth` 140).
    - `item_card.dart`: durum rozeti, başlık, alt başlık ve yıldızlar.
    - Uzun bas / sağ tık menüsü: durumu hızlı değiştir veya sil + geri al.
  - `item_form_page.dart` (`/library/lists/:id/items/:itemId|new`, tam ekran):
    - Alanlar: kapak, başlık (zorunlu), şablona göre alt başlık etiketi, durum, 1–5 yıldız (`rating_stars.dart`, aynı yıldıza basınca puan temizlenir), not.
    - Kaydetme: "Kaydet" ile ya da geri tuşuyla otomatik. Başlıksız yeni öğe atılır. Bitmiş öğede bitiş tarihi gösterilir.
  - Kapaklar:
    - `CoverStore` arayüzü (`cover_store.dart`, koşullu export; `_io` ve `_stub` uygulamaları). `image_picker` 1.2.4 kullanılıyor; Android'de izinsiz sistem fotoğraf seçicisi açılıyor.
    - Seçilen görsel 900×1350 / %85 kaliteyle `<appSupport>/covers/<uuid>.<ext>` olarak kaydediliyor; DB'de yalnızca dosya adı tutuluyor.
    - Kapak değiştirilip ya da kaldırılıp kaydedilince eski dosya siliniyor. Formdan vazgeçilince seçilip kullanılmayan dosya siliniyor.
    - Kapak yoksa `InitialsCover` gösteriliyor: başlıktan renk ve Türkçe büyük harfle baş harfler.
  - Repository'ye `getCollection` / `getItem` eklendi: tek seferlik okuma, form yüklemesinde kullanılıyor. Drift stream'iyle `.first` widget testinde takılıyordu.
  - İkon taşıyan ChoiceChip'lerde onay işareti kapatıldı (`showCheckmark: false`), çünkü ikonu örtüyordu.
  - Testler:
    - Toplam 187, hepsi yeşil.
    - `cover_store_test.dart` (geçici klasör, kopyalama, uzantı, silme, klasör dışına çıkamama, baş harfler).
    - `lists_pages_test.dart` (oluşturma, öğe ekleme, kapak akışları, filtre ve arama, menüler, geri al, 320/1280 px, 3 stil × 2 mod).
    - `FakeCoverStore` + `TestDeps.covers`.
    - `flutter analyze --fatal-infos` temiz.
  - Doğrulama:
    - Android emülatörde liste oluştur → öğe ekle → durum ve puan → gerçek fotoğraf seçiciyle kapak → ızgarada kapaklı kart ✓.
    - Windows'ta uygulama açıldı ✓ (yalnızca PrintWindow ile görüntü alındı, giriş otomasyonu yapılmadı).
  - Açık konular:
    - Kalıcı silmede (Faz 6 temizliği) yetim kapak dosyaları kalabilir.
    - Geniş ekranda arama çubuğu tam genişlikte (Adım 5).

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 2 planı (onaylı, 2026-12-02) — her adım ayrı commit:**
1. ~~Tema stilleri + Görünüm ayarları~~ ✓ (2026-12-02).
2. ~~Veri katmanı (DB konumu, şema v3, repository'ler)~~ ✓ (2026-12-02).
3. ~~Notlar UI~~ ✓ (2026-12-02).
4. ~~Listeler UI + kapaklar~~ ✓ (2026-12-02).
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

- 2026-12-02 — Faz 2 / Adım 3: Notlar UI (hub, masonry ızgara, etiketler, otomatik kaydeden editör, checklist, renkler, geri al); 160 test; Android + Windows doğrulandı.
- 2026-12-02 — Faz 2 / Adım 2: DB dosyası uygulama destek klasörüne taşındı, Türkçe arama anahtarı, şema v3 (notes/tags/collections), not + liste repository'leri; 127 test; GitHub remote + CI yeşil.
- 2026-12-02 — Faz 2 / Adım 1: seçilebilir tema stilleri (Sakin/Sıcak/Lüks × açık/koyu), Görünüm ayarları, `app_settings` + şema v2; 76 test, Android + Windows doğrulandı.
- 2026-12-02 — Faz 1 Android doğrulaması (Pixel_6 emülatör): izin akışı, test bildirimi, tam saatli alarm, yeniden başlatma sonrası bildirim, açık/koyu tema — hepsi ✓.
- 2026-12-02 — Faz 1 — Çekirdek: Drift (schemaVersion 1, SyncColumns), reminders repository, NotificationScheduler + kayan pencere planlayıcı/senkronizasyon, izin akışı, Ayarlar > Bildirimler, Android workmanager + boot; 47 test; Windows'ta gerçek bildirim doğrulandı.
- 2026-12-01 — Faz 0 — Temel kurulum: proje, paketler, tema tokenları, l10n, adaptif iskelet (bar/rail), Windows pencere ayarı (başlık çubuğu düzeltmesi dahil), CI, 17 test.
- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
