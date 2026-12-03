<p align="center">
  <img src="docs/images/tanitim.png" alt="Şebbo: Hayatınızı Planlayın" width="720">
</p>

# Şebbo — Hayatınızı Planlayın

Notlarını, planlarını, rutinlerini ve koleksiyonlarını tek bir yerde toplayan,
**reklamsız ve sosyal özelliği olmayan** kişisel bir organizasyon uygulaması.
Önce cihazında çalışır, internet gerektirmez; istersen ücretsiz bir hesapla
verilerin telefonun ve bilgisayarın arasında eşitlenir.

- **Android:** Google Play'de kapalı test aşamasında
- **Windows:** [Son sürümü indir](https://github.com/YerdemA/dijital-dunyam/releases/latest)
  (kurulum ya da taşınabilir zip; ayrıntılar [proje sayfasında](https://yerdema.github.io/dijital-dunyam/))

<p align="center">
  <img src="docs/images/ekran-bugun.png" alt="Bugün ekranı" width="200">
  <img src="docs/images/ekran-rutinler.png" alt="Rutinler" width="200">
  <img src="docs/images/ekran-notlar.png" alt="Notlar" width="200">
  <img src="docs/images/ekran-luks.png" alt="Lüks tema" width="200">
</p>

## Amaç

Günlük hayatı düzenlemek için çoğu zaman beş ayrı uygulama gerekir: not
defteri, takvim, alışkanlık takibi, okuma/izleme listesi, ders programı...
Şebbo bunları tek, sakin ve hızlı bir uygulamada birleştirir:

- Ne yapacağını **ilk bakışta** anlarsın; her işlem en fazla iki dokunuşla başlar.
- Verilerin **önce senin cihazındadır**; hesap tamamen isteğe bağlıdır.
- Telefonda ve bilgisayarda aynı his: dar ekranda alt menü, geniş ekranda yan
  menü ve iki panelli düzen.

## Özellikler

| Modül | Neler yapabilirsin |
| --- | --- |
| **Bugün** | Günün rutinleri, bugünkü etkinlikler, yaklaşan doğum günleri ve sabitlenmiş notlar tek ekranda |
| **Notlar** | Başlık ve içerik, etiketler, sabitleme, renkler, yapılacaklar listesi (checklist) notları, arama |
| **Listeler** | Kitap, film, dizi, oyun ya da özel listeler; durum, puan, not ve kapak görseli |
| **Takvim** | Tek seferlik ve tekrarlayan etkinlikler, tüm gün etkinlikleri, birden fazla hatırlatıcı, renkler; Android'de telefon takvimini de gösterebilir |
| **Doğum günleri** | Yaklaşan doğum günleri, girilecek yaş, takvimde gösterim ve hatırlatma |
| **Rutinler** | Her gün, belirli günler ya da N günde bir; günde birden fazla saat, seri (streak), haftalık özet, bildirimden "Tamamlandı / 10 dk ertele" |
| **Tablolar** | Ders ve spor programı şablonları ya da boş tablo; hücre rengi, satır/sütun düzenleme, PNG olarak paylaşma |

Ayrıca:

- **Hatırlatıcılar:** bildirimler cihazda planlanır, sunucu gerektirmez.
- **Hesap ve eşitleme:** e-posta ile ücretsiz hesap; değişiklikler cihazlar arasında eşitlenir. Hesap ve tüm veriler uygulama içinden silinebilir.
- **Yedekleme:** tüm verileri tek bir dosyaya dışa aktarma ve geri yükleme.
- **Genel arama:** bütün modüllerde tek yerden arama.
- **Görünüm:** üç stil (Sakin, Sıcak, Lüks) × açık/koyu tema.
- **Masaüstü:** klavye kısayolları (Ctrl+N, Ctrl+F, Esc), fare ile gezinme ve yeni sürüm bildirimi.

## Kullanılan teknolojiler

| Katman | Araç |
| --- | --- |
| Arayüz | [Flutter](https://flutter.dev) 3.50, Material 3 ve özel tasarım tokenları |
| Durum yönetimi | Riverpod + riverpod_generator |
| Gezinme | go_router (sekmeli `StatefulShellRoute`) |
| Yerel veritabanı | Drift (SQLite), sürümlenmiş şema ve migration testleri |
| Modeller | freezed + json_serializable |
| Bildirimler | flutter_local_notifications, timezone, workmanager (Android) |
| Bulut | Supabase: kimlik doğrulama, Postgres + satır düzeyi güvenlik (RLS), depolama |
| Telefon takvimi | device_calendar_plus (yalnızca okuma) |
| Yerelleştirme | gen-l10n (ARB); arayüz Türkçe |
| Windows | window_manager, Inno Setup kurulumu |
| Kalite | very_good_analysis, birim ve widget testleri, GitHub Actions |

**Mimari:** Ekran → Provider → Repository → Drift. Asıl veri her zaman cihazdaki
veritabanındadır (offline-first); Supabase yalnızca hesap ve eşitleme içindir.
Eşitlenen her kayıt cihazda üretilen bir UUID taşır, silmeler yumuşak silmedir
ve çakışmalarda son değişiklik kazanır.

## Geliştirme

Flutter 3.50 (stable) gerekir. Üretilen dosyalar (`*.g.dart`, `*.freezed.dart`,
yerelleştirme) depoda tutulmaz; klonladıktan sonra üret:

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows        # ya da bir Android cihaz
```

Uygulama `env.json` olmadan bulutsuz (hesapsız) çalışır. Bulut özellikleri için
[`env.example.json`](env.example.json) dosyasını `env.json` olarak kopyalayıp
kendi Supabase projenin bilgilerini gir ve `--dart-define-from-file=env.json`
ile çalıştır. Supabase şeması: [`supabase/`](supabase/README.md).

```bash
flutter analyze --fatal-infos
flutter test
```

Windows sürümleri, `vX.Y.Z` etiketi gönderildiğinde GitHub Actions tarafından
derlenip [Releases](https://github.com/YerdemA/dijital-dunyam/releases)
sayfasında yayınlanır.

## Gizlilik

Şebbo reklam ve analiz aracı içermez; verilerin satılmaz ya da paylaşılmaz.
Ayrıntılar: [Gizlilik politikası](https://yerdema.github.io/dijital-dunyam/gizlilik/) ·
[Hesap silme](https://yerdema.github.io/dijital-dunyam/hesap-silme/)

## İletişim

Yusuf Erdem Aykaç — öneri ve hata bildirimleri için
[GitHub Issues](https://github.com/YerdemA/dijital-dunyam/issues).
