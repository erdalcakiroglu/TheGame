# UI-07 / HUD-07 — Yeni görev HUD'u test ve kabul raporu

| Alan | Değer |
|---|---|
| Kapsam | UI/UX v2.0 §11 kabul kriterleri; HUD-02…HUD-06 sonrası |
| Otomatik test | `tests/test_modern_hud.gd` (61 kontrol) ve bütün test takımı |
| Performans ölçümü | `tests/bench_hud.gd` (elle, gerçek çizimle çalıştırılır; test takımına girmez) |
| Geri dönüş | Klasik arayüz eski HUD'u kullanır (Ayarlar › Arayüz › Klasik); eski HUD silinmedi |

## Kabul kriterleri (§11)

| Kriter | Sonuç | Nasıl doğrulandı |
|---|---|---|
| Standart HUD alanı ≤ %10 | **Mini harita hariç %9,9; mini haritayla %14,1** (kullanıcı kararı: mini harita Standart modda açık kalır) | 1080p, %100, Standart: görünen kalıcı göstergelerin kutu birleşimi / ekran (4 px ızgara). Uyarı ve mesaj hariç |
| Hız, irtifa, yön, can, enerji, süre, ekipman eski HUD ile aynı | Sağlandı | Test: değerler gizli eski gösterge panelinden okunur ve karşılaştırılır |
| 359°/000°, sıfır, eksik veri, boş ekipman | Sağlandı | Test: 359,6 → 000°, -1 → 359°; değer yoksa "—"; sıfır "0"; mühimmatsız uçakta "Mühimmat yok" |
| Duraklatma, zaman çarpanı, irtifa, hangar, yardım, görevi bırakma | Sağlandı | Test: II/1×/2×/5×, Q/E ve kademe düğmeleri, park yerinde Hangar düğmesi ve penceresi, H ve Esc menüsündeki Kontroller, onaylı Görevi Bırak |
| 720p, 1080p, 1440p, ultrawide, 4K; %75, %100, %125, %150 | Sağlandı | Test: 5 çözünürlük × 4 ölçek × 3 mod; uyarılar, uzun mesaj ve büyük mini harita açıkken göstergeler ekranda, birbirine binmiyor |
| Okunurluk (parlak gökyüzü, karanlık arazi, hava) | Ekran görüntüleriyle gözden geçirildi | Açık/öğle, sisli/akşam, yağmurlu/öğle (içeriden), bulutlu/sabah. Yazılar ince koyu konturlu; uyarı etiketleri koyu zeminli. 720p'de %75 ölçekte yazı okunmuyordu: ölçeğe alt sınır eklendi (küçük yazı ekranda en az 9 piksel; 720p'de %75 → ~%104) |
| Dört renk teması, dört görünüm modu, yeniden açılışta kalıcılık | Sağlandı | Test: Tab (Minimal/Standart/Detaylı), B (sinematik), renk ve ölçek anında uygulanır; mod, renk, ölçek ve mini harita görev yeniden açılınca korunur; sinematik saklanmaz |
| HUD gizliyken Esc; kritik uyarılar normal modlarda görünür | Sağlandı | Test: sinematik modda Esc menüyü açar; kilitlenme uyarısı üç modda ve her ölçek/çözünürlükte görünür |
| Oyun dünyası, uçuş ve savaş mekaniklerinde regresyon yok | Sağlandı | Bütün test takımı: yalnız bilinen 7 `test_save` hatası (yerel 50.000 başlangıç kredisi ayarı) |
| Önce/sonra kare süresi, medyan artış ≤ %5 | Artış görülmedi; ölçüm gürültülü | 1920×1080, dikey eşitleme kapalı, aynı görev ve komutlar, eski–yeni–eski sırası. Yeni HUD medyanı eski HUD ortalamasına göre 1. ölçüm −%5,1 (iki eski ölçüm farkı %3,7), 2. ölçüm −%11,4 (fark %16,2). Ölçümler sırasında bilgisayarda oyun açıktı; kesin oran için oyun kapalıyken `tests/bench_hud.gd` yeniden çalıştırılmalı |

## Ölçüm ayrıntısı

Standart mod, 1080p, %100 (tuval birimi 1280×720):

| Gösterge | Ekran oranı |
|---|---|
| Mini harita (normal) | %4,0 |
| Yön şeridi | %1,6 (450 referans piksele daraltıldı) |
| Hız şeridi / irtifa şeridi | %1,5 / %1,5 |
| Uçak durumu | %1,5 |
| Süre ve zaman hızı | %1,4 |
| Ekipman | %1,4 |
| Görev | %0,5 |
| Yükseklik kademesi düğmeleri | %0,3 |
| Uçuş durumu yazısı | %0,1 |

## Açık konular

- Mini harita Standart modda açıkken alan hedefi aşılır (kullanıcı kararı). Minimal mod mini haritasızdır; N ile kapatılabilir.
- Ekran dışındaki hedeflerin yazıları kenara taşınmaz; saldırılan hedef için kenarda yön oku vardır.
- Mini harita kendi renklerini kullanır; HUD renk temasıyla değişmez.
- Azaltılmış hareket ayarı HUD'da gerekmedi (HUD'da animasyon yok); UI-10'da genel ayar olarak ele alınabilir.
