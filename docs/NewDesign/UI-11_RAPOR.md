# UI-11 — Bütünleşik test, erişilebilirlik ve performans raporu

| Alan | Değer |
|---|---|
| Kapsam | UI/UX v2.0 §28 (UX-01…UX-21) ve §28.1 kabul kapısı; UI-01…UI-10 sonrası |
| Yeni otomatik test | `tests/test_ui_matrix.gd` (63 kontrol): 11 ekran × 5 çözünürlük, kontrast, odak, uçtan uca akış |
| Performans ölçümü | `tests/bench_ui.gd` (elle, gerçek çizimle; test takımına girmez) ve HUD için `tests/bench_hud.gd` (UI-07) |
| Bütün test takımı | 1613 kontrol; yalnız bilinen 7 `test_save` hatası (yerel `starting_credits` 50.000 ayarı) |
| Geri dönüş | Bu rapor yazıldığında: Ayarlar › Görüntü › Arayüz stili › Klasik. UI-12'den sonra eski arayüz yoktur; geri dönüş yalnız Git ile (UI-11 commit'i) |

## Bu pakette yapılan düzeltmeler

| Bulgu | Düzeltme |
|---|---|
| 8 yeni ekran açıldığında klavye odağı hiçbir denetimde değildi; klavyeyle gezinmek için önce fareyle tıklamak gerekiyordu | Her ekran açılışta odağı bir denetime verir: Komuta Merkezi › Genel Bakış, Hangar › seçili uçak kartı (yoksa filtre), Görev Merkezi › seçili görev kartı, Görev Hazırlığı › görev seçimi, Görev Kayıtları › açık sekme, Tedarik › seçili uçak tipi, Bakım › sekme |
| Görev Hazırlığı'ndan çıkış her seferinde 1,7–2,4 sn donuyordu. Ekran, arka planda süren görev harita çizimlerinin bitmesini bekliyor, sonra sonuçları atıyordu; bu yüzden aynı iş her açılışta yeniden yapılıyordu | Çizimler artık onları başlatan ekrandan bağımsız sürüyor (`MissionMaps._tasks` statik); çıkış beklemiyor, sonuçlar önbelleğe giriyor. Görev Hazırlığı açılışı 1,7 sn'den 0,2 sn'ye, ondan sonra açılan ekranınki 1,0 sn'den 0,08 sn'ye indi |

## Test matrisi (§28)

