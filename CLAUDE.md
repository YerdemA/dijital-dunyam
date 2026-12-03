# CLAUDE.md — Dijital Dünyam

Bu dosya, Claude Code'un bu projede her oturumda uyacağı kuralları içerir.
Ayrıntılı ürün planı `docs/PLAN.md` dosyasında, anlık durum `DURUM.md` dosyasındadır.

## Her oturumun başında ve sonunda

1. **Başlarken:** `DURUM.md` dosyasını oku. "Şu an yapılan" alanı doluysa oradan devam et. Boşsa "Sonraki adım"ı öner ve onay al.
2. **Büyük işlerde:** Yeni bir özellik, mimari değişiklik veya 3'ten fazla dosyayı etkileyen bir iş için kod yazmadan önce plan çıkar ve onay al.
3. **Bitirirken (zorunlu):** Her görevin sonunda `DURUM.md` dosyasını güncelle (aşağıdaki "DURUM.md kuralları" bölümüne bak). Ardından anlamlı bir commit mesajı öner veya kullanıcı isterse commit at.

## Proje özeti

- **Uygulama adı: Şebbo** (2026-12-04; mağazada "Şebbo: Hayatınızı Planlayın"). İç adlar değişmez: Dart paketi `dijital_dunyam`, Android paketi `com.yerdema.dijitaldunyam`, DB dosyası, Windows `Runner.rc` içindeki `CompanyName`/`ProductName` (veri klasörü `%APPDATA%\com.yerdema\dijital_dunyam` bunlardan türetilir), yedek biçimi kimliği ve Windows bildirim AUMID'i (değişirse veri ya da bildirim kimliği kaybolur).
- Tek kullanıcılı, sosyal özelliği olmayan kişisel bir organizasyon uygulaması. Modüller: Notlar, Listeler (kitap/film vb.), Takvim, Doğum günleri, Rutinler, Tablolar (ders/spor programı).
- **MVP platformları: Android + Windows.** Gelecek platformlar: iOS ve macOS (web opsiyonel). Kod, bu platformların sonradan eklenmesini zorlaştırmayacak şekilde yazılır.
- Offline-first: Asıl veri cihazdaki Drift (SQLite) veritabanındadır. Hesap isteğe bağlıdır ve yalnızca Supabase ile yedekleme/senkronizasyon içindir (Faz 6).
- Arayüz dili Türkçe, çeviri altyapısı (gen-l10n) ilk günden kuruludur.
- Hedef: premium his, ilk bakışta anlaşılır arayüz, her işlem en fazla iki dokunuş/tıkla başlar.

## Teknoloji yığını

