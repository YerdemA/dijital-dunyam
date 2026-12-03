# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 5 — Bugün, arama, ilk açılış (Adım 3/5 ✓)
**Son güncelleme:** 2026-12-03

## Son yapılan

- 2026-12-03 — **Faz 5 / Adım 3: İlk açılış tanıtımı + ilk hatırlatmada bildirim izni ✓.**
  - `features/onboarding/presentation/welcome_page.dart` (`/welcome`): 3 sayfa (onaylı metinler; modül rozetleri 3×2, zil + onay, kilitli telefon), kaydırma, nokta göstergesi, "Atla" (son sayfada gizli), "İleri"/"Başla"; klavye → / Enter ileri, ← geri, Esc atla. "Giriş yap" Faz 6'ya kadar yok (`TODO(auth)`).
  - `onboarding_controller.dart` (keepAlive, varsayılan `true`; `main` ilk kareden önce `load()` eder). Kayıtlı bayrak yoksa ve `AppDatabase.hasUserData()` (canlı not/liste/etkinlik/kişi/rutin/tablo; hatırlatmalar sayılmaz) doğruysa tanıtım atlanır ve bayrak yazılır. Router `redirect`: bitmediyse `/welcome`.
  - Ayarlar: `SettingsFlag {onboardingDone, notificationPromptShown}` + `loadFlag`/`saveFlag` (`app_settings`'te `flag.<ad>`).
  - `features/settings/presentation/first_reminder_prompt.dart`: hatırlatmalı etkinlik/kişi/rutin kaydından sonra, izin yoksa, cihazda bir kez açıklama sayfası + sistem istemi ("Şimdi değil" de bir daha sormaz; Ayarlar'da duruyor). Üç formun `_close`'una bağlandı.
  - Testler: 384 yeşil (+14: tanıtım 6, izin istemi 3, `has_user_data_test` 4, bayrak 1); analyze temiz.
  - Emülatör: test DB'si `/sdcard/dd_backup/` klasörüne yedeklendi, sonra silindi (temiz kurulum). Tanıtım 3 sayfa + "Başla" → Bugün boş durumu görüldü. **Emülatör şu an temiz DB ile tanıtım ekranında**; yedek Adım 5'teki "2 dakika" ölçümünden sonra geri yüklenecek.
  - **Windows'ta açık konu:** İlk çalıştırmada, Ayarlar'daki "Test bildirimi" hatırlatması (1 satır) kullanıcı verisi sayıldı ve gerçek DB'ye `app_settings.flag.onboardingDone = true` yazıldı. Kural düzeltildi (hatırlatmalar sayılmıyor). Bayrağı silme girişimim izin sınıflandırıcısınca engellendi; satır yerinde duruyor, bu yüzden Windows'ta tanıtım görünmüyor. Kullanıcı isterse siler.

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 5 planı — Bugün, arama, ilk açılış (onaylandı 2026-12-03; Adım 3'teki tanıtım metinleri koda geçmeden kullanıcıya onaylatılacak).** Bitti sayılır: yeni kullanıcı 2 dakikada bir rutin ve bir etkinlik ekleyebiliyor. Her adım ayrı commit:
1. ~~**Bugün paneli:**~~ ✓ (2026-12-03) tarih başlığı; bölümler: bugünün rutinleri (buradan işaretlenir, ilerleme), bugünkü etkinlikler (saat sırası, tüm gün üstte), yaklaşan doğum günleri (7 gün), sabitlenmiş notlar. Boş bölüm gizlenir; hepsi boşsa "Rutin ekle / Etkinlik ekle" kısayollu boş durum. geniş pencerede iki sütun. Şema değişmez.
2. ~~**Global arama:**~~ ✓ (2026-12-03) her sekmenin üst çubuğunda arama simgesi + Ctrl+F (kabuk düzeyi) → arama ekranı. Notlar, liste öğeleri, etkinlikler, kişiler, rutinler, tablolar (ad + hücre metinleri; `grids.searchText` doldurulur, şema değişmez) mevcut `searchText` sütunlarında Türkçe duyarsız aranır. Sonuçlar modüle göre gruplu; dokununca ilgili ekran açılır. Repository'lere `search(query)` + birim testleri.
3. ~~**İlk açılış:**~~ ✓ (2026-12-03) 3 ekranlı tanıtım (her şey tek yerde / hatırlatmalar ve rutinler / veriler cihazında, hesap isteğe bağlı) + Atla + "Başla". `app_settings`'te `onboardingDone`. Bildirim izni artık ilk hatırlatmalı kayıtta istenir (etkinlik, doğum günü, rutin; mevcut `ensureNotificationPermission` bağlanır — şu an yalnızca Ayarlar'dan isteniyor).
4. **Boş durumlar + ilk deneyim cilası:** tüm boş durumların gözden geçirilmesi (tek cümle + "İlkini ekle"), Bugün'den modüllere kısayollar; bekleyen küçük işler: soğuk açılışta ilk dokunuşun yutulması, Lüks koyu SegmentedButton kontrastı.
5. **Doğrulama:** "2 dakika" senaryosu: temiz kurulum → tanıtım → bir rutin + bir etkinlik (widget testi adım/dokunuş sayısıyla + emülatörde `pm clear` sonrası süre ölçümü); analyze + test; Android + Windows.
- **Sıradaki: Adım 4 — Boş durumlar + ilk deneyim cilası.**

**Faz 5 kararları (2026-12-03, onaylı):** doğum günü penceresi 7 gün; tanıtım metinleri onaylı; "Giriş yap" Faz 6'ya kadar gizli; verisi olan kurulumda tanıtım atlanır; bildirim izni ilk hatırlatmalı kayıtta açıklamayla bir kez istenir.
- Kullanıcının deneyebilecekleri (Windows): rutin bildirim düğmeleri; tabloyu "PNG olarak kaydet".

**Faz 4 planı — Rutinler + Tablolar (onaylandı 2026-12-02).** Bitti sayılır: bildirimden "Tamamlandı" seriyi artırıyor; ders programı okunaklı. Her adım ayrı commit:
1. ~~**Rutin verisi + seri:**~~ ✓ (2026-12-02) şema v5 (`routines`: ad, ikon, renk, sıklık her gün / haftanın günleri / her N günde bir, başlangıç günü, saatler (dakika listesi, boş olabilir), hatırlatma açık/kapalı; `routine_logs`: rutin, gün, saat (null = saatsiz), tamamlanma, erteleme). Repository, rutin günü / seri / haftalık ilerleme hesabı + birim testleri, migration testi.
2. ~~**Bildirimler + eylemler:**~~ ✓ (2026-12-02) `RoutineReminderSource` (tamamlanan saat iptal, erteleme kayıttan gelir). Android: "Tamamlandı" / "10 dk ertele" arka plan işleyicisi (DB'ye yazar + senkron). Windows: uygulama açıkken eylemler; kapalıyken bildirim uygulamayı açar (sınırlama Ayarlar'da yazılır). Emülatörde bildirimden "Tamamlandı" → seri artıyor.
3. ~~**Rutinler ekranı + form:**~~ ✓ (2026-12-03) bugünün rutinleri (saat sırası, tek dokunuşla işaretleme, seri, son 7 gün); bugün olmayanlar ayrı başlıkta; form (ad, ikon, renk, sıklık, saatler, hatırlatma); Geri al'lı silme; hızlı ekle "Rutin", Ctrl+N, geniş düzen.
4. ~~**Tablolar verisi + düzenleyici:**~~ ✓ (2026-12-03) şema v6 (`grids`, `grid_cells`); şablonlar Ders (Pzt–Cum × 8), Spor (7 gün), Boş (3×3); hücre metni + rengi; satır/sütun ekle-sil-yeniden adlandır; yatay kaydırma + zoom, başlıklar sabit; Kütüphane kartı + hızlı ekle "Tablo".
5. ~~**Görsel paylaşma + doğrulama:**~~ ✓ (2026-12-03) PNG (Android paylaş, Windows "PNG olarak kaydet"; paket desteği o adımda kontrol edilir); analyze + test; emülatör + Windows; 5×8 ders programının telefonda okunaklılığı.

**Faz 4 kararları (2026-12-02):** seri = o günün tüm saatleri tamamlandıysa gün sayılır, rutin olmayan günler seriyi bozmaz, bugün henüz bitmediyse bozulmaz; ders hatırlatıcısı MVP'de yok; Windows'ta eylemler yalnızca uygulama açıkken, kapalıyken bildirim uygulamayı açar; saatsiz rutin serbest (bildirimsiz, günde bir).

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

- 2026-12-03 — Faz 5 / Adım 2: global arama (tüm modüllerde Türkçe duyarsız, tablolarda hücre metinleri; arama düğmesi + Ctrl+F); 370 test (383fe1f).
- 2026-12-03 — Faz 5 / Adım 1: Bugün paneli (bugünkü rutinler işaretlenebilir, etkinlikler, 7 günlük doğum günleri, sabitlenmiş notlar, iki düğmeli boş durum, geniş pencerede iki sütun); 361 test (c4ffe8b).
- 2026-12-03 — Faz 4 / Adım 5: tabloyu PNG olarak paylaşma (Android paylaşım menüsü, masaüstünde kaydet penceresi) ✓; Faz 4 tamamlandı (cfa05b8).
- 2026-12-03 — Faz 4 / Adım 4: şema v6 (`grids`, `grid_cells`), Tablolar listesi, şablonlar (Ders / Spor / Boş), sabit başlıklı düzenleyici (hücre metni + rengi, satır/sütun işlemleri, zoom), Kütüphane kartı, hızlı ekle "Tablo"; 347 test.
- 2026-12-03 — Faz 4 / Adım 3: Rutinler ekranı (bugünün rutinleri, işaretleme, seri, son 7 gün), rutin formu, hızlı ekle "Rutin", ortak `ColorSwatchButton`; 319 test; emülatör + Windows.
- 2026-12-02 — Faz 4 / Adım 2: RoutineReminderSource, bildirim düğmeleri (Tamamlandı / 10 dk ertele; Android arka plan işleyicisi + ActionBroadcastReceiver, Windows açıkken), emülatörde doğrulandı; 311 test.
- 2026-12-02 — Faz 4 / Adım 1: şema v5 (routines, routine_logs), DriftRoutineRepository, RoutineSchedule (rutin günü, seri, haftalık durum); 300 test.
- 2026-12-02 — Faz 3 / Adım 5: hızlı ekle Etkinlik + Doğum günü; emülatörde saat ileri alınarak doğum günü ve tekrarlayan etkinlik bildirimi doğru günde geldi → Faz 3 bitti; 277 test.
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
