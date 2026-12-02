# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 3 — Takvim + Doğum günleri (plan onaylandı 2026-12-02; Adım 1/5 ✓, sıradaki Adım 2)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 3 / Adım 1: veri + tekrar motoru ✓.**
  - Şema v4 (`from3To4`):
    - `events` tablosu (`lib/features/calendar/data/events_table.dart`): başlık, not, tüm gün, `startAt`/`endAt`, IANA `timeZone`, `rrule`, `exDates` (JSON), `color`, `searchText`; `events_start` indeksi.
    - `people` tablosu (`lib/features/birthdays/data/people_table.dart`): ad, ay/gün (CHECK), yıl opsiyonel, not, `searchText`.
    - Anlık görüntü `drift_schemas/app_database/drift_schema_v4.json`; `schema_v4.dart` üretildi; v3→v4 veri koruma testi yazıldı.
  - Zaman modeli (`features/calendar/domain/event.dart`):
    - Saatli etkinlik = UTC an + oluşturulduğu IANA bölge.
    - Tüm gün etkinlik = *floating date* (tarihin UTC gece yarısı, `end` son gün dahil). Her bölgede aynı tarihte görünür.
  - Tekrar motoru (`event_recurrence.dart`):
    - `rrule` 0.2.18 kullanılıyor. Duvar saatinde açılıp `timezone` ile ana çevriliyor; yaz saatinde 09:00 yine 09:00 kalıyor.
    - COUNT seri başından sayılıyor.
    - Pencere dışı tekrarlar açılmıyor.
    - Geçersiz RRULE tekil etkinlik sayılıyor.
    - `allBetween` sıralı veriyor: aynı günde tüm gün etkinlikler önce.
    - RFC davranışı korunuyor: aylık 31'i olmayan ayları ve yıllık 29 Şubat artık olmayan yılları atlıyor.
  - Doğum günleri (`features/birthdays/domain/person.dart`, `Birthdays`):
    - Geçerlilik kontrolü (29 Şubat; yıl 1900–bu yıl ve artık yıl uyumu).
    - 29 Şubat artık olmayan yılda 28 Şubat'a düşüyor.
    - `next`, `ageOn`, `between` hesapları.
  - Repository'ler:
    - `DriftEventRepository`: pencere sorgusu = tüm tekrarlayanlar + ±2 gün yakınındaki tekiller; doğrulama; "yalnızca bu tekrarı sil / geri al" (`exclude/includeOccurrence`).
    - `DriftPersonRepository`: ada göre sıralı; yeni kişide varsayılan "o gün" hatırlatması.
    - Hatırlatmalar ortak `reminders` tablosunda tutuluyor: `SourceReminders` yardımcısı farkı uyguluyor (kalan satır korunur, çıkan yumuşak silinir, yeni eklenir). Sahibi silinince hatırlatma satırları duruyor, geri alınca aynen dönüyor.
  - `core/utils/time_zones.dart`: saat dilimi kurulumu bildirim planlayıcısından ortak `TimeZones.init()`'e taşındı (main + planlayıcı + arka plan isolate'i).
  - Testler: 234 yeşil (+34: tekrar motoru 15, doğum günü hesapları 4, iki repository 11, migration). `flutter analyze --fatal-infos` temiz.
  - Doğrulama: gerçek v3 veritabanları v4'e geçti. Android emülatörde 1 not ve 1 liste yerinde ✓; Windows'ta hatasız açıldı ✓.
  - Henüz arayüz yok (Adım 3–4).

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 3 planı — Takvim + Doğum günleri (onaylandı 2026-12-02).** Bitti sayılır: tekrarlayan etkinlik ve doğum günü bildirimi doğru günde geliyor. Her adım ayrı commit:
1. ~~**Veri + tekrar motoru**~~ ✓ (2026-12-02). Ayrıntılar:
   - Şema v4 ve migration testi.
   - `events` tablosu: başlık, not, başlangıç/bitiş UTC, tüm gün, saat dilimi (IANA), RRULE, EXDATE listesi, renk anahtarı.
   - `people` tablosu: ad, ay, gün, yıl (opsiyonel), not.
   - Hatırlatmalar mevcut `reminders` tablosunda tutulur (`sourceType` event/birthday + `minutesBefore`).
   - Tekrar hesabı `rrule` 0.2.18 paketiyle yapılır (saf Dart). Tekrarlar duvar saatine göre açılır, ardından `timezone` ile gerçek ana çevrilir; böylece yaz saati geçişinde saat kaymaz.
   - Repository'ler ve birim testleri: yaz saati, ayın 31'i, 29 Şubat, haftanın belirli günleri, COUNT/UNTIL, EXDATE.
2. **Bildirim kaynakları:**
   - `EventReminderSource` ve `BirthdayReminderSource`; mevcut senkronizasyon servisine bağlanır.
   - Tüm gün etkinlik ve doğum günü hatırlatması o gün 09:00'da gider. 29 Şubat doğum günü artık yıllarda 28 Şubat'ta kutlanır. Doğum yılı biliniyorsa yaş bildirimde gösterilir.
   - Kayıt değiştiğinde yeniden senkronize edilir. Planlayıcı testleri yazılır.
3. **Takvim ekranı:**
   - Ay ızgarası (Pazartesi başlangıçlı, etkinlik ve doğum günü noktaları) + seçili günün ajandası. ≥1200 px'te ikisi yan yana.
   - Ay değiştirme oku, kaydırma, "Bugün" düğmesi, masaüstünde ←/→ ile gezinme.
   - Etkinlik formu: başlık, tüm gün, başlangıç/bitiş, tekrar (Yok / Her gün / Her hafta + gün seçimi / Her ay / Her yıl; aralık; bitiş: hiç / tarihe kadar / N kez), birden çok hatırlatma, renk, not.
   - Tekrarlayan etkinlik silinirken sorulur: "Yalnızca bu" (EXDATE) veya "Tüm seri".
4. **Kişiler (doğum günleri):**
   - Hub'daki Kişiler kartı.
   - Yaklaşan doğum günleri listesi: kaç gün kaldı, kaç yaşına giriyor.
   - Form: ad, gün/ay, yıl opsiyonel, hatırlatma (o gün / 1 gün önce / 1 hafta önce), not.
   - Doğum günleri takvimde kendi rengiyle gösterilir.
5. **Bağlantılar + doğrulama:**
   - Hızlı ekle: Etkinlik ve Doğum günü bağlanır; Ctrl+N çalışır.
   - analyze + test.
   - Android emülatörde saat ileri alınarak tekrarlayan etkinlik ve doğum günü bildirimi doğru günde mi kontrol edilir.
   - Windows toast doğrulanır.

**Onaylanan kararlar (2026-12-02):** saatlik gün/hafta zaman çizelgesi Faz 3'te yok (ay + ajanda); tekrarlayan etkinlikte tekil işlem yalnızca silme (EXDATE), düzenleme tüm seriye uygulanır.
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
