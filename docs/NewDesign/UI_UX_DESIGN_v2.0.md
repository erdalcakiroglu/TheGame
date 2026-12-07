# Air Force Commander — UI/UX Design Document

| Alan | Değer |
|---|---|
| Dosya | `UI_UX_DESIGN.md` |
| Sürüm | **2.0 — kapsamlı UI/UX modernizasyon tasarımı** |
| Tarih | 2026-12-08 |
| Konsept | Next Generation Air Command Interface / Modern Military HUD |
| Motor | Godot 4.x / GDScript (önceki proje kararı; kurulu sürüm doğrulanacak) |
| Platform | Windows PC; ileride tablet ve mobil |
| Referans çözünürlük | 1920 × 1080 |
| Durum | Tasarım onaylı; teknik analiz, uygulama ve test bekliyor |
| Önceki belge | UI_UX_DESIGN.md v1.0 — oyun içi HUD |

## 0. Yönetici özeti ve belge kullanımı

Bu sürüm, v1.0 belgesindeki Modern Military HUD gereksinimlerini korur ve ana menüden görev sonuçlarına kadar bütün ekranlara ortak bir görsel kimlik getirir. Kullanıcının onayladığı yaklaşım: sinematik ana menü, modern komuta merkezi, görsel filo seçimi, 3D hangar, görev kartları, kompakt ekipman seçimi ve bağımsız HUD.

**Değişmeyecekler:** mevcut oyun kuralları, ekonomi, kayıt formatı (zorunlu ve onaylı bir migrasyon olmadıkça), filo kapasitesi, bakım ve teslimat hesapları, görev sonuçları, uçuş/savaş davranışları ve mevcut içerik katalogları. Bu belge bir UI/UX modernizasyonudur; yeni savaş sistemi veya gerçek askeri performans simülasyonu geliştirme talimatı değildir.

**Tasarım kaynakları:** önceki v1.0 Markdown belgesi; kullanıcının paylaştığı uçuş ekranı, ana menü, üs/hangar ve iki görev hazırlığı ekranı; ardından onaylanan v2.0 tasarım önerisi. Kaynak kod, kayıt dosyaları ve performans ölçümleri sağlanmadığından işlevlerin gerçek API karşılıkları henüz doğrulanmamıştır. Ekran görüntülerindeki değerler örnek oturum verileridir, varsayılan oyun dengesi değildir.

### Belge haritası

| Bölüm | Konu |
|---|---|
| 1–13 | Korunan v1.0 HUD tasarımı, HUD mimarisi ve alt fazlar |
| 14–15 | Yeni ekran analizi, ortak tasarım sistemi |
| 16–25 | Navigasyon, ana menü, üs, hangar, tedarik, bakım, görevler, ekipman, sonuçlar ve ayarlar |
| 26 | Ortak Godot UI mimarisi, veri bağlama, responsive ve performans |
| 27–29 | Birleşik yol haritası, kabul kriterleri, AI uygulama talimatları |
| 30 | Açık kararlar ve değişiklik kaydı |

Öncelik kuralı: bölüm 27 tüm UI projesinin ana planıdır; bölüm 10 yalnızca HUD alt planıdır. Menü renkleri bölüm 15'te, HUD'a özel renk ve çizgi kuralları bölüm 4'te tanımlıdır. v1.0 metnindeki önceki faz kimlikleri `HUD-xx` olarak ayrıştırılmıştır. GDD/TDD/ROADMAP ile olası çelişkiler teknik analiz sırasında raporlanacak, onay olmadan değiştirilmez.

## 1. Oyun içi HUD — amaç ve kapsam

Mevcut üçüncü şahıs kameralı 3D oyun ekranını modern, okunabilir ve minimalist bir HUD ile yeniden düzenlemek. Referans oyunların genel tasarım dilinden yararlanılacak; görselleri ve arayüzleri birebir kopyalanmayacaktır.

-   Oyun dünyası tam ekran render edilmeli; HUD ayrı bir katmanda bulunmalı.
-   Standart modda HUD bileşenlerinin kapladığı ekran alanı için hedef %10 veya daha azdır. Bu hedef henüz ölçülmemiştir.
-   Uçuş, görev, hasar ve ekipman mekanikleri değiştirilmeyecek.
-   Yeni özellikler mevcut veri modelinin desteklediği ölçüde gösterilecek; eksik telemetri uydurulmayacak.
-   İlk aşamada PC; mobil dokunmatik kontrol tasarımı sonraki fazdır.

## 2. Mevcut uçuş ekranı analizi

Paylaşılan ekran görüntüsünde 3D pist, hangarlar, ada coğrafyası ve takip kamerası bulunmaktadır. Sol üst panel uçuş bilgilerini, pusulayı ve yapay ufku; sağ üst panel görev, zaman, irtifa seçimi ve ayarları; alt şerit araç ve ekipman durumunu içerir.

  -----------------------------------------------------------------------------------------------
  Sorun                                 Tasarım kararı
  ------------------------------------- ---------------------------------------------------------
  Büyük sol ve sağ paneller             Kenarlarda bağımsız dijital göstergeler

  Can ve enerji tekrarları              Tek araç durum bileşeni

  Tam genişlikte alt şerit              Sağ alt kompakt ekipman göstergesi

  Ses ve grafik ayarları sürekli açık   ESC menüsüne taşı

  Dünya etiketlerinin çakışması         Önceliklendirme ve etiket sadeleştirme

  Kalın turuncu dünya çemberi           Görsel kalınlık ve opaklığı azalt; mevcut anlamını koru

  Yoğun çerçeveler                      İnce çizgiler ve yerel kontrast gölgesi
  -----------------------------------------------------------------------------------------------

## 3. HUD ekran yerleşimi

``` text
┌──────────────────────────────────────────────────────────────┐
│ GÖREV 04             060  075  090  105  120       11:13/15:00 │
│ Takımada Baskını               ▼                  1×  II  ⚙  │
│ Hedef 1/3                      090°                  ☀ Açık │
│                                                              │
│ HIZ                                                    İRTİFA │
│ 000 km/sa                                         000 m      │
│  ┆                    OYUN DÜNYASI                    ┆      │
│  ┆                                                    ┆      │
│                                                              │
│                                                              │
│ Mini harita  İHA-42                              EKİPMAN     │
│    ◉         Gövde 64%                           MAM-C ×8    │
│              Enerji 100%          ÜSTE           Hangar      │
└──────────────────────────────────────────────────────────────┘
```

Şema temsili olup piksel hassasiyetinde bir tasarım değildir. Merkezde sürekli büyük panel bulunmayacaktır. Sayılar ekran görüntüsündeki örnek durumu temsil eder.

  ------------------------------------------------------------------------------------------
  Bileşen                        Anchor                          Referans boyut / yerleşim
  ------------------------------ ------------------------------- ---------------------------
  MissionDisplay                 Top Left                        260 × 90 px üst sınır

  HeadingTape                    Top Center                      480 × 72 px

  MissionTimer / QuickControls   Top Right                       260 × 100 px

  SpeedTape                      Center Left                     130 × 220 px

  AltitudeTape                   Center Right                    140 × 220 px

  MiniMap                        Bottom Left                     180 px çap

  AircraftStatus                 Bottom Left, mini harita yanı   230 × 100 px

  EquipmentDisplay               Bottom Right                    240 × 100 px

  FlightState                    Bottom Center                   İçeriğe göre

  WarningDisplay                 Top Center, pusulanın altında   İçeriğe göre; geçici
  ------------------------------------------------------------------------------------------

Ölçüler başlangıç önerileridir; ekran testleriyle küçültülebilir. Kenar boşluğu 24--32 px. Paneller birbirine veya güvenli ekran sınırlarına taşmamalı.

## 4. HUD görsel tasarım sistemi

  Token            Değer     Kullanım
  ---------------- --------- ----------------------------
  hud_primary      #9DECC8   Military Green, varsayılan
  hud_ice          #7EDCF9   Ice Blue alternatif
  hud_amber        #F3C477   Amber alternatif
  hud_white        #F3F5F6   White alternatif
  surface          #101B24   Menü ve yerel kontrast
  text_secondary   #B4C8C9   İkincil bilgi
  caution          #E4B76F   Uyarı
  critical         #E16B6B   Kritik durum

