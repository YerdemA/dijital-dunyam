# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 0 → Faz 1 (Faz 0'ın iki doğrulaması açık, aşağıya bak)
**Son güncelleme:** 2026-12-01

## Son yapılan

- 2026-12-01 — **Faz 0 — Temel kurulum uygulandı.**
  - `flutter create` (org `com.yerdema`, platformlar android+windows). Android `applicationId`/`namespace` = `com.yerdema.dijitaldunyam`; uygulama etiketi ve Windows başlığı "Dijital Dünyam". `PLAN.md` → `docs/PLAN.md` taşındı. Git başlatıldı.
  - Paketler (`pubspec.yaml`): flutter_riverpod 3.5, riverpod_generator 4, go_router 18.1, drift 2.35 + drift_flutter, freezed 4, json_serializable, window_manager **0.6.0**, very_good_analysis **11.0.0** (+ `public_member_api_docs` kapalı), riverpod_lint 3.2 (`plugins:` ile). 0.7.x / 11.1.0 Flutter 3.50 / Dart 3.14 istediği için kullanılmadı.
  - Tema: `lib/core/theme/` — `app_palette.dart` (tek renk kaynağı, geçici nötr palet), `app_colors.dart` (ThemeExtension: modül renkleri, açık/koyu), `app_tokens.dart` (AppSpacing/AppRadius/AppSizes/AppMotion), `app_typography.dart`, `app_theme.dart`, `theme_context.dart`.
  - l10n: `l10n.yaml`, `lib/core/l10n/app_tr.arb`, çıktı `lib/core/l10n/generated/` (commit'lenmez), `context.l10n`.
  - Navigasyon: `core/router/app_router.dart` (riverpod_generator, `StatefulShellRoute.indexedStack`: `/today`, `/calendar`, `/routines`, `/library` + `/settings`). `core/layout/adaptive_scaffold.dart`: <600 NavigationBar + orta FAB; 600–1199 rail; ≥1200 genişletilmiş rail + "Ekle" FAB. Ctrl+N hızlı ekleme sheet'i, Esc kapatır.
  - Pencere: `core/platform/window_setup.dart` — yalnızca min 360×560 (window_manager 0.6 native API mantıksal px kullanır). Açılış boyutu/konumu native runner'da (`windows/runner/main.cpp`: 1280×720, origin 10,10). `AppPlatform` `dart:io` kullanmıyor.
  - Düzeltme (aynı gün): Dart'tan `setSize(1280×800)` + `center()` + gereksiz DPI çarpımı, pencereyi 125% ölçekli ekranda çalışma alanından taşırıp başlık çubuğunu (küçült/büyüt/kapat) ekranın üstüne itiyordu. Boyutlandırma runner'a bırakıldı.
  - CI: `.github/workflows/ci.yml` (Flutter 3.47.6; gen-l10n → build_runner → analyze --fatal-infos → test).
  - Testler: 17 test (`test/core/...`): breakpoint'ler, bar↔rail geçişi, sekme değişimi, ayarlar, "+"/Ctrl+N/Esc, açık/koyu tema, AppPlatform.
  - Doğrulama: `flutter analyze --fatal-infos` temiz, `flutter test` yeşil, `flutter run -d windows` açıldı (başlık ve min boyut Win32 API ile kontrol edildi).

## Şu an yapılan

- (boş)

## Sonraki adım

**Önce Faz 0'ın açık kalan iki doğrulaması:**
1. Android'de çalıştır: `flutter run -d <android-cihaz-id>` (emülatör veya cihaz; bu oturumda bağlı cihaz yoktu). Açık/koyu temada sekmeleri kontrol et.
2. Repo GitHub'a push edildikten sonra CI'ın yeşil olduğunu doğrula (riverpod_lint eklentisinin CI'da sorunsuz çalıştığını da gör).

**Faz 1 — Çekirdek** (başlamadan plan çıkar ve onay al):
1. Drift: `core/database/app_database.dart` (`driftDatabase()`), ortak alan mixin'i (`id` UUID v4, `createdAt`, `updatedAt`, `deletedAt`, `userId`, `isDirty`), `schemaVersion` + `drift_schemas/` anlık görüntüleri ve migration testi altyapısı.
2. Repository deseni: arayüz `domain/`, uygulama `data/`; yumuşak silme + `deletedAt IS NULL` filtresi; repository birim testleri (in-memory Drift).
3. `NotificationScheduler` arayüzü + Android ve Windows uygulamaları (flutter_local_notifications + timezone + flutter_timezone; sürümleri ve Windows zamanlanmış bildirim desteğini pub.dev'de doğrula). Kayan pencere, deterministik bildirim kimliği, iOS 64 limiti sabiti. Android: `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM` (yoksa yaklaşık), `RECEIVE_BOOT_COMPLETED`; workmanager yalnızca Android. Windows: AUMID/GUID, açılışta yeniden planlama.
4. İzin akışı (ilk hatırlatıcıda, nedeni açıklanarak).
5. "+" hızlı ekleme sheet'ini gerçek seçeneklerle doldur (henüz formlar olmadan yönlendirme).
6. Faz 1 bitti sayılır: test bildirimi doğru saatte geliyor (Android'de yeniden başlatma sonrası da); Windows davranışı belgelenmiş.

## Bekleyen kararlar

- [ ] Görsel yön: minimal, sıcak/pastel veya koyu/lüks? (Şu an geçici nötr palet: `app_palette.dart`; Faz 2'den önce karar verilmeli. Font gömme de bu karara bağlı.)
- [ ] Mağaza adı ve paket adı: varsayılan `Dijital Dünyam` / `com.yerdema.dijitaldunyam` (kodda bu varsayılan uygulandı)
- [ ] Notlarda zengin metin/Markdown ilk sürümde olacak mı? (Faz 2'den önce)
- [ ] Liste kapakları API'den otomatik mi çekilecek, yoksa kullanıcı kendi görselini mi seçecek? (Faz 2'den önce)
- [ ] Ders programından otomatik ders hatırlatıcısı MVP'de olacak mı? (Faz 4'ten önce)
- [ ] Doğum günlerini rehberden içe aktarma (yalnızca Android) olacak mı?
- [ ] Telefon takvimindeki etkinlikler gösterilecek mi?
- [ ] Flutter 3.50'ye ne zaman geçilecek? (window_manager 0.7.x ve very_good_analysis 11.1 bunu bekliyor; geçişte CI'daki `flutter-version` de güncellenmeli)
- [x] ~~Üretilen dosyalar commit'lenecek mi?~~ → **Hayır** (2026-12-01). İstisna: `drift_schemas/`. Ayrıntı CLAUDE.md "Kod kuralları".

## Bilinen sorunlar / riskler

- Windows'ta zamanlanmış bildirim desteği ve arka planda yeniden planlama, Faz 1'de doğrulanmalı.
- window_manager 0.6 yeni nativeapi tabanlı; boyutlar mantıksal px (125%'te doğrulandı). Çoklu monitör / DPI değişiminde davranış ileride gözlenmeli.
- Ortam: `flutter doctor` Android lisanslarının kabul edilmediğini (`flutter doctor --android-licenses`) ve 3 ayrı `adb` bulunduğunu bildiriyor; Android'de cihaz algılama sorunu olursa ilk buraya bak.
- Pencere açılışta ortalanmıyor (runner sol üstte açar). Ortalama/son boyutu hatırlama istenirse çalışma alanına göre sınırlandırarak yapılmalı (Faz 5 cilası).

## Geçmiş

- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi.
- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
