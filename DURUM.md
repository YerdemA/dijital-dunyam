# DURUM — Şebbo (iç ad: Dijital Dünyam)

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 6 — Hesap, senkron, yayın (Adım 5 ve 6 sürüyor)
**Son güncelleme:** 2026-12-03

## Son yapılan

- 2026-12-03 — **Faz 6 / Adım 4: Senkronizasyon motoru ✓**
  - **Bulgu + düzeltme:** depolar düzenlemede `is_dirty` işaretlemiyordu. Şema v7 (`lib/core/database/sync_triggers.drift`): `updated_at` değişince `is_dirty = 1` yapan 12 SQLite tetikleyicisi. Migration testi var; emülatörün gerçek DB'sinde v6→v7 sorunsuz.
  - `core/database/row_merge.dart`: `mergeRow` (son yazan kazanır, yeni id eklenir, benzersizlik çakışması atlanır). Yedekleme de artık bunu kullanıyor.
  - `lib/features/sync/`:
    - `SyncEngine` sırası: hesap sahiplenme → eksik kapakları yükle → kirli satırları tablo sırasıyla 200'lük partilerle gönder → değişenleri çek (`server_updated_at` + id imleci, 500'lük sayfa, 2 dk geri bakış) → eksik kapakları indir → 1 günden eski kullanılmayan kapakları iki tarafta sil.
    - Gönderim sırasında düzenlenen satır kirli kalır. Cihazın kabul etmediği bulut satırı atlanır ve loglanır.
    - `SupabaseSyncRemote`: PostgREST + `covers` bucket. Hatalar `SyncFailure` (network/auth/server) olarak döner.
    - `SyncStateStore`: imleçler `app_settings`'te; başka bir hesapla girişte sıfırlanır.
    - `SyncController` tetikleri: giriş/açılış, düzenleme sonrası 3 sn bekleme (yalnızca kirli satır varsa), uygulamaya dönüş, açıkken 15 dakikada bir, elle.
  - Arayüz: Ayarlar > Hesap'ta son eşitleme zamanı, eşitleniyor durumu ve hata mesajı (bağlantı yok / oturum bitti / sunucu), ayrıca "Şimdi eşitle" düğmesi. `CoverStore.list()` eklendi.
  - **Gerçek sunucu testi** (geçici test, sonra silindi): iki bellek-içi "cihaz" + geçici kullanıcı.
    - 603 satır ve 1 kapak gitti, karşı cihaza geldi (sayfalama dahil).
    - Çakışan düzenlemede yeni olan kazandı. Silme taşındı. Kirli satır kalmadı.
    - Oturumsuz istemci RLS ile reddedildi (42501).
    - Test kullanıcısı ve kapakları silindi (0 kullanıcı, bucket boş).
  - Testler: 450 yeşil (+28; `test/features/sync/`). `FakeSyncRemote` sunucu kurallarını taklit eder. Analyze temiz.
  - **Bulgu (Adım 6):** kullanıcı silinince Storage'daki kapakları kalıyor; hesap silme bunları ayrıca silmeli.
  - Arka planda eşitleme yok; yalnızca uygulama açıkken eşitler (`// TODO(ios)` notu var). Windows'ta denenmedi: gerçek DB'ye v7 migration'ı yazılırdı (Adım 5'te kullanıcı onayıyla).

## Şu an yapılan