-   Ana font Rajdhani, ikincil font Inter; Türkçe karakter kapsamı ve dağıtım lisansı doğrulanmalı.
-   Ana sayılar 32--40 px; normal HUD metni 14--18 px; ikincil metin 12--14 px.
-   Çizgiler 1--2 px; panel arka planı %0--35 opaklık. Menü yüzeyleri daha opak olabilir.
-   Parlak gökyüzü ve karanlık arazi üzerinde okunabilirlik için ince koyu kontur veya yerel gölge kullanılmalı.
-   Renk tek başına durum bildirmemeli; ikon ve metin de kullanılmalı.
-   HUD ölçeği %75--150; animasyonlar 100--200 ms; azaltılmış hareket seçeneği önerilir.

## 5. Bileşen davranışları

### 5.1 SpeedTape ve AltitudeTape

Sol ve sağ orta kenarlarda simetrik dijital göstergeler. Büyük mevcut değer, küçük birim etiketi ve isteğe bağlı kayan ölçek. Hız km/sa, irtifa m olarak mevcut arayüzle uyumlu kalır. Gösterge animasyonu yalnızca görsel interpolasyon yapar; gerçek oyun değerini değiştirmez. Veri mevcut değilse `—` gösterilir. İrtifa referansı mevcut oyun modelinden doğrulanmalıdır.

### 5.2 HeadingTape

Üst ortada yatay yön şeridi, sabit merkez işaretçisi ve üç haneli derece değeri. 359° → 000° geçişi kesintisiz görünmelidir. Mevcut yön verisini kullanır. Türkçe yön etiketleri tutarlı olmalıdır.

### 5.3 ArtificialHorizon

İnce dijital çizgilerle isteğe bağlı yapay ufuk. Varsayılan standart modda kapalı; detaylı modda mevcut kamera/uçuş telemetrisi destekliyorsa açık. Pitch ve roll değerleri mevcut değilse bileşen gizlenir; kamera hareketinden sahte telemetri üretilmez.

### 5.4 MissionDisplay ve MissionTimer

Sol üstte görev adı, numarası ve tamamlanan hedef sayısı. Sağ üstte süre, zaman çarpanı ve hava durumu. Süre formatı MM:SS. Duraklatma ve 1×/2×/5× seçenekleri mevcut oyun komutlarına bağlı kalır. İrtifa seçimi mevcut işlevi korunarak kompakt açılır kontrol veya kısayol menüsüne taşınır.

### 5.5 AircraftStatus

Sol altta araç adı, gövde/can ve enerji göstergeleri. Yüzde hesabı mevcut maksimum değere dayanır; örnek 70/110 ≈ %64. Tek veri kaynağı kullanılmalı. Bölgesel hasar silüeti yalnızca böyle bir veri modeli ileride mevcut olursa eklenir. Renk eşikleri mevcut oyun kurallarından alınır; HUD kendi hasar kurallarını tanımlamaz.

### 5.6 MiniMap

Sol altta dairesel, sade oyun haritası. Yalnızca mevcut oyunun oyuncuya zaten sunduğu kurgusal harita bilgilerini gösterir. Dost/rakip işaretleri farklı şekil ve renklerle ayrılır. Aç/kapat ve genişletme seçenekleri. Mevcut harita veri kaynağı yoksa sonraki faza bırakılır; gerçek radar simülasyonu bu çalışmanın kapsamında değildir.

### 5.7 EquipmentDisplay

Sağ altta seçili ekipman adı ve kalan adet. Örnek: MAM-C ×8. Ayrıntılar fare üzerine geldiğinde veya ekipman menüsü açıldığında gösterilir. Boş ekipman ve kullanılamayan durumlar açık metinle belirtilir. Mevcut ekipman seçimi ve komutları korunur.

### 5.8 WarningDisplay

Pusulanın altında geçici bildirim alanı. Bilgi mesajları önerilen 3 saniye sonunda kaybolur; kritik uyarılar ilgili oyun durumu sürdükçe kalır. Aynı olay tekrar tekrar panel oluşturmamalı. Kritik \> uyarı \> bilgi önceliği; metin ve ikon zorunlu. Süre önerisi testle ayarlanabilir.

### 5.9 World labels

Mevcut oyun nesnesi etiketleri sadeleştirilir. Çakışan etiketler görsel önceliğe göre gizlenir veya gruplanır. Yeni tespit, hedefleme veya savaş algoritması eklenmez. Ekran dışındaki etiketler güvenli sınırlar içinde kalır.

## 6. HUD modları

  ----------------------------------------------------------------------------------------------
  Bileşen                            Minimal        Standart       Detaylı        Sinematik
  ---------------------------------- -------------- -------------- -------------- --------------
  Görev ve süre                      Evet           Evet           Evet           Hayır

  Hız/irtifa                         Kompakt        Evet           Evet           Hayır

  Pusula                             Hayır          Evet           Evet           Hayır

  Yapay ufuk                         Hayır          Hayır          Veri varsa     Hayır

  Mini harita                        Hayır          Veri varsa     Veri varsa     Hayır

  Can/enerji                         Kompakt        Evet           Evet           Hayır

  Ekipman                            Evet           Evet           Evet           Hayır

  Kritik uyarılar                    Evet           Evet           Evet           Hayır

  Rüzgâr, uçuş süresi, üs mesafesi   Hayır          İsteğe bağlı   Evet           Hayır
  ----------------------------------------------------------------------------------------------

Standart varsayılan moddur. Sinematik mod fotoğraf/video içindir; oyun sırasında uyarıları da gizlediği açıkça belirtilmeli. ESC menüsü her modda erişilebilir olmalıdır.

## 7. Etkileşim ve ayarlar

Mevcut H (kontroller) ve diğer tuş eşlemeleri korunmalı; H tuşu hangar için yeniden kullanılmamalı. Yeni eylemler InputMap üzerinden tanımlanır; önerilen kısayollar çakışma kontrolünden sonra atanır.

  Input action (öneri)    İşlev
  ----------------------- ------------------------------------
  hud_cycle_mode          Minimal / Standart / Detaylı
  hud_toggle_visibility   Sinematik moda geçiş ve geri dönüş
  hud_toggle_minimap      Mini harita aç/kapat
  ui_cancel               ESC menüsü

Ayarlar menüsü: ses, grafik kalitesi, HUD rengi, ölçeği, modu, mini harita ve azaltılmış hareket. Ayarlar mevcut kayıt altyapısına eklenmeli; yoksa Godot ConfigFile ile `user://` altında saklanması önerilir. Görevi bırakma komutu onay istemeli. Hangar erişimi mevcut oyun durumuna bağlı kalmalıdır.

## 8. Godot HUD mimarisi

``` text
ui/hud/
  ModernHUD.tscn
  HUDController.gd
  HUDTheme.tres
  SpeedTape.tscn
  AltitudeTape.tscn
  HeadingTape.tscn
  ArtificialHorizon.tscn
  MiniMap.tscn
  AircraftStatus.tscn
  EquipmentDisplay.tscn
  MissionDisplay.tscn
  MissionTimer.tscn
  WarningDisplay.tscn
  QuickControls.tscn
  HUDSettings.tscn
```

Önerilen sahne ağacı: CanvasLayer → Control (Full Rect) → kenar anchor grupları → bağımsız Control sahneleri. MarginContainer, HBoxContainer ve VBoxContainer ile yerleşim; Theme ile merkezi stil; TextureProgressBar ile durum çubukları; Tween veya AnimationPlayer ile görsel geçişler. Etkileşimsiz Control öğelerinde mouse_filter IGNORE; gerçek butonlarda uygun olay tüketimi kullanılmalı. HUD kamera ve dünya transformlarından bağımsız kalmalı.

### 8.1 Veri sözleşmesi (kavramsal)

  Alan                                         Tip              Kaynak
  -------------------------------------------- ---------------- -------------------------
  speed_kmh, altitude_m, heading_deg           float            Mevcut araç telemetrisi
  pitch_deg, roll_deg                          nullable float   Varsa uçuş telemetrisi
  health_current, health_max, energy_percent   float            Araç durumu
  aircraft_name, flight_state                  string           Araç durumu
  mission_name, mission_index                  string / int     Görev sistemi
  elapsed_seconds, limit_seconds               float            Görev saati
  objectives_done, objectives_total            int              Görev sistemi
  selected_equipment, equipment_count          string / int     Ekipman sistemi
  weather_label, wind_label                    string           Hava durumu sistemi
  time_scale, paused                           float / bool     Oyun zaman sistemi

