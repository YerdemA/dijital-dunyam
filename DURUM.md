# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 4 — Rutinler + Tablolar (plan onaylandı 2026-12-02; Adım 4/5 ✓, sıradaki Adım 5)
**Son güncelleme:** 2026-12-03

## Son yapılan

- 2026-12-03 — **Faz 4 / Adım 4: Tablolar verisi + düzenleyici ✓.**
  - Şema v6: `grids` (ad, tür, satır/sütun listeleri JSON `{id, label}`) + `grid_cells` (gridId, rowId, columnId, içerik, renk; benzersiz konum indeksi). `from5To6` + migration testi (v5→v6 rutinleri korur).
  - Domain ve repository:
    - `features/tables/domain/grid.dart`: `Grid`, `GridLine`, `GridCell`, `GridKind` (lessons / sport / blank), `GridCellColor`, `GridAxis`, `GridLimits` (50 satır/sütun, 200 karakter).
    - `DriftGridRepository`: oluştur / yeniden adlandır / sil / geri al; satır-sütun ekle (konuma), adlandır, sil; silinen satırın hücreleri gizlenir, geri alınca döner; hücre yaz (boşsa temizlenir). Son satır/sütun silinemez.
  - Ekranlar:
    - `tables_page.dart` (`/library/tables`): liste ("8 satır · 5 sütun"), boş durum, sağ tık / uzun basma → sil (Geri al'lı), Ctrl+N.
    - `new_grid_flow.dart`: şablon seçimi. Ders programı (Pazartesi–Cuma × "1. ders"…"8. ders"), Spor programı (7 gün × 4 hareket), Boş tablo (A–C × 1–3). Oluşturup düzenleyiciyi açar. Kısa ekranda kaydırılabilir.
    - `grid_editor_page.dart` (`/library/tables/:id`, tam ekran):
      - `two_dimensional_scrollables` (flutter.dev) `TableView`; başlık satırı ve sütunu sabit, iki yönde kaydırma.
      - Hücreye dokun → metin + renk penceresi (Kaydet / Vazgeç / Temizle).
      - Başlığa dokun → adlandır, önce/sonra ekle, sil (Geri al'lı).
      - Sondaki "+" ile satır/sütun ekleme. Yeni etiket bir sonraki ders/hareket ya da gün olur ("Cuma"dan sonra "Cumartesi").
      - Zoom: düğmeler, Ctrl + / − / 0, iki parmakla pinch (%60–200, sistem yazı boyutuyla çarpılır). Başlığa dokununca tablo adı değişir; menüden silinir.
    - Kütüphane kartı "N tablo" sayıyor; hızlı ekle "Tablo" bağlandı (artık "Yakında" yok).
  - Ortak `core/widgets/text_input_dialog.dart`.
  - Testler: 347 yeşil (+28), analyze temiz.
  - Android emülatörde: şablon seçimi, ders programı, hücreye "Matematik" (mavi), başlık menüsü, %60 zoom'da 5 günün telefona sığması.
  - Windows: Tablolar boş durumu koyu temada doğru. Başlangıç sayfası geçici değiştirilip geri alındı; gerçek DB v6'ya taşındı (yalnızca boş tablolar).
  - Emülatör test DB'sinde "Ders programı" tablosu kaldı.
  - Not: tables_pages_test'te bir test başarısız olunca sonraki test takılıyor (başarılı çalışmada sorun yok); sebebi araştırılmadı.

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 4 planı — Rutinler + Tablolar (onaylandı 2026-12-02).** Bitti sayılır: bildirimden "Tamamlandı" seriyi artırıyor; ders programı okunaklı. Her adım ayrı commit:
1. ~~**Rutin verisi + seri:**~~ ✓ (2026-12-02) şema v5 (`routines`: ad, ikon, renk, sıklık her gün / haftanın günleri / her N günde bir, başlangıç günü, saatler (dakika listesi, boş olabilir), hatırlatma açık/kapalı; `routine_logs`: rutin, gün, saat (null = saatsiz), tamamlanma, erteleme). Repository, rutin günü / seri / haftalık ilerleme hesabı + birim testleri, migration testi.
2. ~~**Bildirimler + eylemler:**~~ ✓ (2026-12-02) `RoutineReminderSource` (tamamlanan saat iptal, erteleme kayıttan gelir). Android: "Tamamlandı" / "10 dk ertele" arka plan işleyicisi (DB'ye yazar + senkron). Windows: uygulama açıkken eylemler; kapalıyken bildirim uygulamayı açar (sınırlama Ayarlar'da yazılır). Emülatörde bildirimden "Tamamlandı" → seri artıyor.
3. ~~**Rutinler ekranı + form:**~~ ✓ (2026-12-03) bugünün rutinleri (saat sırası, tek dokunuşla işaretleme, seri, son 7 gün); bugün olmayanlar ayrı başlıkta; form (ad, ikon, renk, sıklık, saatler, hatırlatma); Geri al'lı silme; hızlı ekle "Rutin", Ctrl+N, geniş düzen.
4. ~~**Tablolar verisi + düzenleyici:**~~ ✓ (2026-12-03) şema v6 (`grids`, `grid_cells`); şablonlar Ders (Pzt–Cum × 8), Spor (7 gün), Boş (3×3); hücre metni + rengi; satır/sütun ekle-sil-yeniden adlandır; yatay kaydırma + zoom, başlıklar sabit; Kütüphane kartı + hızlı ekle "Tablo".
5. **Görsel paylaşma + doğrulama:** PNG (Android paylaş, Windows "PNG olarak kaydet"; paket desteği o adımda kontrol edilir); analyze + test; emülatör + Windows; 5×8 ders programının telefonda okunaklılığı.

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