- 2026-12-03 — **Faz 6 / Adım 5–6 + kullanıcı istekleri** (commit'lendi ve push edildi)
  - **Flutter 3.50.1'e geçildi:** `material_ui`/`cupertino_ui` importları, CI `flutter-version: 3.50.1`, AGP 9.1.1 (3.50 en az bunu istiyor).
  - **Ad: Şebbo** (arayüz, Android etiketi, Windows pencere başlığı, yedek dosya adı `sebbo-yedek-`). İç kimlikler değişmedi.
  - **Başka hesap:** cihazda başka hesabın verisi varsa girişte sorulur ("Bu hesaba aktar" / "Bu cihazdan kaldır"). Ayarlar'da uyarı satırı. Misafir verisi otomatik sahiplenilir.
  - **Hesap silme:** `public.delete_account()` (migration `20261204090000`, **buluta gönderildi**), önce Storage kapakları silinir. Ayarlar > Hesap > "Hesabı sil" (+ "Bu cihazdaki verileri de sil"). Gerçek sunucuda doğrulandı: satır 0, kapak 0, kullanıcı 0.
  - **Gizlilik politikası:** `docs/legal/gizlilik-politikasi.md` (KVKK; uygulama içinde Ayarlar > Hakkında ve kayıt ekranında). Ad ve e-posta yer tutucu.
  - **Telefon takvimi** (`device_calendar_plus`, yalnızca Android, yalnızca okuma): takvimde bir kez "gösterilsin mi?" kartı; ajanda satırı ve ay noktaları; Ayarlar > Takvim anahtarı; izin reddedilirse "Ayarları aç".
  - Not düzenleyici: boşaltılan not artık kaydedilmeden silinir (Geri al içeriği geri getirir).
  - Android yayın: upload anahtarı (`ozel/belgeler/imzalama/`), `key.properties` ile imzalama, `USE_EXACT_ALARM`. Windows: `msix_config` (Store kimliği yer tutucu).
  - `ozel/` (git dışı): 6 simge fikri (`simge-fikirleri/simge-fikirleri.html`), yayın rehberi (`belgeler/yayin-rehberi.md`), mağaza metinleri, veri güvenliği yanıtları, gizlilik/hesap silme web sayfaları (`web/`).
  - Testler 466 yeşil (+ takvim testleri), analyze temiz.
  - **E-posta (ücretsiz yol):** Gmail SMTP (kullanıcı panelde girer). Uygulamada kodlu akışlar: kayıt sonrası 6 haneli kod, doğrulanmamış girişte yeni kod, "Şifremi unuttum" (kod + yeni şifre). Şablonlar `supabase/templates/`, `config.jsonc`'de onay açık; buluta `config push` SMTP girildikten sonra yapılacak (diff yalnızca onay + 2 konu).
  - **Web sayfaları yayında (GitHub Pages, `gh-pages` dalı, depo artık public):** https://yerdema.github.io/dijital-dunyam/gizlilik/ ve /hesap-silme/. Kaynak `ozel/web/`. Geçmişte gizli anahtar yok (tarandı).
  - Release APK telefonda (Xiaomi 2201117SG), Windows release açık; Windows gerçek DB'si önce `ozel/belgeler/yedek-windows-db-2026-12-03/` içine yedeklendi (boştu). AAB: `ozel/belgeler/play/sebbo-0.1.0+1.aab`.
  - **SMTP + onay canlı:** Gmail SMTP kullanıcıca girildi; `config push` ile onay + Türkçe şablonlar yüklendi (SMTP'ye dokunulmadı). Kod e-postası spam'e düşmedi.
  - **Adım 5 gerçek cihaz testi (telefon release + Windows release, kullanıcının hesabı):** telefonda not + etkinlik → Windows'a geldi; telefonda düzenleme ve silme → Windows'a geçti; etkinlik hatırlatması telefonda tam zamanlı alarm olarak kuruldu, silinince iptal edildi. Doğrulama: telefon ekranı + Windows DB salt okunur.
  - **Bulgu + düzeltme:** `Runner.rc`'de `ProductName` "Sebbo" yapılınca Windows veri klasörü `com.yerdema\Sebbo` oldu (eski kullanıcıların verisi görünmezdi). `ProductName` yeniden `dijital_dunyam`; CLAUDE.md'ye not. Test sırasında oluşan `%APPDATA%\com.yerdema\Sebbo` klasörü artık kullanılmıyor (silinebilir). Eski klasördeki DB v6→v7 sorunsuz geçti.
  - **Simge: 6 "Parçalar"** (kullanıcı seçti): Android adaptif + eski boyutlar, Windows `app_icon.ico`, MSIX `assets/icon/sebbo_logo.png`, Play 512 (`ozel/magaza/gorseller/`). Kaynaklar `ozel/simge-fikirleri/secilen/`.
  - PC'den telefona eşitleme de kullanıcıca denendi ✓ (yeniden giriş + PC'de düzenleme → telefonda göründü). Paket adı `com.yerdema.dijitaldunyam` kalıyor (kullanıcı, 2026-12-03).
  - Commit `44fb998` push edildi; GitHub CI (Flutter 3.50.1) yeşil.
  - **Play görselleri hazır** (`ozel/magaza/gorseller/`): 8 ekran görüntüsü 1080×1920 (Türkçe başlıklı çerçeve; ham çekimler `ham/`), tanıtım görseli 1024×500, simge 512. Çekimler emülatörde, mağaza sürümüyle ve örnek veriyle (yedekten geri yükleme) yapıldı; emülatördeki eski test verisi `/sdcard/dd_backup` içinde duruyor.
  - **Play inceleme test hesabı** açıldı ve e-postası doğrulandı (`yusuferdemaykacc+sebbo-play@gmail.com`); şifre ve Play "Uygulama erişimi" talimatı `ozel/belgeler/play-test-hesabi.md` içinde.
  - Kullanıcı AAB'yi Play kapalı teste gönderdi; test kullanıcıları Google Gruplar ile davet edilecek.
  - **Windows dağıtımı: GitHub Releases** (Microsoft Store ertelendi, kullanıcı kararı): Inno Setup kurulum + taşınabilir zip, `v*` etiketiyle GitHub Actions'ta derlenir (`release-windows.yml`, `windows/installer/sebbo.iss`). Supabase secret'ları repo'ya eklendi. Kurulum bu PC'de sessiz kurulumla denendi (kullanıcı başına, `%LOCALAPPDATA%\Programs\Sebbo`, Başlat menüsü + masaüstü kısayolu, kaldırma kaydı); kurulan uygulama mevcut veriyi açtı. `v0.1.0` yayınlandı. İndirme bölümü web sayfasında (`ozel/web/`, üretici `ozel/belgeler/build_web.py`).
  - **"Yeni sürüm var" bildirimi (yalnızca Windows, `AppPlatform.supportsUpdateCheck`):** açılışta GitHub API'den son sürüm okunur (`lib/features/update/`); daha yeniyse bir kez snackbar ("İndir" sürüm sayfasını açar) ve Ayarlar > Hakkında'da "Sürüm" satırı (+ İndir). Hata/çevrimdışı = sessiz. Yeni paketler: `http`, `url_launcher`, `package_info_plus` (Android/Windows/iOS/macOS destekli). Testler 477 yeşil. Kurulu exe sürümü `0.1.0+1` ve gerçek API yanıtı doğrulandı; bildirim ilk kez v0.1.1 yayınlanınca görünecek.
  - **v0.1.1 (+2)** yayınlandı: Windows GitHub Releases + Play kapalı test AAB'si (`ozel/belgeler/play/sebbo-0.1.1+2.aab`). İlk sürüm (0.1.0+1) Play incelemesini geçti (2026-12-03).
  - **Sonraki sürümde:** `pubspec.yaml` `version` artır (Play için `+N` her yüklemede artmalı) → AAB + `vX.Y.Z` etiketi.

## Sonraki adım

**Faz 6 planı — Hesap, senkron, yayın (onaylandı 2026-12-03).** Bitti sayılır: iki cihaz arasında (telefon + PC) veri eşitleniyor. Her adım ayrı commit:
1. ~~**JSON yedek / geri yükleme:**~~ ✓ (2026-12-03) hesapsız; tüm senkron tabloları (yumuşak silinenler dahil, böylece birleştirme doğru olur) + kapak görselleri (base64) tek `.json` dosyasında. Geri yüklemede `id` ile birleştirme, `updatedAt` yeni olan kazanır; `app_settings` cihazda kalır. Birim testleri.
2. ~~**Supabase kurulumu + şema:**~~ ✓ (2026-12-03) `supabase_flutter`, `env.json` (`--dart-define-from-file`), Postgres tabloları SQL migration'da, RLS `user_id = auth.uid()`, `updated_at` indeksi.
3. ~~**Auth:**~~ ✓ (2026-12-03) e-posta kayıt/giriş/şifre sıfırlama/çıkış; Ayarlar'daki gizli "Giriş yap" açılır; çoklu sağlayıcıya açık katman; misafir → hesap açınca yerel kayıtlara `userId`.
4. ~~**Senkronizasyon motoru:**~~ ✓ (2026-12-03) `isDirty` push, son çekimden sonra değişenleri pull, son yazan kazanır, yumuşak silme taşınır; tetikleyiciler (açılış, değişiklik sonrası debounce, elle); kapaklar Storage'a; yetim kapak temizliği. Birim testleri.
5. **İki cihaz doğrulaması:** emülatör + Windows aynı hesap; ekle/düzenle/sil/çakışma; bildirimler yeniden planlanıyor.
6. **Yayın hazırlığı:** kendi SMTP + e-posta onayı + kodlu şifre sıfırlama (uygulama içi), hesap silme (Play şartı; Storage'daki kapaklar da silinmeli), gizlilik politikası, Play kapalı test (imzalama, AAB, `USE_EXACT_ALARM` beyanı), Windows MSIX (AUMID ile bildirimleri yeniden doğrula).

**Faz 6 kararları (2026-12-03):** e-posta onayı şimdilik kapalı, Adım 6'da kendi SMTP (Resend/Brevo vb.) bağlanınca açılır (kullanıcı onayı); şifre sıfırlama da Adım 6'ya taşındı (ücretsiz planda varsayılan göndericiyle e-posta şablonu değiştirilemiyor; kodlu şablon `supabase/templates/recovery.html` hazır, `config.jsonc`'de yorum satırında); paket adı `com.yerdema.dijitaldunyam` kesin; mağaza adı henüz belli değil; `USE_EXACT_ALARM` kullanılacak (takvim/hatırlatma uygulaması; Adım 6'da manifest + Play beyanı); Supabase projesini Claude oluşturdu (kullanıcı onayıyla, Frankfurt).

**Faz 5 kararları (2026-12-03, onaylı):** doğum günü penceresi 7 gün; tanıtım metinleri onaylı; "Giriş yap" Faz 6'ya kadar gizli; verisi olan kurulumda tanıtım atlanır; bildirim izni ilk hatırlatmalı kayıtta açıklamayla bir kez istenir.
- Kullanıcının deneyebilecekleri (Windows): rutin bildirim düğmeleri; tabloyu "PNG olarak kaydet"; Ayarlar > Yedekleme > "Yedeği dışa aktar" (kaydet penceresi). Geri yükleme gerçek verilerle birleşir, hiçbir şey silmez.

**Faz 4 planı — Rutinler + Tablolar (onaylandı 2026-12-02).** Bitti sayılır: bildirimden "Tamamlandı" seriyi artırıyor; ders programı okunaklı. Her adım ayrı commit:
1. ~~**Rutin verisi + seri:**~~ ✓ (2026-12-02) şema v5 (`routines`: ad, ikon, renk, sıklık her gün / haftanın günleri / her N günde bir, başlangıç günü, saatler (dakika listesi, boş olabilir), hatırlatma açık/kapalı; `routine_logs`: rutin, gün, saat (null = saatsiz), tamamlanma, erteleme). Repository, rutin günü / seri / haftalık ilerleme hesabı + birim testleri, migration testi.
2. ~~**Bildirimler + eylemler:**~~ ✓ (2026-12-02) `RoutineReminderSource` (tamamlanan saat iptal, erteleme kayıttan gelir). Android: "Tamamlandı" / "10 dk ertele" arka plan işleyicisi (DB'ye yazar + senkron). Windows: uygulama açıkken eylemler; kapalıyken bildirim uygulamayı açar (sınırlama Ayarlar'da yazılır). Emülatörde bildirimden "Tamamlandı" → seri artıyor.
3. ~~**Rutinler ekranı + form:**~~ ✓ (2026-12-03) bugünün rutinleri (saat sırası, tek dokunuşla işaretleme, seri, son 7 gün); bugün olmayanlar ayrı başlıkta; form (ad, ikon, renk, sıklık, saatler, hatırlatma); Geri al'lı silme; hızlı ekle "Rutin", Ctrl+N, geniş düzen.
4. ~~**Tablolar verisi + düzenleyici:**~~ ✓ (2026-12-03) şema v6 (`grids`, `grid_cells`); şablonlar Ders (Pzt–Cum × 8), Spor (7 gün), Boş (3×3); hücre metni + rengi; satır/sütun ekle-sil-yeniden adlandır; yatay kaydırma + zoom, başlıklar sabit; Kütüphane kartı + hızlı ekle "Tablo".
5. ~~**Görsel paylaşma + doğrulama:**~~ ✓ (2026-12-03) PNG (Android paylaş, Windows "PNG olarak kaydet"; paket desteği o adımda kontrol edilir); analyze + test; emülatör + Windows; 5×8 ders programının telefonda okunaklılığı.

**Faz 4 kararları (2026-12-02):** seri = o günün tüm saatleri tamamlandıysa gün sayılır, rutin olmayan günler seriyi bozmaz, bugün henüz bitmediyse bozulmaz; ders hatırlatıcısı MVP'de yok; Windows'ta eylemler yalnızca uygulama açıkken, kapalıyken bildirim uygulamayı açar; saatsiz rutin serbest (bildirimsiz, günde bir).

- Faz 3 sonrası küçük işler (istenirse):
  - Windows'ta etkinlik hatırlatmasıyla gerçek toast denemesi (ayrı bir test DB'si ile, ör. DB yolunu geçersiz kılan bir geliştirici ayarı).
  - Kalıcı silmede yetim kapak dosyalarının temizliği (Faz 6).

**Faz 3 kararları (2026-12-02):** saatlik gün/hafta zaman çizelgesi yok (ay + ajanda); tekrarlayan etkinlikte tekil işlem yalnızca silme (EXDATE), düzenleme tüm seriye uygulanır.

**Faz dışı açık maddeler:**
- Mümkünse gerçek Android telefonda test bildirimi (üretici pil optimizasyonları).

## Bekleyen kararlar

- [x] ~~Uygulama simgesi~~ → **6 "Parçalar"** (2026-12-03, şimdilik).
- [x] ~~Gizlilik politikası adı/e-postası~~ → Yusuf Erdem Aykaç, kişisel Gmail; GitHub Pages'te yayında (2026-12-03).
- [ ] Microsoft Store kimlik değerleri (`msix_config`).
- [x] ~~Başka hesapla giriş~~ → **Kullanıcıya sorulur** (2026-12-03).
- [x] ~~Mağaza adı~~ → **Şebbo** ("Şebbo: Hayatınızı Planlayın") (2026-12-03).
- [x] ~~Telefon takvimi~~ → **Kullanıcıya sorulur**, yalnızca okuma (2026-12-03).
- [x] ~~Flutter 3.50~~ → **Geçildi** (2026-12-03).
- [x] Tasarım soruları şimdilik Claude'da; kullanıcı denedikçe istek iletecek (2026-12-03).
- [ ] Geniş pencerede Notlar için de iki panel? Şimdilik hayır, Claude'un kararı (2026-12-03); kullanıcı isterse eklenir.
- [ ] Doğum günlerini rehberden içe aktarma (yalnızca Android) olacak mı?
- [x] ~~`USE_EXACT_ALARM`?~~ → **Kullanılacak** (2026-12-03); Faz 6 / Adım 6'da manifest + Play beyanı.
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

- 2026-12-03 — Faz 6 / Adım 3: Auth ✓ — Supabase e-posta auth (onay kapalı), `AuthRepository`, giriş ekranı, Ayarlar > Hesap, misafir verisini sahiplenme (`claimLocalData`), emülatörde gerçek sunucuyla denendi; 422 test.
- 2026-12-03 — Faz 6 / Adım 2: Supabase projesi `dijital-dunyam` (Frankfurt), şema migration (12 tablo, RLS, `server_updated_at`, eski kopya yeniyi ezmez, `covers` deposu), `supabase_flutter` + `core/cloud`, INTERNET izni; canlı RLS doğrulaması; 409 test.
- 2026-12-03 — Faz 6 / Adım 1: JSON yedek / geri yükleme (Ayarlar > Yedekleme; id ile birleştirme, yeni `updated_at` kazanır, kapaklar dahil; `FileExporter`/`FileImporter`); emülatörde dışa aktar → `pm clear` → geri yükle doğrulandı; 406 test.
- 2026-12-03 — Faz 5 / Adım 5: "2 dakika" doğrulaması (8 dokunuşluk widget testi, emülatörde temiz kurulumdan ~16 sn); Faz 5 tamamlandı; 386 test (51d02e3).
- 2026-12-03 — Faz 5 / Adım 4: boş durum metinleri tek cümle, `TabPlaceholderPage` silindi, Lüks tema seçili renk kontrastı ≥ 7:1 (`AppTheme.readable`); 385 test (a83df48).
- 2026-12-03 — Faz 5 / Adım 3: ilk açılış tanıtımı (3 sayfa, veri varsa atlanır), ilk hatırlatmalı kayıtta bir kez bildirim izni; 384 test (e136ec1). Windows DB'de `flag.onboardingDone` satırı duruyor (kullanıcıya bırakıldı).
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