Alan adları öneridir; mevcut sınıflara adaptör ile eşlenir. HUDController oyun durumunu okur ve görünümü günceller. Komutlar mevcut oyun API'lerine iletilir. HUD oyun mantığının sahibi değildir. Değer değişimlerinde sinyal tabanlı güncelleme; sürekli değişen telemetride yalnızca görünür bileşenleri güncelleme tercih edilir. Her karede sahne oluşturma veya dosya okuma yapılmamalı.

## 9. Responsive tasarım ve erişilebilirlik

1920×1080 referans; 1280×720, 1366×768, 2560×1440, 2560×1080 ve 3840×2160 test edilmeli. Anchor ve container kullan; sabit ekran koordinatlarına bağımlı olma. 720p veya yüksek HUD ölçeğinde ikincil bilgileri katla, ölçek şeritlerini kısalt, gerekli bilgileri okunamaz boyuta küçültme. Ultrawide ekranlarda ana göstergelerin aşırı uzaklaşmasını önle. Mobil için safe area, yatay ekran ve en az yaklaşık 48 mantıksal piksel dokunma hedefi ileride değerlendirilecek. Dokunmatik tasarımın tamamlandığı varsayılmamalı.

## 10. HUD alt uygulama planı

  ----------------------------------------------------------------------------------------------------------------------------------------------------------------
  Faz                     İş                                                                                   Kabul koşulu
  ----------------------- ------------------------------------------------------------------------------------ ---------------------------------------------------
  HUD-01                   Mevcut sahne, sinyal ve InputMap envanteri; ekran görüntüsü ve performans baseline   Eski işlevler belgelenmiş, geri dönüş noktası var

  HUD-02                   CanvasLayer, Theme, responsive yerleşim                                              1080p ve 720p taşma yok

  HUD-03                   Hız, irtifa, pusula                                                                  Mevcut telemetri ile değerler eşleşiyor

  HUD-04                   Görev, süre, araç durumu, ekipman                                                    Tekrarlanan bilgi yok; komutlar çalışıyor

  HUD-05                   Ayarlar, HUD modları, uyarılar                                                       Mod geçişleri ve kayıt doğrulandı

  HUD-06                   Mini harita ve dünya etiketleri                                                      Veri varsa doğru görünüm, çakışma azalıyor

  HUD-07                   Görsel ve performans testleri                                                        Kabul kriterleri sağlanıyor
  ----------------------------------------------------------------------------------------------------------------------------------------------------------------

Eski HUD geçiş sürecinde geri dönüş seçeneği olarak tutulmalı; yeni HUD doğrulanmadan silinmemeli. Her faz ayrı Git commit ve ekran görüntüsüyle belgelenmeli.

## 11. HUD test ve kabul kriterleri

-   [ ] Standart HUD alanı hedefi ≤ %10: 1080p ekran görüntüsünde görünür bileşen sınır kutularının birleşim alanı / ekran alanı ile ölç; tam ekran şeffaf kök düğümü dahil etme. Geçici uyarılar ayrı ölçülür.
-   [ ] Hız, irtifa, yön, can, enerji, süre ve ekipman değerleri eski HUD ile aynı oyun durumunda eşleşiyor.
-   [ ] 359°/000° geçişi; sıfır ve maksimum değerler; eksik veri; boş ekipman doğru gösteriliyor.
-   [ ] Duraklatma, zaman çarpanı, irtifa seçimi, hangar, yardım ve görevi bırakma işlevleri korunuyor.
-   [ ] 720p, 1080p, 1440p, ultrawide ve 4K; %75, %100 ve %150 ölçeklerde taşma ve çakışma kontrolü.
-   [ ] Parlak gökyüzü, karanlık arazi ve farklı hava koşullarında okunabilirlik.
-   [ ] Dört renk teması, dört görünüm modu, yeniden başlatma sonrası ayar kalıcılığı.
-   [ ] HUD gizliyken ESC erişimi; kritik uyarıların normal modlarda görünürlüğü.
-   [ ] Oyun dünyası, uçuş ve savaş mekaniklerinde regresyon yok.
-   [ ] Aynı sahne ve donanımda önce/sonra FPS ve frame time ölçümü; önerilen hedef medyan frame time artışı %5'i aşmamalı. Hedef donanıma göre doğrulanacak.

## 12. HUD uygulamasına özel AI talimatları

1.  Önce mevcut projeyi incele; sahne ağacı, HUD scriptleri, sinyaller, veri kaynakları ve InputMap eşlemelerini raporla.
2.  Bu belgeyi GDD, TDD ve ROADMAP ile birlikte değerlendir. Çelişki varsa kullanıcıya bildir; sessizce mimari değiştirme.
3.  HUD çalışmasına başlamadan önce HUD-01 ve HUD-02 için dosya değişiklik planı sun. Ana uygulama sırası ve onay kapıları bölüm 27’de tanımlanmıştır.
4.  Mevcut oyun mekaniklerini, 3D modelleri, kamera davranışını ve veri kataloglarını değiştirme.
5.  Mevcut sınıf ve alan isimlerini doğrulamadan yeni bağımlılık varsayma. Adaptör kullan; eksik özellikleri açıkça raporla.
6.  Her faz sonunda değişen dosyaları, test sonuçlarını, ekran görüntülerini, açık sorunları ve geri dönüş adımlarını belirt.
7.  Kullanıcı onayı olmadan kapsamı büyütme veya eski HUD'ı kaldırma.

## 13. HUD açık kararları ve sınırlamaları

Bu HUD bölümü önceki HUD tasarım tartışması ve paylaşılan uçuş ekranı görüntüsüne dayanır. Godot kaynak kodu, gerçek sahne ağacı ve performans ölçümleri incelenmemiştir. Boyutlar, animasyon süreleri, yeni InputMap eylemleri, ayar saklama yöntemi, faz isimleri ve kabul eşikleri öneridir. Mini harita ve yapay ufuk mevcut veri kaynaklarına bağlıdır. Kamera FOV değişikliği, bölgesel hasar ve mobil kontroller bu fazda zorunlu değildir. Referans oyunlara ait varlıklar kullanılmayacak; font ve ikon lisansları dağıtımdan önce doğrulanacaktır.

---

# Bölüm B — Menü, komuta merkezi ve görev akışı

## 14. Mevcut ekranların analizi

| Ekran | Görüntüde gözlenen mevcut durum | Yeni tasarım kararı |
|---|---|---|
| Ana menü | Ortalanmış panel; üsse git, yeni oyun, çıkış; ses ve görüntü ayarları; kayıt özeti | Tam ekran sinematik sahne, sol navigasyon, kompakt kayıt özeti; ayrı ayarlar |
| Üs | Üs günü, kredi, sonraki gün, hangar, kullanımda/bakımda/tedarikte sütunları, sipariş ve geçmiş | Ortak üst durum çubuğu, sol navigasyon, ayrı işlevsel ekranlar |
| Filo | Model grupları, araç kimliği, can, her satırda bilgi ve göreve hazırlama | Görsel kartlar, seçili araç ayrıntısı, tek ana eylem |
| Uçak siparişi | Model dropdown, metin bilgileri, sipariş butonu; dolu kapasitede engel | Katalog kartları, seçili modelin fiyat ve teslim süresi, açık kapasite uyarısı |
| Görev hazırlığı | Görev, hava, gün saati, zorluk dropdown; ekipman satırları, adet, doldur, bilgi, kapasite ve ücret | Görev kartları, ikonlu seçenekler, 3D araç önizleme, kart tabanlı ekipman ve sabit eylem alanı |
| Görev geçmişi | Satır bazlı başarı/başarısızlık metinleri, en iyi skorlar | Filtrelenebilir liste, okunabilir sonuç ve skor sütunları |
| Uçuş | Büyük HUD panelleri, üst üste metinler, sürekli ayarlar | Bölüm 1–13'teki modern HUD |

Gözlenen örnek durum: üs günü 229, 49.226 kredi, 12/12 hangar, 10 kullanımda, 2 bakımda, 0 tedarikte. Bakım örnekleri İHA-32 ve İHA-42; her birinin ekranda 1 gün kaldığı görülüyor. Görev örnekleri İlk Sorti, Üç Hedef, Korunan Komuta, Takımada Baskını ve Liman Baskını. Bunlar sabit veri, zorunlu içerik listesi veya test dışı varsayılan değer olarak koda yazılmayacak.

## 15. Design System — ortak tasarım standartları

### 15.1 Görsel kimlik

