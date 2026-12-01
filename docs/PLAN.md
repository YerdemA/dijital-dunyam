# Dijital Dünyam — Proje Planı

> Kaynak: claude.ai'deki "Dijital Dünyam — Proje Planı" dokümanı (2026-10-29). MVP platformları 2026-12-01'de Android + Windows olarak güncellendi.

## 1. Vizyon ve kararlar

Kişinin notlarını, planlarını, rutinlerini ve koleksiyonlarını tek bir yerde topladığı, sosyal etkileşimi olmayan kişisel bir uygulama. Başarı ölçütleri: kullanıcı ne yapacağını 3 saniyede anlar, her işlem en fazla iki dokunuşla başlar ve uygulama premium hissettirir.

| Karar | Seçim |
| --- | --- |
| Platform | **MVP: Android + Windows.** Sonra: iOS + macOS (web opsiyonel). Hepsi tek Flutter kod tabanından. |
| Veri | Offline-first (Drift/SQLite); hesap varsa Supabase ile senkronizasyon |
| Hesap | İsteğe bağlı (misafir olarak başlanabilir) |
| Gelir | Şimdilik ücretsiz; ödeme altyapısı sonradan eklenebilir |
| MVP kapsamı | Notlar, Listeler, Takvim, Doğum günleri, Rutinler, Tablolar |
| Dil | Türkçe; çeviri altyapısı hazır |

## 2. Mimari

Ekran → Riverpod provider → Repository → Drift (asıl veri). Bildirim servisi ve senkronizasyon servisi yerel veriyi okur. Supabase yalnızca yedekleme ve senkronizasyon içindir.

Senkronizasyon (Faz 6): Değişen kayıtlar (`isDirty`) buluta gönderilir, son çekimden sonra güncellenenler indirilir. Çakışmada son yazan kazanır (`updatedAt`). Misafir kullanıcı hesap açınca yerel kayıtlara `userId` atanır ve hepsi yüklenir. Supabase tarafında RLS kuralı: `user_id = auth.uid()`.

### Tablolar

| Modül | Tablolar |
| --- | --- |
| Notlar | `notes`, `tags`, `note_tags` |
| Listeler | `collections` (tür/şablon: kitap, film, dizi, oyun, özel), `collection_items` (başlık, kapak, durum, puan, not) |
| Takvim | `events` (başlangıç, bitiş, tüm gün, RRULE, renk), `reminders` (kaynak türü + id, ne kadar önce) |
| Doğum günleri | `people` (ad, ay, gün, yıl opsiyonel, hatırlatma ayarı) |
| Rutinler | `routines` (sıklık, günler, saatler, renk/ikon), `routine_logs` (tarih, tamamlandı) |
| Tablolar | `grids` (şablon, satır/sütun başlıkları), `grid_cells` (satır, sütun, metin, renk) |

Her tabloda ortak alanlar bulunur: `id` (UUID), `createdAt`, `updatedAt`, `deletedAt`, `userId`, `isDirty`.

## 3. Bildirim stratejisi

- Bildirimler cihazda planlanır ve sunucu gerektirmez. Tek giriş noktası `NotificationScheduler` arayüzüdür; platforma göre uygulaması değişir.
- **Kayan pencere:** Yalnızca önümüzdeki N gün planlanır ve en yakın tarihliler önceliklidir. Yeniden planlama şu durumlarda yapılır: (a) her veri değişikliğinde, (b) uygulama açılışında, (c) Android'de günde bir kez workmanager ile, (d) Android'de cihaz yeniden başlatıldığında.
- Bildirim kimliği kaynak id + tarihten türetilir; böylece güncelleme veya silmede doğru bildirim iptal edilir.
- İzin, kullanıcı ilk hatırlatıcısını eklerken ve nedeni açıklanarak istenir.
- Rutin bildiriminde "Tamamlandı" ve "10 dk ertele" eylemleri bulunur (platform desteğine göre).
- Doğum günü bildirimi varsayılan olarak o gün sabah gönderilir; isteğe bağlı olarak 1 gün veya 1 hafta önce. Doğum yılı biliniyorsa yaş bildirimde gösterilir.
- **Windows:** Zamanlanmış toast desteği Faz 1'de doğrulanacak. Arka plan görevi yoktur, bu yüzden açılışta yeniden planlanır.
- **iOS (gelecek):** En fazla yaklaşık 64 bekleyen bildirim olabilir. Pencere boyutu bu sınıra göre hesaplanır.

## 4. Uygulama yapısı

Gezinme sekmeleri:

1. **Bugün:** Günün rutinleri, bugünkü etkinlikler, yaklaşan doğum günleri ve sabitlenmiş notlar. Uygulama bu ekranla açılır.
2. **Takvim:** Ay, hafta ve gün görünümleri. Etkinlikler ve doğum günleri farklı renklerde gösterilir.
3. **Rutinler:** Bugün yapılacaklar, seri (streak) ve haftalık ilerleme.
4. **Kütüphane:** Notlar, Listeler, Tablolar ve Kişiler kartları.

