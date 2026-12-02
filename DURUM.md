# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 3 — Takvim + Doğum günleri (plan onaylandı 2026-12-02; Adım 3/5 ✓, sıradaki Adım 4)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 3 / Adım 3: Takvim ekranı ✓.**
  - `features/calendar/presentation/calendar_page.dart`:
    - Pazartesi başlangıçlı 6 haftalık ay ızgarası (`PageView`, kaydırarak ay değişir), güne en çok 3 renkli nokta.
    - Seçili günün ajandası: renk çubuğu, "09:00 – 10:00" / "Tüm gün", tekrar ikonu.
    - ≥1200 px'te ızgara + ajanda yan yana (sağda `listPaneWidth`).
    - ‹ › ve "Bugün" düğmeleri; ←/→ gün, ↑/↓ hafta (ay dışına çıkınca ızgara da kayar); Ctrl+N seçili güne yeni etkinlik.
    - Uzun basma / sağ tık → "Etkinliği sil".
  - `event_form_page.dart` (`/calendar/events/:id?date=&occurrence=`):
    - Başlık, tüm gün anahtarı, başlangıç/bitiş tarih+saat. Başlangıç kayınca süre korunuyor; bitiş başlangıçtan önce olamıyor.
    - Tekrar satırı → `recurrence_sheet.dart` (Yok/Günlük/Haftalık+günler/Aylık/Yıllık, sıklık, bitiş: hiç / tarihte / N kez).
    - Hatırlatma çipleri: ekle/kaldır.
      - Saatli: başlarken, 5/10/15/30 dk, 1/2 saat, 1/2 gün, 1 hafta.
      - Tüm gün: o gün / 1 gün / 2 gün / 1 hafta önce, hepsi 09:00.
    - Renk (takvim rengi + 8), not.
    - Geri/Esc ile kaydediyor, "Kaydet" de var.
    - Seri etkinlikte "Değişiklikler tüm seriye uygulanır" notu.
  - Silme (`event_actions.dart`): tekrarlayan etkinlikte "Yalnızca bu" (EXDATE) / "Tüm seri" seçimi; ikisi de "Geri al"lı.
  - `domain/recurrence_spec.dart`: form seçimleri ↔ RRULE. Form dışı kurallar (BYMONTHDAY vb.) "Özel tekrar" olarak korunuyor. UNTIL son günün 23:59:59'u (duvar saati).
  - `calendar_view.dart`: ızgara günleri, bir etkinliğin hangi günleri kapsadığı (gece yarısı biten ertesi güne taşmaz) ve güne göre gruplama. `calendar_page_providers.dart`: ay başına `monthOccurrences` akışı.
  - Tokenlar: `calendarCellMinHeight`, `calendarDayBadge`, `eventDot`, `eventColorBar`, `colorSwatch`; `AppPalette.eventHues` (not renkleriyle aynı). Kullanılmayan `emptyCalendarMessage` ARB'den çıktı.
  - **Tahminle seçtiğim varsayılanlar** (istenirse değişir):
    - Yeni saatli etkinlikte "10 dk önce", tüm günde "o gün 09:00" hatırlatması.
    - Bugün için yeni etkinlik bir sonraki tam saatte başlıyor, diğer günlerde 09:00'da; süre 1 saat.
  - Testler: 268 yeşil (+18: RRULE dönüşümü 3, takvim hesapları 4, ekran 11), analyze temiz.
  - Doğrulama:
    - Windows geniş pencere koyu temada ✓ (ekran görüntüsü).
    - Android emülatörde: etkinlik ekleme, günlük tekrar, noktalar, uzun basma → "Yalnızca bu" sil + Geri al ✓. Bildirim senkronu 14 hatırlatma planladı; tek tekrar silinince 1 iptal, 13 korundu ✓.
    - Emülatörün test veritabanında "Kosu" etkinliği kaldı.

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
2. ~~**Bildirim kaynakları:**~~ ✓ (2026-12-02)
   - `EventReminderSource` ve `BirthdayReminderSource`; mevcut senkronizasyon servisine bağlanır.
   - Tüm gün etkinlik ve doğum günü hatırlatması o gün 09:00'da gider. 29 Şubat doğum günü artık yıllarda 28 Şubat'ta kutlanır. Doğum yılı biliniyorsa yaş bildirimde gösterilir.
   - Kayıt değiştiğinde yeniden senkronize edilir. Planlayıcı testleri yazılır.
3. ~~**Takvim ekranı:**~~ ✓ (2026-12-02)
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