Koyu lacivert / grafit yüzeyler, modern havacılık tipografisi, kontrollü turkuaz vurgular ve sinematik mevcut 3D varlıklar. Her paneli turkuaz çerçeveyle çevreleme. Seçim, odak ve önemli durumlar ayırt edilebilir olmalı; diğer yüzeyler hafif ton farklarıyla ayrılır. Menü ekranlarında HUD'un aşırı şeffaf stilini kullanma; okunabilirlik önce gelir.

| Token | Değer | Kullanım |
|---|---|---|
| `bg_base` | `#0B121B` | Tam ekran zemin |
| `surface_1` | `#15232E` | Kart, panel |
| `surface_2` | `#192B36` | Yükseltilmiş yüzey |
| `surface_border` | `#344854` | Nötr kenar, ayırıcı |
| `accent` | `#69DCC2` | Seçim, vurgu, olumlu durum |
| `action_fill` | `#286E5E` | Birincil eylem zemini |
| `text_primary` | `#E4EDF4` | Başlık ve normal metin |
| `text_muted` | `#9CB1BF` | Yardımcı metin |
| `warning` | `#E4B76F` | Bakım, kapasite, kredi |
| `danger` | `#E16B6B` | Hata, başarısızlık |
| `info` | `#7EBCE3` | Tedarik ve bilgi |

HUD renk temaları bölüm 4'te ayrı tanımlıdır; oyuncunun HUD renk seçimi tüm menü renklerini değiştirmek zorunda değildir. Durumlar renk yanında metin ve ikonla da gösterilir. Metin/zemin kontrastı normal metinde en az 4,5:1, büyük metinde 3:1 hedeflenir; gerçek render üzerinde kontrol edilir.

### 15.2 Tipografi ve ölçüler (1080p referans)

| Bileşen | Öneri |
|---|---|
| Başlık / oyun logosu | Rajdhani, 52–72 px; ana menüye özel |
| Ekran başlığı | Rajdhani, 32–40 px |
| Panel başlığı | Inter veya Rajdhani, 22–26 px |
| Normal metin | Inter, 16–18 px |
| Yardımcı metin | Inter, 14–16 px |
| KPI sayıları | 32–44 px, eşit genişlikli rakamlar mümkünse |
| Boşluk sistemi | 4, 8, 12, 16, 24, 32 px |
| Ekran kenar boşluğu | 24–32 px |
| Kart radius | 6–10 px |
| Buton yüksekliği | 44–52 px |
| İkon | 20–24 px; ortak çizgi stili |
| Geçiş | 150–250 ms; kısa, kesintisiz |

Fontların Türkçe karakter desteği, oyun dağıtım lisansı ve fallback davranışı doğrulanacak. Referans oyunların ekranları, logoları ve görsel varlıkları kopyalanmayacak. Sayılar Türkçe arayüzde tutarlı biçimlenir: 49.226 kredi, %64, 12/12. İngilizce terimler dosya/bileşen adlarında kalabilir; oyuncu metinleri tek dilde olmalı.

### 15.3 Ortak bileşen kataloğu

| Bileşen | Davranış |
|---|---|
| PrimaryButton | Ekranın ana eylemi; mümkünse tek adet |
| SecondaryButton / IconButton | İkincil eylem; kısa etiket veya tooltip |
| StatusChip | Hazır, bakımda, tedarikte, başarısız vb.; metin + ikon |
| AircraftCard / MissionCard | Görsel, kısa isim, durum ve seçili/odak durumu |
| StatBar | Mevcut/max değer; gerçek veri varsa doluluk |
| CapacityBar | Mevcut kapasite hesabını görselleştirir; yapay fiziksel bağlantı noktaları göstermez |
| QuantityControl | Mevcut artır/azalt/doldur komutlarını bağlar |
| InfoDrawer | Detay bilgileri açılır panelde; ESC ile kapatılır |
| ConfirmDialog | Geri dönülmez veya kritik işlem için açık açıklama |
| EmptyState / ErrorState | Boş veya eksik veriyi açıklar, uygunsa geri dönüş sunar |
| Toast / InlineNotice | Sonuç, doğrulama hatası veya kısa durum bilgisi |

Her etkileşimli bileşenin normal, hover, focus, pressed, selected ve disabled durumları tanımlanır. Disabled eylem yalnızca soluk renk değil, nedenini belirten metin veya erişilebilir açıklama içerir. Dekoratif öğeler tıklama alanı oluşturmaz. Birincil eylemlerde çift tıklama/tekrar komutuna karşı işlem süresince kilit kullanılır.

## 16. Navigasyon ve ekran akışı

```
MainMenu
  ├─ Settings / Controls
  └─ CommandCenter (Genel Bakış)
       ├─ Hangar ────────────────┐
       ├─ MissionCenter ─────────┤
       ├─ AircraftMarketplace   │
       ├─ MaintenanceCenter      │
       ├─ MissionHistory         │
       ├─ Statistics (veri varsa)│
       └─ Settings              │
                                ▼
                  MissionBriefing / EquipmentSelection
                                ▼
                   Gameplay + ModernHUD + PauseMenu
                                ▼
                        MissionDebriefing
                                ▼
                           CommandCenter
```

Hangardan gelindiğinde araç; görev merkezinden gelindiğinde görev önceden seçili olur. Kalan seçimler hazırlık ekranında tamamlanır. Ekran değişimleri sırasında seçili kimlikler korunur. Geri dönüş, önceden kullanılan seçimleri mümkünse muhafaza eder. Bir görev başlatmak için mevcut oyun doğrulaması geçilmelidir. Yeni oyun, çıkış, görevi bırakma, gün ilerletme gibi mevcut işlemlerin kayıt ve durum etkileri teknik analizde belirlenir; arayüz bunları değiştirmez.

ESC önceliği: açık diyalog > açık bilgi paneli > ayarlar/alt ekran > önceki ekran veya mevcut pause menüsü. Mevcut H yardım tuşu korunur. Görev sırasında üs menüsüne erişim yalnızca mevcut oyun izin veriyorsa mümkündür. Aynı kayıt üzerinde iki paralel ekranın farklı değerler göstermesi engellenir.

## 17. Main Menu — sinematik ana menü

**Amaç:** İlk açılışta oyun kimliği ve devam etme seçeneği açık olmalı; büyük ortalanmış form kaldırılır.

```
┌──────────────────────────────────────────────────────────────┐
│ AIR FORCE                     SİNEMATİK HANGAR               │
│ COMMANDER                     Mevcut 3D araç / ışık           │
│ ──────────                                                   │
│ › Komuta merkezine dön                                       │
│   Yeni oyun                                                  │
│   Ayarlar                                                    │
│   Kontroller                                                 │
│   Çıkış                                                      │
│ Sürüm                         ÜS GÜNÜ | FİLO | KREDİ         │
└──────────────────────────────────────────────────────────────┘
```

- Sol %30–40: logo, kısa navigasyon, seçili satırda ince vurgu; sağ %60–70: 3D arka plan. Arkada koyu gradient ile yazı kontrastı korunur.
- Geçerli kayıt varsa Komuta merkezine dön birincil eylemdir. Kayıt yoksa yeni oyun birincil olur; devam gizli veya gerekçeli disabled olur. Bozuk kayıt mevcut hata akışına bağlanır.
- Sağ altta gerçek kayıt özeti; kayıt yoksa uydurma kredi/filo/gün gösterilmez. Yeni oyun mevcut kaydı etkiliyorsa onayda bu etki açıkça yazılır.
- Ses ve grafik ayarı merkezi ayarlara taşınır. Ayarlara erişim ana menüden ve pause ekranından mümkün olur.
- Öncelik mevcut hava üssü/hangar ve araç varlıklarının tekrar kullanılmasıdır. Statik ekran görüntüsü düşük kalite modu veya sahne yokluğunda fallback olur. Yavaş kamera hareketi isteğe bağlı; azaltılmış hareket ayarında durur. Menü arka planı oyun simülasyonunu veya üs gününü ilerletmez.

**Kabul:** menüdeki mevcut üç eylem işlevini korur; yeni/var olan/bozuk kayıt senaryoları kontrol edilir; menü arka planı yüklenemediğinde navigasyon çalışır; 720p'de bütün menü seçenekleri erişilebilir.

## 18. Command Center — üs ve genel bakış

**Amaç:** Üs ekranındaki bilgi yoğunluğunu azaltırken kritik durum ve bir sonraki eylemi görünür tutmak.