Merkezdeki **+** butonu hızlı ekleme sayfasını açar (Not, Etkinlik, Rutin, Liste öğesi, Doğum günü, Tablo). Profil simgesi Ayarlar ve hesap ekranına götürür. Uygulamada global arama bulunur.

**Adaptif düzen:** <600 px'te alt NavigationBar ve FAB; ≥600 px'te NavigationRail; ≥1200 px'te genişletilmiş rail ve liste-detay iki panel (Windows'ta varsayılan görünüm).

| Modül | MVP | Sonraki sürümler |
| --- | --- | --- |
| Notlar | Başlık/içerik, etiket, sabitleme, renk, arama, checklist notu | Zengin metin, fotoğraf, klasör |
| Listeler | Şablonlar (Kitap, Film, Dizi, Oyun, Özel); durum, puan, not; kapaklı ızgara | API'den otomatik kapak, istatistik |
| Takvim | Tekil ve tekrarlayan etkinlik, tüm gün, birden fazla hatırlatma, renk kategorisi | Cihaz takvimi senkronizasyonu, iCal |
| Doğum günleri | Ad, tarih, yıl (opsiyonel), hatırlatma, yaklaşanlar listesi, takvimde gösterim | Rehberden içe aktarma, hediye notları |
| Rutinler | Günlük, haftanın belirli günleri veya her N günde bir; günde birden fazla saat; seri; bildirim eylemleri | Isı haritası, ana ekran widget'ı |
| Tablolar | Şablonlar (Ders, Spor, Boş); hücre metni ve rengi; yatay görünüm/zoom; görsel olarak paylaşma | Ders hatırlatıcısı |

## 5. Tasarım ilkeleri

- Tasarım tokenları (renk, 4/8 tabanlı boşluk, radius, gölge) tek yerde tanımlanır. Tek font ailesi uygulamaya gömülür (ör. Inter/Manrope). Açık ve koyu tema desteklenir. Her modülün bir vurgu rengi vardır.
- Boş durumlar hem açıklayıcı hem yönlendiricidir. Hero geçişleri, tamamlama animasyonu ve hafif titreşim (mobilde) kullanılır. Animasyonlar 150–300 ms aralığındadır.
- Yükleme çarkı neredeyse hiç görünmez (yerel DB). Silme işlemi "Geri al" snackbar'ı ile yapılır.
- İlk açılışta 3 ekranlık tanıtım ve ardından "Misafir olarak devam et" / "Giriş yap" seçenekleri sunulur.
- Masaüstünde hover durumları, klavye kısayolları ve iki panelli düzen bulunur.
- Erişilebilirlik: dokunma alanı ≥48 dp, sistem yazı boyutu desteği ve yeterli kontrast.

## 6. Yol haritası

| Faz | İçerik | Bitti sayılır |
| --- | --- | --- |
| 0 — Temel | Proje, lint, CI, klasör yapısı, tema tokenları, l10n, 4 sekmeli adaptif iskelet, Windows pencere ayarları | Boş sekmeler Android + Windows'ta, açık/koyu temada çalışıyor; CI yeşil |
| 1 — Çekirdek | Drift + ortak alanlar, repository deseni, NotificationScheduler (Android + Windows), izin akışı, "+" sheet | Test bildirimi doğru saatte geliyor (Android'de yeniden başlatma sonrası da); Windows davranışı belgelenmiş |
| 2 — Notlar + Listeler | İki modül; tasarım dili burada oturur | CRUD, geri al, arama, ızgara görünümü |
| 3 — Takvim + Doğum günleri | RRULE, hatırlatmalar | Tekrarlayan etkinlik ve doğum günü bildirimi doğru günde geliyor |
| 4 — Rutinler + Tablolar | Seri, bildirim eylemleri, tablo düzenleyici | Bildirimden "Tamamlandı" seriyi artırıyor; ders programı okunaklı |
| 5 — Bugün, arama, ilk açılış | Bugün paneli, global arama, tanıtım, boş durumlar | Yeni kullanıcı 2 dakikada bir rutin ve bir etkinlik ekleyebiliyor |
| 6 — Hesap, senkron, yayın | Supabase Auth (e-posta; Google sonra), RLS, senkronizasyon, JSON yedek, gizlilik politikası, Play kapalı test, Windows MSIX | İki cihaz arasında (ör. telefon + PC) veri eşitleniyor |

**Gelecek (MVP sonrası):** iOS + macOS sürümleri (Sign in with Apple, bildirim limitleri, entitlement'lar), web (opsiyonel), ana ekran widget'ları, premium özellikler.
