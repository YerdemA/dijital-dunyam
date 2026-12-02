# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 3 — Takvim + Doğum günleri ✓ (2026-12-02). Sıradaki: Faz 4 — Rutinler + Tablolar (plan onayı bekleniyor)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 3 / Adım 5: Bağlantılar + doğrulama ✓ → Faz 3 bitti.**
  - `core/widgets/quick_add_sheet.dart`: hızlı ekle menüsünde "Etkinlik" bugünün tarihiyle yeni etkinlik formunu, "Doğum günü" yeni kişi formunu açıyor. "Yakında" yalnızca Rutin ve Tablo'da kaldı. Ctrl+N (kabukta hızlı ekle, Takvim/Kişiler'de kendi formu) zaten çalışıyordu.
  - Testler: 277 yeşil (+2 hızlı ekle testi), analyze temiz.
  - Android emülatörde (root ile saat ileri alınarak, sonra otomatik saate geri dönüldü):
    - `dumpsys alarm`: Kosu her gün 18:50 (9 Aralık yok, yani EXDATE çalışıyor), Deniz'in doğum günü 3 Aralık 09:00, Toplantı 19:50.
    - Saat 3 Aralık 08:59:30'a alındı → 09:00'da "Doğum günü: Deniz / Bugün" geldi. Toplantı'nın vakti geçmiş olduğu için o da hemen geldi.
    - Saat 18:49:30'a alındı → 18:50'de "Kosu / 19:00 başlıyor" geldi (tekrarlayan etkinlik doğru günde).
  - Windows: uygulama açıldı, senkronizasyon hatasız (gerçek DB'ye test verisi yazılmadı). Gerçek toast Faz 1'de aynı zamanlayıcıyla doğrulanmıştı; etkinlik/doğum günü kaynakları platformdan bağımsız ve birim testli. Etkinlikli bir Windows toast denemesi gerçek DB'ye veri yazmayı gerektirdiği için yapılmadı.
  - Emülatör test DB'sinde kalanlar: Kosu (her gün), Toplantı, Ayse, Deniz.

## Şu an yapılan

- (boş)

## Sonraki adım

- **Faz 4 — Rutinler + Tablolar** (docs/PLAN.md). Bitti sayılır: bildirimden "Tamamlandı" seriyi artırıyor; ders programı okunaklı. Kod yazmadan önce adım adım plan çıkarılıp onay alınacak.
- Faz 3 sonrası küçük işler (istenirse):
  - Windows'ta etkinlik hatırlatmasıyla gerçek toast denemesi (ayrı bir test DB'si ile, ör. DB yolunu geçersiz kılan bir geliştirici ayarı).
  - Lüks koyu temada SegmentedButton seçili etiket kontrastı.
  - Soğuk açılıştan sonraki ilk dokunuşun yutulması (debug'da görüldü).
  - Kalıcı silmede yetim kapak dosyalarının temizliği (Faz 6).

**Faz 3 kararları (2026-12-02):** saatlik gün/hafta zaman çizelgesi yok (ay + ajanda); tekrarlayan etkinlikte tekil işlem yalnızca silme (EXDATE), düzenleme tüm seriye uygulanır.

**Faz dışı açık maddeler:**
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

- 2026-12-02 — Faz 3 / Adım 4: Kişiler ekranı (yaklaşan doğum günleri, yaş, geri sayım), kişi formu, takvimde doğum günleri; 275 test.
- 2026-12-02 — Faz 3 / Adım 3: Takvim ekranı (ay ızgarası + ajanda, iki panel, klavye), etkinlik formu (tekrar sayfası, hatırlatmalar, renk), tek tekrar/seri silme; 268 test.
- 2026-12-02 — Faz 3 / Adım 2: `EventReminderSource` + `BirthdayReminderSource` (09:00 yerel, duvar saatiyle süre), senkron tetikleyicileri, sync zinciri hatası düzeltildi, `TimeZones.device/initForTests`; 250 test.
- 2026-12-02 — Faz 3 / Adım 1: şema v4 (events, people), tekrar motoru (rrule + timezone, EXDATE), doğum günü hesapları, `SourceReminders`, `TimeZones`; 234 test.
- 2026-12-02 — Faz 2 / Adım 5: hızlı ekle → Liste öğesi, Listeler iki panel (≥1200 px), Ctrl+N/Ctrl+F/Esc (`PageShortcuts`), arama çubuğu genişliği; 200 test. Faz 2 tamamlandı.
- 2026-12-02 — Faz 2 / Adım 4: Listeler UI + kapaklar (kapaklı ızgara, durum filtresi, öğe formu, `CoverStore` + image_picker, baş harf kapağı); 187 test; Android + Windows doğrulandı.
- 2026-12-02 — Faz 2 / Adım 3: Notlar UI (hub, masonry ızgara, etiketler, otomatik kaydeden editör, checklist, renkler, geri al); 160 test; Android + Windows doğrulandı.
- 2026-12-02 — Faz 2 / Adım 2: DB dosyası uygulama destek klasörüne taşındı, Türkçe arama anahtarı, şema v3 (notes/tags/collections), not + liste repository'leri; 127 test; GitHub remote + CI yeşil.
- 2026-12-02 — Faz 2 / Adım 1: seçilebilir tema stilleri (Sakin/Sıcak/Lüks × açık/koyu), Görünüm ayarları, `app_settings` + şema v2; 76 test, Android + Windows doğrulandı.
- 2026-12-02 — Faz 1 Android doğrulaması (Pixel_6 emülatör): izin akışı, test bildirimi, tam saatli alarm, yeniden başlatma sonrası bildirim, açık/koyu tema — hepsi ✓.
- 2026-12-02 — Faz 1 — Çekirdek: Drift (schemaVersion 1, SyncColumns), reminders repository, NotificationScheduler + kayan pencere planlayıcı/senkronizasyon, izin akışı, Ayarlar > Bildirimler, Android workmanager + boot; 47 test; Windows'ta gerçek bildirim doğrulandı.
- 2026-12-01 — Faz 0 — Temel kurulum: proje, paketler, tema tokenları, l10n, adaptif iskelet (bar/rail), Windows pencere ayarı (başlık çubuğu düzeltmesi dahil), CI, 17 test.
- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