```
┌──────────────────────────────────────────────────────────────┐
│ AIR COMMAND       ÜS GÜNÜ    KREDİ    FİLO     Sonraki gün  │
├───────────────┬──────────────────────────────────────────────┤
│ Genel Bakış   │ GÖREVE HAZIR | BAKIMDA | TEDARİKTE | HANGAR │
│ Hangar        │                                              │
│ Görev Merkezi │ Filo özeti                  Bakım bildirimleri│
│ Bakım         │ Model / adet / durum        Son görevler     │
│ Tedarik       │                                              │
│ Geçmiş        │ Tüm filoyu gör ›            Geçmişi gör ›    │
│ İstatistik    │                                              │
│ Ayarlar       │                                              │
└───────────────┴──────────────────────────────────────────────┘
```

Üst şerit 64–80 px; sol navigasyon 220–260 px, dar ekranda ikon/çekmece biçimine dönüşebilir. İçerik alanında dört özet KPI, filo özeti, bakım bildirimleri ve son görevler. Filo grupları mevcut model kimliği ile oluşturulur; bir model hem hazır hem bakımda araç içeriyorsa durumlar ayrı sayılarla sunulur. Sayılar gerçek kayıt anlık görünümünden gelir. Hangar ve bakım kartları ilgili ekrana navigasyon sağlar.

Sonraki gün düğmesi mevcut gün ilerletme komutuna bağlanır. İşlem bitene kadar tekrar basılması engellenir; tamamlandığında üst durum şeridi, bakım, tedarik ve filo görünümü aynı veri revizyonuna göre güncellenir. Eğer gün ilerleme geri alınamaz bir işlemse mevcut kurallarla uyumlu onay tasarlanır. Geçmiş boşsa boş durum, hiç bakım yoksa olumlu boş durum gösterilir; boş sütunlar için büyük alan ayrılmaz.

**Kabul:** hazır/bakım/tedarik ve kapasite rakamları eski ekranla eşleşir; bir gün ilerletme tek kez uygulanır; yeni gün sonrası tüm görünür değerler tutarlıdır.

## 19. 3D Hangar — filo ve araç seçimi

**Amaç:** Metin tablosunu görsel filo gezintisine dönüştürmek ve seçilen araç için tek bir eylem sunmak.

```
┌──────────────────────────────────────────────────────────────┐
│ ‹ Komuta merkezi                  HANGAR             Kredi  │
├───────────────────────────────────────┬──────────────────────┤
│ Model adı                             │ Seçili araç kimliği  │
│                                       │ Hazır / bakımda      │
│           3D HAVA ARACI               │ Gövde, hız, süre     │
│           döndür / yakınlaştır        │ Oyun kapasitesi      │
│                                       │ [Göreve hazırla]     │
├───────────────────────────────────────┴──────────────────────┤
│ [Tümü] [Hazır] [Bakımda]    Kaydırılabilir filo kartları ›     │
└──────────────────────────────────────────────────────────────┘
```

Masaüstünde önizleme yaklaşık %65–70, detay %30–35. Filo kartları altta yatay kaydırılır; model adı, bireysel araç kimliği, durum, gerekirse gövde özeti. Model gruplaması veya filtre, aynı araç kimliğini korur. Seçili kart belirgin; klavye okları ve fare ile gezinti. Mevcut Bilgi işlevi ayrıntı paneline taşınır. Uygun araç varsa Göreve hazırla tek birincil eylemdir; bakım veya başka geçersiz durumda neden belirtilir. Boş filtre sonucu geri dönüş sunar.

3D önizleme ayrı `SubViewport`/sahne ile yapılmalı; oyun içi aktif hava aracı instance'ı doğrudan taşınmamalı. Önizleme kopyasında oyun mantığı çalıştırılmaz; yalnızca görsel model, kamera ve ışık. Fare sürükleme model dönüşüne, tekerlek sınırlı yakınlaştırmaya bağlanır; hareket oyun kontrolüne sızmaz. Kapanınca viewport devre dışı bırakılır. Düşük kalite veya eksik asset durumunda statik lisanslı/modelden alınmış görsel kullanılır. Her kart için ayrı 3D viewport açılmaz; tek seçili model render edilir. Oyun içi sayısal niteliklerin birimleri mevcut katalogdan doğrulanır; karşılaştırma çubuklarının ölçeği bilinmiyorsa yalnızca değer gösterilir.

**Kabul:** seçili model ve araç kimliği doğru eşleşir; bakımda araç göreve yanlışlıkla başlatılamaz; 12 veya daha fazla kartta gezinti çalışır; seçili model değişimi kayıt durumunu değiştirmez; eksik görsel oyun akışını engellemez.

## 20. Aircraft Marketplace — uçak tedariki

Model dropdown yerine veri kataloğundan üretilen kart ızgarası. Üstte kredi ve kapasite; kartta model görseli, adı, oyun içi fiyat, teslimat süresi ve bilgi eylemi. Seçili model detayında sipariş özeti, sipariş butonu, varsa yoldaki araçlar. Filtre/sıralama ancak mevcut alanlar destekliyorsa uygulanır.

Sipariş uygunluğu mevcut ekonomi ve hangar kurallarından okunur. Ekranda görülen dolu hangar uyarısı korunur; tedarikteki araçların kapasite hesabına dahil edilmesi mevcut sistem üzerinden doğrulanır. Fiyat, teslimat süresi ve kredi değeri işlem öncesi güncel veriyle yeniden doğrulanır. Sipariş başarılıysa kayıt ve özet panelleri yenilenir; başarısızsa açık neden ve tekrar deneme/geri dönüş. Arayüz kendi fiyat, indirim, teslimat veya yeni filo limiti üretmez.

**Kabul:** dolu kapasite, yetersiz kredi, geçerli sipariş ve teslimat tamamlanması eski davranışla eşleşir; hızlı çift tıklamada çift sipariş oluşmaz; model kataloğu büyüdüğünde elle yeni ekran kodu gerekmemesi hedeflenir.

## 21. Maintenance Center — bakım merkezi

Bakımda olan araçların ayrı ekranı: araç görseli, kimlik, model, gövde durumu ve kalan bakım günü. Mevcut sistemde varsa bakım işlemleri gösterilir; yoksa yeni tamir butonu veya ücret eklenmez. Bakımın ilerlemesi mevcut üs günü sistemine bağlı kalır. Bakım tamamlanınca araç hazır listesine taşınır ve açık filtre/özet yenilenir. Bakım süresi/ilerleme oranı için başlangıç süresi verisi yoksa yalnızca kalan gün gösterilir; sahte yüzde üretilmez.

**Kabul:** örnek oturumdaki iki bakım kaydı doğru listelenir; sıfır bakımda anlamlı boş ekran; gün ilerletme sonrası mevcut bakım durumu doğru güncellenir.

## 22. Mission Center — görev seçimi

Görevler, mevcut katalogdan oluşturulan görsel kartlarla listelenir. Kart başlıkları mevcut görev adı ve numarası, kısa görev açıklaması, tanımlı görev derecesi ve veri varsa önceki başarı/en iyi skor. Görev önizlemeleri mevcut oyun dünyasından alınmış, aynı boyut oranında ve tutarlı ekran görüntüleri olabilir; görsel yoksa nötr placeholder. Gerçek coğrafi veya askeri veri eklenmez.

Görev derecesi ile oyuncunun seçtiği zorluk ayrı alanlardır; biri diğerini sessizce değiştirmez. Görevi seçmek yalnızca hazırlık durumunu oluşturur, oyunu hemen başlatmaz. Varsa mevcut erişim/kilit kuralları korunur; yeni kilit ve ilerleme sistemi tasarlanmaz. Liste boyutuna göre arama/filtre opsiyoneldir. Görev açıklaması mevcut içerikten okunur; kısaltılmış metnin tam hali bilgi panelinde erişilebilir.

**Kabul:** bütün mevcut görevler seçilebilirlik kuralları korunarak erişilebilir; kart adı ve açıklaması katalogla eşleşir; seçilen görev hazırlık ekranına doğru geçer; görsel eksikliği seçimleri engellemez.

## 23. Mission Briefing ve Equipment Selection

**Amaç:** Önceki iki büyük formun yerine görev hazırlığını anlaşılır, görsel ve tek bir başlatma noktası olan yapıya dönüştürmek. Masaüstünde üç bölge; dar ekranda adım bazlı veya sekmeli görünüm. Adım göstergesi bilgi amaçlıdır; gereksiz zorunlu ekran geçişleri oluşturulmaz.