| ID | Senaryo | Sonuç | Nasıl doğrulandı |
|---|---|---|---|
| UX-01 | Geçerli kayıtla açılış | Sağlandı | `test_main_menu_v2`: sağ alt özet kayıttaki gün, kredi ve filoyla aynı. `test_ui_matrix` uçtan uca: Devam → Komuta Merkezi |
| UX-02 | Kayıt yok / bozuk kayıt | Sağlandı | `test_main_menu_v2`, `test_save`: kayıt yoksa "yeni" durumu; bozuk kayıtta uyarı ve bildirim, dosya yedeklenir, değer uydurulmaz. Bozuk ayar dosyasında klasik arayüz |
| UX-03 | Yeni oyun ve iptal | Sağlandı | `test_main_menu_v2`: yeni kariyer onay ister, odak Vazgeç'te; iptal kaydı değiştirmez |
| UX-04 | Komuta merkezi / üs günü | Sağlandı | `test_command_center`: göstergeler kayıtla eşleşir; çift basışta gün bir kez ilerler ve kaydedilir |
| UX-05 | Filo seçimi ve bakım durumu | Sağlandı | `test_hangar_v2`: kart → doğru uçak kimliği; bakımdaki uçakta Göreve Hazırla gerekçeyle kapalı; 12 kartta klavye gezintisi |
| UX-06 | Eksik model / düşük kalite | Sağlandı | `test_hangar_v2`, `test_main_menu_v2`, `test_briefing`: Düşük kalitede 3D kurulmaz, seçim ve eylemler çalışır. Görsel gelmeden kartlar ikonla açılır. Ölçüm aşağıda |
| UX-07 | Tedarik kapasitesi ve kredi | Sağlandı | `test_logistics`: dolu hangar ve yetersiz kredi gerekçeyle kapalı (eski kural); hızlı çift tıklama tek sipariş |
| UX-08 | Bakım ve teslimat sonrası gün | Sağlandı | `test_logistics`, `test_command_center`: Sonraki Gün sonrası onarım, teslimat, sayılar ve listeler güncel |
| UX-09 | Görev seçimi, geri, tekrar giriş | Sağlandı | `test_mission_center`, `test_briefing`: seçim korunur; Geri gelinen ekrana döner; görev kendiliğinden başlamaz |
| UX-10 | Briefing doğrulaması | Sağlandı | `test_briefing`: sıfır mühimmat, tam kapasite, aşım, kredi, keşif görevinde mühimmatsız kalkış eski kurallarla aynı |
| UX-11 | Hava/gün saati/zorluk | Sağlandı | `test_briefing`: seçimler göreve geçer; hava savunması olmayan görevde "zorluk etkisiz" açıklaması |
| UX-12 | Görev başlat / iptal / sonuç | Sağlandı | `test_ui_matrix` uçtan uca: tek görev sahnesi, bırakınca Görev Sonucu, Üsse Dön; geçmişe tek satır. `test_records`: sonuç ekranını yeniden açmak kaydı değiştirmez |
| UX-13 | Görev geçmişi | Sağlandı | `test_records`: filtreler, boş durum, 40 satırda sayfalama, en iyi puan tutarlılığı |
| UX-14 | Ayarlar ve yeniden başlatma | Sağlandı | `test_settings`: her seçim hemen saklanır ve yeniden açılınca okunur; eski ayarlar korunur |
| UX-15 | ESC, klavye ve fare | Sağlandı | `test_ui_matrix`: 11 ekranda açılış odağı. Ekran testleri: Esc önce açık katmanı kapatır, sonra bir üst ekrana döner; onay pencerelerinde odak Vazgeç'te; görevde H yardımı ve Esc menüsü (`test_modern_hud`) |
| UX-16 | 720p, 1080p, 1440p, ultrawide, 4K | Sağlandı | `test_ui_matrix`: 11 ekran (Ayarlar'ın 5 sekmesi dahil) × 5 çözünürlük, dolu örnek kayıtla. Görünür alan dışına taşan denetim yok; birincil eylem görünür ve en az 28 piksel yüksek. HUD için `test_modern_hud` (UI-07) |
| UX-17 | Ölçek %75/100/150 | Kısmen | Görev HUD'unda %75–150 ölçek var ve test edildi (UI-07). Ekranlarda ayrı arayüz ölçeği yok: ekranlar pencere boyuyla ölçeklenir. En küçük yazı 720p'de 10 piksel (sınır 9). Ekranlar için ölçek ayarı ayrı karar gerektirir (açık konu 1) |
| UX-18 | Renk/kontrast ve hareket | Sağlandı | `test_ui_matrix`: tema renk çiftleri WCAG AA'yı geçer (en düşükleri: tehlike rengi yüzey 2 üstünde 4,5:1, birincil düğme yazısı 5,1:1, soluk yazı yüzey 2 üstünde 6,6:1). Durum etiketleri renk, ikon ve yazıyla gösterilir. Azaltılmış hareket: `test_settings` |
| UX-19 | HUD standart ve diğer modlar | Sağlandı | UI-07 raporu (`UI-07_HUD-07_RAPOR.md`): standart HUD alanı mini harita hariç %9,9 (kullanıcı kararı: mini harita açık kalır) |
| UX-20 | Önce/sonra performans | Sağlandı | HUD: UI-07 raporu (artış görülmedi). Ekranlar: aşağıdaki ölçüm |
| UX-21 | Kayıt uyumluluğu | Sağlandı | `test_save`: eski kayıt yüklenir ve `.old` olarak saklanır. `test_ui_matrix`: ekran gezintisi kayıt dosyasını bayt bayt değiştirmez. Kayıt biçimi ve oyun değerleri v2.0 boyunca değişmedi |

## Performans (§26.4, §28.1)

1920×1080 pencere (görünen alan 1920×1061), dikey eşitleme kapalı, 300 kare, azaltılmış hareket. Örnek kayıt: 11 uçak, bakım, teslimat, 40 görevlik geçmiş. Bilgisayar: geliştirme makinesi. Kare süreleri düzeltmeden önceki çalıştırmadan alındı; düzeltme sonrası çalıştırma aynı anda çalışan test takımı yüzünden %10–20 daha gürültülüydü. Açılış süreleri düzeltme sonrası ölçümdür (milisaniye).

| Ekran | Yüksek: medyan / p95 / en kötü | Düşük: medyan / p95 / en kötü | Açılış (yüksek / düşük) |
|---|---|---|---|
| Ana menü (3D hangar) | 10,2 / 13,2 / 13,8 | 1,2 / 2,3 / 3,0 | 1882 / 555 |
| Komuta Merkezi | 1,2 / 2,4 / 3,2 | 1,2 / 2,2 / 2,8 | 170 / 139 |
| Hangar (3D önizleme) | 4,5 / 6,4 / 7,4 | 1,3 / 2,4 / 2,8 | 248 / 241 |
| Görev Merkezi | 1,3 / 2,4 / 3,1 | 1,3 / 2,4 / 3,2 | 123 / 120 |
| Görev Hazırlığı (3D önizleme) | 3,7 / 5,3 / 6,4 | 1,9 / 3,5 / 4,1 | 198 / 100 |
| Görev Sonucu | 1,2 / 2,5 / 3,1 | 1,1 / 2,3 / 2,9 | 66 / 77 |
| Görev Kayıtları | 1,2 / 2,5 / 3,5 | 1,1 / 2,2 / 2,9 | 75 / 100 |
| Tedarik | 1,4 / 2,7 / 3,3 | 1,2 / 2,2 / 2,7 | 152 / 158 |
| Bakım | 1,2 / 2,6 / 3,0 | 1,1 / 2,3 / 3,0 | 24 / 23 |

- Bütün ekranlar 60 FPS bütçesinin (16,7 ms) altında. En ağırı yüksek kalitede ana menü: 3D hangar sahnesi, medyan 10,2 ms.
- Düşük kalitede 3D kurulmaz; bütün ekranların medyanı 2 ms'nin altında (UX-06 fallback).
- Ana menünün ilk açılışı (1,9 sn yüksek, 0,6 sn düşük) oyunun ilk sahnesi olduğu için model ve gölgelendirici yüklemesini de içerir.

## Ekran görüntüleri

720p ve 1080p'de 11 ekranın görüntüsü alındı ve gözden geçirildi: Ana menü, Komuta Merkezi, Ayarlar, Hangar, Görev Merkezi, Görev Hazırlığı, Görev Sonucu, Geçmiş, İstatistik, Tedarik, Bakım. Dolu örnek kayıt kullanıldı (gerçek kayıt değil). Kesilme veya üst üste binme görülmedi. 720p'de açılış odağı halkası görünür. Görüntüler depoya eklenmedi; aynı adımlarla yeniden alınabilir. Önceki paketlerin görüntüleri kendi raporlarında anlatıldı.

## Kabul kapısı (§28.1)

- [x] Yeni ekranın eski işlev eşleme listesi tamamlandı (UI-00 raporu; her paket raporunda güncellendi).
- [x] Ana akış: ana menü → üs → görev seçimi → hazırlık → uçuş → sonuç → üs çalışıyor (`test_ui_matrix` uçtan uca; uçuş kısmı görevi bırakarak).
- [x] Eski kayıttaki durum yeni ekranlarda doğru görüntüleniyor; ekran gezintisi tek başına ekonomiyi, günü veya hasarı değiştirmiyor.
- [x] 720p ve 1080p ekran görüntüleri, klavye ve fare testleri ve hata durumları raporlandı.
- [x] 3D önizleme performansı ölçüldü; düşük kalite fallback doğrulandı.
- [x] Kalan açık sorunlar, uygulanmayan isteğe bağlı özellikler ve geri dönüş yolu belgelendi (aşağıda).
- [x] Kullanıcı kabulünden sonra eski arayüzün kaldırılması için ayrı karar verildi: kullanıcı yeni arayüzü kabul etti, eski arayüz UI-12'de ayrı değişiklikle kaldırıldı (8 Aralık 2026).

## Açık konular ve uygulanmayanlar

1. **Ekran arayüz ölçeği yok (UX-17 kısmen).** Yalnız görev HUD'unun ölçeği var. Ekranlar pencereyle ölçeklenir ve 720p'de bile okunur kalır. Ayrı bir ölçek ayarı yeni bir seçenek olur; istenirse ayrı iş paketi.
2. **Fareyle üstüne gelince animasyon yok.** Renk değişimi var; büyüme veya kayma animasyonu yok.
3. **Tuş atama yok.** Kontroller sekmesi yalnız okunur.
4. **Görev içi Esc menüsünde hareket ayarı yok.** Azaltılmış hareket ayarı ana menüden ve Komuta Merkezi'nden yapılır.
5. **Geçmiş satırının ayrıntısı yok.** Kayıt, satır başına yalnız gün, görev, uçak, sonuç ve puan tutar; yeni telemetri eklenmedi.
6. **Ekran dışındaki hedef etiketleri kenara sabitlenmez.** Bu, görev HUD'unun (UI-07) bir sınırı.
7. **Mini harita HUD renk temasını izlemez.** Bu da görev HUD'unun (UI-07) bir sınırı.
8. **Ses sekmesinin ikonu genel bir ikon.** Kit'te hoparlör ikonu yok.
9. **İngilizce dil paketi yapılmadı.** Ekran metinleri hâlâ `data/locales/tr.json`'dan okunuyor. Ayrı iş paketi.
10. **Ana menünün ilk açılışı yüksek kalitede 1,9 sn sürüyor.** Bu sürede 3D hangar yükleniyor (oyunun ilk sahnesi).

## Geri dönüş

- **Kullanıcı:** Ayarlar › Görüntü › Arayüz stili › Klasik. Eski menü, üs, hazırlık, HUD ve sonuç ekranları aynen çalışır.
- **Kod:** Her paket ayrı commit (`2.0 UI-0x: …`); bir paket geri alınabilir.
- **Eski arayüzün kaldırılması:** Kullanıcı kabulünden sonra ayrı bir değişiklik olarak yapılır; bu pakette yapılmadı.
