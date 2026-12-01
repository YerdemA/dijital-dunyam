# DURUM — Dijital Dünyam

> Bu dosya her görevin başında okunur ve sonunda güncellenir. Kurallar için `CLAUDE.md` dosyasındaki "DURUM.md kuralları" bölümüne bak.

**Aktif faz:** Faz 0 — Temel
**Son güncelleme:** 2026-12-01

## Son yapılan

- 2026-12-01 — Proje planı hazırlandı (`docs/PLAN.md`). `CLAUDE.md` ve `DURUM.md` oluşturuldu. MVP platformları Android + Windows olarak belirlendi; iOS/macOS ileride eklenecek. Henüz kod yazılmadı.

## Şu an yapılan

- Faz 0 — Temel kurulum (onaylı plan uygulanıyor): flutter create, git, paketler, tema tokenları, l10n, adaptif iskelet, pencere ayarı, CI.

## Sonraki adım

**Faz 0 — Temel kurulum:**

1. Ortamı doğrula: `flutter doctor` (Android toolchain + Visual Studio C++ iş yükü), Windows Geliştirici Modu.
2. Flutter projesini oluştur: proje adı `dijital_dunyam`, org `com.yerdema`, platformlar `android,windows`. Git'i başlat ve `.gitignore` dosyasını ayarla.
3. Paketleri ekle ve lint kurallarını ayarla. `core/` + `features/` klasör iskeletini oluştur.
4. Tema tokenlarını (açık/koyu, modül renkleri; geçici palet) ve gen-l10n'i (`app_tr.arb`) kur.
5. go_router ile 4 sekmeli adaptif iskeleti oluştur (Bugün, Takvim, Rutinler, Kütüphane): dar ekranda NavigationBar, geniş ekranda NavigationRail. Ortada "+" hızlı ekleme butonu (şimdilik boş sheet).
6. Windows için minimum pencere boyutu ve başlığı ayarla (window_manager).
7. GitHub Actions ekle: `flutter analyze` + `flutter test`.

**Faz 0 bitti sayılır:** Boş sekmeler Windows'ta ve Android'de açık/koyu temada çalışıyor, pencere daraltılınca bar ↔ rail geçişi yapılıyor, analiz temiz ve CI yeşil.

## Bekleyen kararlar

- [ ] Görsel yön: minimal, sıcak/pastel veya koyu/lüks? (Faz 0'da geçici palet kullanılır; Faz 2'den önce karar verilmeli)
- [ ] Mağaza adı ve paket adı: varsayılan `Dijital Dünyam` / `com.yerdema.dijitaldunyam`
- [ ] Notlarda zengin metin/Markdown ilk sürümde olacak mı? (Faz 2'den önce)
- [ ] Liste kapakları API'den otomatik mi çekilecek, yoksa kullanıcı kendi görselini mi seçecek? (Faz 2'den önce)
- [ ] Ders programından otomatik ders hatırlatıcısı MVP'de olacak mı? (Faz 4'ten önce)
- [ ] Doğum günlerini rehberden içe aktarma (yalnızca Android) olacak mı?
- [ ] Telefon takvimindeki etkinlikler gösterilecek mi?
- [ ] Üretilen dosyalar (`*.g.dart`) commit'lenecek mi? (Faz 0'da karar verilecek)

## Bilinen sorunlar / riskler

- Windows'ta zamanlanmış bildirim desteği ve arka planda yeniden planlama, Faz 1'de doğrulanmalı.

## Geçmiş

- 2026-12-01 — Planlama tamamlandı; başlangıç dosyaları oluşturuldu.