```
┌──────────────────────────────────────────────────────────────┐
│ ‹ Geri      1 Görev — 2 Araç — 3 Ekipman — 4 Onay     Kredi │
├───────────────────┬───────────────────┬──────────────────────┤
│ Görev görseli     │ Model / araç ID   │ Ekipman kartları     │
│ Görev açıklaması  │ 3D önizleme       │ − adet + / Doldur   │
│ Hava durumu       │                   │ Bilgi                │
│ Gün saati         │ Araç durumu       │ Kapasite / bedel     │
│ Zorluk            │ Kapasite özeti    │ Doğrulama mesajı     │
├───────────────────┴───────────────────┴──────────────────────┤
│ ‹ Geri                Seçim özeti          Görevi Başlat ›   │
└──────────────────────────────────────────────────────────────┘
```

### 23.1 Görev ve ortam seçimleri

Sol bölge %25–28; görev önizlemesi, mevcut açıklama, görev derecesi ve hava/gün saati/zorluk ayarları. Açılır listeler yerine ikonlu seçim grupları tercih edilir. Yalnızca mevcut katalogda bulunan seçenekler sunulur; önceki tasarımdaki hava durumu ikonları kavramsal örnektir. Çok seçenek varsa dropdown veya açılır panel kullanılabilir. Seçili durum ikon, metin ve vurgu ile gösterilir. Zorluk belirli bir görevde etkisiz ise mevcut açıklama korunur; kullanıcıya etkiliymiş gibi gösterilmez. Hava/gün saati önizleme değişimi opsiyoneldir, mevcut ortam verisini sadece görüntüler.

### 23.2 Araç önizlemesi

Orta bölge %38–42; seçili model görseli veya hangardaki hafif 3D önizleme, araç kimliği, gövde, mevcut durum ve kapasite özeti. Araç değiştirme gerekirse hangara dönülebilir; yeni araç seçildiğinde geçerliliğini kaybeden taslak seçimler mevcut kurala göre temizlenir veya yeniden doğrulanır, oyuncuya bildirilir. Görselin üzerinde gerçek bağlantı noktası veya mühendislik yükleme şeması oluşturulmaz; kapasite tamamen mevcut oyun arayüzünün soyut birimi olarak kalır.

### 23.3 Ekipman kartları ve doğrulama

Sağ bölge %30–35; veri kataloğundaki uyumlu oyun ekipmanları kart olarak listelenir. Her kartta isim, küçük ikon, seçili adet, azalt/artır, mevcut Doldur ve Bilgi komutları. Uzun istatistik satırları açılır bilgi paneline taşınır; değerler ve açıklamalar mevcut oyundan olduğu gibi bağlanır. Kartlar yeni performans hesabı veya gerçek mühimmat optimizasyonu yapmaz. Özet alanında toplam kullanılan kapasite, mevcut limit, yükleme bedeli ve kredi. Kapasite göstergesi soyut oyun birimlerinin görselleştirmesidir; mevcut maksimum ve doluluk değerini kullanır, 12 örneği sabit değildir.

Taslak seçimler görev başlatılana kadar kaydı/ekonomiyi değiştirmemeli **eğer mevcut sistemin işlem modeli buna uygunsa**; gerçek ücretlendirme anı mevcut sistemden doğrulanır, değiştirilmez. Ekrandaki “kullanılırsa” açıklaması korunur ve varsa farklı ödeme zamanları açıkça gösterilir. Görev başlatma butonu mevcut doğrulama sonucuna göre aktif/pasif. Sıfır ekipman durumunda ekrandaki mevcut uyarı gösterilir. Kapasite sınırı, uyumluluk, kredi ve mevcut diğer şartlar mevcut doğrulama API'sine bağlanır; UI ikinci bir kural motoru değildir. Kullanıcı miktar değiştirince özet güncellenir; Doldur mevcut komutu kullanır, yeni otomatik ekipman tavsiye sistemi eklenmez. Bilgi paneli kapanınca taslak seçimler korunur.

### 23.4 Alt eylem alanı

Sabit alt bar 64–80 px, dar ekranda güvenli alanın üstünde. Geri, kısa seçim özeti ve Görevi Başlat. Form hataları hem ilgili kontrol yanında hem özet alanında gerekirse kısa şekilde görünür. Başlatma sırasında tekrar komut engellenir; mevcut görev başlatma başarısızsa hazırlık ekranı ve taslak korunur.

**Kabul:** önceki görev hazırlığı ekranındaki görev, araç, hava, gün saati, zorluk, ekipman adetleri, bilgi, doldur, kapasite, bedel ve geri/başlatma işlevlerinin tamamı karşılanır. Sıfır, tam kapasite, uyumsuz seçim, yetersiz kaynak ve geçerli seçim senaryolarında eski ve yeni ekran aynı sonucu verir. Mobil veya 720p düzeninde başlatma eylemi içerik arkasında kaybolmaz.

## 24. Mission Debriefing, Mission History ve Statistics

### 24.1 Görev sonuçları

Görev bitince ana sonuç, görev adı, puan ve varsa mevcut süre/ödül/gövde bilgileri. Başarı/başarısızlık metin ve renk/ikon ile ayrılır. Örnek görünüm: büyük sonuç başlığı, 2–4 özet kartı, mevcut sonuç ayrıntıları ve tek Üsse Dön düğmesi. Gerçek sonuç verisi yoksa ilgili kart gizlenir. Ödül veya hasar sonucu yeniden hesaplanmaz. Sonuç kaydı/ödül işlemi yalnızca mevcut oyun akışı tarafından uygulanır; sonuç ekranını tekrar açmak aynı ödülü yeniden vermemelidir.

### 24.2 Görev geçmişi

Tarih/üs günü, araç kimliği, görev adı, sonuç ve puan için ayrı sütunlar. Son kayıtlar varsayılan üstte, mevcut veri sırası gerekirse korunur. Başarı durumuna ve göreve göre filtre; çok kayıt için sayfalama veya yeniden kullanılan satırlar. Bir satır seçildiğinde kayıt destekliyorsa ayrıntı açılır. En iyi puanlar mevcut skor kaynağından okunur; yeni sıralama/ödül mekanizması eklenmez.

### 24.3 İstatistikler

Mevcut geçmişten güvenilir biçimde elde edilebilen genel oyuncu istatistikleri. Yeni istatistik tablosu veya oyun telemetrisi gerektiriyorsa ayrı iş olarak onaya sunulur. Henüz veri yoksa menüde gizlenebilir. Ekran görüntüsündeki örnek skorlar yalnızca mockup verisi, gerçek canlı kaynak değildir.

**Kabul:** görev sonuçları, en iyi puanlar ve geçmiş mevcut kayıtla eşleşir; boş geçmiş düzgün görünür; tekrar açma kayıt veya ödülü çoğaltmaz.

## 25. Settings, etkileşim, animasyon ve ses

Merkezi ayar ekranı: Ses, Görüntü, HUD, Kontroller ve varsa Erişilebilirlik sekmeleri. Mevcut ses seviyesi ve Düşük/Orta/Yüksek kalite seçenekleri korunur. HUD modları/renk/ölçek bölüm 6–7'ye göre bağlanır. Ayarların ne zaman uygulanacağı ve kalıcılığı mevcut sistemle uyumlu olmalıdır. Öneri: ses anlık, daha maliyetli grafik değişimleri mevcut uygulama kuralına göre; kaydedilmeyen ayar varsa geri dönüşte anlaşılır durum. Ayarların yeniden başlatma sonrası kalıcılığı test edilir. Yeni kısayollar ancak InputMap çakışma kontrolünden sonra atanır.

Pause menüsü mevcut duraklatma ve zaman davranışlarını korur; menüye girişin otomatik duraklatma etkisi teknik analizde belirlenir. ESC tüm HUD modlarında erişilebilir. Görevi bırakma ve kayıt üzerine yazma gibi işlemler onay ister. Kritik mesajlar yalnız renk veya sesle iletilmez.

Animasyon: hover 100–150 ms; panel/ekran geçişi 150–250 ms; yavaş sinematik kamera isteğe bağlı. Odak değişimi görsel olarak izlenebilir, klavye navigasyonu hover gerektirmez. Azaltılmış hareket ayarı arka plan hareketi ve uzun geçişleri kaldırır; işlevsel durum bilgisi kaybolmaz. Yeni menü sesleri lisansı doğrulanmış ve kısa olmalı; ses kapalıyken hiçbir temel bilgi kaybolmaz. Animasyonlar arayüzü bloklamamalı veya oyun komutlarını birden fazla tetiklememeli.

