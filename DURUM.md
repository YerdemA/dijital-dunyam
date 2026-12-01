# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 1 — Çekirdek (kod tamam, Windows doğrulandı; Android cihaz doğrulaması açık)
**Son güncelleme:** 2026-12-02

## Son yapılan

- 2026-12-02 — **Faz 1 — Çekirdek uygulandı.**
  - Paketler: flutter_local_notifications 23.0.4 (+ _windows 4.0.1), timezone 0.11.2, flutter_timezone 5.1.1, workmanager 0.10.10 (yalnızca Android, `dart:io` içerdiği için koşullu export arkasında), clock 1.1.3.
  - Drift: `core/database/app_database.dart` (schemaVersion 1, `driftDatabase(shareAcrossIsolates)`), `sync_columns.dart` (id UUID v4, createdAt/updatedAt/deletedAt UTC, userId, isDirty), `build.yaml` (`store_date_time_values_as_text`, make-migrations ayarı). Şema anlık görüntüsü `drift_schemas/app_database/drift_schema_v1.json` (commit'li).
  - Hatırlatıcılar: `core/reminders/` — `reminders` tablosu (sourceType, sourceId, minutesBefore, fireAt, title, body), freezed `Reminder`, `ReminderRepository` + `DriftReminderRepository` (yumuşak silme, restore, `deletedAt IS NULL`), `StandaloneReminderSource`.
  - Bildirimler: `core/notifications/` — `NotificationScheduler` arayüzü, `LocalNotificationScheduler` (Android + Windows; AUMID `Yerdema.DijitalDunyam`, sabit GUID), saf `NotificationPlanner` (14 gün, maks. 400 / iOS 64), FNV-1a deterministik id, `NotificationSyncService` (fazlaları iptal, eksikleri planla, içerik değişince yeniden planla, hatalı öğe diğerlerini durdurmaz, çalıştırmalar sıralı), `NotificationSyncController` (veri değişikliği debounce 300 ms, açılış/resume, masaüstünde 6 saatte bir), Android günlük workmanager görevi, `notification_bootstrap.dart` (provider'lar ve arka plan aynı kurulumu kullanır).
  - İzin akışı: `NotificationPermissionSheet` (önce açıklama, sonra sistem izni), `NotificationPermissionController`.
  - Ayarlar: Bildirimler bölümü — izin durumu, tam saatli alarm (Android), Windows sınırlama açıklaması, "Test bildirimi gönder (1 dk sonra)".
  - "+" sheet: 6 seçenek (modül renkleri), dokununca "Yakında".
  - Android: manifest'e `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM`, eklenti receiver'ları; `compileSdk = 37`, core library desugaring; `android/gradle.properties` içinde `kotlin.incremental=false` (aşağıdaki risk).
  - Testler: 47 test yeşil (planner, id, sync servisi, Drift repository, şema doğrulama, ayarlar/izin akışı, "+" sheet, önceki iskelet testleri). `flutter analyze --fatal-infos` temiz.
  - **Windows doğrulaması (gerçek, geçici smoke giriş noktasıyla; dosya silindi):** zamanlanmış toast uygulama açıkken ✓ ve **uygulama kapalıyken ✓** geldi (Windows bildirim geçmişinden doğrulandı). Uygulama açılışında senkronizasyon çalışıyor (`Notification sync: ...` logu).
  - **Kullanıcı doğrulaması (Windows):** Gerçek uygulamada Ayarlar → "Test bildirimi gönder" ile planlanan bildirim 23:52'de (yerel saat) geldi. Windows için Faz 1 bitiş kriteri ✓.
  - **Android:** `flutter build apk --debug` ✓. Cihazda çalıştırılmadı (bağlı cihaz yok).

## Şu an yapılan

- (boş)

## Sonraki adım

**Faz 1'in açık doğrulamaları (Android cihaz/emülatör gerekiyor):**
1. `flutter run -d <android-cihaz-id>` → Ayarlar → "Test bildirimi gönder" → izin sayfası → izin ver → 1 dk içinde bildirim geliyor mu?
2. "Tam zamanında hatırlatma" kapalıysa "İzin ver" ile sistem ekranı açılıyor mu; dönünce durum güncelleniyor mu?
3. Yeniden başlatma testi: test bildirimini planla (ör. 3–5 dk sonrası için geçici olarak) → cihazı yeniden başlat → bildirim yine geliyor mu?
4. Android'de açık/koyu temada sekmeler ve "+" sheet (Faz 0'dan açık kalan madde).
5. Repo push edilince CI yeşil mi (Linux'ta Drift/sqlite testleri dahil)?

**Faz 2 — Notlar + Listeler** (başlamadan plan çıkar ve onay al; önce aşağıdaki görsel yön ve not/liste kararları gerekli):
1. Notlar: `notes`, `tags`, `note_tags` tabloları (SyncColumns, schemaVersion 2 + make-migrations ile migration testi), repository + testler; liste/ızgara, sabitleme, renk, etiket, arama, checklist notu; geri al snackbar'lı silme.
2. Listeler: `collections` (şablon: kitap/film/dizi/oyun/özel), `collection_items` (durum, puan, not, kapak); kapaklı ızgara.
3. ≥1200 px'te liste-detay iki panel düzeni; Ctrl+N / Ctrl+F kısayolları modül içinde.
4. "+" sheet'te Not ve Liste öğesi seçeneklerini gerçek formlara bağla.

## Bekleyen kararlar

- [ ] Görsel yön: minimal, sıcak/pastel veya koyu/lüks? (Şu an geçici nötr palet: `app_palette.dart`; **Faz 2'den önce** karar verilmeli. Font gömme de bu karara bağlı.)
- [ ] Mağaza adı ve paket adı: varsayılan `Dijital Dünyam` / `com.yerdema.dijitaldunyam` (kodda bu varsayılan uygulandı)
- [ ] Notlarda zengin metin/Markdown ilk sürümde olacak mı? (Faz 2'den önce)
- [ ] Liste kapakları API'den otomatik mi çekilecek, yoksa kullanıcı kendi görselini mi seçecek? (Faz 2'den önce)
- [ ] Ders programından otomatik ders hatırlatıcısı MVP'de olacak mı? (Faz 4'ten önce)
- [ ] Doğum günlerini rehberden içe aktarma (yalnızca Android) olacak mı?
- [ ] Telefon takvimindeki etkinlikler gösterilecek mi?
- [ ] Flutter 3.50'ye ne zaman geçilecek? (window_manager 0.7.x ve very_good_analysis 11.1 bunu bekliyor; geçişte CI'daki `flutter-version` de güncellenmeli)
- [ ] `USE_EXACT_ALARM` kullanılsın mı? Takvim uygulaması olarak uygun olabilir ama Play incelemesine tabi. Şu an yalnızca `SCHEDULE_EXACT_ALARM` + izin yoksa yaklaşık saat. (Faz 6 / mağaza öncesi)
- [ ] Windows bildirim AUMID'i `Yerdema.DijitalDunyam` ve GUID `4a7699c2-…` olarak sabitlendi (tahmin). Değişirse Windows onu yeni uygulama sayar; MSIX'e geçerken (Faz 6) gözden geçir.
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

- 2026-12-01 — Faz 0 — Temel kurulum: proje, paketler, tema tokenları, l10n, adaptif iskelet (bar/rail), Windows pencere ayarı (başlık çubuğu düzeltmesi dahil), CI, 17 test.
- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