| Katman | Araç |
| --- | --- |
| UI | Flutter 3.50 (stable), Material 3 + özel tema. Material widget'ları `package:material_ui/material_ui.dart` ile import edilir (`package:flutter/material.dart` 3.50'de kullanımdan kalktı); yerelleştirme delegeleri `app.dart`'ta material_ui/cupertino_ui'den gelir |
| Durum | Riverpod + riverpod_generator (kod üretimi) |
| Navigasyon | go_router (StatefulShellRoute ile sekmeler) |
| Yerel DB | Drift + drift_flutter (`driftDatabase()`; Android, Windows, iOS, macOS ve web'i tek API ile kapsar) |
| Modeller | freezed + json_serializable |
| Bildirim | flutter_local_notifications + timezone + flutter_timezone |
| Arka plan | workmanager (yalnızca Android/iOS); Windows'ta yeniden planlama uygulama açılışında yapılır |
| Pencere (Windows) | window_manager (minimum boyut, başlık) |
| Bulut (Faz 6) | supabase_flutter (hesap, eşitleme, kapaklar; şema `supabase/migrations/`) |
| Telefon takvimi | device_calendar_plus (yalnızca okuma, isteğe bağlı; `AppPlatform.supportsDeviceCalendar`) |
| Kalite | very_good_analysis veya flutter_lints, GitHub Actions |

Yeni bir paket eklemeden önce pub.dev'deki güncel sürümü ve **Android + Windows** desteğini kontrol et. Ayrıca iOS/macOS desteğini not et. Yalnızca mobil çalışan bir paket gerekiyorsa platform soyutlamasının arkasına koy (aşağıya bak).

## Mimari kuralları

```
lib/
  main.dart
  app.dart                  # MaterialApp.router, tema, l10n
  core/
    theme/                  # tokenlar: renk, boşluk, radius, tipografi, modül renkleri
    router/                 # go_router yapılandırması
    database/               # Drift AppDatabase, ortak tablo mixin'i, migration'lar
    notifications/          # NotificationScheduler arayüzü + platform uygulamaları
    platform/               # AppPlatform: platform yetenekleri tek yerde
    layout/                 # breakpoint'ler, adaptif iskelet (bar/rail)
    widgets/                # ortak bileşenler (boş durum, kart, quick-add sheet...)
    l10n/                   # ARB dosyaları
    utils/
  features/
    <modül>/                # today, notes, lists, calendar, birthdays, routines, tables, settings, auth
      data/                 # Drift tabloları, DAO, repository uygulaması
      domain/               # freezed modeller, repository arayüzü
      presentation/         # ekranlar, widget'lar, provider'lar
test/                       # lib/ yapısını aynalar
```

- **Katman sırası:** Ekran → Provider → Repository → Drift. Ekranlar veritabanına veya Supabase'e doğrudan erişmez.
- **Ortak alanlar:** Her senkronize edilebilir tabloda `id` (cihazda üretilen UUID v4), `createdAt`, `updatedAt`, `deletedAt` (yumuşak silme), `userId` (nullable) ve `isDirty` bulunur. Bu alanlar ortak bir mixin ile eklenir. Sorgular `deletedAt IS NULL` filtresiyle yapılır.
- **Tarih/saat:** DB'de UTC olarak saklanır, arayüzde yerel saate çevrilir. Tekrar kuralları RRULE metni olarak saklanır.
- **Platform kontrolü:** `dart:io` `Platform` kontrolleri kod geneline dağıtılmaz. Tüm kontroller `core/platform/AppPlatform` üzerinden yapılır (ör. `supportsBackgroundTasks`, `isDesktop`). Paylaşılan kodda `dart:io` import edilmez, böylece web seçeneği açık kalır.
- **Bildirimler:** Yalnızca `NotificationScheduler` arayüzü üzerinden yönetilir. Kayan pencere yöntemi kullanılır: yalnızca önümüzdeki N gün planlanır. Bildirim kimliği kaynak id + tarihten deterministik olarak türetilir.
- Migration'lar asla atlanmaz. Şema değişikliği yapıldığında `schemaVersion` artırılır ve migration testi yazılır.

## Platform notları

**Android (MVP)**
- Paket adı: `com.yerdema.dijitaldunyam` (kesinleşmediyse DURUM.md'de "bekleyen karar" olarak tut).
- Android 13 ve üstünde `POST_NOTIFICATIONS` izni gerekir. Saati tam tutturmak için `SCHEDULE_EXACT_ALARM` istenir; izin yoksa yaklaşık saate düşülür. Cihaz yeniden başladığında bildirimler tekrar planlanır (`RECEIVE_BOOT_COMPLETED`).
- `USE_EXACT_ALARM` kullanmadan önce Play politikasını kontrol et.

**Windows (MVP)**
- Geliştirme için Visual Studio 2022 ve "Desktop development with C++" iş yükü gerekir. Eklentiler için Windows Geliştirici Modu açık olmalıdır.
- Adaptif düzen kullanılır: dar ekranda alt NavigationBar, ≥600 px'te NavigationRail, ≥1200 px'te genişletilmiş rail ve liste-detay iki panel. Minimum pencere boyutu ayarlanır.
- Masaüstü beklentileri karşılanır: fare hover durumları, sağ tık menüsü (kritik yerlerde), klavye kısayolları (Ctrl+N yeni öğe, Ctrl+F arama, Esc kapat) ve kaydırma çubukları.
- Bildirimler: flutter_local_notifications'ın Windows desteğini ve zamanlanmış bildirim kabiliyetini kurulumda doğrula. Windows bildirimleri uygulama kimliği (AUMID/GUID) gerektirir. Windows'ta workmanager yoktur; bildirimler uygulama açılışında ve değişikliklerde yeniden planlanır. Bu sınırlama ayarlarda kullanıcıya dürüstçe açıklanır.
- Dağıtım: **GitHub Releases** (şimdilik Microsoft Store yerine). `pubspec.yaml` sürümüyle aynı `vX.Y.Z` etiketi push edilince `.github/workflows/release-windows.yml` Inno Setup kurulumu (`windows/installer/sebbo.iss`, kullanıcı başına, yönetici izni gerekmez) ve taşınabilir zip üretip yayınlar. `AppId` asla değişmez. Supabase değerleri repo secret'larından (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`) gelir. Dosyalar imzasız: SmartScreen uyarısı beklenir. MSIX yapılandırması `pubspec.yaml`'da duruyor (Store ileride).

**iOS ve macOS (gelecek — şimdiden dikkat edilecekler)**
- iOS aynı anda en fazla yaklaşık 64 bekleyen yerel bildirime izin verir. Kayan pencere yöntemi bu sınırı zaten gözetir; bu limit kodda sabit olarak tutulur.
- iOS'ta Google ile giriş sunulursa App Store kuralları gereği "Sign in with Apple" da eklenmelidir. Auth katmanı birden fazla sağlayıcıya açık tasarlanır.
- macOS sandbox ağ erişimi için `com.apple.security.network.client` entitlement'ı gerekir (Faz 6).
- Yalnızca Android/Windows'a özgü bir çözüm yazıyorsan `AppPlatform` arkasına koy ve `// TODO(ios)` / `// TODO(macos)` notu düş.

## Tasarım kuralları

- Ekranlarda sabit renk, boşluk, font boyutu veya radius değeri kullanılmaz. Tüm değerler `core/theme` tokenlarından alınır.
- Açık ve koyu tema her ekranda çalışmalıdır. Her modülün bir vurgu rengi vardır.
- Her listede boş durum bileşeni bulunur: çizim/ikon, tek cümle açıklama ve "İlkini ekle" butonu.
- Silme işlemi onay penceresi yerine "Geri al" seçenekli bir snackbar ile yapılır. Animasyonlar 150–300 ms aralığındadır.
- Dokunma alanı en az 48 dp olmalı ve sistem yazı boyutu ile bozulmamalıdır.
- Kullanıcıya görünen metinler yalnızca ARB dosyalarında (`app_tr.arb`) yer alır. Kodda sabit Türkçe metin bulunmaz.

## Kod kuralları

- Kod, isimlendirme ve yorumlar İngilizce yazılır. Kullanıcı arayüzü metinleri Türkçe olup ARB'de tutulur. Commit mesajları İngilizce ve Conventional Commits formatında yazılır (`feat:`, `fix:`, `chore:`...).
- `flutter analyze` hatasız ve uyarısız olmalıdır. Kod üretimi sonrası `dart run build_runner build --delete-conflicting-outputs` çalıştırılır.
- Repository'ler, tekrar kuralı/tarih hesaplamaları ve bildirim planlama mantığı için birim testi zorunludur.
- Bir özellik "bitti" sayılmadan önce şu adımlar tamamlanır: `flutter analyze` temiz → `flutter test` yeşil → Windows'ta (`flutter run -d windows`) ve mümkünse Android'de denenir.
- **Üretilen dosyalar commit'lenmez (Faz 0 kararı, 2026-12-01):** `*.g.dart`, `*.freezed.dart` ve `lib/core/l10n/generated/` `.gitignore`'dadır; CI ve klon sonrası `flutter gen-l10n` + `build_runner build` ile üretilir. İstisna: `dart run drift_dev make-migrations` çıktıları **commit'lenir**: şema anlık görüntüleri (`drift_schemas/*.json`), `lib/core/database/app_database.steps.dart` ve `test/drift/app_database/generated/` (build_runner bunları üretmez; derleme ve migration testleri için gerekli).
- Tema: 3 seçilebilir stil (`AppThemeStyle`: Sakin/Sıcak/Lüks) × açık/koyu. Ham renkler yalnızca `lib/core/theme/app_palette.dart` içinde (stil başına `StylePalette`); boşluk/boyut/süre tokenları `app_tokens.dart` içinde; köşe radius'u stile bağlıdır ve `context.shapes` (`AppShapes`) ile okunur. Ekranlar `context.colors`, `context.colorScheme`, `context.shapes`, `AppSpacing` vb. kullanır; her yeni ekran üç stilde ve iki modda çalışmalıdır.
- Windows'ta `windows/runner/*.cpp` dosyalarına ASCII dışı karakter yazılmaz (MSVC `/utf-8` olmadan derler); `ü` gibi kaçış kullanılır.
- **`ozel/` klasörü** git'e yüklenmez: mağaza görselleri ve metinleri, simge fikirleri, yayın rehberi, imzalama anahtarı (`ozel/belgeler/imzalama/`), web sayfaları. Android sürüm imzası `android/key.properties` ile yapılır (gitignore'da; yoksa debug imzası kullanılır).
- Gizli anahtarlar (Supabase URL/anon key dahil) koda yazılmaz. `--dart-define-from-file=env.json` kullanılır ve `env.json` dosyası `.gitignore`'a eklenir.

## Sık kullanılan komutlar

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart run build_runner watch --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d windows --dart-define-from-file=env.json
flutter run -d <android-cihaz-id> --dart-define-from-file=env.json
flutter gen-l10n
```

`env.json` olmadan uygulama bulutsuz (hesapsız) çalışır; testler ve CI böyle çalışır. Supabase komutları ve şema kuralları: `supabase/README.md`. Senkronize edilen bir tabloda Drift şeması değişirse aynı commit'te `supabase/migrations/` altına eşleşen bulut migration'ı eklenir.

## DURUM.md kuralları

- Dosyada üç ana alan bulunur: **Son yapılan**, **Şu an yapılan**, **Sonraki adım**. Ayrıca **Bekleyen kararlar** ve **Geçmiş** bölümleri vardır.
- Görev başlarken "Şu an yapılan" alanını doldur. Görev bittiğinde bu içeriği "Son yapılan" alanına taşı (tarih ve kısa özetle), "Sonraki adım"ı güncelle ve eski "Son yapılan"ı "Geçmiş"in en üstüne tek satır olarak ekle.
- Kısa ve somut yaz. Dosya yolları, komutlar ve açık kalan sorunlar belirtilir.
- Kullanıcıya sorulması gereken bir karar ortaya çıkarsa "Bekleyen kararlar"a ekle. Tahminle ilerlediysen bunu açıkça yaz.