## 26. Godot ortak UI mimarisi ve teknik standartlar

### 26.1 Sahne ve dosya organizasyonu (öneri)

Gerçek proje yapısı önce çıkarılır. Aşağıdaki adlar yeni mimari önerisidir, mevcut dosyaların böyle olduğu varsayılmaz.

```text
ui/
  core/
    UITheme.tres
    UIRouter.gd
    UIStateAdapter.gd
    UISettingsAdapter.gd
  components/
    PrimaryButton.tscn
    StatusChip.tscn
    AircraftCard.tscn
    MissionCard.tscn
    CapacityBar.tscn
    QuantityControl.tscn
    InfoDrawer.tscn
    ConfirmDialog.tscn
    EmptyState.tscn
  screens/
    MainMenu.tscn
    CommandCenter.tscn
    Hangar.tscn
    AircraftMarketplace.tscn
    MaintenanceCenter.tscn
    MissionCenter.tscn
    MissionBriefing.tscn
    MissionDebriefing.tscn
    MissionHistory.tscn
    Statistics.tscn
    Settings.tscn
    PauseMenu.tscn
  previews/
    AircraftPreview.tscn
    MenuHangarBackground.tscn
  hud/
    ModernHUD.tscn
    HUDController.gd
    HUDTheme.tres
    ... (bölüm 8)
```

`Control` + anchor/container tabanlı tam ekran kök. Menü teması merkezi Theme resource; HUD kendi temasıyla aynı temel token yaklaşımını paylaşır. UIRouter mevcut sahne geçiş sistemi varsa adaptör olarak çalışır; gereksiz ikinci global navigasyon altyapısı kurulmaz. Tek bir ekran kabuğu (üst şerit, navigasyon, içerik) komuta merkezi alt ekranları tarafından yeniden kullanılır. Modal diyalog ve overlay katmanları tanımlı z-index/input önceliğine sahip olur. Görsel önizlemeler veri ve kayıt nesnelerine yazmaz.

### 26.2 Kavramsal veri sözleşmeleri

| Görünüm modeli | Görüntülenen veri grupları | Mevcut kaynak (doğrulanacak) |
|---|---|---|
| SaveSummary | kayıt durumu, üs günü, kredi, kapasite | Save / Base sistemi |
| FleetSummary | hazır, bakımda, tedarikte, toplam | Filo sistemi |
| AircraftView | araç/model ID, isim, durum, gövde, mevcut nitelikler, asset referansı | Filo + araç kataloğu |
| OrderView | model, fiyat, teslimat, uygunluk ve neden | Tedarik / ekonomi |
| MaintenanceView | araç, kalan gün, mevcut hasar | Bakım sistemi |
| MissionView | görev ID, isim, açıklama, derece, önizleme, varsa geçmiş skor | Görev kataloğu / geçmiş |
| BriefingDraft | seçilen görev/araç kimlikleri, mevcut ortam seçenekleri, ekipman seçimleri, doğrulama özeti | Mevcut görev hazırlığı |
| ResultView | görev/araç kimliği, sonuç, puan, varsa ödül ve süre | Sonuç / geçmiş |
| SettingsView | ses, grafik, HUD, kontrol ayarları | Mevcut ayarlar |

Alanlar kavramsaldır; kodda bu isimlerin varlığı varsayılmaz. UI yalnızca sunum formatı ve geçici seçim durumunun sahibidir. Kaynak veri değişimleri sinyal/olay ile iletilir; değerler ekran açılışında alınır, yalnız gerektiğinde yenilenir. Para, gün, kapasite ve kayıt değişiklikleri tek yetkili mevcut hizmet üzerinden yapılır. UI komutu sonucu başarılı/başarısız olarak ele alınır; UI görünümü işlem tamamlanmadan sahte başarı göstermemelidir. Eksik alan `—` veya gizleme ile ele alınır.

### 26.3 Responsive yerleşim ve giriş

| Referans | Menü davranışı |
|---|---|
| 1920×1080 ve üstü | Tam dashboard, üç sütunlu briefing, büyük hangar önizlemesi |
| 1366×768 / 1280×720 | Daraltılmış navigasyon, kısa başlıklar, içerik scroll, briefing gerekirse iki sütun veya sekme |
| Ultrawide | İçerik için azami genişlik; arka plan tam ekran; ana eylemler fazla uzaklaşmaz |
| 4K | Ölçeklenebilir font/ikon ve container; gerekirse kullanıcı UI ölçeği |
| Tablet/mobil (gelecek) | Yatay yön, safe area, sekmeli briefing, büyük dokunma hedefi, hover alternatifi |

Breakpoints gerçek Godot viewport boyutlarına göre seçilir; belirtilen çözünürlükler test örneğidir, sabit piksel bağımlılığı değildir. UI ölçeği önerisi %75–150; HUD ve menü ölçekleri ayrılabilir. Metin kesilmemeli, Türkçe uzun etiketler satır kırabilmeli. Kullanıcı fare, klavye, ileride dokunma ile aynı temel eylemlere ulaşabilmeli. Tablet/mobil dağıtım veya dokunma desteği bu fazda tamamlanmış kabul edilmez.

### 26.4 Performans, asset ve hata toleransı

Menü/önizleme sahneleri gerektiğinde yüklenir. Seçilmeyen modeller render edilmez; viewport kapalı ekranda güncellenmez. Büyük görseller gerektiğinde küçültülmüş thumbnail kullanır. Uzun geçmiş listeleri sanallaştırılabilir veya sayfalanabilir. Her karede JSON okuma, sahne yaratma veya tüm kart listesini yeniden kurma yapılmaz. Düşük grafik kalitesi ve 3D önizleme hatası için statik fallback. Geçiş sırasında giriş kilidi kısa ve geri alınabilir olmalı; uzun yüklemede durum mesajı. FPS/frame time, menü açılışı, model geçişi ve bellek kullanımı aynı donanım/ayarlarla önce-sonra ölçülür. Asset lisansları, font lisansları ve kullanılan görsel kaynaklar dağıtımdan önce doğrulanır; mevcut 3D varlıkların kullanım hakkı varsayılmaz.

## 27. Birleşik uygulama yol haritası

Her faz bağımsız Git commit, doğrulanabilir ekran görüntüsü, test sonucu ve geri dönüş noktası ile tamamlanır. Yeni ekranlar doğrulanmadan eskileri silinmez; mevcut kayıtların yedeği alınır. Faz numaraları UI çalışmasına özeldir, oyun sürüm numarası değildir.

| Faz | İş | Bağımlılık | Çıkış kriteri |
|---|---|---|---|
| UI-00 | Kaynak kod/sahne/InputMap/veri/kayıt envanteri; baseline | Yok | Eski akış ve API eşleme raporu, güvenli geri dönüş |
| UI-01 | Tema, font, ikon, buton, ortak kart ve navigasyon kabuğu | UI-00 | Ortak bileşen durumları, 720p/1080p testi |
| UI-02 | Sinematik ana menü | UI-01 | Devam, yeni oyun, çıkış ve ayar bağlantıları korunmuş |
| UI-03 | Komuta merkezi | UI-01, UI-02 | Filo/kredi/gün/kapasite eşleşmesi ve gün ilerleme testi |
| UI-04 | 3D hangar ve araç seçimi | UI-03 | Seçili araç, filtre ve önizleme fallback testi |
| UI-05 | Görev merkezi | UI-03 | Mevcut görevler kartlardan erişilebilir |
| UI-06 | Briefing, ekipman ve ortam seçimi | UI-04, UI-05 | Bütün mevcut doğrulamalar ve başlatma akışı korunmuş |
| UI-07 | Modern Military HUD (HUD-01–07 alt fazları) | UI-01; briefing entegrasyonu için UI-06 | Bölüm 11 kabul kriterleri |
| UI-08 | Sonuç, geçmiş, mevcut istatistikler | UI-03, UI-06 | Sonuç ve kayıt tutarlılığı, tekrar ödül yok |
| UI-09 | Tedarik ve bakım merkezi | UI-03, UI-04 | Sipariş/bakım/gün geçişi regresyon testi |
| UI-10 | Merkezi ayarlar, ses, animasyon ve ekran geçişleri | UI-01'den itibaren altyapı; tüm ekranlar | Ayarlar kalıcı, giriş ve geçişler tutarlı |
| UI-11 | Responsive, erişilebilirlik, performans ve bütünleşik test | Önceki fazlar | Bölüm 28 testleri ve açık sorun raporu |

Ayar ekranının temel ses/görüntü ve geri navigasyon işlevleri UI-02'de kullanılabilir olmalı; UI-10 bunların son bütünleştirme ve görsel iyileştirme aşamasıdır. Benzer biçimde eski tedarik/bakım işlevlerine UI-09 tamamlanana kadar erişim korunur. HUD çalışması ayrı geliştirilebilir, ancak ana uçtan uca test UI-06 ile bütünleştirilir.

## 28. Birleşik kabul kriterleri ve test matrisi

Aşağıdakiler tasarım hedefidir, gerçekleştirilmiş test sonucu değildir. HUD'a özel detaylı testler bölüm 11'de devam eder.

| Test ID | Senaryo | Beklenen sonuç |
|---|---|---|
| UX-01 | Geçerli kayıtla açılış | Devam edilebilir, özet mevcut kayıtla aynı |
| UX-02 | Kayıt yok / bozuk kayıt | Uygun boş/hata durumu, veri uydurulmaz |
| UX-03 | Yeni oyun ve iptal | Kayıt etkisi açık, iptal durum değiştirmez |
| UX-04 | Komuta merkezi / üs günü | Sayılar eşleşir, tek gün komutu tek kez çalışır |
| UX-05 | Filo seçimi ve bakım durumu | Araç kimliği doğru, mevcut uygunluk korunur |
| UX-06 | Eksik model / düşük kalite | Statik fallback, navigasyon ve seçim çalışır |
| UX-07 | Tedarik kapasitesi ve kredi | Önceki kurallar korunur, tekrar işlem yok |
| UX-08 | Bakım ve teslimat sonrası gün | Tüm paneller güncel ve tutarlı |
| UX-09 | Görev seçimi, geri, tekrar giriş | Geçerli seçimler korunur; görev otomatik başlamaz |
| UX-10 | Briefing doğrulaması | Sıfır/tam kapasite, geçersiz ve geçerli durumlar eski akışla eşleşir |
| UX-11 | Hava/gün saati/zorluk | Mevcut değerler doğru bağlanır; etkisiz seçenek açıklaması korunur |
| UX-12 | Görev başlat / iptal / sonuç | Tek görev instance'ı; mevcut kayıt ve ödül davranışı aynı |
| UX-13 | Görev geçmişi | Filtre, boş durum, uzun liste ve skor tutarlılığı |
| UX-14 | Ayarlar ve yeniden başlatma | Mevcut ayarlar korunur; yeni tercihlerin kalıcılığı doğrulanır |
| UX-15 | ESC, klavye ve fare | Odak sırası ve modal önceliği doğru; H yardım korunur |
| UX-16 | 720p, 1080p, 1440p, ultrawide, 4K | Kesilme/örtüşme yok; birincil eylemler erişilebilir |
| UX-17 | Ölçek %75/100/150 | Yazı okunabilir; ikincil içerik katlanır veya kaydırılır |
| UX-18 | Renk/kontrast ve hareket | Durum sadece renge bağlı değil; azaltılmış hareket çalışır |
| UX-19 | HUD standart ve diğer modlar | Bölüm 11; standart HUD kaplama hedefi ≤ %10 |
| UX-20 | Önce/sonra performans | Aynı sahne ve donanımda ölçüm; HUD medyan frame time artışı hedef ≤ %5 |
| UX-21 | Kayıt uyumluluğu | Eski kayıt yüklenir; format ve oyun değerlerinde beklenmeyen değişiklik yok |

### 28.1 Kabul kapısı

- [ ] Yeni ekranın eski işlev eşleme listesi tamamlandı.
- [ ] Ana akış: ana menü → üs → araç/görev seçimi → hazırlık → uçuş → sonuç → üs çalışıyor.
- [ ] Eski kayıttaki durum yeni ekranlarda doğru görüntüleniyor; ekran gezintisi tek başına ekonomi/gün/hasar değiştirmiyor.
- [ ] 720p ve 1080p ekran görüntüleri, klavye/fare testleri ve hata durumları raporlandı.
- [ ] 3D önizleme performansı ölçüldü; düşük kalite fallback doğrulandı.
- [ ] Kalan açık sorunlar, uygulanmayan opsiyonel özellikler ve geri dönüş yolu belgelendi.
- [ ] Kullanıcı kabulü alındıktan sonra eski UI'ın kaldırılması için ayrı karar verildi.

## 29. AI kodlama aracına genel uygulama talimatları

Bu belgeyi GDD, TDD ve ROADMAP ile birlikte oku. Önce kaynak kodu analiz et; varsayımsal sınıfları gerçekmiş gibi kullanma. Mevcut oyun mantığını UI yenilemesi bahanesiyle refactor etme.

İlk teslimat kod değil, **UI-00 teknik analiz raporu** olmalıdır:

1. Mevcut Godot sürümü, ana sahneler, scriptler, ekran geçişleri ve InputMap listesini çıkar.
2. Her eski ekranın eylem, veri kaynağı, sinyal, doğrulama ve kayıt etkisini tabloya yaz.
3. Önerilen yeni ekranlarla mevcut ekranları eşleştir; değişecek/yeni dosyaları belirle.
4. Kullanılabilir 3D modeller, hangar sahnesi, thumbnail ve mevcut ayar altyapısını incele.
5. Çelişen GDD/TDD/ROADMAP hükümlerini ve eksik veri/asset/bağımlılıkları raporla.
6. Baseline ekran görüntüleri, test kayıtları, performans ölçüm yöntemi ve Git geri dönüş noktasını belirt.
7. Yalnızca UI-01 için uygulanabilir küçük bir değişiklik planı sun ve kullanıcı onayı al. Onay olmadan uygulamaya başlama.

Sonraki fazlarda önce küçük plan; sonra onaylı değişiklik, test ve rapor. Mevcut UI ile yeni UI'ın karşılaştırılabileceği geçici geçiş mekanizması önerilir; bu mekanizma mevcut kayıt formatını gereksiz değiştirmemelidir. Gerçek veri yoksa üretim ekranında mock değer kullanma. Sadece izole prototip/test fixture içinde açıkça işaretlenmiş örnek değer kullanılabilir. UI iyileştirmesi adı altında yeni ekonomi, oyun dengesi, uçuş, hedefleme veya savunma hesapları ekleme.

Her faz sonunda rapor: değişen dosyalar; tamamlanan test ID'leri; başarısız/çalıştırılamayan testler; önce/sonra ekran görüntüleri; performans ölçümleri varsa sonuçları; bilinen sınırlamalar; geri dönüş adımları; sonraki faz önerisi. Test yapılmadıysa başarılı sayma. Eski ekranların kaldırılması son kullanıcı kabulünden sonra ayrı değişiklik olarak yapılır.

## 30. Açık kararlar ve değişiklik kaydı

| Açık konu | Karar yöntemi |
|---|---|
| Mevcut Godot sürümü ve sahne yolları | UI-00 kaynak envanteri |
| 3D hangar asset'lerinin yeniden kullanılabilirliği | Varlık ve lisans kontrolü; statik fallback |
| Yeni menü navigasyonunun mevcut kayıt akışıyla ilişkisi | Eski eylem/veri eşleme ve regresyon testi |
| İstatistik ekranının veri kapsamı | Var olan geçmiş alanlarının incelenmesi |
| Önizleme hava/gün saati değişimi | Performans ve mevcut veri desteği; opsiyonel |
| Menü UI ölçeği ve breakpoint ayrıntıları | 720p/1080p ve gerçek kullanıcı testi |
| Mobil giriş, cihaz performansı | Sonraki platform fazı |
| %10 HUD alanı ve %5 frame time hedefi | Gerçek önce/sonra ölçümleri |

**v1.0:** Modern Military HUD, dört görünüm modu, renk temaları, Godot HUD bileşenleri ve test standartları.

**v2.0:** v1.0 HUD bölümleri korundu; ana menü, komuta merkezi, hangar, tedarik, bakım, görev merkezi, görev hazırlığı/ekipman, sonuç/geçmiş, ortak ayarlar, tasarım sistemi, birleşik mimari ve kabul planı eklendi. Önceki HUD fazları `HUD-01–07`, bütünleşik UI fazları `UI-00–11` olarak ayrıldı.

**Uygulama durumu:** Bu belge bir tasarım ve uygulama şartnamesidir. Godot kaynak kodu değiştirilmedi, çalıştırılmadı ve test edilmedi. Örnek ekran değerleri ve tasarım ölçüleri doğrulanmış teknik sonuç değildir.
