# Air Force Commander — Oyun Kuralları (Kural Kağıdı)

**Sürüm:** 0.1 taslak | **Tarih:** 2 Aralık 2026 | **Durum:** Önerilen başlangıç değerleri; oyun testinde ayarlanacak

Bu doküman GDD'deki soyut kuralları somutlaştırır. Tüm sayılar kurgusal ve oyun içi birimlerle verilmiştir. Gerçek mühimmat, hedef, menzil veya performans verisi değildir. Değerler `data/` altındaki JSON dosyalarında tutulur, koda gömülmez.

**2D görünümün kaldırılması (1.5, 4 Aralık 2026):** Oyun yalnızca 3D'dir. Eski bölümlerde 2D çizime, 2D kameraya ve sprite/siluete ilişkin maddeler (§10 kamera ve kontroller, §11 araç seçimi, nesne çizimleri, §39–41'deki 2D görseller) tarih kaydıdır; güncel görünüm ve komutlar §42'dedir. Kurallar ve sayılar geçerliliğini korur. `data/` içindeki yalnızca 2D çizime ait alanlar (renkler, `visual.shape`, 2D kamera ayarları, `debug_settings`, `instrument_display` içindeki `cruise_altitude`/`climb_rate`) artık kullanılmaz.

## 1. Zaman
- Oyun zamanı saniye cinsinden ölçülür. Gerçek kare hızından bağımsızdır.
- Hızlar: duraklatma, 1x, 2x, 5x.
- Görev süre sınırı: **15 dakika oyun zamanı**.

## 2. Hava aracı (TB2 benzeri kurgusal araç)
| Alan | Değer |
|---|---|
| Can (HP) | 100 |
| Enerji | 100 (her uçakta; dolu depo) |
| Hareket | 40 birim/sn, 1x hızda (0.0.3: görünür test için 1 birim/sn değerinden yükseltildi, `data/aircraft.json`) |
| Enerji tüketimi | Havadayken `energy_per_second`; uçağın uçuş süresine göre (§34 "Uçuş değerleri") |
| Ekipman kapasitesi | 12 yuva, `data/aircraft.json` → `equipment_slots` (hafif=1, standart=2, ağır=3 maliyet) |

- Enerji 20'nin altına düşerse araç otomatik olarak **RETURNING** durumuna geçer ve üsse döner.
- Enerji 0 olursa araç **DISABLED** olur ve görev başarısız sayılır.
- Üsse inişte enerji ve mühimmat yeniden yüklenir (§17).

## 3. Mühimmat sınıfları
> **1.7 ile değişti:** menziller §52'dedir (üretici değerinden türetilir), hava savunması §55'tedir. Aşağıdaki tablo ve "600" cümlesi 1.6 ve öncesinin kaydıdır.

| Sınıf | Hasar | Temel isabet şansı | Menzil | Kapasite maliyeti |
|---|---|---|---|---|
| Hafif | 30 | %85 | 360 | 1 |
| Standart | 60 | %80 | 500 | 2 |
| Ağır | 100 | %70 | 640 | 3 |

Ağır mühimmatın menzili hava savunma menzilinden (600) uzundur: 600–640 birim arasından savunmaya güvenle ateş edilebilir.

- Her atış bir hedef gerektirir ve atış sonrası mühimmat tükenir. Yeniden yükleme yalnızca üste yapılır (§17).
- Görev içinde atış için araç hedefe **menzil içinde** olmalıdır. Menzil mühimmata göre değişir (`data/munitions.json` → `range`).

## 4. İsabet kuralı
- İsabet şansı = mühimmat temel şansı + hava durumu değiştiricisi.
- Hava durumu değiştiricisi: açık hava 0, alternatif koşul (bulutlu) −5.
- Rastgelelik, görev seed'inden üretilen RandomNumberGenerator ile belirlenir. Aynı seed ve aynı komutlarla sonuç aynı çıkar.
- Oyuncuya sonuç açıkça gösterilir: "İsabet" veya "Iska" ve hasar miktarı.

## 5. Yer nesneleri
| Nesne | Maksimum can | Not |
|---|---|---|
| Depo | 100 | Hedef sayılır |
| Komuta tesisi | 150 | Hedef sayılır |
| Radar | 60 | Hedef sayılır |

Hasar durumu, can yüzdesine göre:
- Sağlam: %75 ve üzeri
- Hafif hasarlı: %50–%74
- Orta hasarlı: %25–%49
- Ağır hasarlı: %1–%24
- Devre dışı: 0

## 6. Hava savunması (tek rakip nesne)
> **1.8 ile değişti:** tek savunma yerine beş katman vardır; güncel değerler ve kurallar §55'tedir. Aşağıdaki sayılar 1.7 ve öncesinin kaydıdır.

| Alan | Değer |
|---|---|
| Can | 80 |
| Menzil | 600 birim |
| Atış aralığı | 10 sn oyun zamanı |
| İsabet şansı | %65 |
| Hasar (araca) | 30 |

- Hava savunması devre dışı olduysa (0 can) ateş etmez.
- Araç menzilde değilse ateş etmez.

## 7. Görev başarı koşulu
- **Başarı:** Üç yer nesnesinin tamamı devre dışı olur VE araç 15 dakika içinde hayatta kalıp üsse döner.
- **Başarısızlık:**
  - Araç can 0 ile düşer.
  - Enerji 0 olur.
  - Süre dolar (15 dakika).
  - Oyuncu görevi terk eder.
- Başarılı görevde puan: devre dışı bırakılan her nesne için 100 puan, hayatta kalma bonusu 50 puan, kalan enerji başına 1 puan.

## 8. Test için kabul kriterleri (0.0.6'dan itibaren)
- Aynı seed ve aynı komut dizisi, iki kez çalıştırıldığında aynı sonucu verir.
- Her sınıf mühimmatın hasarı ve maliyeti kataloğa göre doğru uygulanır.
- Hava savunması menzil dışındayken ateş etmez.
- Başarı ve başarısızlık koşulları her biri için en az bir otomatik testte doğrulanır.

## 9. Açık konular
- Hava durumu değerlerinin dengesi test sonrası belirlenecek.
- Sayısal değerler ilk oynanış testinde ayarlanacak; bu doküman o zaman güncellenecek.

## 10. Harita ve kamera (0.0.2)
Değerler `data/maps.json` ve `data/game_settings.json` içindedir.
- Harita: Island-01, 2048×2048 birim, ada şekli seed (1001) ile üretilir, arazi dekoratiftir.
- Kamera kaydırma hızı: 600 birim/sn (zoom 1x'te; yakınlaştıkça ekran hızı sabit kalır).
- Zoom: başlangıç 0.6, en az 0.35, en çok 2.0, tekerlek adımı ×1.1; imlecin altındaki nokta sabit kalır.
- Kamera harita sınırlarının dışına çıkmaz.
- Kontroller: WASD/ok tuşları kaydırma, orta fare tuşu sürükleme, tekerlek veya `=` / `-` zoom.

## 11. Seçim ve hareket (0.0.3)
- Sol tık: araca tıklanırsa seçilir, boşluğa tıklanırsa seçim kalkar. Seçim alanı araç boyutunun 1,3 katıdır; uzaklaştırınca ekranda en az 24 piksel (`select_min_screen_radius`).
- Sağ tık: araç seçiliyse tıklanan noktaya hareket komutu. Hedef harita sınırları içinde olmalı, dışındaysa komut reddedilir.
- Araç düz çizgide sabit hızla gider; hedefe varınca READY durumuna döner. Zaman çarpanı (2x, 5x) 0.0.9'da eklenecek.
- Enerji tüketimi ve enerji kuralları henüz uygulanmıyor.

## 12. Yer nesneleri: yerleşim ve hasar durumu (0.0.5)
Değerler `data/ground_targets.json` ve `data/missions.json` (`object_spawns`) içindedir.
- Hasar durumu **tam** can yüzdesinden hesaplanır, yuvarlama yoktur: ≥%75 sağlam, ≥%50 hafif, ≥%25 orta, kalan (can > 0) ağır, can 0 ise devre dışı. Örnek: 150 canlı nesnede 112 can = %74,67 → hafif hasarlı.
- Devre dışı nesne hasar almaz. Oyunda onarım yoktur.
- Durumlar renk dışında da ayırt edilir: çatlak çizgisi sayısı artar, devre dışı iken büyük çarpı çizilir. Can çubuğu ve "ad can/maks" yazısı nesnenin üstünde görünür.
- Island-01 yerleşimi: Depo (800, 1150), Komuta tesisi (1250, 800), Radar (1350, 1200).

## 13. Ekipman, hazırlık ve atış (0.0.6)
Değerler `data/munitions.json`, `data/aircraft.json` ve `data/game_settings.json` içindedir.
- Mühimmat sınıfları §3'teki tabloyla aynıdır (hafif 30/%85/1, standart 60/%80/2, ağır 100/%70/3). Aynı sınıftan birden fazla alınabilir; toplam maliyet araç kapasitesini (`equipment_slots`, 12) aşamaz.
- Hazırlık ekranında en az bir mühimmat seçilmelidir. Varsayılan yükleme (hazırlık ekranı olmadan doğrudan görev açılırsa): 1 standart + 1 hafif.
- Atış: araç seçili, alttaki panelden bir mühimmat seçili ve araç hedefe seçili mühimmatın menzili (`range`) kadar veya daha yakınken yer nesnesine **sağ tık**. Boşluğa sağ tık hareket komutudur.
- Reddedilen atış (menzil dışı, mühimmat yok, hedef devre dışı, mühimmat seçilmemiş) mühimmat harcamaz.
- **Varsayılan mühimmat (1.9, kullanıcı isteği, 7 Aralık 2026):** görev başında, yükleme değişince ve ikmalden sonra seçim yoksa mühimmat çubuğundaki ilk mühimmat seçili gelir. Oyuncu istediği zaman başkasını seçebilir. Seçili mühimmat biterse eldeki ilk mühimmata geçilir; hiç mühimmat kalmayınca seçim kalkar.
- **Geçici (0.0.7'ye kadar):** isabet şansı henüz uygulanmıyor, her atış isabet eder ve tam hasar verir. Hava durumu değiştiricisi ve seed'li rastgelelik 0.0.7'de gelecek.
- Mühimmat biterse seçim kalkar. Yeniden yükleme yalnızca üste yapılır (§17).

## 14. Seed, isabet zarı ve olay kaydı (0.0.7)
Değerler `data/game_settings.json` (`mission_seed`) ve `data/munitions.json` (`base_hit_chance`) içindedir.
- **Seed:** `mission_seed` 0 ise görev başında saatten bir seed üretilir; sabit bir sayı (1 ve üstü) yazılırsa her görev aynı seed ile başlar. Seed görev başında ekranda gösterilir ve olay kaydına yazılır.
- **İsabet zarı:** isabet şansı = mühimmat temel şansı + hava değiştiricisi, 0–100 arasına sıkıştırılır. [0,100) aralığında bir zar atılır; zar şanstan **küçükse** isabet, eşit veya büyükse ıska. Örnek: hafif (%85) için 84,99 isabet, 85,0 ıskadır.
- Iska'da mühimmat harcanır, hasar 0'dır. Reddedilen atışta (menzil dışı vb.) zar atılmaz ve mühimmat harcanmaz.
- Hava değiştiricisi şimdilik 0 (açık hava). Bulutlu −5 değeri hava seçenekleriyle 0.0.9'da bağlanacak.
- **Aynı seed + aynı komut dizisi = aynı sonuçlar.** Rastgelelik yalnızca görev seed'inden üretilir.
- **Olay kaydı:** oyun zamanı, nesne kimliği, olay türü ve veri tutulur (mission_started, move_command, move_rejected, state_changed, attack, attack_rejected, target_disabled). Görev kapanınca `user://last_mission_log.json` dosyasına yazılır (Windows: `%APPDATA%\Godot\app_userdata\Air Force Commander\`). Oyun zamanı şimdilik gerçek süredir, `GameClock` 0.0.9'da gelecek.

## 15. Hava savunması ve araç canı (0.0.8)
> Savunma değerleri ve yerleşimi 1.8'de değişti (§55); atış kuralı geçerlidir.

Değerler `data/air_defense.json` ve `data/aircraft.json` içindedir; yerleşim `data/missions.json` (`air_defense_spawns`).
- **Savunma değerleri (§6 ile aynı):** can 80, menzil 600, atış aralığı 10 sn, isabet şansı %65 (0.3'te 50'den yükseltildi), araca hasar 30. Island-01'de (1000, 1000) konumunda tek savunma vardır.
- **Atış kuralı:** yeniden dolum 0 olunca ve araç menzildeyse (≤ 600) savunma ateş eder; zar şanstan küçükse isabet (aynı zar kuralı: §14). Görev başında ilk atış 10 sn sonradır. Menzil dışındayken savunma "hazır" bekler. Araç menzile girince önce kilitlenir (§31, 3 sn), sonra ateş eder ve süre yeniden başlar.
- Devre dışı savunma ateş etmez. Devre dışı araca ateş edilmez.
- Savunmanın zarları ayrı bir rastgelelik akışındandır (`mission_seed` ^ sabit tuz), böylece oyuncunun atış sonuçları savunmanın atış zamanından etkilenmez.
- Araç canı 100. Can 0 olunca araç DEVRE DIŞI olur: hareket edemez, atış yapamaz. (Görevin başarısız sayılması 0.1.0'da bağlanacak.)
- Oyuncu savunmaya diğer yer nesneleri gibi ateş edebilir (sağ tık, mühimmat menzili). Savunma 80 canlıdır; hasar durumları §5'teki eşiklerle aynıdır. Savunma, üç yer hedefinden biri sayılmaz.
- Okunabilirlik: kırmızı menzil halkası, can çubuğu ve "Aktif — yeniden dolum N sn / atışa hazır / Devre dışı" yazısı.
- Zaman: savunma oyun zamanıyla ilerler. Duraklatma ve 2x/5x 0.0.9'da `GameClock` ile bağlanacak.

## 16. Hava durumu ve zaman kontrolü (0.0.9)
Değerler `data/weather.json` ve `data/game_settings.json` (`start_weather_id`, `time_modes`, `time_settings`) içindedir.
- **Hava seçenekleri:** Açık (isabet değiştiricisi 0) ve Bulutlu (−5, §4 ile aynı). Hazırlık ekranında görev başında seçilir, görev boyunca sabittir. Bulutlu görünümde dünya hafif grileşir ve yarı saydam bulutlar görünür; arayüz etkilenmez.
- Değiştirici yalnızca oyuncunun atışlarına uygulanır (§14); hava savunmasının %65 isabeti hava durumundan etkilenmez.
- **Zaman modları:** duraklat, 1x, 2x, 5x (`time_modes`). Düğmeler sağ üstte; klavye: Boşluk duraklat/devam, 1 = 1x, 2 = 2x, 3 = 5x.
- **Başlangıç hızı (1.9, kullanıcı isteği, 7 Aralık 2026):** görev 2x hızla başlar (`time_settings.start_multiplier`, `time_modes` içinden biri olmalı). Oyuncu istediği zaman değiştirebilir.
- **Üsse dönüşte 5x (1.9, kullanıcı isteği, 7 Aralık 2026):** uçak üsse dönüş rotasına girince (üs veya pist komutu ya da otomatik dönüş, §25) oyun saati `time_settings.return_multiplier` (5) hızına geçer; değer `time_modes` içinden biri olmalı. Uçak park edince, başka bir komutla veya elle yönlendirmeyle dönüşten çıkınca ya da düşünce önceki hıza döner. Oyuncu dönüş sırasında hızı değiştirdiyse onun seçimi kalır. Duraklatılmışken ya da hız zaten 5x iken değişiklik yapılmaz.
- **Duraklatma:** oyun zamanı ilerlemez (araç hareketi, savunma yeniden dolumu durur). Arayüz, kamera (pan/zoom) ve hareket komutu verme çalışır; komut duraklatma kalkınca uygulanır. **Duraklatmada atış yapılamaz** ("Oyun duraklatıldı").
- **Çarpan yalnızca GameClock'ta uygulanır:** gerçek kare süresi oyun adımlarına bölünür (`max_step_seconds` = 0,1 sn). Böylece sonuçlar kare hızından bağımsızdır. Tek karenin gerçek süresi `max_frame_seconds` (0,5 sn) ile sınırlanır; daha uzun takılmalarda aradaki süre oyuna yansımaz.
- Ekrandaki "Süre" oyun zamanıdır (2x'te iki kat hızlı akar). Olay kaydı oyun zamanını kullanır.
- Kamera kaydırma ve zoom gerçek zamanlıdır, hızdan etkilenmez.

## 17. Enerji ve görev sonucu (0.1.0, iş paketi 2)
Değerler `data/aircraft.json` (`energy`, `energy_per_second`, `low_energy_threshold`), `data/maps.json` (`base_radius`) ve `data/game_settings.json` (`scoring`) içindedir.
- **Enerji (yakıt):** 100. Araç **havadayken** uçuş süresine göre enerji harcar (TB2 saniyede ~0,083) (`energy_per_second`, oyun zamanı). Havada = hareket ediyor veya üs dairesi dışında bekliyor. Üste beklerken ve duraklatmada azalmaz.
- **Üste ikmal:** uçuş üs dairesi içinde bitince enerji tamamen dolar ve mühimmat hazırlıkta seçilen yüklemeye tamamlanır. İkmal **10 sn** oyun zamanı sürer (`service_seconds`); bu sırada araç hareket edemez ve atış yapamaz, süre bitince enerji ve mühimmat birlikte dolar. Duraklatmada ikmal ilerlemez. Hedefler bitmişse üse iniş anında görev başarılıdır, ikmal beklenmez. Can onarılmaz. Üssün üzerinden durmadan geçmek ikmal sayılmaz.
- **Otomatik dönüş:** enerji 20'nin altına inince araç RETURNING durumuna geçer ve üsse gider; bu sırada komut kabul etmez. Üsse varınca hazır olur. 20 enerji TB2 ile ~9.600 birimlik yola yeter; araç bundan uzaktayken eşiği geçerse düşer.
- **Hareket halinde atış:** araç hareket ederken veya üsse dönerken de menzildeki hedefe ateş edebilir; atış hareketi durdurmaz.
- **Enerji 0:** araç, enerjisinin yettiği son noktada DEVRE DIŞI kalır; görev başarısızdır.
- **Üs:** Island-01'de (1024, 1450), yarıçap 60. Araç bu daire içindeyken "üste" sayılır; harita üzerinde işaretlidir.
- **Başarı:** üç yer hedefinin tamamı devre dışı VE araç hayatta, hazır durumda ve üste (süre sınırı içinde). Hava savunması hedef sayılmaz.
- **Başarısızlık nedenleri:** araç düştü (can 0), enerji bitti, süre doldu (900 sn oyun zamanı = 15 dk), oyuncu "Görevi Bırak"ı onayladı (onay penceresi açıkken oyun durur, vazgeçilince önceki hıza döner). İlk gerçekleşen koşul görevi bitirir. Süre tam dolduğu anda araç hedefler bitmiş şekilde üsteyse görev başarılıdır.
- **Puan (yalnızca başarıda):** devre dışı hedef × 100 + hayatta kalma bonusu 50 + son inişteki (ikmalden önceki) enerji × 1 (tam sayıya aşağı yuvarlanır). Başarısız görevde puan 0.
- **Sonuç ekranı:** başarı/başarısızlık ve nedeni, süre, kalan can, kalan enerji, devre dışı hedef, kullanılan ekipman, puan ve seed. Seçenekler: Tekrar Dene (aynı yükleme ve hava, yeni görev), Hazırlığa Dön, Ana Menü.
- **Uçuş süresi (uçağa göre güncel değerler §34 "Uçuş değerleri"nde):** 1.9'da gerçek havada kalışa göre yeniden oranlandı (kullanıcı kararı). Bir sorti: TB2 1200 sn, ANKA 1549 sn, Akıncı 1386 sn, ANKA-3 894 sn, Kızılelma 490 sn, AKSUNGUR 2000 sn, MQ-9B 1789 sn, Wing Loong II 1265 sn, Global Hawk 1600 sn, Valkyrie 715 sn.

## 18. Ses efektleri (0.1.0)

- Sesler dosya değil, kodla üretilir. Tanımlar `data/sounds.json` içindedir; her ses parçalardan oluşur (dalga: sine/square/triangle/noise, başlangıç-bitiş frekansı, süre, seviye, sönme: linear/none). 15 ses: click, select, move, launch, hit, miss, explosion, defense_fire, aircraft_hit, aircraft_down, warning, lock_on, success, failure, error.
- Genel ayarlar `game_settings.json` → `audio_settings`: `master_volume_db` (−6), `voices` (8 eşzamanlı kanal), `mix_rate` (22050).
- Ses yalnızca geri bildirimdir; oyun sonucunu ve görev seed'ini etkilemez. Gürültü, ses kimliğinden türetilen sabit seed kullanır.
- **M** tuşu sesi kapatır/açar (tüm ekranlarda).
- **F11** tam ekranı açar/kapatır (tüm ekranlarda; seçim saklanmaz).
- Olay → ses: düğme=click, araç seçimi=select, hareket=move, isabet=hit, ıska=miss, geçersiz komut=error, nesne yıkıldı=explosion, hava savunma ateşi=defense_fire (+aircraft_hit), araç devre dışı=aircraft_down, enerji düşük/üsse dönüş=warning, sonuç ekranı=success/failure.

## 19. Menzil halkaları (0.2)
- Araç seçiliyken, elde bulunan her mühimmat türü için menzil halkası çizilir; seçili mühimmatınki kalın ve parlak, diğerleri soluktur. Biten mühimmatın halkası gösterilmez. Renk: `aircraft.json` → `visual.range_color`.

## 20. Görevler (0.2)
> **KARİYER-6** — Bu bölümdeki eski görev veya harita içeriği kaldırıldı. Genel oyun kuralları geçerliliğini korur. Güncel liste için §97’ye bakın.

Değerler `data/missions.json` içindedir; başlangıçta seçili görev `game_settings.json` → `start_mission_id`. Yerleşimler artık haritada değil görevdedir (§12 ve §15'teki yerleşimler "2. Üç Hedef" görevine aittir).
- Tek görev türü vardır: görevdeki tüm yer hedeflerini devre dışı bırak ve üsse dön (§7). Savunmalar hedef sayılmaz.
| Görev | Hedefler | Hava savunması | Süre |
|---|---|---|---|
| 1. İlk Sorti | depo, radar | yok | 900 sn |
| 2. Üç Hedef | depo, komuta, radar | 1 | 900 sn |
| 3. Korunan Komuta | komuta, radar, depo | 2 | 900 sn |

## 21. Sis ve keşif (0.2)
Değerler `data/missions.json` (`fog_zones`), `data/aircraft.json` (`sensors`) ve `game_settings.json` (`fog_settings`) içindedir.
- Görevin hedef bölgesi başta sisle kaplıdır. Sis altındaki hedef ve savunmalar **görünmez ve hedeflenemez** (sağ tık hareket komutu sayılır).
- Sis iki yolla açılır: **çevresel sensör** (aracın her yanında 300 birim) ve **kamera** (burnun baktığı yönde 700 birim, 60°). İkisi yalnız uçak **havadayken** çalışır (TB2 değerleri; tipler §34). Açılan yer görev boyunca açık kalır.
- Gizli hava savunması yine ateş eder; menzil halkası ancak tespit edilince görünür.
- Sis yalnızca oyun zamanı ilerlerken açılır (duraklatmada açılmaz). Araç devre dışıysa açılmaz.
- Hava durumu şimdilik sensör menzilini etkilemez.

## 22. Denge kayıtları (0.2)
- **Mühimmat yetersizliği:** oynanışta 12 yuva ile 3 sorti gerekti. Hasar ve isabet artırıldı: hafif 20/%80 → 30/%85, standart 40/%70 → 60/%80, ağır 70/%55 → 100/%70. Yuva sayısı (12) değişmedi.
- Simülasyonda "2. Üç Hedef" (savunma hariç, tek tür yükleme) artık neredeyse her zaman en çok 2 sortide biter; tek sorti olasılığı yaklaşık %25–45.
- Yan etki: ağır mühimmat savunmayı (80 can) tek isabetle devre dışı bırakır.

## 23. Gösterge paneli, hedef bilgisi ve yardım (0.2)
- **Gösterge paneli (sol üst):** durum, hız, yükseklik, yön, üs mesafesi, kalan uçuş süresi, rüzgar, enerji ve can. Panel görüşü kapatmayacak kadar küçüktür (1.6, kullanıcı isteği); hava durumu yalnız sağ üst panelde yazar. Sağ üstteki görev paneli de aynı nedenle küçük yazı ve dar boşluk kullanır.
- Hız birimi ve yapay ufuk **kurgusal gösterge değerleridir; oyun sonuçlarını etkilemez.** Yükseklik 3D'deki gerçek yüksekliktir ve kuralları etkiler (§42). Rüzgar ise uçuş hızını etkiler (§24). Değerler: `aircraft.json` → `instrument_display` (`speed_scale` uçağa göre: TB2'de 40 birim/sn → 185 km/sa; `cruise_altitude` 4000 m; `climb_rate` 800 m/sn), `weather.json` → `wind` (Açık 8 km/sa 270°, Bulutlu 24 km/sa 315°).
- Yükseklik araç havadayken seyir değerine tırmanır. İniş rotasına girince (üs komutu veya otomatik dönüş) kalan yola orantılı olarak kademeli alçalır ve teker koyduğu anda 0 olur; devre dışı araçta 0'dır.
- **Hedef bilgisi (sağ alt, alt şeridin üstü; 1.9):** görünür bir nesneye sol tık can, durum, mesafe ve seçili mühimmatın menzilde olup olmadığını gösterir; savunmada menzil, isabet ve hasar da yazar. Nesneye sol tık araç seçimini kaldırmaz.
- **Yardım:** H tuşu veya "Kontroller (H)" düğmesi. Esc açık paneli kapatır (§60).
- Hazırlıkta "Doldur" düğmesi kalan kapasiteyi o mühimmatla doldurur.

## 24. Rüzgar, pusula ve uyarılar (0.2)
- **Rüzgarın etkisi:** yer hızı = hareket hızı × (1 + `speed_effect_per_unit` × rüzgar hızı × cos açı); arkadan esen hızlandırır, karşıdan esen yavaşlatır, yandan esen etkisizdir. Alt sınır `min_speed_factor` (0,5). `speed_effect_per_unit` 0,005: Açık (8) en çok ±%4, Bulutlu (24) en çok ±%12. Enerji süreyle harcandığı için karşı rüzgar aynı yolu daha pahalı yapar. Rüzgar yönü "geldiği yön"dür; atışlar etkilenmez, araç sürüklenmez.
- **Pusula:** kırmızı iğne uçuş yönü, sarı nokta üs yönü, mavi ok rüzgarın geldiği yön.
- **Yapay ufuk:** süsleme; tırmanışta ufuk iner, alçalışta çıkar; dönüşte dönüş hızıyla orantılı en çok 30° yatar (sağa dönüşte ufuk sola).
- **ENERJİ uyarısı:** araç havada ve enerji `energy_warning` (35) altındayken yanıp söner. Otomatik dönüş eşiği 20'dir.
- **TEHDİT uyarısı:** araç etkin bir hava savunmasının menzilindeyken yanıp söner ve bir uyarı sesi çalar. Savunma sis altında olsa da uyarır, yerini göstermez.

## 25. Uçuş davranışı (0.2.1)
**Pist (1.9, kullanıcı isteği, 6 Aralık 2026):** tüm haritalarda 360 birim (önce 200). Pist üs noktasının 0,35 boyu (126 birim) gerisinden 0,65 boyu ilerisine uzanır; arazi pist boyunca da düzlenir (`view3d.json` › `runway_flat`: uçlardan 12 birim taşar (2.0 Global Hawk: önce 40; genişleyen düzlük pist sonundaki sırtları silmesin diye), eksenden 62 birime kadar (pist ve banketler; 2.0 Global Hawk: önce 34) tam düz, 125 birimde (önce 100) doğal araziye geçer). **Genişlik (1.9, kullanıcı isteği, 7 Aralık 2026: önce 30):** 60 birim; en geniş uçak (AKINCI, 50 birim kanat açıklığı) pistin üstünde dönebilir (§59). **2.0 AKSUNGUR (10 Aralık 2026):** 64 birim; en geniş uçak artık AKSUNGUR (~61 birim kanat açıklığı). **2.0 Global Hawk (kullanıcı kararı, 11 Aralık 2026):** 110 birim; en geniş uçak artık Global Hawk (~100 birim kanat açıklığı).
Değerler `data/aircraft.json` (`flight`) ve `data/maps.json` (`runway_heading_deg`, `runway_length`, `runway_click_width`) içindedir. Basitleştirilmiş oyun hareketidir, uçuş fiziği değildir.
- **Kalkış:** pist doğrultusunda (Island-01: kuzey) `takeoff_distance` (120) birim düz uçar, sonra hedefe döner.
- **Dönüş:** saniyede en çok `turn_rate_deg` (35°) döner (seyirde yaklaşık 65 birim yarıçap). Hedef dönüş dairesinin içinde kalıyorsa önce düz uzaklaşır.
- **Havada durma yok:** hedef noktaya varınca `loiter_speed` (24 birim/sn) ile daire çizerek bekler. Enerji harcanmaya devam eder.
- **İniş (1.9, kullanıcı isteği, 6 Aralık 2026: önce yaklaşma noktasına her yönden gidip son 250 birimde dönerek ve dalarak iniyordu):** üsse komut verilince veya otomatik dönüşte uçak önce pist uzantısına hizalanır, sonra o doğrultuda süzülüp pist başında teker koyar.
  - **Hizalanma kapısı (kullanıcı kararı, 6 Aralık 2026):** uçak pist başına `final_length` (400 birim ≈ 500 m; TB2 göstergesinde 1 birim ≈ 1,29 m) kala eksende ve pist yönünde olmalıdır; son yaklaşma bu kapıdan önce başlar. Kapıya hizalanmadan gelen uçak pas geçer.
  - **Doğrudan oturma:** uçak pist yönünde ilerliyor ve uzantıyı kapıdan en az üç dönüş yarıçapı önce kesebilecekse uzantı üzerinde ilerideki noktaya yönelir: en çok 45° ile keser, yaklaştıkça yumuşakça oturur.
  - **Trafik dönüşü:** değilse (pistin önünde, yanında veya ters yönde) pistin bulunduğu yanda, eksenden iki dönüş yarıçapı uzakta ve eksene paralel, ters yönde uçar (karşı bacak). Kapının üç dönüş yarıçapı gerisine gelince tam dönüş hızıyla 180° döner ve tam eksenin üstüne gelir.
  - **Meydan turu yanı (2.0 UÇTAN-UCA TUR-1, kullanıcı onayı, 13 Aralık 2026):** karşı bacağın yanı haritada belirlenir (`maps.json` › `pattern_side`: `left`, `right` ya da `nearest`; kalkış yönüne göre). Dört haritada da `left`: tur pistin sol yanından, hangarların karşı tarafından (toplama alanının olduğu yan) uçulur. Uçak hangar tarafından geliyorsa pistin üstünden karşıya geçer. Önce karşı bacak uçağın geldiği yanda uçuluyordu (`nearest`); hangar tarafından gelişte bacak tam hangar sırasının üstünden geçiyor, takip kamerasını çatı dolduruyordu. Alan verilmezse `nearest` sayılır.
  - **Son yaklaşma:** eksenden en çok 4 birim ve 4° sapmayla uzantıya oturunca başlar. Eksenden 25 birimden fazla saparsa pas geçer.
  - **Teker koyma:** pist başında (üs noktasının `rollout_distance` gerisi). Eksenden 25 birim veya 25° fazla sapma ya da pistin 3 birimden fazla üstünde olmak (3D süzülüş) pas geçmektir; pas geçen uçak yaklaşmayı dışarıdan yeniden kurar.
  - Üssün üzerinden geçmek iniş sayılmaz.
  - **Pist üzerine komut (1.9, kullanıcı isteği, 6 Aralık 2026):** havadaki uçağa üs dairesinin (`base_radius` 60) yanında pistin herhangi bir yerine verilen komut da üsse dönüştür: pist boyunca, eksenin iki yanında toplam `runway_click_width` (126 birim; pist 110 birim geniş; 2.0 Global Hawk: önce 80 / 64) şerit (`data/maps.json`). Yerdeki ve kalkış koşusundaki uçakta pistin ilerisine komut kalkış yönüdür; orada yalnızca üs dairesi üs sayılır.
- **İnişte yavaşlama:** iniş rotasında teker koymadan önceki son `slowdown_distance` (400) birimde hız, kalan yola orantılı olarak seyir hızından (40) `landing_speed` (20) değerine düşer. Bu gerçek harekettir, yalnızca gösterge değil.
- **Pistte yavaşlama (1.9, kullanıcı isteği, 6 Aralık 2026):** uçak üs noktasının `rollout_distance` (90) birim gerisinde, pist eşiğinin hemen ardında teker koyar; pist boyunca sabit yavaşlamayla iner ve üs noktasında durur (TB2'de yaklaşık 9 sn). Eksen ve yön denetimi (pas geçme) teker koyma noktasında yapılır. Pistte yavaşlarken komut verilemez ve elle yönlendirilemez; ikmal ve iniş sayılması uçak durunca başlar.
- **Otomatik dönüş (eskisinin yerine):** enerji, `low_energy_threshold` (20) ile "dönüş için tahmini enerji + `return_reserve_energy` (8)" değerlerinden büyük olanın altına inince başlar. Uzakta ve karşı rüzgarda eşik yükselir.
- Uçuş sabit zaman adımıyla ilerler; yol kare hızından bağımsızdır.
- Elle yönlendirme için §44.

## 26. Kayıt ve filo (0.3, iş paketi 1)
Değerler `data/game_settings.json` → `fleet_settings`.
- **Kalıcı durum:** üs günü, hangardaki uçaklar (kimlik, ad, can, kalan tamir günü), yoldaki teslimatlar, görev geçmişi ve görev başına en iyi puan.
- **Yeni oyun:** gün 1, `starting_aircraft` (3) adet tam canlı uçak (İHA-01, 02, 03). Uçak kimlikleri tekrar kullanılmaz.
- **Kayıt dosyası:** `user://save.json` (Windows: `%APPDATA%\Godot\app_userdata\Air Force Commander\`). Önce geçici dosyaya yazılır. Okunamayan kayıt `save.json.bak` olarak saklanır ve yeni oyun açılır.
- `repair_hp_per_day` (25) ve `replacement_days` (5) tamir ve tedarik kurallarındadır (§28).

## 27. Üs ekranı ve hangar (0.3, iş paketi 2)
- **Akış:** ana menü → üs → (uçak seç) → görev hazırlığı → görev → sonuç → üs.
- **Hangar (1.9'da yeniden düzenlendi, kullanıcı isteği, 7 Aralık 2026):** üstte doluluk çubuğu ve "eldeki / sınır · yoldaki" sayısı. Altında üç bölüm: **Kullanımda** (göreve hazır), **Bakımda** (tamirde, kalan gün), **Tedarik hattında** (siparişi verilmiş, teslimata kalan gün). Her bölümde uçaklar tipe göre gruplanır: tip adı, "N adet" etiketi ve Bilgi düğmesi; altında her uçağın adı ve canı. Kullanımdaki her uçağın yanında "Göreve Hazırla" düğmesi vardır. Tamirdeki uçak seçilemez. Bölümler kaydırılabilir.
- **Sağ sütun:** üstte sipariş kartı (tip seçimi, değerler, sipariş düğmesi, engel nedeni); altında son 5 görev kaydı (başarılı yeşil, başarısız kırmızımsı) ve görev başına en iyi puanlar.
- **Sonraki Gün:** üs gününü 1 artırır ve kaydeder. Tamir ve teslimat sayaçları da ilerler (§28).

## 28. Hasar, tamir, kayıp ve tedarik (0.3, iş paketi 3)
- Hangardan uçulan her görev bitince kayda işlenir: görev geçmişi, başarıda en iyi puan, **1 üs günü** (diğer tamir ve teslimatlar ilerler), sonra uçağın durumu.
- **Hasar:** can eksiği varsa uçak tamire girer; süre = hasar / `repair_hp_per_day` (25), yukarı yuvarlanır (1–25 hasar 1 gün, 80 hasar 4 gün). Tamir bitince can tam dolar. Tamirdeki uçak seçilemez.
- **Kayıp:** uçak düşerse (can 0 veya enerji 0) hangardan kalıcı olarak silinir.
- **Görevi Bırak / süre dolması:** uçak üsse dönmüş sayılır; aldığı hasar kalır, kaybedilmez.
- **Tedarik:** düşen uçağın yerine otomatik uçak gelmez; krediyle sipariş edilir (§29, satın alma).
- Üste ikmal canı onarmaz; onarım yalnızca görevler arası tamirdedir.
- **Bilinen açık:** görev sırasında oyun kapatılırsa görev kayda işlenmez.

## 29. Kredi ve ödül (0.4, iş paketi 1)
Değerler `data/game_settings.json` (`economy_settings`) içindedir.
- Kredi kurgusaldır; kayıtta tutulur, üs ekranında gösterilir. Yeni oyun `starting_credits` (1500; 2.0 STOK-1'e kadar 500) ile başlar; ayrıca her takvim gününde oyun ilk açıldığında `daily_credits` (100) verilir (§72).
- **Ödül:** hangardan uçulan **başarılı** görev, puan × `credits_per_score_point` (1) kredi verir (aşağı yuvarlanır). Başarısız görev kredi vermez.
- Kayıt sürümü 3'tür (2: kredi, 3: mühimmat deposu ve günlük kredi tarihi). Eski kayıtlar silinmez: sürüm 1 başlangıç kredisiyle, sürüm 1–2 dolu başlangıç deposuyla devam eder.
### Giderler (iş paketi 2; mühimmat 2.0 STOK-1 ile §72'ye taşındı)
- **Mühimmat:** kullanımda ödenmez; satın alırken ödenir ve depodan düşer (§72). `credit_cost` artık yalnız birim değeridir (hafif 5, standart 20, ağır 40, Teber 60, Tolun 120 = paket fiyatı / paket adedi); hazırlık ekranı yüklemenin değerini bununla yazar.
- **Tamir:** hasar × `repair_cost_per_hp` (2). Düşen uçak için tamir ödenmez.
- Sıra: ödül eklenir, tamir ödenir. Kredi eksiye düşmez: yetmezse eldeki kadar alınır, tamir süresi aynı kalır.
- Hazırlıkta yükleme depodaki adedi aşamaz; görevdeki ikmal depoda olmayan mühimmatı yüklemez (§72).
- Sonuç ekranında aynı yükleme depodaki mühimmata sığmıyorsa "Tekrar Dene" kapalıdır ("Hazırlığa Dön" açık).
- **Yedek uçakla tekrar deneme (2.0 UÇTAN-UCA TEKRAR-1, kullanıcı onayı, 13 Aralık 2026):** uçak kaybedildiyse ya da tamire girdiyse, hangarda aynı tipte göreve hazır (tamirde olmayan) başka bir uçak varsa "Tekrar Dene" ve "Hazırlığa Dön" o uçakla açılır; düğmelerin üstünde hangi uçağın uçacağı yazar ("İHA-01 kaybedildi: tekrar denemede İHA-02 uçar."). Hangardaki sıraya göre ilk hazır uçak seçilir. Aynı tipte hazır uçak yoksa düğmeler önceki gibi kapalıdır; kredi kuralı aynıdır.

### Satın alma ve tıkanma önlemi (iş paketi 3)
Değerler `data/game_settings.json` (`fleet_settings`).
- Üs ekranından seçilen tip sipariş edilir (§34): tipin `price` değeri hemen ödenir, uçak `replacement_days` (5) üs günü sonra gelir.
- Eldeki + yoldaki uçak sayısı `max_aircraft` (12; 1.9'da kullanıcı isteğiyle 6'dan iki katına çıktı) değerini aşamaz.
- **Tıkanma önlemi:** hiç uçak ve sipariş yoksa **ve** kredi en ucuz tipe de yetmiyorsa 1 başlangıç tipi (`aircraft_id`) ücretsiz gönderilir (yine 5 gün sonra). Kredi yetiyorsa oyuncu kendisi sipariş verir. (2.0 STOK-1'e kadar ölçüt "krediyle silahlanabilen uçak yok" idi; mühimmat tıkanması artık §72'deki ücretsiz paketle çözülür.)
- 0.3'te verilmiş, yoldaki ücretsiz teslimatlar iptal edilmez.

## 30. Zorluk ve yeni oyun (0.5, iş paketi 1)
Değerler `data/game_settings.json` (`difficulty_levels`, `start_difficulty_id`). Hazırlık ekranında seçilir.

| Zorluk | Savunma isabeti | Atış aralığı | Ödül |
|---|---|---|---|
| Kolay | %50 (−15) | 12 sn (×1,2) | ×0,75 |
| Normal | %65 | 10 sn | ×1 |
| Zor | %75 (+10) | 8 sn (×0,8) | ×1,5 |

- Zorluk yalnızca hava savunmasını ve kredi ödülünü değiştirir; puan değişmez.
- Hava savunması olmayan görevde temel ödülün zorluk çarpanı ×1’dir. Varsa ek hedefler ayrıca değerlendirilir (§102).
- **Görev ödül çarpanı (2.0, kullanıcı kararı, 8 Aralık 2026):** `missions.json` › `reward_multiplier` (isteğe bağlı, yoksa 1) zorluk çarpanıyla çarpılır. Derecesi **zor** olan dört görevde (Takımadalar saldırı ve keşif, Girit ova ve kalkan) **×2**: Normal'de ×2, Zor'da ×3, Kolay'da ×1,5. Neden: ölçümde (10 görev × 5 uçak × 10 seed) zor görevlerde TB2 ile görev başına 1,3–2,8 uçak kaybedilirken ödül orta görevlerle aynıydı (≈150–270 kredi; bir TB2 600 kredi). Puan değişmez.
- Görev tanımlarındaki "görev derecesi" (kolay/orta/zor) zorluk seçiminden ayrıdır. 2.0 (UI-05) ile `missions.json` içinde ayrı `grade` alanında da tutulur (`easy` / `medium` / `hard`, açıklamadaki dereceyle aynı); yalnızca Görev Merkezi'nde etiket olarak gösterilir, oyun kurallarını değiştirmez.
- **Yeni Oyun** (ana menü): onaydan sonra filo, kredi ve geçmiş sıfırlanır. Eski kayıt `save.json.old` olarak saklanır (yalnızca son bir tane).

## 31. Kilitlenme (0.5, iş paketi 2)
Değer `data/air_defense.json` (`lock_seconds` = 3).
- Menzile giren araca savunma, yeniden dolumu bitmiş olsa bile `lock_seconds` oyun zamanı geçmeden ateş edemez.
- Kilit tamamlanınca, araç menzilde kaldıkça korunur; sonraki atışlar normal atış aralığıyladır. Menzilden çıkmak kilidi sıfırlar.
- Gösterge: savunmanın altında "KİLİTLENİYOR N", kokpit panelinde "● KİLİTLENİYOR N" (birden çok savunmada en kısa süre) ve `lock_on` sesi (sis altındaki savunma da uyarır, yerini göstermez).
- Zorluk seçimi kilit süresini değiştirmez.

## 32. Gizli savunma (0.5, iş paketi 3)
Değer `data/missions.json` (`air_defense_spawns` içinde isteğe bağlı `activation_range`).
- `activation_range` verilen savunma **kapalı** başlar: menzil halkası, tehdit uyarısı, kilit ve ateş yoktur. Sis açıldıysa "Kapalı" yazısıyla görünür ve vurulabilir.
- Araç yarıçapa girince açılır (mesaj, uyarı sesi) ve bir daha kapanmaz. Silahı dolu açılır; ilk atışı yalnızca kilit süresi (§31) geciktirir.
- Yarıçap savunma menzilinden küçük olamaz.
- Şu an yalnızca "3. Korunan Komuta" görevinde ikinci savunma gizlidir (560).

## 33. Devriye gezen savunma (0.5, iş paketi 4)
Değer `data/missions.json` (`air_defense_spawns` içinde isteğe bağlı `patrol`: `to`, `speed`).
- Savunma başlangıç konumu ile `to` arasında `speed` (birim/sn, oyun zamanı) hızıyla gidip gelir. Menzil halkası onunla taşınır; hareket ederken kilitlenir ve ateş eder.
- Devre dışı kalınca durur. Zorluk seçimi hızı değiştirmez.
- Sis: bir kez görülen savunma sonradan nereye giderse gitsin görünür kalır. Görülmemiş savunma açılmış bölgeye girince görünür. Görülmüş devriye savunması sisin üstünde çizilir.
- Şu an yalnızca "3. Korunan Komuta" görevinde ilk savunma (HİSAR A+) devriyededir: (754, 900) ↔ (554, 900), 8 birim/sn.

## 34. Uçak tipleri ve mühimmat (0.6, iş paketi 1 ve 1b)
Değerler `data/aircraft.json` ve `data/munitions.json` içindedir. Can, hasar, sensör ve fiyat gibi **oyun değerleri soyuttur** (GDD §2); hız, havada kalış ve tavan ise gerçek değerlerin sıralamasını izler (aşağıdaki "Uçuş değerleri"). Adlar gerçek platform adlarıdır (kullanıcı kararı); dağıtımdan önce kullanım hakları doğrulanmalıdır.

| Tip (kimlik) | Can | Hız | Enerji | Yuva | Tarama / kamera (açı) | Fiyat | Mühimmat |
|---|---|---|---|---|---|---|---|
| Bayraktar TB2 (`uav_tb2`) | 100 | 40 | 100 | 12 | 300 / 700 (60°) | 600 | MAM-C, MAM-L, Cirit |
| TUSAŞ ANKA (`uav_anka`) | 80 | 42 | 100 | 8 | 440 / 900 (70°) | 700 | MAM-C, MAM-L, Cirit |
| Bayraktar Akıncı (`uav_akinci`) | 160 | 53 | 100 | 18 | 240 / 640 (50°) | 1100 | MAM-C, MAM-L, MAM-T, Cirit, L-UMTAS, Teber-82, TOLUN |
| TUSAŞ ANKA-3 (`uav_anka3`) | 90 | 63 | 100 | 10 | 260 / 600 (55°) | 1500 | Teber-82, TOLUN |
| Bayraktar Kızılelma (`uav_kizilelma`) | 110 | 79 | 100 | 12 | 260 / 600 (55°) | 1800 | MAM-C, MAM-L, MAM-T, Teber-82, TOLUN |
| TUSAŞ AKSUNGUR (`uav_aksungur`) | 130 | 46 | 100 | 14 | 600 / 800 (65°) | 900 | MAM-C, MAM-L, Cirit, L-UMTAS, Teber-82 |
| MQ-9B (`uav_mq9b`) | 150 | 58 | 100 | 18 | 450 / 800 (65°) | 1300 | Hellfire, Brimstone 3, GBU-39, Paveway IV |
| Wing Loong II (`uav_wing_loong2`) | 110 | 49 | 100 | 12 | 300 / 750 (60°) | 800 | Blue Arrow 7, FT-9, FT-7 |
| Global Hawk (`uav_global_hawk`) | 120 | 70 | 100 | 0 (silahsız) | 1200 / 1000 (65°) | 1600 | — |
| Valkyrie (`uav_valkyrie`) | 70 | 87 | 100 | 6 | 260 / 600 (55°) | 1000 | GBU-39 |

### Uçuş değerleri (kullanıcı kararı, 4 Aralık 2026)
Gerçek değerler **karekökle sıkıştırılır**: oyun hızı = 40 × √(seyir hızı / 100 knot), uçuş süresi = 1200 sn × √(havada kalış / 18 saat) (1.9, kullanıcı kararı, 6 Aralık 2026: önce 400 sn idi; TB2 artık 20 dakikalık görevi tek depoyla uçar). Panel hızı gerçek km/sa yazar (`speed_scale`), "uçuş süresi" ise kalan gerçek saniyedir. Enerji her uçakta 100'dür (dolu depo); süre `energy_per_second` = 100 / uçuş süresi ile ayarlanır. Üs ekranı ve bilgi kartı enerji yerine uçuş süresini dakika olarak yazar. Bekleme, iniş ve dönüş hızları seyir hızıyla orantılandı; dönüş yarıçapları değişmedi.

| Uçak | Hesapta seyir | Hesapta havada kalış | Oyun hızı | Uçuş süresi | Panelde seyir |
|---|---|---|---|---|---|
| TB2 | 100 knot | 18 sa | 40 | 1200 sn | 185 km/sa |
| ANKA | 110 knot (üçüncü taraf) | 30 sa | 42 | 1549 sn | 204 km/sa |
| Akıncı | 175 knot | 24 sa | 53 | 1386 sn | 324 km/sa |
| ANKA-3 | 250 knot | 10 sa | 63 | 894 sn | 463 km/sa |
| Kızılelma | 390 knot (0,6 Mach) | 3 sa | 79 | 490 sn | 722 km/sa |
| AKSUNGUR | 130 knot (ikincil kaynak) | 50 sa | 46 | 2000 sn | 241 km/sa |
| MQ-9B | 210 knot (üreticinin azami hızı) | 40 sa | 58 | 1789 sn | 389 km/sa |
| Wing Loong II | 150 knot (280 km/sa, ikincil kaynak) | 20 sa | 49 | 1265 sn | 278 km/sa |
| Global Hawk | 310 knot | 32 sa | 70 | 1600 sn | 574 km/sa |
| Valkyrie | 473 knot (0,72 Mach) | 6,4 sa (3.000 deniz mili ÷ seyir) | 87 | 715 sn | 876 km/sa |

AKSUNGUR (2.0, kullanıcı kararı, 10 Aralık 2026): can, yuva, tarama/kamera ve fiyat soyut değerlerdir (çift motor; altı istasyon; SAR/GMTI radar ve EO/IR; ANKA ile Akıncı arasında). Dönüş 40°/sn (yarıçap TB2 ile aynı), bekleme 28, iniş 23, kalkış 120, radar izi 1,0, `engine_prop`.

MQ-9B (2.0 MQ-9B-0, kullanıcı kararı, 11 Aralık 2026; değerler onaylandı): gerçek örneği uzun kanatlı, tek turboproplu büyük MALE sınıfı İHA'dır (ölçü ve kaynaklar `docs/TEKNIK_BILGILER.md` › MQ-9B). Can 150, yuva 18 (dokuz istasyon, en ağır yük), tarama/kamera 450 / 800 (65°) ve fiyat 1300 soyut değerlerdir (Akıncı'dan dayanıklı ve uzun uçar, AKSUNGUR kadar geniş taramaz). Seyir hızı üreticide yayımlanmaz; hesapta üreticinin azami hızı 210 knot kullanıldı. Dönüş 48°/sn (yarıçap Akıncı ile aynı, ~69 birim), bekleme 35, iniş 29, kalkış 120 (hızla orantılı), radar izi 1,0, `engine_prop`, mühimmat MAM-C, MAM-L, MAM-T, Teber-82 (`light`, `standard`, `heavy`, `teber`). Kanat açıklığı 24 m (AKSUNGUR ile aynı) olduğundan pist ve üs değişmedi. Denge ölçümü (otomatik oyuncu, 14 görev, 1 seed, yüksek irtifa): 14 görevin 14'ü kazanıldı, 4 uçak kaybedildi (Akıncı da 14 / 4; AKSUNGUR 13 / 9); görevler Akıncı'dan çoğunlukla daha kısa sürdü (en uzun 448 sn, Akıncı 480).

Wing Loong II (2.0 Wing Loong II-0, kullanıcı kararı, 11 Aralık 2026; değerler onaylandı): gerçek örneği tek turboproplu orta MALE sınıfı İHA'dır (ölçü ve kaynaklar `docs/TEKNIK_BILGILER.md` › Wing Loong II). Can 110, yuva 12 (altı istasyon), tarama/kamera 300 / 750 (60°) ve fiyat 800 soyut değerlerdir (TB2 ile AKSUNGUR arası; ucuz, orta yüklü). Hesapta seyir 150 knot (280 km/sa; tek ikincil kaynak) ve havada kalış 20 saat (kaynaklar 20 ile 32 saat arasında ayrışır; düşük değer seçildi). Tavan 9.900 m: Orta / Yüksek kademe ANKA (9.100 m) ile Akıncı (12.200 m) arasından ara değerlendi (165 / 435). Dönüş 43°/sn (yarıçap TB2 ile aynı, ~65 birim), bekleme 29, iniş 25, kalkış 120, radar izi 1,0, `engine_prop`, mühimmat MAM-C, MAM-L, Teber-82 (`light`, `standard`, `teber`). Kanat açıklığı 20,5 m olduğundan pist ve üs değişmedi. Denge ölçümü (otomatik oyuncu, 14 görev, 1 seed, yüksek irtifa): 13 kazanma, 14 uçak kaybı (TB2 11 / 18, AKSUNGUR 13 / 9); kaybedilen tek görev Cephe Harekâtı.

Global Hawk (2.0 Global Hawk-0, kullanıcı kararı, 11 Aralık 2026; değerler onaylandı): gerçek örneği çok yüksekten uçan, tek jet motorlu, silahsız keşif İHA'sıdır (HALE; ölçü ve kaynaklar `docs/TEKNIK_BILGILER.md` › Global Hawk). **Silahsızdır** (0 yuva, mühimmat listesi boş): yalnız keşif görevine çıkar. Üstünlüğü: en geniş tarama (1200, kamera 1000, 65°), en yüksek tavan (18.300 m: KORKUT, SUNGUR, HİSAR A+ ve HİSAR O+ Yüksek kademede yetişemez; yalnız SİPER, tavanı 20.000 m, tehdittir) ve uzun uçuş (1600 sn). Can 120 ve fiyat 1600 soyut değerlerdir. Hesapta seyir 310 knot ve havada kalış 32 saat (oyun süresi 1200 × √(32 / 18) = 1600 sn). Orta / Yüksek kademe 220 / 560 (öteki uçakların tavan–yükseklik çizgisi uzatıldı). Dönüş 48°/sn (yarıçap ~84 birim: geniş kanatlı, ağır dönen uçak), bekleme 42, iniş 30, kalkış 160, yavaşlama 450, radar izi 1,0, `engine_jet`. Denge ölçümü: otomatik oyuncu (3 keşif görevi, yüksek irtifa) 3 kazanma, 0 uçak kaybı; görevler 58–83 sn sürdü (Akıncı 130–156 sn, Kızılelma 70–116 sn): keşif görevleri bu uçakla çok kısalıyor. Geniş üs arazisi öteki uçakların sonuçlarını değiştirmedi (TB2 ve Akıncı 14 görevde öncekiyle aynı).

Valkyrie (2.0 Valkyrie-0, kullanıcı kararı, 11 Aralık 2026; değerler onaylandı, kalkış ve iniş kuralı "devam et"): gerçek örneği jet motorlu, gizlilik için biçimlendirilmiş, ucuz "sadık kanat" İHA'sıdır (ölçü ve kaynaklar `docs/TEKNIK_BILGILER.md` › Valkyrie). **En hızlı uçaktır** (87; panelde 876 km/sa) ama canı en düşüktür (70) ve kısa uçar (715 sn). Yuva 6 (iç yuva ve kanat altı: bir TOLUN ile iki MAM-C), tarama/kamera 260 / 600 (55°), fiyat 1000 ve radar izi 0,4 (§55, §131; Kızılelma 0,7, ANKA-3 0,5) soyut değerlerdir. Hesapta seyir 0,72 Mach (473 knot) ve havada kalış 3.000 deniz mili menzilin seyir hızına bölümü (6,4 sa). Tavan 13.700 m (Kızılelma ile aynı, 190 / 500). Dönüş 50°/sn (seyirde yarıçap ~100 birim), bekleme 52, paraşüt açma hızı 34 (`landing_speed`), `engine_jet`. **Pist kullanmaz:** rampadan roketle kalkar, paraşütle toplama alanına iner (§70).

Kaynaklar ve üretici sayfalarıyla farklar: `docs/TEKNIK_BILGILER.md` §4.

| Mühimmat (kimlik) | Hasar | İsabet | Menzil | Yuva | Kredi |
|---|---|---|---|---|---|
| MAM-C (`light`) | 30 | %85 | 360 | 1 | 0 |
| MAM-L (`standard`) | 60 | %80 | 500 | 2 | 20 |
| MAM-T (`heavy`) | 100 | %70 | 640 | 3 | 40 |
| Teber-82 (`teber`) | 180 | %75 | 400 | 5 | 60 |
| TOLUN (`tolun`) | 90 | %80 | 900 | 4 | 70 (§74) |

- Önceki bölümlerdeki "hafif / standart / ağır" sırasıyla MAM-C / MAM-L / MAM-T'dir. Araç yalnızca kendi `equipment_ids` listesindekileri taşır.
- `lock_multiplier`: savunmanın kilitlenme süresi (§31) bununla çarpılır. ANKA-3'te 2 (6 sn), diğerlerinde 1.
- Yeni oyun `starting_aircraft` adet `aircraft_id` tipiyle başlar. Teslimat kaydı tipi tutar; eski kayıttaki tipsiz teslimat başlangıç tipidir. Tamirde olmayan uçak yüklenirken tam canlı sayılır.
- **Tıkanma önlemi (§29 güncellemesi):** sipariş yoksa, hangarda eldeki krediyle mühimmat yüklenebilen uçak yoksa **ve** kredi en ucuz tipe (600) yetmiyorsa 1 ücretsiz TB2 gönderilir. Bu, yalnızca ücretli mühimmat taşıyan ANKA-3 ile kalınması durumunu da kapsar.
- **Bilgi kartı:** üste ve hazırlıkta "Bilgi" düğmesi; oyun değerleri ile teknik bilgiyi ayrı gösterir (teknik bilgi L10N-1'den beri dil dosyasında: `data.aircraft.<id>.summary|rows`, `data.munition.<id>.summary|rows`). Teknik bilgiler Aralık 2026'da açık kaynaklardan kontrol edildi; kaynaklar ve farklar `docs/TEKNIK_BILGILER.md` dosyasındadır. `*` işaretli satırlar üreticiden doğrulanmamıştır.
- **Hangar ve tedarikte uçak özellikleri (2.0 BİLGİ-1, kullanıcı isteği, 14 Aralık 2026: "UAV bilgilerini daha anlaşılır yapmalıyız"):** değerler birimleriyle yazılır: seyir hızı km/sa (görevdeki hız göstergesiyle aynı çevrim: `move_speed` × `instrument_display.speed_scale`), uçuş süresi dakika, mühimmat yükü "n yuva" (yuvası olmayan uçakta "Silahsız"), kamera menzili "n birim", radar izi "%n (düşük iyi)". Hangarda her özelliğin altındaki çubuk, değeri katalogdaki en iyi uçağa oranlar (radar izinde çubuk gizliliği gösterir); fareyle üstüne gelince özelliğin oyunda ne işe yaradığı bir cümleyle açıklanır. "Taşıyabildiği mühimmat" satırı, uçağın mühimmatlarını yalnız o türle yüklendiğinde taşıyabildiği en çok adetle listeler (yuva ÷ mühimmatın yuva bedeli). "Bilgi" kartındaki oyun değerleri satırı da aynı birimleri kullanır (uçak: gövde, seyir hızı km/s, uçuş süresi, yuva, kamera menzili birim; mühimmat: menzil birim, kapladığı yuva, birim değeri). Tedarik ekranı (2.0 BİLGİ-1c): uçak ayrıntısında aynı "Taşıyabildiği mühimmat" listesi; mühimmat ayrıntısında menzil birimli (asgari menzili olan mühimmatta "130 – 360 birim"), güdüm açıklamalı ("Lazer (hedefi görmesi gerekir)", "GPS (arazinin üstünden aşar)"), "Kapladığı yer n yuva" ve o mühimmatı kullanabilen uçak tiplerini sayan "Taşıyan uçaklar" satırı. Hazırlık ekranı (2.0 BİLGİ-1d): her mühimmat kartında "n yuva · depoda n" satırının altında "Hasar n · menzil n · lazer/GPS" satırı; üstüne gelince güdümün ne anlama geldiği yazar. Hazırlık kartındaki ipucu asgari atış mesafesini de yazar. İngilizce metinlerde tekil düzeltmesi (2.0 BİLGİ-1e): "1 slots", "1 days", "1 units", "1 credits" yerine "1 slot", "1 day"…; sözcük listesi `data/locales/en.json` › `format.singular_words` içindedir, Türkçede liste boştur. Yalnızca gösterimdir; hiçbir oyun değeri değişmedi.

## 35. İkinci harita (0.6, iş paketi 2)
> **KARİYER-6** — Bu bölümdeki eski görev veya harita içeriği kaldırıldı. Genel oyun kuralları geçerliliğini korur. Güncel liste için §97’ye bakın.

Değerler `data/maps.json` (`island_02`) ve `data/missions.json` (`archipelago_strike`).
- Takımada-02: dört ada, pist **doğuya** bakar (`runway_heading_deg` 90), üs güneybatı adasında (225, 1755; 8 Aralık 2026'da güneybatıya taşındı: keşif görevindeki SİPER dahil hiçbir savunmanın menzili üsse ulaşmaz, kalkışta kaçınılmaz hasar olmaz). `visual.islands` ada listesidir; verilmezse haritada ortada tek ada çizilir. Arazi dekoratiftir.
- "4. Takımada Baskını": üç hedef üç ayrı adada, iki sabit hava savunması, süre 900 sn.

## 36. Keşif görevi (0.6, iş paketi 3)
> **KARİYER-6** — Bu bölümdeki eski görev veya harita içeriği kaldırıldı. Genel oyun kuralları geçerliliğini korur. Güncel liste için §97’ye bakın.

Her görevin `data/missions.json` içinde `objective` alanı vardır: `strike` (taarruz) veya `recon` (keşif).
- Keşifte hedef, `object_spawns` noktalarını sensör veya kamerayla **tespit etmektir**; nokta görünür olunca sayılır. Atış gerekmez; vurmak ek puan vermez. Hava savunmaları sayılmaz.
- Başarı: tüm noktalar tespit edilmiş **ve** araç hayatta üste. Puan: tespit başına `points_per_target` (100) + hayatta kalma + kalan enerji; kredi ve zorluk kuralları aynıdır.
- Keşif görevine mühimmatsız kalkılabilir. Silahsız uçak (mühimmat listesi boş: Global Hawk) yalnız keşif görevine çıkar; saldırı görevinde hazırlık ekranı nedeni yazar ve başlatmaz. Görev sırasında hangarda silahsız uçağa geçilebilir (§51). Tıkanma önleminde silahsız uçak "kullanılabilir" sayılmaz.
- "5. Takımada Keşfi": Takımada-02, dört nokta, bir sabit ve bir gizli savunma, süre 900 sn.

## 37. Okunabilirlik (0.7, iş paketi 1)
- Harita yazıları yakınlaştırmadan bağımsız, ekranda aynı boyuttadır ve koyu dış çizgilidir; kilit uyarısı daha büyüktür.
- Görülen yer nesnesi ve yazıları sisin üstünde çizilir.
- Kokpit paneli yazıları büyütüldü; kilit lambası kalan saniyeyi gösterir (§31).

## 38. Ses seviyesi ve motor sesi (0.7, iş paketi 2)
- Ana menüde ve görev ekranında "Ses" kaydırıcısı (0–100, varsayılan `audio_settings.default_volume_percent`). Seçim `user://options.json` dosyasında saklanır; "Yeni Oyun" sıfırlamaz. M tuşu geçici olarak susturur.
- Motor sesi kodla üretilir (`data/sounds.json` › `engines`): `engine_prop` (TB2, ANKA, Akıncı, AKSUNGUR, MQ-9B, Wing Loong II) ve `engine_jet` (ANKA-3, Kızılelma, Global Hawk, Valkyrie); uçak `engine_sound` ile seçer.
- Motor yalnızca araç pistte hareket ederken veya havadayken duyulur; perde hıza göre `min_pitch`–`max_pitch` arasında değişir. Duraklatma, devre dışı kalma ve sessizlikte susar. Zaman hızlandırma perdeyi değiştirmez.

## 39. Uçak siluetleri ve efektler (0.7, iş paketi 3)
- Her uçağın `visual.shape` alanı kodla çizilen stilize bir silüet seçer: `tb2`, `anka`, `akinci`, `flying_wing` (ANKA-3), `delta_canard` (Kızılelma). Ölçekli model değildir; oyun değerlerini etkilemez.
- 2.0 TB2 (9 Aralık 2026): 3D'de TB2 gövdesi fotoğraf referanslarıyla Blender betiğinde kurulan modeldir (kanat 12 m, boy 6,5 m, yükseklik 2,2 m). Yalnızca görünümdür; hız, dayanıklılık, tespit ve atış kuralları değişmez.
- 2.0 TB2-3 hareket (9 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): yatış dönüş hızıyla artar (`bank_per_turn` 1,6), en çok 34° ve saniyede en çok 40° değişir; burun tırmanışla en çok 11,5° kalkar. Kalkışta pistten `rotate_height` (30 m) yükselene dek burun en az 7° yukarıdadır; inişte son `flare_height` (5 m) metrede 4° yukarıda süzülür, teker koyunca burun `settle_rate` (2,5) ile yavaşça iner. Kanatçıklar yatışa geçerken en çok 18° açılır (sola yatış: sol kanatçık yukarı, sağ aşağı), dönüşte biraz açık kalır; ters V dümenler en çok 14° döner: tırmanışta ikisi birden dışa-yukarı, dönüşte zıt yönde (`yaw_share` 0,3). Yüzeyler saniyede en çok 70° döner. Yerde giderken tekerler gidilen yola göre döner. Kanat ucu beyaz çakarlar uçuşta 1,3 sn'de bir çift çakar (0,05 sn), kuyruk tepesi ve göbekteki kırmızı ışıklar saniyede bir yanar (0,14 sn); ışıklar gerçek saate göre çalışır, oyun hızından etkilenmez. Diğer dört uçak eski yatış ve yunuslamayı kullanır.
- 2.0 ANKA3-3 hareket (9 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): ANKA-3 de TB2'nin yumuşak yatış, kalkış/iniş duruşu, teker dönüşü ve ışık kurallarını kullanır. Kuyruksuz olduğundan dört elevon hem yatış hem yunuslama yapar: en çok `elevon_deg` (16°) açılır; sola yatışta sol elevonlar yukarı, sağlar aşağı, tırmanışta hepsi yukarı. Kanat uçlarında beyaz çakar, sırtta ve karında kırmızı döner ışık vardır. İniş takımı katlanır (kullanıcı kararı): kalkışta pistten `gear_up_height` (12 m) yükselince `gear_seconds` (4 sn, oyun süresi) içinde toplanır; sürenin ilk `gear_leg_share` (%75) kadarında burun bacağı geriye, ana bacaklar gövdeye doğru katlanır, son `gear_door_share` (%35) kadarında kapaklar kapanır; tam katlıyken takım gizlenir. İnişte yavaşlama alanına girince ya da son yaklaşmada aynı süreyle ters sırada açılır (önce kapaklar, sonra bacaklar); yerde ve pistte yavaşlarken hep açıktır. Vurulan uçakta takım olduğu gibi kalır. TB2'nin takımı gerçekteki gibi sabittir, uçuşta da görünür (kullanıcı kararı, 9 Aralık 2026). ANKA'da takım havada gizlenir (eski davranış; Akıncı AKINCI-3, Kızılelma KIZILELMA-3 ile katlanır takıma geçti).
- 2.0 ANKA3 (9 Aralık 2026): 3D'de ANKA-3 gövdesi fotoğraf referanslarıyla Blender betiğinde kurulan modeldir (kanat 13,1 m, boy 8,9 m, yükseklik 2,5 m). Yalnızca görünümdür; hız, dayanıklılık, radar izi, tespit ve atış kuralları değişmez.
- 2.0 AKINCI-1 (9 Aralık 2026): 3D'de Akıncı gövdesi fotoğraf ve çizim referanslarıyla Blender betiğinde kurulan modeldir (kanat 20,4 m, kıvrık uçlar dahil; boy 12,2 m; yükseklik 4,1 m). Yalnızca görünümdür; hız, dayanıklılık, radar izi, tespit, mühimmat yuvası ve atış kuralları değişmez.
- 2.0 AKINCI-2 boya (9 Aralık 2026, yalnız görünüm): fotoğraflardaki gibi dikey kuyruğun iki yanında Türk bayrağı, yalnız sol kanadın üstünde ve arka gövdenin iki yanında kokart, kanat kökünde kırmızı kesik "basılmaz" çizgisi; egzozlar ısıdan bronzlaşmış, pervane göbekleri parlak. Firma yazısı ve logosu konmaz.
- 2.0 AKINCI-3 hareket (9 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): Akıncı da yumuşak yatış, kalkış/iniş duruşu, teker dönüşü ve ışık kurallarını kullanır. Klasik kuyruklu olduğundan kanatçıklar (`aileron_deg` 18°) yatışta zıt açılır, irtifa dümenleri (`elevator_deg` 15°) tırmanışta birlikte yukarı, istikamet dümeni (`rudder_deg` 15°) dönüş yönüne açılır. Kanat uçlarında beyaz çakar, dikey kuyruk tepesinde ve karında kırmızı döner ışık vardır. İniş takımı gerçekteki gibi katlanır, ANKA-3 ile aynı süre ve sırayla (`gear_seconds`, `gear_up_height`, `gear_leg_share`, `gear_door_share`): burun bacağı öne, ana bacaklar geriye ve içe, kanat kökü hizasında karındaki yuvalara girer; kapaklar karında, ortaya yakın menteşelidir (yuvaların yeri alttan çekilmiş uçuş fotoğrafından çıkarıldı).
- 2.0 KIZILELMA-1 (10 Aralık 2026): 3D'de Kızılelma gövdesi fotoğraf ve çizim referanslarıyla Blender betiğinde kurulan modeldir (boy 14,5 m, burun pitotu hariç; kanat 10 m; yükseklik 3,5 m). Jet izi art yakıcısızdır (fotoğraflarda alev görünmez). Yalnızca görünümdür; hız, dayanıklılık, radar izi, tespit, mühimmat yuvası ve atış kuralları değişmez.
- 2.0 KIZILELMA-2 boya (10 Aralık 2026, yalnız görünüm): fotoğraflardaki gibi orta koyu gri yarı mat boya; iki dikey kuyruğun dış yüzünde Türk bayrağı, yalnız sol kanadın üstünde ve burnun iki yanında düşük görünürlüklü beyaz çerçeveli ay-yıldızlı kokart, ön gövdenin kenar çizgisi boyunca ince beyaz şerit. Firma yazısı, logosu ve kuyruk amblemi konmaz.
- 2.0 KIZILELMA-3 hareket (10 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): Kızılelma da yumuşak yatış, kalkış/iniş duruşu, teker dönüşü ve ışık kurallarını kullanır. Kanat başına iç flaperon ve dış kanatçık yatışta birlikte zıt açılır (`aileron_deg` 18°); tümü dönen ön kanatçıklar (`canard_deg` 12°) tırmanışta hücum kenarını kaldırır; iki dikey kuyruğun dümenleri (`rudder_deg` 15°) dönüş yönüne birlikte açılır. Kanat uçlarında beyaz çakar, sırtta ve karında kırmızı döner ışık vardır. Kumanda yüzeylerinin ek yerleri koyu çizgidir; yüzey sapınca aralık açılır. Gerçekte olduğu gibi yüzeyler en çok dönüşe girerken ve çıkarken açılır, sabit dönüşte birkaç derecede kalır. İniş takımı gerçekteki gibi katlanır, ANKA-3 ile aynı süre ve sırayla: burun bacağı öne, ana bacaklar ileri ve biraz içe, alt gövdedeki yuvalara girer; burun kapakları içe, ana kapaklar dışa kapanır. Bacaklar ve jantlar fotoğraflardaki gibi açık renktir; ana lastik ~0,6 m, burun lastiği ~0,44 m çaptadır.
- 2.0 ANKA-1 (10 Aralık 2026): 3D'de TUSAŞ ANKA gövdesi fotoğraf referanslarıyla Blender betiğinde kurulan modeldir (kanat 17,5 m, boy 8,6 m, yükseklik 3,25 m). Operasyonel tür ANKA-S esas alınır: burunda uydu anteni kubbesiyle yükselen ön gövde, sırtta motor hava girişli kambur, geniş açılı V kuyruk, arkada üç palli itici pervane, burun altında kamera topu, arka karında sarkık radar kaportası. Yalnızca görünümdür; hız, dayanıklılık, sensör, mühimmat yuvası ve atış kuralları değişmez.
- 2.0 ANKA-3 hareket (10 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): ANKA da yumuşak yatış, kalkış/iniş duruşu, teker dönüşü ve ışık kurallarını kullanır. Dış kanatçıklar yatışta zıt açılır (`aileron_deg` 18°), iç flaplar sabittir. Yukarı V kuyruğun iki dümeni (`vtail_deg` 14°) tırmanışta birlikte yukarı, dönüşte ikisi birden dönüş yönüne açılır (TB2'nin ters V'sinde dönüş payı terstir). Kanat uçlarında beyaz çakar, motor kamburunda ve karında kırmızı döner ışık vardır. İniş takımı gerçekteki gibi katlanır, öteki uçaklarla aynı süre ve sırayla: burun bacağı geriye, iki kapaklı karın yuvasına; ana bacaklar geriye ve içe yatar, teker kanat kökünün arkasında alt yan yuvada yarı açık kalır (uçuş fotoğraflarındaki gibi). Bu yüzden ANKA'nın takımı seyirde gizlenmez; ana tekerlerin alt yanı görünür.
- 2.0 ANKA-2 boya (10 Aralık 2026, yalnız görünüm): fotoğraflardaki gibi hafif mavimsi orta-açık gri boya; iki V kuyruk yüzünün dışında Türk bayrağı, arka gövdenin iki yanında kırmızı-beyaz kokart; kanatçık, flap ve kuyruk dümenlerinin ek yerleri koyu çizgi; siyah pervane palleri, gövde renginde göbek. Firma yazısı ve logosu konmaz.
- 2.0 AKSUNGUR-1 (10 Aralık 2026): 3D'de TUSAŞ AKSUNGUR gövdesi fotoğraf referanslarıyla Blender betiğinde kurulan modeldir (kanat 24,2 m, boy 12,5 m, burun pitotu hariç; yükseklik 3,1 m). Kısa, iri ve yuvarlak burunlu gövde, gövdenin üstüne oturan uzun düz kanat, kanadın altına asılı iki motor yuvası ve çekici üç palli pervaneler (beyaz göbek), yuvalardan arkaya uzanan iki ince kuyruk kirişi; kirişlerin ucunda firar kenarı dik, kirişin altına da uzanan dik kuyruklar ve aralarında kiriş hizasında yatay kuyruk. Burun altında en önde kamera topu, kanat başına üç istasyon, kanadın arkasında sırtta anten direği. Yalnızca görünümdür; hız, dayanıklılık, sensör, mühimmat yuvası ve atış kuralları değişmez.
- 2.0 AKSUNGUR-2 boya (10 Aralık 2026, yalnız görünüm): fotoğraflardaki gibi açık mavimsi gri boya; iki dik kuyruğun dış yüzünde Türk bayrağı, kirişlerin dış yanında ve yalnız sol kanadın üstünde kokart. Firma yazısı, logosu ve kuyruk numarası konmaz.
- 2.0 AKSUNGUR-3 hareket (10 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): AKSUNGUR da yumuşak yatış, kalkış/iniş duruşu, teker dönüşü ve ışık kurallarını kullanır. Kanatçıklar yatışta zıt açılır, kirişler arasındaki yatay kuyruğun iki irtifa dümeni tırmanışta birlikte yukarı, iki dik kuyruğun istikamet dümenleri dönüş yönüne birlikte açılır. Kanat uçlarında beyaz çakar, sırttaki anten direğinin tepesinde ve karında kırmızı döner ışık vardır. İniş takımı Akıncı ile aynı süre ve sırayla katlanır: burun bacağı geriye gövdeye, ana bacaklar geriye motor yuvalarına girer (ana tekerler fotoğraflardaki gibi motor yuvalarının altındadır); her yuvanın iki kapağı yuva kenarlarında menteşeli, içe kapanır.
- 2.0 MQ-9B-1 (11 Aralık 2026): 3D'de MQ-9B gövdesi Blender betiğinde kurulan modeldir (kanat 24 m, boy 11,7 m, yükseklik ~3,8 m; ölçüler üreticinin veri sayfasından, biçim açık kaynak bilgisinden; kullanıcının fotoğrafı yok). Kısa yuvarlak burun ve üstünde uydu anteni kamburu, ince uzun gövde; gövdenin ortasına oturan, hücum kenarı düz, firar kenarı uca doğru daralan uzun kanat ve uçta yukarı kıvrık kanatçık; yukarı V kuyruk ve altında dümenli karın yüzgeci; arkada dört palli itici pervane (pervane üreticisinin sertifika haberi); arka karında motor hava girişi, iki yanda egzoz; karında kamera topu; kanat başına dört istasyon. Kanat ucu kıvrımı, kamburun biçimi ve takımın yeri fotoğrafla doğrulanmadı. Yalnızca görünümdür; oyun değerleri değişmez.
- 2.0 MQ-9B-2 boya (11 Aralık 2026, yalnız görünüm): açık gri boya; V kuyruğun dış yüzlerinde Türk bayrağı, arka gövdenin iki yanında kokart (öteki uçaklar gibi). Firma yazısı, logosu ve kuyruk numarası konmaz.
- 2.0 MQ-9B-3 hareket (11 Aralık 2026, yalnız görünüm; değerler `view3d.json` › `aircraft_motion`): kanatçıklar yatışta zıt açılır; yukarı V kuyruğun iki dümeni tırmanışta birlikte yukarı, dönüşte firar kenarları dönüş yönüne; karın yüzgecindeki istikamet dümeni dönüş yönüne açılır. Kanat ucu kıvrımlarının tepesinde beyaz çakar, sırttaki soğutma girişinde ve karında kırmızı döner ışık vardır. İniş takımı öteki uçaklarla aynı süre ve sırayla katlanır: burun bacağı geriye, iki kapaklı karın yuvasına; ana bacaklar geriye ve içe arka karına (katlı teker motor hava girişinin arkasında kalır, takım havada gizlenir).
- 2.0 Wing Loong II-1..3 (11 Aralık 2026, yalnız görünüm): 3D'de Wing Loong II gövdesi MQ-9B ile aynı yapıda Blender betiğinde kurulan modeldir (kanat 20,5 m, boy 11 m, yükseklik 4,1 m; kullanıcının fotoğrafı yok). MQ-9B'den farkları: daha kısa kanat ve uçta belirgin (~0,8 m) yukarı kıvrık kanatçık, daha dik açılı ve yüksek V kuyruk, üç palli itici pervane, kanat başına üç istasyon, biraz daha açık gri boya. İşaretler, kumanda yüzeyleri, ışıklar ve katlanır takım MQ-9B'deki gibidir. Pal sayısı, kamburun ve takımın biçimi fotoğrafla doğrulanmadı.
- 2.0 Global Hawk-1..3 (11 Aralık 2026, yalnız görünüm): 3D'de Global Hawk gövdesi Blender betiğinde kurulan modeldir (kanat 39,9 m, boy 14,5 m, yükseklik 4,7 m; kullanıcının fotoğrafı yok): uydu antenini örten şişkin alınlı burun, oval gövde, alttan oturan çok uzun ince kanat, arka gövdenin sırtında jet kaportası (önde hava girişi, V kuyruğun arasından çıkan egzoz), dışa yatık yukarı V kuyruk, burun altında kamera topu, karında radar kaportası. Gövde ve kuyruk orta gri, kanat beyaz. Kanatçıklar ve V kuyruk dümenleri öteki uçaklar gibi sapar; takım (burunda tek, ana bacaklarda çift teker) kalkıştan sonra karına katlanır; kanat uçlarında çakar, sırtta ve karında kırmızı döner ışık. Silah istasyonu ve pilon yoktur. Boya dağılımı, kaporta ve takımın biçimi fotoğrafla doğrulanmadı.
- Efektler: atış izi, isabet, ıska, hedef/uçak patlaması, uçağa isabet parlaması. Yalnızca görseldir; isabet atış anında belirlenir.
- Sis altında görülmemiş savunmanın atış izi çizilmez.
- Uçak düşünce sonuç ekranı `ui_settings.wreck_delay_seconds` (4,5 sn; 1.9'da 1,5'ten yükseltildi, düşüş görülsün diye) sonra açılır; kayıt hemen yazılır.

## 40. Arazi görünümü (0.8, iş paketi B)
- Dağ, orman, nehir, kumsal, sığ su ve kıyı köpüğü **yalnızca görünümdür**: uçuşu, tespiti, atışı ve puanı etkilemez.
- `data/maps.json` → `visual`: `ridges` (sırt çizgisi noktaları + `size_range`), `forests` (`position`, `radius`), `rivers` (kontrol noktaları + `width` [kaynak, ağız]), `tree_spacing` (22), `snow_min_size` (iki haritada 70) ve renkler.
- Ayrıntılar harita seed'inden üretilir; aynı harita her zaman aynı görünür.
- Üs ve pist çevresine dağ ve ağaç konmaz. Nehirler denize ulaştığı yerde biter.
- Sisin kenarı gölgelendiriciyle (`fog.gdshader`) yumuşatılır ve yavaşça dalgalanır. Neyin görüldüğü değişmez; görünen kenar kare sınırından yaklaşık bir iki kare sapabilir.

## 41. Hareket hissi (0.8, iş paketi C)
- Hepsi **yalnızca görünümdür**; atışın isabeti ve hasarı yine atış anında uygulanır.
- Uçak havadayken gölgesi ayrılır (kalkışta açılır, inişte kapanır) ve arkasında kısa, silinen bir iz bırakır.
- Canı yarının altındaki uçak kara duman bırakır. Vurulup devre dışı kalan yer nesnesi ve düşen uçak tüter; duman rüzgar yönüne sürüklenir.
- Atışlarda uçan mühimmat çizilir (uçuş süresi 0,25–0,6 sn; savunma mühimmatı 0,35 sn). İsabet, ıska ve patlama görüntüsü varışta başlar.
- Görülmemiş savunmanın mühimmatı çizilmez (§23). Oyun duraklatılınca bu görüntüler donar.
- İsabet, ıska, patlama, uçağa isabet ve düşme sesleri görüntüyle birlikte, mühimmat varınca çalar; savunmanın atış sesi atış anında çalar.
- Oyuncunun atışında atış anında kısa fırlatma sesi (`launch`) çalar.
- Araç inince motor sesi ve perdesi `audio_settings.engine_fade_out_seconds` (2,5 sn) içinde sönerek durur; görev inişle bitse de sönme sonuç ekranında sürer.

## 42. Yükseklik ve 3D görünüm
Ayarlar `data/view3d.json` içindedir. Kademeler ve tırmanma 1.1'de, savunma ve görüş kuralları 1.3 ve 1.4'te uygulanır.

| Kademe | Sahnedeki yükseklik (TB2) | Savunmanın fark etme menzili çarpanı | Kendi sensör ve kamera menzili çarpanı |
|---|---|---|---|
| Alçak (kalkış) | 60 | 0,70 | 0,65 |
| Orta | 140 | 0,85 | 0,85 |
| Yüksek | 360 | 1,00 | 1,00 |


**Uçağın tavanı (kullanıcı kararı, 4 Aralık 2026):** gösterge gerçek ölçekli metre yazar; sahne sıkıştırılmıştır (harita küçük, en yüksek dağ 223 birim). Alçak her uçakta aynıdır (1.000 m, sahnede 60). Orta tavanın yarısı, Yüksek servis tavanının kendisidir. Aradaki değerler ara değerlenir; bu yüzden dağ üstünden aşarken yazan metre yaklaşıktır. Değerler `data/aircraft.json` › `altitude`:

| Uçak | Tavan (gösterge) | Orta / Yüksek (sahne) |
|---|---|---|
| TB2 | 6.100 m (20.000 ft) | 140 / 360 |
| ANKA | 9.100 m (30.000 ft) | 160 / 420 |
| Akıncı | 12.200 m (40.000 ft) | 180 / 480 |
| ANKA-3 | 12.200 m (40.000 ft) | 180 / 480 |
| Kızılelma | 13.700 m (45.000 ft) | 190 / 500 |
| AKSUNGUR | 12.200 m (40.000 ft) | 180 / 480 |
| MQ-9B | 12.200 m (40.000 ft) | 180 / 480 |
| Wing Loong II | 9.900 m (32.500 ft) | 165 / 435 |
| Global Hawk | 18.300 m (60.000 ft) | 220 / 560 |
| Valkyrie | 13.700 m (45.000 ft) | 190 / 500 |

Fark etme ve sensör çarpanları kademeye bağlıdır, uçağa göre değişmez. GDD'deki "gerçek performans modellenmez" ilkesinin tek istisnası bu tavan sıralamasıdır.

- **Yaklaşma ve süzülüş (1.9, kullanıcı isteği, 6 Aralık 2026):** üsse dönerken uçak seçili kademeden yaklaşma yüksekliğine (Alçak kademe; pist başı daha yüksekse pistin 45 birim üstü, `pattern_clearance`) iner. Alçalma açısı yer hızının en çok %22'si kadardır (`max_descent_slope`; dalmaz). Son yaklaşmada pist başına inen sabit açılı çizgiyi izler: yükseklik pist başına kalan yolun %12'si (`glide_slope`, yaklaşık 7°). Çizginin altındaysa çizgiye gelene dek yüksekliğini korur. Yaklaşma altındaki tepeye 10 birimden (`terrain_margin`; pist başına doğru azalır) fazla yaklaşmaz. Ayarlar `view3d.json` › `landing`.
- **Kalkış kademesi (1.9, kullanıcı isteği, 6 Aralık 2026):** uçak kalkışta yalnızca Alçak kademeye (`start_altitude` = 0) çıkar; daha yükseğe oyuncu çıkarır. İnince kademe yine Alçak'a döner; oyuncu yerdeyken başka kademe seçerse kalkışta oraya çıkar. (Önce Orta'ya çıkıyordu.)
- Kademe **Q / E** tuşları veya sağ paneldeki **Alçak / Orta / Yüksek** düğmeleriyle seçilir.
- Tırmanma hızı 45 birim/sn, alçalma hızı 28 birim/sn. Dikey hız birden değişmez (ivme 22 birim/sn²; tırmanışı keserken 60).
- **Arazi takibi** (`data/view3d.json` › `terrain_follow`): uçak 8 sn ilerisine (en çok 360 birim) bakar, tepelere en az 28 birim üstünden aşacak şekilde erken ve yumuşak tırmanır; ileride yine yüksek arazi varsa iki tepe arasında alçalmaz. Önüne aniden dağ çıkarsa (keskin dönüş) 90 birim/sn'ye kadar sert tırmanabilir. Arazi seçili kademeden yüksekse uyarı verir.
- Savunma ancak araç fark etme menzilindeyse **ve** arada arazi yoksa görür. Görüş kesilince kilit sıfırlanır.
- Fark etme menzili = savunma menzili × kademe çarpanı. Çarpan uçağın o anki yüksekliğinden hesaplanır (kademeler arasında ara değerli): Q'ya basınca etki, uçak alçaldıkça gelir.
- Görüş, savunmanın 10 birim yüksekliğindeki direğinden uçağa bakılır. Gizli savunma da aynı koşulla (etkinleşme yarıçapı × çarpan **ve** görüş) açılır. Devriye savunması hareket ederken aynı kurallarla görür.
- Atış için uçaktan hedefe (zeminin 8 birim üstüne) görüş hattı gerekir; yoksa atış yapılmaz, mühimmat harcanmaz.
- TEHDİT uyarısı 3D'de yalnızca savunma uçağı gerçekten görüyorsa yanar (§23'teki 2D kuralından farklı).
- Görüş örtüsü (C): tespit edilmiş, açık savunmaların **seçili** kademede uçağı görebileceği yerler kırmızıdır. Görüş çizgisi: kırmızı görüyor, yeşil menzilde ama arazi gizliyor.
- Savunma mühimmatı 3D'de 0,9 sn uçar (yalnızca gösterim; sonuç atış anında belirlenir).

**Sensör ve keşif (1.4):**
- Çevresel sensör ve kamera menzili (§21, uçağa göre) yükseklik çarpanıyla çarpılır; kamera açısı değişmez. Çarpan uçağın o anki yüksekliğinden ara değerlenir.
- Bir sis karesi ancak menzildeyse **ve** uçaktan karenin ortasına (zeminin 8 birim üstüne) görüş hattı varsa açılır. Arazi arkası örtülü kalır; açılan kare görev boyunca açık kalır.
- Görülmemiş hedef görünmez, seçilemez ve vurulamaz (2D ile aynı).
- Görüş, uçak en az 6 birim yer, yaklaşık 3,4° yön veya 6 birim yükseklik değiştirince yeniden hesaplanır (akıcılık için).
- Görünüm: keşfedilmemiş alan araziyi izleyen yarı saydam sis örtüsüdür; mavi çizgi sensör dairesinin ve kamera konisinin sınırıdır. 1.2–1.3'teki sarı arama halkası kaldırıldı.

**Tüm içerik (1.5):**
- Beş görevin beşi de 3D açılır.
- Hava seçenekleri dörde çıktı (`data/weather.json`; yalnızca atış isabeti ve rüzgar etkilenir, sensör ve savunma etkilenmez):

| Hava | İsabet değiştiricisi | Rüzgar (km/sa, geldiği yön) |
|---|---|---|
| Açık | 0 | 8, 270° |
| Bulutlu | −5 | 24, 315° |
| Yağmurlu | −10 | 32, 225° |
| Sisli | −8 | 4, 90° |

- Gökyüzü, güneş, pus, yağmur ve dumanın sürüklenmesi görünümdür (`data/view3d.json` › `weather`).
- Kanat altında kalan mühimmat görünür. Büyükler içte yer alır, istasyon sayısını aşan yük çizilmez. Atışta mühimmat boşalan istasyondan çıkar. Ortak modellerin boyutlarını `store_scale` belirler.
- ANKA-3'te iki dış askı yalnızca SOM-J gösterir. Hangarda örnek olarak bir çift, görev hazırlığında seçilen adet, uçuşta kalan adet görünür. Tek füze solda taşınır. Çift yükte önce sağ, sonra sol askı boşalır. Atıştan sonra pilon kalır. SOM-J yüklenmemişse pilonlar da gizlenir. TEBER ve TOLUN dış askılara taşınmaz. Taşıma modelinin kanatları katlıdır, ayrılan füze ortak uçuş modelini kullanır.
- **Mühimmat biçimleri (2.0 MÜHİMMAT-2, kullanıcı onayı, 14 Aralık 2026):** kanat altındaki mühimmat türüne göre dokuz biçimden biriyle çizilir (`data/view3d.json` › `store_shape`), boyu `store_scale` ile ölçeklenir. **MAM-C** (ince gri gövde, yuvarlak arayıcı burun, sarı bant, ortada dört kanat, kuyrukta dört kanatçık), **MAM-L** (kısa kalın gövde, yarım küre burun ve arayıcı camı, sarı bant, geniş kanatlar), **MAM-T** (dar arayıcı burun, geniş ön gövde, incelen arka gövde, sırtta kanat çifti) ve **TEBER** (yeşil bomba gövdesi, beyaz burun ve kuyruk kiti, beyaz kuşaklar) kullanıcının verdiği üretici görsellerine göre çizildi ve kendi renklerini taşır (2.0 MÜHİMMAT-2d, 14 Aralık 2026; oyuna resim ya da firma logosu eklenmez). **Roket** (ince uzun gövde, sivri burun): Cirit. **Füze** (eski ortak biçim): L-UMTAS, Hellfire, Brimstone, BA-7. **Bomba** (kalın gövde, burunda kanard, büyük kuyruk kanatları): Paveway IV, FT-9. **Süzülme bombası** (sivri burun, sırtta kanat çifti): TOLUN, GBU-39, FT-7. **SOM-J** (2.0 MÜHİMMAT-3, üretici görsellerine göre: köşeli açık gri gövde, keski burun, karında hava alığı, iki mavi bant, açılır kanatlar, kuyruk kanatçıkları; motorludur, alev ve duman iziyle uçar). Biçimler gerçek mühimmatın genel görünüşünü andırır, ölçülü kopya değildir. Önizlemeler (2.0 MÜHİMMAT-2c): brifingde kanat altı seçilen yüklemeyi görevdeki dizilişle gösterir (büyükler içte, artı/eksi ile hemen değişir); hangarda uçağın taşıyabildiği mühimmatlar, her türden bir çift olarak istasyonlar dolana dek dizilir. Küçük resimlerde eski füze biçimi görünür. Uçan mühimmat da aynı biçimle çizilir (2.0 MÜHİMMAT-2b; uzaktan seçilsin diye kanat altındakinden büyük): füze, roket ve SOM-J motor alevi ve duman iziyle uçar; MAM, bomba ve süzülme bombası motorsuzdur, alev ve duman izi bırakmaz. Hava savunması füzeleri eski ortak füze biçimindedir. Yalnızca görünümdür.
- **Alttan bakış (2.0 KAMERA-1, kullanıcı isteği, 14 Aralık 2026):** takip kamerası orta tuş ya da Shift + sol sürüklemeyle uçağın altına da iner; alt sınır yatayın 40° altıdır (`chase_camera.min_pitch_deg` = −40; önce yatayın 3° üstüydü). Kanat altındaki mühimmat böyle görülür. Kamera yatayın altına indikçe yüksekteki dikleşme ve ileriye bakış kapanır, bakış uçakta kalır. Kamera araziye girmez: yere yakınken (pistte) alttan bakış arazinin izin verdiği kadar iner. F kamerayı eski açısına döndürür. Yalnızca görünümdür.
- Filo, tamir, kredi ve görev geçmişi 2D ile aynı kurallarla işler.

**3D haritası (kullanıcı kararı, 4 Aralık 2026; `data/view3d.json` › `maps`):** Island-01 her yönden 512 birim büyütülür (2048 → 3072). Görev ve harita dosyalarındaki konumlar 2D sisteminde kalır, 3D açılışında birlikte kaydırılır; üs–hedef mesafeleri ve dolayısıyla enerji ve süre dengesi değişmez. Eklenenler: savunmaların çevresinde dik kaya sırtları (`walls`; yükseklik 115–125, taban yarıçapı 68–72), kıyı boyunca yeni sıradağlar, ormanlar ve nehir uzantıları. Büyütülen haritada arazi örnek aralığı 6 birimdir. Takımada haritası büyütülmedi.
- Görevlerde savunma değerleri `data/air_defense.json` ve zorluktan gelir (§15, §30–33).

**Kararlar (kullanıcı onaylı, 4 Aralık 2026):**
1. Alçakta savunmanın fark etme menzili kısalır (yukarıdaki çarpanlar). — 1.3
2. Kendi sensör ve kameran da araziye takılır: arazi arkası görülmez; yüksekte menzil tam, alçakta daralır (daralma değeri 1.4'te belirlenir). — 1.4
3. Atış için hedefe görüş hattı gerekir. — 1.3
4. Tırmanmak ilk sürümde enerji harcamaz.
5. Tuşlar: **Q** alçal, **E** yüksel; 1/2/3 zaman hızı olarak kalır. — 1.1

**3D taarruz (1.2):** atış, isabet, hasar ve menzil kuralları 2D ile aynıdır; menzil harita düzleminde ölçülür, yükseklik sayılmaz. Görüş hattı koşulu 1.3'te eklenir. Yalnızca gösterim değeri: mühimmat 280 birim/sn hızla, en az 0,6 en çok 1,6 sn uçar (`data/view3d.json` › `munition`). Keşif görünümü gelene kadar (1.4) görevin arama bölgesi yerde sarı halka ile gösterilir.

**Üs çevresi (1.6):** üssün 200 birim çevresi (2.0 Global Hawk: büyüyen üs için; önce 160) tam düzdür (yükseklik 9), 240 birimde araziye karışır (`data/view3d.json` › `base_flat_core`, `base_flat_radius`; önceki değerler 94 ve 170). Üs yapıları yalnızca görünümdür: vurulamaz, görüş hattını ve uçuşu etkilemez.

**Yer nesnelerinin görünümü ve yıkılışı (2.0 YER-1, 10 Aralık 2026):** Yalnızca görünümdür; hasar, can, isabet ve görüş kuralları değişmez.
- Malzeme: hedefler ve kamp binaları ortak yer malzemesini kullanır. Yüzey türleri: beton (kalıp derzleri, 6 m'lik zemin plakaları, gözenek, leke), oluklu sac (kemer çatılar; yer yer pas), boyalı metal, branda (kum torbası, kamyon brandası), cam, lastik (teker, palet), asfalt (pist, köprü yolu), moloz. Desen nesnenin kendi ölçüsünden üretilir (doku resmi yoktur); uzakta ince desen silinir.
- Kir: duvarların dibinde zeminden sıçrayan çamur (lastikte koyu), duvarlarda yağmur izi, üst yüzeylerde toz; zemine değen yerler gölgede kalır.
- Beton zemin (depo, komuta, radar, havaalanı, deniz üssü): kenarında arazinin üstüne yansıyan çakıl ve toz şeridi vardır, zeminin keskin kenarı araziye karışır.
- Yanık: hasar sırasına göre her yüzey kurumla kararır (pay 0 / 0,12 / 0,24 / 0,38 / 0,52; önceki düz kararmayla aynı), lekelerde koyulaşır, boya kahverengiye döner. Hafif hasardan itibaren zeminde ve duvar diplerinde düzensiz kenarlı iki kurum lekesi görünür.
- Yıkılış (parçalar havada eğilmez): yapı duvarları yerinde kalır, üstleri testere gibi düzensiz bir çizgiyle kırılır, kırık kenar kurumla kararır, içi koyu görünür; kırılan yapının dibinde moloz yığını belirir. Çatı ve üst kat dayandığı duvar kırılınca onunla birlikte iner (havada kalmaz); kemer çatılar önce kısmen kırılır. Yüksekteki ince levhalar (çatı örtüsü, radar platformu), araç kuleleri ve dönen antenler kopup yere düşer (dönen anten durur, kule uçağa dönmez). Direkler, borular ve vinç dibinden eğilir ya da devrilir. Araçlar, park etmiş uçaklar ve konteynerler yerinde çöküp yanar; gemi yan yatıp batar; köprü açıklığı bir ucundan nehre iner. Yıkılış sabittir: aynı model her görevde aynı biçimde yıkılır (rastgelelik kullanılmaz).
- Depo (2.0 YER-3, 10 Aralık 2026): beton zemin üstünde gerçek bir lojistik depo gibi çizilir: oluklu sac kaplı, beşik çatılı çelik depo binası (büyük sürgülü kapı, insan kapısı, pencereler, yağmur oluğu ve inişleri, çatı havalandırmaları, kapı önünde çarpma direkleri); toprak örtülü kemer cephanelik (beton ön duvar ve kanatlar, iki kanatlı çelik kapı, toprak üstünde havalandırma); toprak set içinde iki dik yakıt tankı (konik çatı, korkuluk, kafesli merdiven, borular ve vanalar) ve pompa binası; zeytin yeşili ve kum rengi konteynerler (biri üstte), brandalı ve tahta palet yığınları, ışık ve anten direği. Toprak set ve cephanelik örtüsü otlu toprak yüzeyidir. Yıkılış: hafif hasarda palet yığınları kırılır; orta hasarda üstteki konteyner düşer, ilk tank ve depo çatısı kırılır, cephanelik kapısı öne düşer; ağır hasarda ikinci tank kırılır, konteynerler yerinde çöker, direk eğilir; devre dışıda depo duvarları, cephanelik ön duvarı ve pompa binası kırılır. Hedefin boyutu, beton zemini ve hasar kuralları değişmez.
- Komuta tesisi (2.0 YER-3, 11 Aralık 2026): beton zemin üstünde gerçek bir korunaklı komuta yeri gibi çizilir: arka ve batı yüzü toprak setle örtülü, kalın döşemeli betonarme sığınak (zırh kapaklı mazgal pencereler, saçaklı çelik giriş kapısı, önünde üç beton T-duvar, çatıda hava alma kuleleri ve egzoz bacası, dış çelik merdiven, korkuluk); sığınağın üstünde sıvalı harekât katı (güneşlikli pencereler; çatıda klima üniteleri, kamçı antenler ve yagi anten); üçgen kesitli kafes haberleşme kulesi (panel antenler, mikrodalga çanakları, paratoner, kırmızı ikaz ışığı); kaide üstünde uydu haberleşme çanağı; kızaklı haberleşme kabini (klima, kamçı antenler, teleskopik direk); jeneratör ve yakıt tankı; kuzey ve doğu kenarda toprak dolu tel kafes (HESCO) duvar. Yıkılış: hafif hasarda kule dibinden tesisin içine eğilir; orta hasarda harekât katının çatısı (antenler, klima) kırılır, uydu çanağı yere düşer; ağır hasarda harekât katı kırılır, kabin ve jeneratör yerinde çöker, doğu duvarı yıkılır; devre dışıda sığınak ve T-duvarlar kırılır (toprak set yerinde kalır). Hedefin boyutu, beton zemini ve hasar kuralları değişmez.
- Radar istasyonu (2.0 YER-3, 11 Aralık 2026): beton zemin üstünde gerçek bir sabit hava gözetleme radar mevzii gibi çizilir: dört ayaklı çelik kafes kule (çapraz bağlar, ızgara platform, korkuluk, iç merdiven, kırmızı ikaz ışığı), tepede döner kaide ve dönen arama anteni (yatayda ve dikeyde eğri yansıtıcı, arka kafes, önde besleme boynuzu, üstte IFF anten dizisi); çatısında küçük radom olan sıvalı harekât binası (duvar tipi klimalar); sac kaplı verici kabini; jeneratör ve yakıt tankı; binadan kuleye ayaklı kablo kanalı; zemin kenarında dikenli tel kollu tel örgü çit (güneyde kapı boşluğu). Anten eskisi gibi döner. Yıkılış: hafif hasarda jeneratör çöker, yakıt tankı yırtılır; orta hasarda radom kırılır, verici kabini çöker; ağır hasarda anten kopup kulenin dibine düşer (dönmez), bina kırılır; devre dışıda kule dibinden tesisin içine eğilir. Hedefin boyutu, beton zemini ve hasar kuralları değişmez.
- Havaalanı (2.0 YER-3, 11 Aralık 2026): beton zemin üstünde gerçek bir askeri hava üssünün bir kesiti gibi çizilir: zemini boydan boya geçen asfalt pist (kenar çizgileri, kesikli orta çizgi, kenar ışıkları); pistin kenarında beton apron ve uçaklara giden sarı taksi çizgileri; burunları piste dönük üç savaş uçağı (tek motorlu genel bir avcı: kabarcık kanopi, karın hava alığı, kanat ucu füzeleri, gövde altı yakıt tankı, iniş takımı; ulusal işaret yok); beton kemerli korunaklı uçak sığınağı (önde raylı iki kanatlı çelik kapı, arkada egzoz saptırıcı); kontrol kulesi (camlı kabin, dış merdiven, anten, ikaz ışığı); rüzgâr tulumu; set duvarı içinde iki dik yakıt tankı. Yıkılış: hafif hasarda ilk uçak yerinde yanar ve pistte ilk krater açılır; orta hasarda kule kabini ve bir tank kırılır, ikinci uçak yanar, ikinci krater açılır; ağır hasarda üçüncü uçak yanar, ikinci tank kırılır, sığınak kapısı öne yere düşer, üçüncü krater açılır; devre dışıda sığınak kırılır. Krater: düzensiz yanık lekesi, kalkık toprak sırtı, koyu çukur, dışa kalkmış asfalt plakaları ve saçılan moloz (zemin kazılmaz; YER-1'de ertelenen krater). Hedefin boyutu, beton zemini ve hasar kuralları değişmez.
- Deniz üssü (2.0 YER-3, 11 Aralık 2026): beton rıhtım üstünde gerçek bir deniz üssü gibi çizilir: karada oluklu sac bakım ambarı (rıhtıma bakan iki sarmal kepenk), iki katlı liman ofisi (çatıda anten direği ve sabit liman radarı), raylı portal liman vinci (döner kabin, A çerçeve, denize uzanan kafes bom, kanca), konteynerler, rıhtım kenarında sarı emniyet şeridi ve babalar, aydınlatma direği; denize uzanan kazıklı iskele (babalar, dikey ve yüzer usturmaçalar, lambalar, uçta yeşil fener); iskelenin iki yanında palamarla bağlı iki savaş gemisi (V gövde, su hattında siyah şerit, eğik yüzlü gizli üst yapı, köprü camları, piramit direk, baca, baş topu, korkuluk, can salı kapları). Gemilerden biri hava savunmalıdır: baş güvertede sekiz hücreli dikey atış sistemi, üst yapının kıç ucunda yakın savunma topu (beyaz radar gövdesi ve kubbe, namlu demeti), direğin önünde ateş kontrol radarı kubbesi, aldatıcı atıcılar ve direğin tepesinde dönen 3B arama radarı. Öbür gemide kıç güvertede dört gemisavar füze kanisteri ve sabit seyir radarı vardır. Gemiler şimdilik ateş etmez (yalnız görünüm; gerçek ateş ayrı aşamada, değerler onaylanınca). Yıkılış: hafif hasarda bir konteyner yığını çöker; orta hasarda öbür konteynerler çöker, liman ofisi kırılır; ağır hasarda hava savunmalı gemi yan yatıp batar (radarı durur), ambar çatısı kırılır, vinç denize devrilir; devre dışıda ikinci gemi de batar, ambar kırılır. Hedefin boyutu, rıhtımı ve hasar kuralları değişmez.
- Köprü (2.0 YER-3, 11 Aralık 2026): gerçek bir karayolu köprüsü gibi çizilir: üç açıklık, iki şeritli asfalt yol (kenar çizgileri, kesikli orta çizgi, genleşme derzleri), iki yanda bordürlü kaldırım, alçak beton korkuluk duvarı üstünde galvaniz korkuluk, aydınlatma direkleri; dış açıklıklar dört öngerilmeli beton I kiriş ve diyaframlar üstünde, orta açıklık çelik Warren kafes (alt ve üst başlık, dikmeler, çaprazlar, üst rüzgâr bağları, portal dirsekleri, düğüm levhaları); nehir ayakları temel üstünde iki yuvarlak kolon ve çekiç başlık (mesnetler), kenar ayakları kıyıya gömülü beton duvar, kanat duvarları ve yaklaşım yolu. Yıkılış eskisi gibi: orta hasarda orta kafes açıklık, ağır hasarda batı açıklığı, devre dışıda doğu açıklığı bir ucundan nehre iner. Köprünün boyu, yeri ve hasar kuralları değişmez.
- Devriye gemisi (2.0 YER-4, 11 Aralık 2026): gerçek bir hızlı devriye botu gibi çizilir (32 m, görsel boyut içinde): V tabanlı, sert kenarlı gövde, eğik baş bodoslaması, düz ayna kıç, su hattında siyah şerit, su altı kırmızı boya; baş kasarada parapet, kıçta korkuluk; eğik yüzlü üst yapı, öne eğik köprü camları, köprü kanatlarında iki makineli tüfek, köprü üstünde elektro-optik nişangâh ve projektörler, baca, can salı kapları; dört ayaklı kafes direk, direk tepesinde dönen yüzey arama radarı, seren ve seyir fenerleri; baş güvertede gizli kuleli top; kıç güvertede kısa menzilli hava savunma fırlatıcısı (iki yanda ikişer füze tüpü, ortada elektro-optik kafa; şimdilik yalnız görünüm, gerçek ateş ayrı aşamada) ve beşikte sert gövdeli şişme bot, bot vinci. Dümen suyu: baş dalgası, gövde yanında köpük, kıçta açılan köpük izi, iki yana açılan Kelvin dalgaları; yalnız gemi giderken görünür, gemi durunca ya da batınca kaybolur. Yıkılış: hafif hasarda radar durur, hava savunma fırlatıcısı çöker; orta hasarda direk sancağa devrilir, bot çöker; ağır hasarda köprü katı kırılır, top namlusu sarkar; devre dışıda gemi yan yatıp oturur (güverte su hizasında, kırık üst yapı su üstünde). Hedefin boyutu, canı ve hareket kuralı değişmez.
- Konvoy (2.0 YER-4, 11 Aralık 2026): gerçek bir askeri ikmal konvoyu gibi sık düzende giden dört araç çizilir (~32 m; araçlar gerçek ölçüde, aralar ~2 m; uçlar görsel boyut çemberinin biraz dışına taşar): önde mayına karşı korumalı zırhlı 4x4 (V taban, motor kaputu, eğik kalın camlar, zırh kapılar, arka kapıda yedek teker, tavanda uzaktan kumandalı silah istasyonu, kamçı antenler), brandalı 4x4 yük kamyonu (düz burunlu kabin, kasada çember üstüne branda, yakıt deposu, alet kutusu, yedek teker, hava emiş borusu), yakıt tankeri (elips kesitli tank, kuşak bantları, üstte yürüme yolu ve kapaklar, arkada hortum dolabı ve merdiven), ikinci brandalı kamyon. Araçlar zeytin yeşili kamuflajlıdır (ulusal işaret ve yazı yok). Konvoy eğimli yolda öne-arkaya ve yana yatar, iki ucu zemine oturur. Yıkılış eskisi gibi: hafif hasarda ilk kamyon, orta hasarda tanker, ağır hasarda öncü araç, devre dışıda son kamyon yerinde yanar. Hedefin boyutu, canı ve hareket kuralı değişmez.

## 43. Görüntü kalitesi (1.6)
Ana menüden ve görev ekranından seçilir, kaydedilir (`options.json`). Yalnızca görünümü etkiler. Değerler `data/view3d.json` › `quality`:

| Kademe | 3D çözünürlüğü | Gölge | 1080p ölçümü (takip / içeriden / kuş bakışı) |
|---|---|---|---|
| Düşük | %67 | yok | 106 / 113 / 90 FPS |
| Orta (varsayılan) | %80 | 2 dilim, 600 birim | 69 / 76 / 59 FPS |
| Yüksek | %100 | 4 dilim, 900 birim | 48 / 53 / 42 FPS |

Ölçüm: 6 Aralık 2026, §49–§51 sonrası. Intel Iris Xe, 1920×1080 tam ekran, "Üç Hedef", açık hava, uçak havada, oyun duraklatılmış, kare sınırı kapalı, Godot editörü açık, editör sürümüyle (paketlenmiş exe ile değil). Parlama (§48) Orta ve Yüksek'te açıktır. Arayüz her kademede tam çözünürlüktedir.

Uçuşta (Orta, 5x hız), takip / içeriden / kuş bakışı: açık hava 62 / 73 / 56 FPS, yağmur 63 / 71 / 56 FPS. En yavaş %1 kare 17–20 ms; bazı ölçümlerde tek seferlik 40–56 ms takılma görüldü (nedeni incelenmedi).

Kenar yumuşatma (§66'da eklendi): Düşük'te yok, Orta ve Yüksek'te SMAA.

## 44. Elle yönlendirme (1.6, kullanıcı kararı)
- **Sol tuş basılı çekme:** sağa/sola çekmek uçağı o yöne döndürür; yukarı çekmek yükseltir, aşağı çekmek alçaltır. Yön uçağa göredir (ekrana göre değil).
- Çekme miktarıyla orantılıdır: ilk 14 piksel etkisiz, 140 pikselde tam (`data/view3d.json` › `steering`). Tam dönüş uçağın kendi `turn_rate_deg` değeridir; tırmanma ve alçalma hızı §42'deki değerlerdir.
- **Serbest yükseklik:** Alçak ile uçağın Yüksek kademesi arasında her değer seçilebilir. Q / E veya düğmeler yeniden kademeye döndürür. Yanan düğme en yakın kademedir. Savunma ve sensör çarpanları o anki yükseklikten hesaplanır (§42); arazi takibi sürer, uçak dağa çarpmaz.
- **Bırakınca** uçak yönünü ve yüksekliğini koruyup düz uçar. Sağ tık otomatik rotaya döndürür; inmek için üsse sağ tıklanır.
- **Harita kenarı:** kenara 160 birim kala dışarı doğru uçan uçak kendiliğinden içeri döner.
- Yerde, kalkışta, pistte yavaşlarken, otomatik dönüşte ve ikmalde yönlendirilemez. Düşük enerjide otomatik dönüş elle uçuşu keser (§25).
- Elle uçarken sağ tıkla atış ve sol tıkla (sürüklemeden) hedef bilgisi aynen çalışır.
- Kamera artık **orta tuşla** (veya Shift + sol sürükleme) döndürülür.

## 45. Nehir suyu ve bitki örtüsü (1.6)
Yalnızca görünümdür; atış, savunma ve uçuş kuralları değişmez. Değerler `data/view3d.json` › `river`, `vegetation`.
- **Nehir:** yatak kaynaktan denize hiç yükselmez; arazi en az 3, en çok 28 birim yarılır ve iki yakada su seviyesinden yüksek bir kıyı bırakılır. Kaynakta ince, denize doğru genişler.
- **Arazi değişikliği:** bu yarma nehir çevresinde zemin yüksekliğini değiştirir; görüş hattı yalnızca bu dar şeritte etkilenebilir.
- **Island-01'in ikinci nehri** 3D haritaya eklenen dağların üzerinden geçtiği için 3D'de ayrı bir güzergahtan kuzey kıyısına akar (`maps` › `river_courses`).
- **Bitkiler:** ormanlarda iğne yapraklı ve yapraklı ağaçlar karışıktır (yapraklı payı %28); nehir kıyılarında ve çayırlarda seyrek ağaç ve çalı vardır. Su, üs çevresi (250 birim) ve hedef çevresi (45 birim) boş kalır. Çalılar 1.100 birimden uzakta çizilmez.
- Ağaçlar ve çalılar görüşü kesmez, hedef gizlemez.
- Ek bitkilerin (kıyı ve çayır) sıklığı görüntü kalitesine bağlıdır: Düşük %25, Orta %60, Yüksek %100. Ormanlar her kademede aynıdır.

## 46. Deniz durumu (1.6, kullanıcı isteği)
Yalnızca görünümdür; isabet, rüzgar etkisi ve uçuş değişmez. Değerler `data/view3d.json` › `weather` › hava › `sea`. Dalgalar o havanın rüzgar yönünde ilerler.

| Hava | En yüksek dalga (birim) | Tepe köpüğü | Görünüm |
|---|---|---|---|
| Açık | 0,7 | yok | sakin, koyu mavi |
| Bulutlu | 3,2 | az | çalkantılı |
| Yağmurlu | 6,0 | yoğun | kabarık, koyu gri, kıyıda geniş köpük |
| Sisli | 0,25 | yok | durgun (rüzgar zayıf) |

- Kıyıya yaklaşırken dalga küçülür; karayı basmaz.
- Dalganın yüksekliği kameranın önündeki yaklaşık 900 birimde gerçektir; daha uzakta yalnızca ışık ve köpükle görünür.
- Nehirler hava durumundan etkilenmez.

## 47. Gün saati (1.6, kullanıcı kararı)
Hazırlık ekranında seçilir: **Sabah**, **Öğle** (varsayılan), **Akşam**. Değerler `data/view3d.json` › `daytime`.
- Yalnızca görünümdür: isabet, savunma, sensör ve uçuş aynıdır. Gece yoktur.
- Sabah güneş doğuda alçak ve pembe-sarı; akşam batıda alçak ve turuncu, gölgeler uzun. Öğle önceki görünümdür.
- Kapalı havada saatin renk tonu soluklaşır. Keşif örtüsü sabah ve akşam koyulaşır. Hava savunması görüş örtüsü (kırmızı) karanlıkta soluklaşır (`danger_scale`: Sabah 0,85, Öğle 1, Akşam 0,6, Gece 0,35; §66). Sensör yelpazesinin dolgusu da aynı oranlarda soluklaşır (`sensor_scale`: Sabah 0,85, Öğle 1, Akşam 0,6, Gece 0,35; §66).
- Seçim ses ve görüntü kalitesi gibi kaydedilir (`options.json`); "tekrar dene" aynı saati kullanır.

## 48. Efektler (1.6, kullanıcı kararı)
Yalnızca görünüm ve sestir; isabet, hasar ve uçuş değişmez. Değerler `data/view3d.json` › `effects`, `weather` › `rain` › `lightning`.
- **Patlama:** savrulan parçalar; yerdeki büyük patlamada ayrıca yayılan şok halkası ve görev boyunca kalan yanık izi (en çok 12). Havada ve denizde iz kalmaz.
- **Uçak:** kalkış ve inişte pist tozu (yağmurda su serpintisi; 2.0 TB2 oyun testi, 10 Aralık 2026, kullanıcı onayı: yalnız pist şeridinin üstünde ve tekerler yere değmek üzereyken, `view3d.json` › `effects.dust_height` 8 birim ≈ 3 m, önce 32; son yaklaşmada ağaçların üstünde toz kalkmaz); jetlerde art yakıcı görünümü (1.9, kullanıcı isteği): beyaz-sarı akkor lüle çekirdeği, turuncu halka ve arkaya uzanan, turuncudan mor-pembeye dönüp sönen üç katmanlı alev; alev boyu titrer. Kısa egzoz izi sürer. Pervaneler uçarken döner.
- **Hasarlı uçak** (1.9, kullanıcı isteği): savunma mühimmatı görüntüde uçağa varınca, sağ kanattan duman çıkar ve uçağın arkasında iz bırakır. Canı %75'in altında açık gri, %50'nin altında koyu duman; %35'in altında kanatta alev yanar, duman alevin gerisinden başlar. Duman 0,07 saniyede bir tüter; yerde (iniş sonrası) üç kat seyrektir. Üste ikmalde can dolunca kesilir.
  - **Gövdede isabet izi (1.9, kullanıcı isteği; 6 Aralık 2026'da kullanıcı kararıyla küçültüldü, delikler kaldırıldı):** her isabet uçağın boyasında küçük bir yanık izi bırakır: ortası kurumla kararır, kurum kuyruğa doğru biraz uzar, çevresi kahverengi ısı izidir. Yalnızca boyadır; uçağın yapısı bozulmaz. İlk iz dumanın çıktığı sağ kanattadır; sonrakiler gövde ve kanatlara dağılır (en çok 6; sonrası son izi biraz büyütür). İzin boyu kanat açıklığının `hit_radius` (0,045; TB2'de yaklaşık 0,5 m) katı, büyük isabette en çok 1,4 katıdır. Can `pit_below` (%50) altına inince izlerin çevresinde küçük şarapnel delikleri (koyu noktalar) belirir, %25'te en yoğundur. Uçak yanarken (%35 altı) izlerin ortasında seyrek kor parlar ve uçak çok hafif yalpalar (`wobble` 0,015 radyan). Mühimmatta iz çıkmaz. Can dolunca izler silinir. Yedek uçakta iz yoktur.
  - **Düşüş (1.9, kullanıcı isteği, 7 Aralık 2026; önce havada patlayıp kayboluyordu):** canı biten uçak, savunma mühimmatı görüntüde varınca isabet alır ve yanarak düşer: ileri hızının `forward_share` (0,8) kadarıyla süzülür (yatay hız `drag` 0,35 ile azalır), burnu yere döner (en çok `max_pitch` 1,1 radyan), kendi ekseninde döner (`roll_rate` 1,6 radyan/sn), arkasında alev ve kara duman bırakır. Yerçekimi düşüş yaklaşık `fall_seconds` (3 sn) sürecek biçimde seçilir, en az `min_gravity` (15); alçakta düşüş daha kısadır. Yere çarpınca patlar, enkaz yerinde tüter, düşme sesi o an çalar. Burun kamerası açıksa takip kamerasına geçilir. Yalnızca görünümdür: uçak durumu devre dışı kalınca değişir. Düşüş gerçek süreyle işler; oyun duraklatılınca bekler, görev bitince tamamlanır. Yerdeki uçak olduğu yerde patlar. Değerler `data/view3d.json` › `crash`.
  - Değerler `data/view3d.json` › `aircraft_damage` (`smoke_below` 0,75, `dark_below` 0,5, `fire_below` 0,35, `puff_seconds` 0,07, `hit_radius` 0,045, `pit_below` 0,5, `wobble` 0,015).
- **Şimşek:** yalnızca yağmurlu havada, 8–20 saniyede bir; gök aydınlanır, 0,4–2,2 saniye sonra gök gürler. Duraklatınca durur.
- **Parlama:** patlama, şimşek ve jet alevi parlar. Düşük görüntü kalitesinde kapalıdır.
- **Sarsıntı:** 360 birimden yakın patlama ve uçağa isabet kamerayı kısaca sarsar; uzaklaştıkça zayıflar.

## 49. İçeriden görünüm (1.6, kullanıcı isteği)
Yalnızca görünümdür; uçuş, atış, keşif ve savunma kuralları değişmez. Değerler `data/view3d.json` › `inside_camera`.
- **V** tuşu sırayla takip → içeriden → kuş bakışı → takip geçer. Görev takip kamerasıyla başlar.
- Kamera uçağın burnundadır, uçakla birlikte döner, yatar ve yunuslar; uçağın gövdesi çizilmez. Pilot kabini çizilmez.
- **Uçuş göstergesi:** gerçek ufka oturan ufuk ve yunuslama çizgileri, burun işareti, yön şeridi, hız ve yükseklik kutuları.
- **Radar ekranı** (sol alt): uçak ortada, burnu yukarıda; radar dairesi, kamera konisi, mühimmat menzilleri, üs, kuzey ve yalnızca keşfedilmiş hedef ve savunmalar (savunmanın ateş menziliyle). Ölçek en uzak menzile göre kendiliğinden ayarlanır; ekran dışındaki nesne kenarda küçük görünür.
- Yerdeki sensör ve menzil çizgileri de görünmeye devam eder.
- Orta tuş (veya Shift + sol) sürükleme etrafa baktırır, tekerlek görüşü daraltır veya genişletir, **F** ileriye döndürür.
- Uçak düşerse görünüm kendiliğinden takip kamerasına döner.

## 50. Menzillerin iki katına çıkarılması (1.6, kullanıcı kararı)
Uçuş yüksekliği ve hıza göre menziller kısa kalıyordu: daireler uçağın altında ve gerisinde görünüyordu. Radar, kamera, mühimmat ve hava savunması menzilleri ile gizli savunmanın `activation_range` değeri **2 ile çarpıldı** (§3, §6, §21, §34 güncel). Hız, hasar, isabet, kilit ve ateş aralığı değişmedi.
- Sensör ve kamera yalnız uçak havadayken çalışır: görev başında pistten hedef görülmez. **Tekerler yerdeyken de çalışmaz (2.0 UÇTAN-UCA KEŞİF-1, kullanıcı onayı, 13 Aralık 2026):** pistte yavaşlarken (teker koyduktan sonra) ve kalkış koşusunun başında (yükselme payı `view3d.json` › `sensor_ground` › `min_lift` = 0,15'in altındayken; TB2'de koşunun ilk 18 birimi) keşif yapılmaz. Önce uçak pistten ayrılmadan ve teker koyduktan sonra da keşif sürüyordu.
- Orta (başlangıç) kademede savunmalar pistteki uçağı arazi yüzünden görmez. Yüksek kademede "Üç Hedef" ve "Korunan Komuta" savunmaları üs çevresini görebilir.
- Görev dengesi bu değerlerle henüz ayarlanmadı (1.0-A).

## 51. Üste uçak ve mühimmat değiştirme (1.6, kullanıcı isteği)
- Uçak yerdeyken (pistte) alt şeritte **Hangar** düğmesi görünür. Pencerede uçak ve yükleme seçilir. İkmal sürerken de açılabilir.
- **Süre:** uçağın `service_seconds` değeri (10 sn oyun zamanı). Görev süresi işlemeye devam eder; bu sırada hareket ve atış yoktur.
- **Uçak değişimi:** sürenin ilk yarısında eski uçak hangara girer, ikinci yarısında yeni uçak hazır, tam enerjili ve seçilen yüklemeyle çıkar. Aynı uçak seçilirse yalnız mühimmat değişir.
- **Eski uçak:** hasarlıysa tamire girer ve o görevde bir daha seçilemez (tamir ve bedeli görev sonunda, §28 ve §29). Hasarsızsa yeniden seçilebilir.
- **Kayıp ve yedek:** uçak düşerse ve hangarda hazır uçak varsa görev bitmez; oyun durur, yedek seçilir (veya görev bırakılır). Düşen uçak kalıcı olarak silinir. Yedek hangardan çıkar (süre aynı). Yedekle uçulup inilmeden görev başarılı sayılmaz; hedefler tamamlanmışken yedek üste bekliyorsa ekranda "üsse dön" yerine kalkıp inmesi gerektiği yazar. Hazır uçak yoksa görev eskisi gibi biter.
- **Kredi:** yeni yüklemenin bedeli, görevde harcananlar düşüldükten sonra kalan krediyi aşamaz. Yalnız kullanılan mühimmat ödenir.
- Uçak tipi değişince hız, enerji, sensör, tavan, kilitlenme çarpanı, ses ve model de değişir. Puan son uçulan uçağın değerleriyle hesaplanır.

## 52. Mühimmat menzilleri (1.7, kullanıcı kararı)
GDD §2'ye istisna: menziller üreticinin yayımladığı değerlerden türetilir (kaynaklar `docs/TEKNIK_BILGILER.md`). §3 ve §50'deki menzil sayılarının yerine geçer. Hasar ve isabet oyun değeridir.

| Mühimmat | Yayımlanan | Azami (`range`) | Asgari (`min_range`) |
|---|---|---|---|
| MAM-C | 1–8 km | 360 | 130 |
| MAM-L | 1–15 km | 500 | 130 |
| MAM-T | İHA'dan 30+ km | 700 | 0 |
| Teber-82 | 2–28 km | 680 | 180 |
| TOLUN | 102 km | 1300 | 0 |

- **Azami menzil** yayımlanan azami değerin kareköküyle orantılıdır (MAM-L = 500 esas alınarak, yuvarlanmış). **Asgari menzil** de aynı karekök kuralıyla sıkıştırılır: 1 km = 130, 2 km = 180; yayımlanmayanlarda 0'dır (`data/view3d.json` › `range_scale`: 15 km = 500 birim). **Değişiklik (11 Aralık 2026, kullanıcı onayı):** önce asgari menzil azami menzile düz oranlıydı (MAM-C 45, MAM-L 35, Teber 50); aynı gerçek değer (1 km) iki mühimmatta farklı çıkıyordu.
- **Yükseklik:** azami menzil Yüksek'te %100, Orta'da %85, Alçak'ta (ve yerde) %60; aradaki yüksekliklerde ara değer (`view3d.json` › `altitudes` › `weapon_range_factor`). Asgari menzil değişmez.
- Asgari menzilden yakına atış reddedilir ("Çok yakın"), mühimmat harcanmaz. Seçili mühimmatın asgari menzili turuncu halkayla ve radarda gösterilir.
- Hazırlık ekranı ve mühimmat düğmesi azami (Yüksek kademe) menzili yazar; halkalar ve hedef bilgisi o anki yüksekliğe göredir.
- Güdüm tipi ve uçuş süresi §53'tedir.

## 53. Güdüm tipi ve uçuş süresi (1.7)
Değerler `data/munitions.json` (`guidance`, `speed`).

| Mühimmat | Güdüm | Uçuş hızı (birim/sn) |
|---|---|---|
| MAM-C, MAM-L, MAM-T | `laser` | 90 |
| Teber-82 | `gps` | 80 |
| TOLUN | `gps` | 110 |

- **Lazer:** atış anında hedefe görüş hattı gerekir (2.0: ayrıca kamera menzili, §76). **GPS:** hedef daha önce keşfedilmişse (haritada görünüyorsa) arazi arkasından da atılır. Teber'in lazer modu modellenmez.
- **Uçuş süresi:** mesafe / hız, oyun zamanıdır (2x ve 5x'te kısalır, duraklatmada bekler). Mühimmat atışta harcanır, zar atışta atılır; hasar, mesaj, isabet sesi ve patlama **varışta** gelir.
- Atıştan sonra uçak uzaklaşabilir veya düşebilir; yoldaki mühimmat yine varır. Hedef o sırada yıkılmışsa ek hasar olmaz.
- Hızlar kataloglarda yayımlanmaz; oyun varsayımıdır. GPS güdümlü mühimmat görüntüde yay çizer (görüntüdeki yay arazi çarpışması hesaplamaz).

## 54. Radar haritalama (1.7, kullanıcı kararı)
- Radar keşif uçağı **ANKA**'dır: havadayken `scan_radius` **900** (önce 440, §34'ün yerine). Yükseklik çarpanı (§42) ve arazi gölgesi yine geçerlidir.
- Açılan alan görev boyunca açık kalır: ANKA ile haritalayıp üste **Hangar**'dan (§51) taarruz uçağına geçilir; GPS güdümlü mühimmat keşfedilen hedefe uzaktan atılır.

## 55. Katmanlı hava savunması ve görünmezlik (1.8, kullanıcı kararı)
Değerler `data/air_defense.json`, `data/aircraft.json` (`radar_signature`) ve `data/missions.json` içindedir. Tek savunmanın (`sam_01`) yerini beş katman alır; hepsi **düşman** savunmasıdır.

| Katman | Gerçek menzil / irtifa | Oyun menzili | Tavan | Algılayıcı | Can | Atış aralığı | İsabet | Hasar | Kilit |
|---|---|---|---|---|---|---|---|---|---|
| KORKUT | ~4 km / yayımlanmamış | 260 | 3.000 m (varsayım) | radar | 60 | 4 sn | %45 | 12 | 2 sn |
| SUNGUR | 8+ km / 4 km | 360 | 4.000 m | kızılötesi | 40 | 8 sn | %55 | 25 | 2 sn |
| HİSAR A+ | 15+ km / 10+ km | 500 | 10.000 m | radar | 80 | 10 sn | %65 | 30 | 3 sn |
| HİSAR O+ | 40+ km / 15+ km | 820 | 15.000 m | radar | 100 | 12 sn | %70 | 40 | 4 sn |
| SİPER | 100+ km / ~20 km | 1300 | 20.000 m | radar | 120 | 16 sn | %75 | 60 | 6 sn |
| SAMP/T (2.0, §71) | ~120 km / ~20 km | 1410 | 20.000 m | radar | 120 | 14 sn | %75 | 60 | 5 sn |
| Tor-M1 (2.0, §120) | 12 km / 6 km | 447 | 6.000 m | radar | 70 | 8 sn | %45 | 30 | 3,5 sn |
| S-300 PMU1 (2.0, §120) | 150 km / ~30 km | 1581 | 30.000 m | radar | 130 | 16 sn | %70 | 70 | 6 sn |
| Patriot PAC-3 (2.0, §120) | ~100 km / ~24 km | 1291 | 24.000 m | radar | 120 | 12 sn | %80 | 60 | 5 sn |

- **Menzil sıkıştırması:** mühimmatla aynı (§52): gerçek km'nin karekökü, 15 km = 500 birim. Kaynaklar `docs/TEKNIK_BILGILER.md` §6.
- Can, atış aralığı, isabet, hasar ve kilit **oyun denge değeridir**; yayımlanmış verilerden türetilmez. Zorluk (§30) isabeti ve atış aralığını her katmana aynı biçimde uygular (§30 tablosundaki mutlak sayılar HİSAR A+ örneğidir).
- Asgari menzil ve asgari irtifa uygulanmaz.
- **Eğik menzil (11 Aralık 2026, kullanıcı onayı):** savunmanın gerçek menzili eğik mesafedir; uçak yükseldikçe yerde ölçülen erişimi √(R² − h²) olur (R: gerçek menzil km, h: uçağın göstergedeki yüksekliği km). Hesap gerçek km'de yapılır, sonra §52'deki karekök kuralıyla geri sıkıştırılır (`sight_rules.gd` › `horizontal_reach`). Menzil halkası, radar ekranı, görüş örtüsü, kilit, ateş, TEHDİT uyarısı ve isabet şansının menzil payı bu erişimi kullanır. Radar izi çarpanı bundan sonra uygulanır. Örnekler (Yüksek kademe): HİSAR A+ TB2'ye (6.100 m) 500 → 478, ANKA'ya (9.100 m) 500 → 446; HİSAR O+ Akıncı'ya (12.200 m) 820 → 801; SİPER aynı yükseklikte 1300 → 1295; SUNGUR TB2 Orta'ya (3.050 m) 360 → 345. Alçak'ta (1.000 m) fark küçüktür: KORKUT 260 → 256, SUNGUR 360 → 358.
- **Tavan:** uçağın göstergedeki yüksekliği savunmanın tavanından büyükse savunma onu göremez: kilit, ateş, etkinleşme, TEHDİT uyarısı, görüş çizgisi, görüş örtüsü ve radar ekranındaki menzil dairesi yoktur. Kademeler: Alçak 1.000 m, Orta tavanın yarısı, Yüksek uçağın tavanı.

| Savunma | Ulaşabildiği uçuş seviyesi |
|---|---|
| KORKUT | yalnız Alçak |
| SUNGUR | Alçak; TB2'nin Orta seviyesi |
| HİSAR A+ | Alçak, Orta; TB2 ve ANKA'nın Yüksek seviyesi |
| HİSAR O+, SİPER, SAMP/T | hepsi |

- **Görünmezlik:** radarlı savunmanın bu uçağa karşı menzili `radar_signature` ile çarpılır: ANKA-3 **0,35**, Kızılelma **0,45**, Valkyrie **0,4**, diğerleri 1 (§131). SUNGUR (kızılötesi) etkilenmez. Katsayılar oyun varsayımıdır; üreticiler sayısal radar izi yayımlamaz. §34'teki `lock_multiplier` (ANKA-3'e 2 kat kilit süresi) **kaldırıldı**.
- Yükseklik çarpanı ve arazi gölgesi (§42) tavan ve radar iziyle birlikte uygulanır.

| Görev | Savunmalar (2D koordinatı) |
|---|---|
| 1. İlk Sorti | yok |
| 2. Üç Hedef | SUNGUR (1000, 1000), HİSAR A+ (1250, 720) |
| 3. Korunan Komuta | HİSAR A+ devriye (754, 900) ↔ (554, 900), HİSAR A+ gizli (1300, 650; 560), SUNGUR (1300, 940) |
| 4. Takımada Baskını | HİSAR A+ (1184, 764), KORKUT (1320, 1430), SUNGUR (600, 620), HİSAR O+ (1330, 900) |
| 5. Takımada Keşfi | HİSAR A+ (1154, 764), KORKUT gizli (1300, 1440; 320), SUNGUR (560, 640), HİSAR O+ (1330, 900), SİPER (1315, 733) |

- **Görünüm** (`visual.model`, yalnız görünümdür): KORKUT paletli araçta iki namlulu kule ve arama radarı; SUNGUR hafif 4x4 araçta dört atımlı kule; HİSAR A+ paletli araçta dört kanisterli kule; HİSAR O+ 6x6 kamyonda dikey kanisterler ve radar; SİPER 8x8 kamyonda eğik kalkan kanister bloğu ve yanında radar aracında dönen panel. Kule uçağa döner, radar döner; hasarda parçalar devrilir. KORKUT (2.0 YER-2) bir batarya olarak görünür: önde iki Silah Sistemi Aracı, arkada direğinde dönen arama radarı ve iki uzun telsiz anteni olan Komuta Kontrol Aracı (görsel boyut içinde; gerçek bataryada araçlar daha açık durur). Silah aracı gerçek araca göre çizilir: ACV-30 tipi paletli şasi, çok yüzlü kule, kafes silah kolunda iki 35 mm namlu, kule arkasında takip radarı ve elektro-optik, kulenin iki yanında dörder sis bombası atıcısı, üç tonlu kamuflaj (kum, zeytin yeşili, koyu gri). Kule, namlu ve takip radarı uçağı görürken ona sınırlı hızla döner (kule ~90°/sn, namlu ve radar ~57°/sn; namlu −15° … +85°); görmeyince kule yerinde kalır, namlu bekleme açısına iner. Kod çizimi kuleler de aynı hızla döner. Devriyedeki savunma aracı gidiş yönüne döner, devriyenin ucunda yerinde döner (~40°/sn). Hasarda birinci silah aracının namlusu ve takip radarı eğilir, arama radarı kopup düşer (orta hasar); kuleler kopup aracın yanına düşer, ikinci aracın namlusu da eğilir (ağır hasar); araçlar yanar (devre dışı). Yalnız görünümdür; isabet, görüş ve kilit kuralları değişmez. HİSAR A+ (2.0 YER-2) da gerçek araca göre çizilir: KORKUT ile aynı paletli şasi, arkası yükseltilmiş elektronik bölmesi, arka köşelerde dik duran ikişer kanisterli iki fırlatıcı (4 atışa hazır füze), ortada A-çerçeve direk; direğin tepesinde dönen dikdörtgen arama radarı, altında elektro-optik kutu (termal/gündüz kamera, lazer mesafe ölçer), önde 7,62 mm uzaktan komutalı silah; zeytin yeşili üzerine koyu yeşil ve kara lekeler. E/O kutusu uçağı görürken ona döner. Kapalı (uyuyan) savunmanın radarı dönmez. Kapalıyken ya da yürürken (devriye) fırlatıcılar öne, bölme tavanına yatar, direk radar ve E/O ile birlikte öne katlanır (radar ön güvertede yatar); savunma açılınca ~8 sn'de dikilir; direk katlıyken E/O uçağı izlemez. Yalnız görünümdür; atış kuralları değişmez. Hasarda radar durur ve E/O eğilir (orta hasar), direk radarla birlikte ve bir fırlatıcı eğilir (ağır hasar), araç yanar ve öbür fırlatıcı devrilir (devre dışı). HİSAR O+ (2.0 YER-2) fırlatma aracıdır: 6x6 arazi kamyonu, burunlu kabin, kabin arkasında ekipman bölmesi ve üstünde uçağa dönen elektro-optik kafa, katlanmış yükleme vinci; kasanın arkasında yan yana üç, arka arkaya iki kanisterlik blok, arkasında yere inen taban levhası, teleskopik direk (tepede anten kümesi) ve dört dengeleme ayağı. Çalışırken blok dik, direk açık, ayaklar yerdedir; kapalıyken ya da yürürken blok kasaya yatar, direk iner, ayaklar ve levha kalkar; savunma açılınca blok ~8 sn'de dikilir. HİSAR O+ bir batarya olarak görünür: fırlatma aracının sağında arama radarı vardır (4x4 çekici kamyon, kasasında jeneratör, dolaplar ve brandalı yük; tek dingilli römorkta dolaplar, korkuluklu üst güverte, merdiven, ışık direği, dört ayak; güvertede geriye yatık büyük dikdörtgen panel döner). Kapalı savunmanın radarı dönmez. Boya kum üzerine zeytin yeşili ve kahverengi lekeler, kanister bloğu düz yeşil. Hasarda direk ve E/O eğilir, radar paneli kopup düşer (orta hasar), blok devrilir (ağır hasar), araçlar yanar (devre dışı). Yalnız görünümdür; kurallar değişmez. SİPER (2.0 YER-2) de bir batarya olarak görünür: fırlatma aracı 8x8 kamyon, kabin arkasında güç ünitesi, kasanın önünde kapaklı cihaz dolapları; arkadan menteşeli, iki pistonla öne doğru ~55° kalkan altı kutu kanisterli blok (yan yana üç, iki kat; eğik atış), arkada yere inen levha, dört ayak. Yanında ateş kontrol radarı: 6x6 kamyon, kabin arkasında cihaz bölmesi, döner kaide üstünde geriye yatık uzun panel (arkasında iki kablo kanalı), arkada soğutma dolabı, dört ayak, merdivenler. Boya düz kum rengi. Kapalıyken ya da yürürken blok kasaya yatar, pistonlar iner, radar paneli geriye yatar (katlı panel dönmez, düz konumuna döner), ayaklar ve levha kalkar; açılınca blok ~8 sn'de kalkar. Hasarda radar paneli kopup düşer (orta hasar), pistonlar çöker ve blok kasaya yığılır (ağır hasar), araçlar yanar (devre dışı). Gerçek bataryadaki ateş kontrol merkezi aracı çizilmedi. Yalnız görünümdür; kurallar değişmez.
- Görüş örtüsü (C): uzun menzilde kare boyu büyür ve hesap birkaç kareye yayılır; örtü bir iki saniye gecikmeyle güncellenebilir.
- **Denge (1.0-A, kullanıcı kararı, 6 Aralık 2026):** hedef zorluk eğrisi TB2 için 1. görev risksiz, 2. hafif, 3. orta, 4. ve 5. zor. "2. Üç Hedef"te KORKUT yerine HİSAR A+ kondu (yüksekten uçmak artık riskten muaf değil); "3. Korunan Komuta"nın derecesi "orta" yazıldı; "5. Takımada Keşfi" açıklaması ANKA veya ANKA-3 önerir. Ölçüm: üsten hedefe düz uçuşta hedef başına beklenen can kaybı (kaba hesap, uçuş oynatılmadı). Her görevde arazi arkası veya uzaktan atışla risksiz yol bulunur; bu bilinçli bırakıldı. ANKA-3'ün gücü fiyatıyla dengelenir. Ekonomi ve mühimmat hasarı bu adımda değişmedi.
- **Denge (2.0, kullanıcı kararı, 8 Aralık 2026):** "3. Korunan Komuta" fazla kolaydı (otomatik ölçümde beş uçak tipiyle de kayıp 0): devriye KORKUT yüksekten uçan uçağa ulaşamıyordu. Devriye savunması HİSAR A+ yapıldı ve batıya, depo tarafına alındı; üs menzil dışındadır (en yakın 610, menzil 500). Ölçüm (10 seed, yüksek irtifa): TB2 ve ANKA görev başına ortalama 0,8 uçak kaybeder, Akıncı, ANKA-3 ve KIZILELMA 0; başarı %100.
- **İsabet şansı (1.9, kullanıcı kararı, 7 Aralık 2026; önce yalnızca savunmanın oranı ve zorluk):** her atışta şans yeniden hesaplanır ve zar bu şansa göre atılır. Hesap `air_defense_system.gd` › `hit_chance`, değerler `data/game_settings.json` › `defense_hit` ve `data/weather.json` › `game_stats` › `defense_hit_modifier`.
  - **Başlangıç:** savunmanın oranı (tablodaki) + zorluk payı (§30).
  - **Hava (sensöre göre puan):** Açık 0 / 0; Bulutlu radar 0, kızılötesi −10; Yağmurlu radar −5, kızılötesi −20; Sisli radar 0, kızılötesi −15. (Oyuncunun atışındaki hava payı ayrıdır: §16.)
  - **Menzilin ucu:** uzaklık savunmanın menzilinin yarısını (`falloff_start` 0,5) aşınca şans menzilin ucuna dek doğrusal olarak `range_penalty` (20) puan düşer. Yarı menzilde 0, 3/4'te 10, uçta 20.
  - **Radar izi:** yalnızca radarlı savunmada (1 − iz) × `signature_penalty` (45) puan düşer: ANKA-3 (0,35) −29, Valkyrie (0,4) −27, KIZILELMA (0,45) −25, diğerleri (1,0) 0. Yavaş uçağa ayrıca §131 indirimi uygulanır. Kızılötesi SUNGUR'u etkilemez. Radar izi ayrıca fark etme menzilini kısaltmaya devam eder.
  - **Sınır:** sonuç en az `min_chance` (%5), en çok %100'dür. Savunmanın kendi oranı %5'ten düşükse alt sınır odur.
  - Örnek: Yağmurda menzilin ucundaki ANKA-3'e HİSAR-O (%70): 70 − 5 − 20 − 15 = %30. Açık havada yakındaki TB2'ye SUNGUR: %55.
  - Iska mesajı o atıştaki şansı yazar. Hedef bilgisindeki isabet, savunmanın temel oranıdır.
  - Yükseklik, hız ve manevra isabeti etkilemez; yükseklik yalnızca fark etme menzilini değiştirir (§42).
- **Vurulan parça (1.9, kullanıcı isteği, 7 Aralık 2026):** savunmaya gelen her isabet ya sensöre (radarlı savunmada radar, SUNGUR'da kızılötesi sensör) ya da rampaya (fırlatıcı) gelir. Hangisi olduğu görev seed'inden üretilen ayrı bir zar akışıyla seçilir (`sensor_share` 0,5: yarı yarıya); oyuncunun isabet zarlarını etkilemez. Can her durumda aynı miktarda düşer. Değerler `data/game_settings.json` › `defense_degrade`.
  - **Parça kaybı:** parçaya gelen toplam hasar / (azami can × `part_hp_share` 0,5), en çok 1. Örnek: 80 canlı HİSAR A+'nın sensörüne 20 hasar = 0,5 kayıp.
  - **Sensör:** menzil (fark etme, kilit ve ateş menzili) kayıp × `range_loss` (0,5) oranında kısalır; en çok yarıya iner. Görüş örtüsü ve isabet şansının menzil payı (yukarıda) kısalan menzile göre hesaplanır.
  - **Rampa:** atış aralığı kayıp × `interval_gain` (1,0), kilitlenme süresi kayıp × `lock_gain` (1,0) oranında uzar; en çok iki katına çıkar. Süren kilit de aynı süre kadar uzar; başlamış yeniden dolum değişmez, sonraki dolum uzun aralıkla başlar.
  - Oyuncuya isabet mesajında vurulan parça ve yeni değer yazar ("Radar vuruldu: menzil 375 (önce 500)."). Hedef bilgisi panelinde hasarlı parça ve önceki değer, savunmanın 3D etiketinde "radar hasarlı / rampa hasarlı" görünür.
  - Savunmanın isabet oranı ve araca verdiği hasar parça hasarıyla değişmez.

## 56. Kurgusal Girit haritası (1.9, kullanıcı kararı)
> **KARİYER-6** — Bu bölümdeki eski görev veya harita içeriği kaldırıldı. Genel oyun kuralları geçerliliğini korur. Güncel liste için §97’ye bakın.

Değerler `data/maps.json` (`crete_01`), `data/view3d.json` › `maps` › `crete_01`, `data/missions.json` (`crete_*`) ve `data/ground_targets.json` (`naval_base`) içindedir. Kaynak: `Girit/` klasöründeki coğrafya belgesi ve harita resmi.
- **Dünya:** 4096 × 4096 birim, arazi örnek aralığı 8 (örnek sayısı büyütülmüş Island-01 ile aynı: 512). Büyütme (margin) yoktur.
- **Ana ada:** Girit silüetinden elle çizilmiş kıyı çokgeni (`visual.coastlines`; noktalar resimden 4 birim/piksel ölçekle alındı, kıyıya 14 birimlik kıvrım eklenir). Doğu–batı uzunluğu yaklaşık 3.450 birim.
- **Yeryüzü:** batıda Lefka Ori benzeri yüksek kütle, ortada adanın en yüksek zirvesi (Psiloritis benzeri, sahnede ~140 birim, karlı), doğuda Dikti benzeri dağ halkası ve içinde Lasithi benzeri plato, güneyde Messara benzeri ova ve Asterousia benzeri kıyı sırtı, doğu ucunda Sitia dağları. Batıda Samaria benzeri kanyonu nehir yatağı oyar. Dört nehir, yedi orman.
- **Üs adası:** ana adanın kuzeyinde, açık denizde (merkez 2050, 955; yarıçap 330, doğu-batı yönünde iki kat uzun: `stretch` [2, 1]; 1.9'da son yaklaşma kara üstünde kalsın diye batıya uzatıldı, önce merkez 2300, 950 olan yuvarlak adaydı). Pist doğuya bakar. Kuzey kıyısına uzaklık yaklaşık 1.200 birim (TB2 ile ~30 sn). Kuzeyde ve güneyde birer küçük ada vardır.
- Gerçek askeri tesisler, üsler ve savunma konumları kullanılmaz; yerleşim kurgusaldır.
- **Adanın kalkanı (iş paketi 2):** düşman adası §55'teki beş katmanla korunur. Mevziler kurgusaldır ve her görev yalnız kendi bölgesindeki mevzileri etkinleştirir:
  - Kuzey kıyısı (liman): HİSAR A+ (2585, 2409), KORKUT (2578, 2374).
  - Batı dağları: HİSAR A+ (720, 2320), KORKUT (921, 2382), SUNGUR (583, 2318).
  - Güney ovası: HİSAR O+ (2280, 2620), HİSAR A+ (2460, 2560), KORKUT (2150, 2728), SUNGUR (1984, 2604).
  - Doğu platosu (kalkanın kalbi): SİPER (2830, 2500) dağ halkasının içinde (2.0: SAMP/T (2760, 2520) ile değişti, §71); HİSAR A+ (2715, 2526), iki KORKUT (2778, 2572; 2875, 2402), SUNGUR (2814, 2440); doğuda HİSAR O+ (3368, 2635).
  - Dış halka (keşif): KORKUT (2764, 2514), SUNGUR (3436, 2634).
- **Deniz üssü** (`naval_base`, kullanıcı isteği): kuzey kıyısında (2575, 2300); can 180, görsel boyut 44. Karada ambar, vinç ve konteynerler; denize uzanan iskelenin iki yanında bağlı iki savaş gemisi. İskele kendiliğinden en derin yöne döner, iskele ve gemiler deniz yüzeyinde durur. Rıhtım bloğu hedef noktasına oturur ve deniz dibine kadar iner. Hasarda gemiler yan yatar.
- **Görevler** (süre 1200 sn):

  | Görev | Tür | Hedefler | Derece |
  |---|---|---|---|
  | 6. Girit Keşfi | keşif | 4 nokta | kolay |
  | 7. Liman Baskını | vuruş | deniz üssü, depo | orta |
  | 8. Batı Dağları Baskını | vuruş | komuta, depo | orta |
  | 9. Ova Baskını | vuruş | komuta, depo, radar | zor |
  | 10. Kalkanı Del | vuruş | radar, komuta; 2.0'da THAAD bataryası (§71) | zor |

- **Denge ölçümü:** rota üsten hedeflere ve geri düz çizgi, her hedefte 12 sn bekleme, savunmalar sağlam (kötümser ölçü). Aynı ölçüyle TB2 beklenen hasarı alçak / orta / yüksek: Liman %99 / %78 / %97 (karşılaştırma: "2. Üç Hedef" %99 / %113 / %97); Batı %146 / %166 / %117 ("3. Korunan Komuta" %129 / %146 / %117); Ova %350 / %362 / %360 ("4. Takımada Baskını" %285 / %281 / %246); Kalkan %289 / %307 / %389 ("5. Takımada Keşfi" %491 / %632 / %608). Keşifte TB2 yüksekte %0.
- Çizilmiş kıyıda kıyı uzaklığı yalnız 360 birim içinde hesaplanır (açılış 17,5 sn → 3,2 sn); arazi ve deniz bu uzaklıkta zaten doyar.
- Akıcılık (6 Aralık 2026, 1080p, Orta, 5x uçuş): ortalama 60 FPS, en kötü kare 20 ms.

## 57. Sensör ışınları ve atak dairesi (1.9, kullanıcı kararı, 6 Aralık 2026)
Değerler `data/view3d.json` › `attack` içindedir. Kaynak: TB2'nin kamera, termal, lazer mesafe ölçer ve işaretleyicisi burundaki tek döner kürededir; Akıncı ve Kızılelma'da MURAD AESA radarı burundadır; sabit kanatlı İHA hedefin üstünden geçmez, kamerası hedefte uzaktan daire çizer.
- **Sensör ışınları:** sensör noktası gövdenin en önündeki onda birlik dilimin altıdır (burun altı). Tarama dairesi ve kamera konisi bu noktanın yere izdüşümünden çizilir; sensörden konisinin iki ucuna ve yerdeki tepesine çizgiler, aralarına sensörde belirgin, yerde sönen yarı saydam bir yelpaze iner. İçeriden görünümde ışınlar gizlenir. Sis açma kuralı uçağın konumundan çalışır (fark burun boyu kadardır, en çok ~18 birim).
- **Atak (sağ tık hedefe):**
  - Hedef menzildeyse atış hemen yapılır; değilse uçak hedefin çevresindeki **atak dairesine** gider ve atış, menzil, asgari menzil ve görüş hattı uygun olunca kendiliğinden yapılır ("… atış menziline gidiliyor" mesajı). Mühimmat yoksa, duraklatılmışsa veya uçak dönüşteyse eskisi gibi neden bildirilir. Her sağ tık tek atıştır.
  - Atak dairesinin yarıçapı: seçili mühimmatın şu anki yükseklikteki menzilinin %70'i (`orbit_share`); asgari menzilin 1,3 katından (`min_range_margin`) ve uçağın bekleme hızındaki dönüş dairesinin 1,6 katından (`turn_margin`) küçük olmaz. Mühimmat seçili değilse 300 birim (`fallback_radius`). Yükseklik değişince yarıçap da değişir; hedef hareket ederse daire onu izler.
  - Uçak daireye teğet girer, dairede bekleme hızına iner ve atıştan sonra da dairede kalır. Hedef yıkılınca daire sürer, kamera normal takibe döner. Başka bir hareket ya da elle yönlendirme komutu atak dairesini bitirir.
  - **Kamera topu hedefe kilitlenir:** atak sürerken kamera konisi ve sis açma burnun değil hedefin yönüne bakar.
  - **Takip kamerası** atakta hedef–uçak doğrultusunda uçağın arkasına ve biraz yukarısına geçer; uçak ekranın altında kalır, hedef kadrajdadır. Hedef görünmüyorsa (sis) normal takip sürer.

- **Hedef işaretleri ve görüş (1.9, kullanıcı isteği, 6 Aralık 2026):** keşfedilmiş, sağlam her yer hedefinin üstünde küçük sarı bir eşkenar dörtgen, saldırılan hedefin (savunma da olabilir) çevresinde kırmızı köşeli nişangah çizilir. İşaretler arazinin önündedir: hedef dağ veya ağaç arkasında kalsa da yeri görünür. Saldırılan hedef ekran dışındaysa ekran kenarında yönünü gösteren kırmızı ok çıkar. Atakta takip kamerası, hedefin zeminine giden görüş çizgisi araziyi 8 birim aşana dek yumuşakça yükselir (en çok 700 birim). Hedef yazıları küçültüldü (yazı boyu 28'den 20'ye). Yalnızca görüntüdür; atış için görüş kuralı (§52) değişmez.

## 58. Yer hedeflerinin çevresindeki askerler ve binalar (1.9, kullanıcı isteği, 6 Aralık 2026)
Yalnızca görüntüdür: oyun durumunu, puanı, savunmayı ve sisi etkilemez. Sayılar `data/ground_targets.json` › `visual.soldiers` (depo 10, komuta 14, radar 7, deniz üssü 14; hava savunmalarında yok; en çok 30. İlk sürümde 6 / 8 / 4 / 8 idi), davranış `data/view3d.json` › `soldiers` içindedir.
- **Görünüm:** miğferli, yelekli, sırt çantalı ve tüfekli basit asker modeli; boy 1,8 m (`model_scale` ile 4,5 birim). Hedef görünmüyorsa (sis) askerler de görünmez.
- **Asker görünümü (2.0 YER-5, 11 Aralık 2026):** gerçek bir piyade eri gibi çizilir (genel, işaretsiz): kamuflaj rengi üniforma, taktik yelek (şarjör, telsiz ve yan cepler), muharebe kaskı (kılıf bandı, gece görüş bağlantısı), kemer, sırt çantası ve üstünde rulo, eldivenler; tüfek alçak hazır tutuşta (dipçik, gövde, şarjör, el kundağı, namlu, nişangâh); bacakta dizlik, yan cep, bot. Boy, sayı, yürüyüş, kaçış ve yüzüstü yatma kuralları değişmez.
- **Yerleşim:** hedefin çevresinde görsel boyutun 1,5–2,2 katı uzaklıkta (`patrol_ring`), sabit açı dizisiyle dağılır (rastgelelik yok). Deniz ve dik yamaç (6 birimde 3 birimden fazla yükseklik farkı, `max_slope`) atlanır; yer bulunamazsa asker eksik kalır.
- **Sakin:** her asker hedefin çevresinde kısa bir yay boyunca 3,5 birim/sn (`walk_speed`) yürür, uçlarda yaklaşık 3 sn (`pause_seconds`) bekler.
- **Alarm:** hedef hasar alınca ya da 160 birim (`alarm_distance`) içine patlama (ıska dahil) düşünce askerler hedeften 70 birim (`flee_distance`) uzağa 12 birim/sn (`run_speed`) koşar ve yüzüstü yatar. Denize ve dik yamaca koşulmaz; uygun yön yoksa olduğu yerde yatar.
- **Kışla ve yatakhane:** `visual.buildings` (depo: kışla; komuta ve deniz üssü: kışla + yatakhane; radar: yatakhane). Kışla tek katlı, beşik çatılı (16 × 5,6 m); yatakhane iki katlı, düz çatılı (13 × 6 m). Bina hedefin görsel boyutunun 2,9 katı uzaklıktaki halkaya, yer yoksa 3,9 katına (`view3d.json` › `camp.rings`), kapısı hedefe bakacak biçimde oturur. Deniz, nehir yatağı ve kıyı şevi (orta çizgiden yarım genişliğin 1,5 katı, `river_clearance`; 2.0 HARİTA-YER), ayak izinde 7 birimden fazla yükseklik farkı (`max_step`), üsse 260 birimden yakın yer (`base_clearance`), diğer hedef ve savunmaların yakını ve diğer binalar atlanır; yer bulunamazsa bina eksik kalır. Temeli eğimli zeminde en alçak noktaya iner. Bina yerlerinde ağaç çıkmaz; askerler binaların içinden geçmez. Binalar hasar görmez.
- **Kışla ve yatakhane görünümü (2.0 YER-5, 11 Aralık 2026):** gerçek kamp binaları gibi çizilir (taban ölçüleri, yerleşim ve temel değişmez). Kışla: tek katlı sıvalı briket bina, koyu kaide, saçaklı beşik oluklu sac çatı (mahya başlığı, yağmur oluğu ve inişleri), alınlıklarda havalandırma panjuru, demir parmaklıklı pencereler (çerçeve, orta kayıt, beton denizlik), ön yüzde ortada kapı (beton saçak, basamaklar, lamba, sayaç kutusu), arka yüzde duvar tipi klimalar, çatıda havalandırma bacaları. Yatakhane: iki katlı sıvalı betonarme bina, kat hizasında beton kuşak, iki katta pencereler (alt katta parmaklıklı), giriş kapısı ve beton saçak, arka kapı, duvar tipi klimalar, düz çatıda parapet, ayaklı su deposu, klima üniteleri, çatı kapağı ve anten, yağmur inişleri. Binalar hasar görmez.

## 59. 3D hava üssü görünümü (1.9, kullanıcı isteği, 7 Aralık 2026)
Yalnızca görüntüdür: iniş, kalkış, hangar ziyareti ve oyun kuralları değişmez. Yapılar `scripts/view3d/base_model.gd` içinde kurulur; hareketli parçaların hızları `data/view3d.json` › `airbase` içindedir.
- **Pist:** kenar omuzları, asfalt döşeme tonları, iniş bölgesinde lastik izleri; her iki uçta piyano tuşları, eşik çizgisi, pist numarası (pist yönünden: yön 0 → iniş ucunda "36", karşı uçta "18"), temas bölgesi ve nişan işaretleri. Kalkış sonunda sarı oklu taşma alanı. Kenar ışıkları sarımsı beyaz, iniş eşiği yeşil, pist sonu kırmızı.
- **Yaklaşma ışıkları:** iniş eşiğinin ötesinde 8 birim aralıklı yedi ışık çubuğu ve bir çapraz çubuk. Çakar, en uzak çubuktan piste doğru her 0,09 sn'de (`strobe_step`) bir çubuk ilerler; dizi bitince 5 adım (`strobe_pause`) söner.
- **PAPI:** nişan işaretinin hizasında, pistin solunda dört kutu: içteki ikisi beyaz, dıştaki ikisi kırmızı (doğru süzülüş açısı görüntüsü; sabittir).
- **Hangar yolu (2.0, kullanıcı isteği, 8 Aralık 2026: önce 24 birim yarıçaplı, sağa 90°'den fazla dönüp sola geri gelen oval yol; "gereksiz S çiziyor, göz yoruyor"):** uçak üs noktasından 18 birim yarıçaplı tek bir çeyrek kavisle sağa dönüp A taksi yoluna oturur ve düz giderek hangar 2'ye girer. Yol sık noktalıdır, yön adım başına 3°'den az değişir; sarı taksi çizgisi bu yolu izler. Yolun iki yanı en büyük uçağın kanat açıklığı (2.0: AKSUNGUR, ~61 birim; önce AKINCI 50) ve gövde boyu kadar boştur: araç, tabela, direk ve bina bu alana konmaz (`tests/test_hangar.gd` denetler). Hangar ziyaretinin süresi değişmez.
- **Hangardan çıkış (2.0, kullanıcı isteği, 8 Aralık 2026: önce hangar 2'den A yoluyla çıkıp pistte geri gidiyor, U dönüşü ve S kavisiyle eksene oturuyordu):** uçak **hangar 3**'ten çıkar, C taksi yolu boyunca batıya gider, 18 birim yarıçaplı tek bir çeyrek kavisle sağa dönüp pist eksenine oturur ve 28 birim düz giderek üs noktasına **kalkış yönünde** gelir. U dönüşü ve S kavisi yoktur. Sarı çizgi bu yolu gösterir. Yol, giriş yolu gibi kanat açıklığı ve gövde boyu kadar boştur (`tests/test_hangar.gd`).
- **Geniş üs (2.0 Global Hawk, kullanıcı kararı, 11 Aralık 2026):** Global Hawk'ın ~100 birim kanat açıklığı için pist 110 birime çıktı; pistin doğusu ve batısındaki bütün yapılar pist kenarıyla birlikte 23 birim dışa kaydı. Hangar 2 ve 3 genişliği 68'den 112'ye, duvarı 13,5'ten 14,5'e (kapı 13,7), kemeri 9'dan 13'e çıktı. A yolu üs noktasının 60 birim ilerisine (önce 18), C yolu 60 birim gerisine (önce 51), küçük hangar 1, B yolu ve park alanı kuzeye (z -134) taşındı; uçak üs noktasından önce 42 birim düz gider, sonra aynı 18 birim yarıçaplı kavisle A'ya döner. Çit: x -104 ile 141, z -148 ile 122 arası. Aşağıdaki maddelerde geçen eski ölçüler bu maddeyle değişmiştir.
- **Pistle büyüyen yerleşim (1.9):** pist 60 birime çıkınca pistin batısındaki yapılar (yakıt, kışla, itfaiye, araçlar) ve batı çiti 15 birim batıya, taksi yolu ağızları, bekleme çizgileri, tabelalar, apron kenarı ve B apron kolu 15 birim doğuya kaydı; hangarlar ve kule yerinde kaldı. Tabelalar uçak yollarının dışında kalsın diye taksi yollarının güney yanına alındı (A: z -56, B: z -81).
- **Taksi yolları:** A (hangar 2 girişi, 24 birim geniş), B ve C (hangar 3 çıkışı, üs noktasının 46 birim gerisinde, 24 birim geniş) bağlantıları; sarı orta çizgi, iki düz iki kesik çizgili bekleme noktası, mavi kenar ışıkları ve harfli konum tabelası. B'den gelen apron kolu küçük hangara (1) bağlanır.
- **Apron:** beton plaka derzleri, sarı kenar ve yönlendirme çizgileri, hangar kapılarında sarı-siyah tehlike şeridi; üç aydınlatma direği (biri iki büyük hangarın arasında). Kuzeydeki beyaz çerçeveli park alanında yakıt kamyonu ve iki mühimmat arabası, hangar 1 önünde uçak çekici durur; güneydeki park alanı kalktı (C yolu oradan geçer), kamyonu pistin batısına alındı.
- **Hangarlar:** numaralı ("HANGAR 1–3"), kemer çatılı. 2 (giriş) ve 3 (çıkış; **2.0: önce küçük ve kapalıydı**) 68'er birim geniştir (2.0 AKSUNGUR: önce 62 ve 58; hangar 3, C taksi yolu ve çıkış yolu 5 birim kuzeye, hangar 1 3 birim güneye, kuzey çit ve köşe kuleleri 76'dan 88'e kaydı) ve açıktır ve en büyük uçağı alır (44 birim derin, kapı 12,7 birim yüksek); içleri aydınlık, tezgâh ve takım dolapları kanat uçlarının dışında durur. Hangar 1 küçük (24 × 24) ve kapalıdır. Sağ çit hangarların arkasında kalacak biçimde x = 118'dedir.
- **Diğer yapılar:** kule (**2.0: hangar 3 büyüyünce radarla birlikte pistin batısına, yakıt tanklarının güneyine taşındı;** çatısında "KULE" yazısı, tepesinde 1,4 sn'de bir yanıp sönen kırmızı engel ışığı, `blink_seconds`), kule yanında dakikada 12 tur dönen hava trafik radarı (`radar_rpm`), taşma duvarlı yakıt tankları ve pompa odası ("YAKIT"), kışla ("KIŞLA"), üç bölmeli itfaiye binası ve itfaiye aracı ("İTFAİYE"), çitin dört köşesinde gözetleme kulesi. Yazılar `data/locales` içindeki `airbase.*` anahtarlarından gelir.
- **Bina görünümü (2.0 YER-5, 11 Aralık 2026; kullanıcı "devam et"):** üs binaları gerçek bir askeri hava üssündeki gibidir; yerleri, yer izleri, hangar iç ölçüleri ve kapı yüksekliği (12,7 birim), çatı yükseklikleri ve yazıların yeri değişmez. Hangarlar: beton kaide üstünde dikey oluklu sac duvarlar, dışta çelik kolonlar, üst pencere bandı, oluklu sac kemer çatı (mahyada havalandırmalar, oluk ve yağmur inişleri), kapı üstünde ray kirişi; açık hangarlarda sürgülü kapı kanatları iki yandaki duvar uçlarının önünde toplanmıştır (kapı açıklığı boştur), hangar 1'in kapısı kapalı kanatlardır; arkada saçaklı insan kapıları. Kule: pencere bantlı, giriş saçaklı harekât binası (çatıda klima ve çanak anten), merdiven pencere şeritli kare gövde, sekizgen kabin döşemesi ve korkuluklu dış gezinti yolu, dışa eğik kabin camları, saçaklı çatı, rüzgâr ölçerli anten direği. Radar: kafes direk, ara sahanlıklar, merdiven, korkuluklu üst platform; dönen başlıkta eğri yansıtıcı ve besleme boynuzu. Yakıt sahası: taşma duvarlı beton havuzda bombeli uçlu üç yatay tank (beton beşikler, üstte korkuluklu yürüme yolu, sahanlıklı merdiven, havalandırma), toplama ve dolum boruları, pompa odası. Kışla: iki tek katlı sıvalı blok (parapetli düz çatı, pencereler, saçaklı kapı, klimalar). İtfaiye: kırmızı seksiyonel kapılı üç bölme, kırmızı alın bandı, hortum kulesi, çatıda siren. Aydınlatma direkleri konik, merdivenli, projektör başlıklı; gözetleme kuleleri çaprazlı çelik ayaklı, camlı kabinli, projektörlü. Çatı yazısı uzunsa (dile göre) parapet içine sığacak kadar küçülür.

## 60. Arayüz düzeltmeleri (1.9, kullanıcı isteği, 7 Aralık 2026)
Yalnızca arayüzdür; oyun kuralları ve sayıları değişmez.
- **Pencere oranı:** temel boyut 1280×720; pencere veya ekran oranı farklıysa görüntü kenarlara siyah bant koymadan genişler (`window/stretch/aspect = "expand"`). Paneller köşelerine yapışık kalır; 16:10 ve 21:9 ekranlar tüm alanı kullanır.
- **Görev mesajı:** üst ortada, yarı saydam bir bant içinde ve metne göre daralır; sol gösterge paneli ile sağ üst paneli örtmez (en çok 760 birim geniş, uzun mesaj alt satıra geçer). Boşken gizlidir.
- **Görevi Bırak onayı** Türkçedir ("Görevi Bırak" / "Devam Et"); açılınca odak "Devam Et"tedir, Enter yanlışlıkla görevi bitirmez.
- **Esc:** görevde sırayla yardımı, hangar penceresini veya hedef bilgisini kapatır. Düşen uçağın yerine yedek seçimi Esc ile kapanmaz.
- **Hedef bilgisi** sağ alt köşededir; içeriden görünümün yükseklik kutusunu örtmez. Mesafe "birim" ile yazar.
- **Gösterge paneli** genişliği sabittir ("KİLİTLENİYOR N" yazısı çıkınca zıplamaz); sönük uyarı lambaları okunur kalır.
- **Sonuç ekranı:** iç boşluklu, başlık ortalı; "Tekrar Dene" veya "Hazırlığa Dön" kapalıysa nedeni düğmelerin üstünde yazar (uçak tamirde, kaybedildi veya aynı yükleme için kredi yetmiyor); yedek uçakla açıksa hangi uçağın uçacağı yazar (§29). Seed küçük ve sönük yazılır. Süre, kalan can ve kalan enerji tek satırdadır (kayıp listesi uzasa da panel ekrana sığar).
- **Üs ekranı:** "Sonraki Gün" ve sipariş sonrası başlığın altında kısa rapor çıkar ("Gün 8 başladı: 1 uçak tamirden çıktı · 1 uçak teslim edildi.", "Bayraktar TB2 sipariş edildi: 5 gün sonra hangarda."). Dar sütundaki satırlar kesilmez, alt satıra geçer; bakım satırı "tamir N gün" yazar.
- **Ana menü:** durum satırı krediyi de yazar; "Üsse Git" açılışta klavye odağındadır (Enter ile girilir).

## 61. Görev kaydı (2.0 SAVE, kullanıcı kararı, 8 Aralık 2026)
Oyun kuralları ve ekonomi değişmez; yalnız süren görev askıya alınıp sürdürülebilir.
- **Tek yuva:** süren görev `user://mission_save.json` dosyasına yazılır (kariyer kaydından ayrı). Esc menüsünde "Kaydet ve Çık"; ana menüde ve Komuta Merkezi'nde "Göreve Devam Et". Görev duraklatılmış açılır.
- **Otomatik kayıt:** her **120 oyun saniyesinde** bir aynı yuvaya (`game_settings.json` › `save_settings.autosave_seconds`; 10–3600). Oyun zorla kapanırsa görev son otomatik kayıttan sürer.
- **Kayıt alınmayan anlar:** uçak düşmüşken ve görev bittikten sonra. Görev bitince (başarı, başarısızlık, bırakma) kayıt silinir.
- **Askıdayken kapalı işlemler:** yeni görev ve Sonraki Gün (ekranda nedeni yazar). Sipariş açıktır ve anında teslim edilir (§176).
- **Askıdaki görevi bırakma** (Komuta Merkezi): görev içindeki bırakmayla aynı kural (§27, §51): görev başarısız, uçak aldığı hasarla döner, harcanan mühimmat ödenir.
- **Yeni Kariyer** askıdaki görevi de siler.
- **Yüklenemeyen kayıt** (bozuk dosya, başka kayıt sürümü, değişmiş oyun verisi) yedeklenip kaldırılır; kredi ve filo etkilenmez.

## 62. Dördüncü harita "Kıyı Cephesi" ve harita ölçeği (2.0 HARİTA-01, kullanıcı isteği, 8 Aralık 2026)
> **KARİYER-6** — Bu bölümdeki eski görev veya harita içeriği kaldırıldı. Genel oyun kuralları geçerliliğini korur. Güncel liste için §97’ye bakın.

Değerler `data/maps.json` (`coast_01`), `data/missions.json` (`coast_recon`), `data/view3d.json` › `maps` › `coast_01`.
- **Harita:** 6000 × 6000 birim, hayali. Kuzeyde büyük bir kara kütlesi (batıda burun, kuzeybatıda geniş körfez, güneyde denize uzanan yarımada; kıyı hattı kullanıcının verdiği referans görselin genel biçimini izler), güneyinde boğazlarla ayrılan dokuz ada. Kara, haritanın kenarına taşmaz: dünya sınırında kesik arazi görünmesin diye kuzey ve doğu kıyısı da çizildi.
- **Arazi:** ortada doğu-batı yönünde ana sıradağ (en yüksek), güneyinde ona koşut ikinci sıra (ortasında nehrin geçtiği boğaz); ikisinin arası vadi, güneyi kıyı ovası. Batıda, doğuda ve batı burnunda küçük sıralar; on bir orman; dört nehir (güneye, kuzey körfezine, batıya ve doğu kıyısına).
- **Üs:** güneydeki üs adasında (2350, 3720), pist **kuzeye** bakar. Kalkış noktasından anakara kıyısına 415 birim: en yavaş uçakla (TB2, 40 birim/sn) kalkıştan sonra yaklaşık **10 sn**, en hızlıyla (KIZILELMA, 79 birim/sn) yaklaşık 5 sn (`tests/test_coast_map.gd` 8–12 sn aralığını denetler).
- **Menzil:** haritanın köşeden köşeye gidiş dönüşü yaklaşık 17.000 birim; enerji uyarısına kadar en kısa menzil KIZILELMA'da yaklaşık 31.000 birimdir. Hiçbir uçak bu haritada menzil yüzünden görev yapamaz durumda kalmaz.
- **"11. Kıyı Keşfi"** (kolay, keşif, 1200 sn): güney ovasında depo ve komuta tesisi, batı yamacında radar, batı adasında depo. KORKUT (komuta) ve SUNGUR (radar); ikisi de yüksek irtifaya ulaşamaz.
- **Harita ölçeği:** haritada isteğe bağlı `scale` (0,1–20; yoksa 1). Katalog yüklenirken haritanın dünya boyutu, üs noktası, kıyı, ada, orman, sırt (genişliğiyle birlikte) ve nehir konumları ile o haritadaki görevlerin hedef, savunma, devriye konumları ve sis bölgeleri (yarıçapıyla) bu sayıyla çarpılır (`scripts/data/map_scale.gd`). Pist boyu, üs yarıçapı, savunma menzilleri, `activation_range`, devriye hızı ve uçak hızları değişmez: ölçek büyüdükçe uçuşlar uzar, "kalkıştan 10 sn" süresi de ölçekle uzar. Arazi örnek aralığı ölçekle büyür (örnek sayısı aynı kalır).
- **Sınır:** ölçek arazi ayrıntısını seyreltir ve sis ızgarasını büyütür (hücre 24 birim; 6000'de 250 × 250, 60.000'de 2500 × 2500). 60.000 × 60.000 için parçalı arazi ve parçalı sis gerekir; bu ayrı bir iş paketidir, `scale` tek başına yetmez.
- **Ölçüm (8 Aralık 2026, geliştirme bilgisayarı, 1600 × 900):** görev açılışı yaklaşık 7 sn, kalkış öncesi 60 kare/sn.

## 63. Rastgele hava ve gün saati (2.0 HARİTA-02, kullanıcı isteği, 9 Aralık 2026)
Değerler `data/game_settings.json` (`briefing_weather_id`, `weather_random_weights`) ve `data/view3d.json` › `daytime` (`default`, `random_weights`, `night`). Seçim `scripts/systems/mission_conditions.gd`.
- **Hazırlık ekranı:** hava ve gün saati seçeneklerinin başına "Rastgele" eklendi ve ikisinde de seçili gelir. Oyuncu isterse belirli bir hava ya da saat seçebilir (deneme için); seçmezse her görev farklı koşulla açılır. Özet satırı "Rastgele" yazar; görevin havası görev içinde sağ üst panelde görünür.
- **Hava:** rastgele seçilmişse görev başında görev seed'inden belirlenir (savaş zarlarından ayrı, tuzlu üreteç: isabet zarlarının sırası değişmez). Ağırlıklar: Açık 4, Bulutlu 3, Yağmurlu 2, Sisli 1 (%40 / %30 / %20 / %10). Seçilen havanın bütün kuralları (§16, isabet payları) aynen uygulanır. Aynı seed aynı havayı verir.
- **Gün saati:** yalnızca görünümdür, kuralları etkilemez. Rastgele seçilmişse görev seed'inden: Sabah 2, Öğle 4, Akşam 2, Gece 2 (%20 / %40 / %20 / %20).
- **Gece (yeni):** ay ışığı (soğuk renkli, öğle ışığının yaklaşık beşte biri), koyu lacivert gök, ortam ışığı 0,45. Pist, taksi yolu ve yaklaşma ışıkları ile hangar aydınlatması öne çıkar. Görüş, sis ve isabet kuralları değişmez.
- **Tekrar Dene:** oyuncunun seçimiyle açılır; seçim "Rastgele" ise hava yeniden belirlenir. Askıya alınan görev kaydedilen hava ve saatle açılır (kayıtta `weather_id` belirlenen hava, `weather_choice` oyuncunun seçimi, `state.view.daytime` gün saati).
- Daha önce gün saati seçmiş oyuncunun seçimi `options.json` içinde durur; rastgeleye dönmek için hazırlıkta "Rastgele" seçilir.
- Doğrudan açılışta (hazırlık ekranı olmadan, testler) hava verilmezse eskisi gibi `start_weather_id` kullanılır.

## 64. Kıyı Cephesi görevleri (2.0 HARİTA-03, 9 Aralık 2026)
> **KARİYER-6** — Bu bölümdeki eski görev veya harita içeriği kaldırıldı. Genel oyun kuralları geçerliliğini korur. Güncel liste için §97’ye bakın.

Değerler `data/missions.json`. Dört görevin süresi 1200 sn; zor görevlerde ödül çarpanı 2 (§30).

| Görev | Derece | Hedefler | Savunmalar (2D koordinatı) |
|---|---|---|---|
| 11. Kıyı Keşfi | kolay, keşif | 2 depo, radar, komuta | KORKUT (3542, 2760), SUNGUR (1690, 2580) |
| 12. Körfez Limanı | orta | deniz üssü, depo, radar (güney yarımadası) | KORKUT (3700, 3160), SUNGUR (3540, 3340); gemilerde HİSAR A+ ve SUNGUR (§67; karadaki HİSAR A+ (3600, 3080) 11 Aralık 2026'da kalktı) |
| 13. Vadi Baskını | zor | komuta, radar, 2 depo (iki sıradağın arası) | HİSAR O+ (3221, 2129), KORKUT gizli (2700, 2100; 320), KORKUT (3020, 2152), KORKUT (3489, 2196), SUNGUR (3880, 2120) |
| 14. Cephe Harekâtı | zor | 2 depo, 2 radar, 2 komuta (batı, kuzey ovası, kuzey burnu, doğu, doğu adası) | SİPER (4300, 720), HİSAR O+ (4900, 2300), HİSAR A+ (4100, 800), KORKUT devriye (3598, 1204) ↔ (3798, 1104), KORKUT (1200, 1700), KORKUT (5050, 2450), SUNGUR (1750, 2200), SUNGUR (5120, 3300) (2.0'da SİPER yerine SAMP/T, aynı yerde; §71) |

- Hiçbir savunmanın menzili üsse ulaşmaz (en yakını üsten 1400 birim).
- **Denge ölçümü** (otomatik oyuncu, 6 seed, hep yüksek irtifa, açık hava, 3 uçaklık filo; kazanma oranı / görev başına kaybedilen uçak):

| Görev | TB2 | ANKA | AKINCI | ANKA-3 | KIZILELMA |
|---|---|---|---|---|---|
| 12. Körfez Limanı | %100 / 0,5 | %100 / 0,7 | %100 / 0 | %100 / 0 | %100 / 0 |
| 13. Vadi Baskını | %100 / 1,8 | %33 / 2,7 | %100 / 1,0 | %100 / 0,2 | %100 / 0,8 |
| 14. Cephe Harekâtı | %50 / 2,5 | %16 / 2,8 | %100 / 1,2 | %100 / 0,5 | %100 / 0,7 |

- İlk yerleşim ucuz uçaklar için fazla sertti (Vadi'de TB2 %16, Cephe'de %0): Vadi'deki gizli HİSAR A+ gizli KORKUT oldu, Cephe'de SİPER kuzey burnuna çekildi ve batıdaki HİSAR A+ KORKUT oldu. En uzun görev 923 sn sürdü (sınır 1200). Otomatik oyuncu dağların arkasından yaklaşmaz ve alçalmaz; insan oyuncu daha az kayıp verebilir.
- "11. Kıyı Keşfi" ölçülmedi.

## 65. Yeni hedef tipleri: köprü, havaalanı, gemi, konvoy (2.0 HARİTA-04, kullanıcı isteği, 9 Aralık 2026)
Değerler `data/ground_targets.json` ve `data/missions.json`. Hasar, görünürlük ve vuruş kuralları öteki yer hedefleriyle aynıdır (§12, §58); yeni olan yapı biçimi ve hareket.

| Hedef | Biçim | Can | Boyut | Asker | Yapı |
|---|---|---|---|---|---|
| Köprü | `bridge` | 140 | 40 | 0 | Üç açıklıklı yol köprüsü; nehrin iki yakasındaki en yüksek noktaları birleştirecek yönde kurulur. Hasarla açıklıklar sırayla çöker. |
| Havaalanı | `airfield` | 150 | 60 | 12 (+ koğuş, yatakhane) | Beton zemin, pist, apron, üç uçak, hangar, kule, yakıt tankları. Hasarla uçaklar, kule, hangar çatısı ve hangar sırayla yıkılır. |
| Karakol gemisi | `ship` | 120 | 40 | 0 | Denizde, dümen suyu izi bırakır. Yok edilince batar. |
| Konvoy | `convoy` | 90 | 30 | 0 | Zırhlı öncü araç ve üç kamyon. Hasarla araçlar sırayla devrilir. |

- **Hareketli hedef (yeni):** görevde bir hedefe `patrol` (`to`, `speed`) verilirse hedef başlangıç noktasıyla `to` arasında gidip gelir (savunma devriyesiyle aynı kural, §33). Hız birim/oyun saniyesidir; hedef yok edilince durur. Konum ve yolda alınan mesafe görev kaydına yazılır. Vuruş anındaki konum geçerlidir; 3D'de mermi hareket eden hedefi izler.
- **Yerleşim kuralı:** gemi rotasının her noktası denizde, konvoy rotası ve öteki hedefler karada olmalı (`tests/test_coast_map.gd`).
- **Görev değişiklikleri:**
  - **12. Körfez Limanı:** limanın doğusunda karakol gemisi (3980, 3020) ↔ (4200, 3420), hız 6; yeni sis bölgesi (4090, 3220), yarıçap 300.
  - **13. Vadi Baskını:** ikinci depo yerine nehir üstünde köprü (3299, 2296); SUNGUR köprünün yanına (3380, 2350) taşındı; doğudaki sis bölgesi köprüye (3300, 2300), yarıçap 260.
  - **14. Cephe Harekâtı:** kuzey ovasındaki komuta yerine havaalanı (3600, 1100); doğudaki depo yerine konvoy (5000, 2420) ↔ (4960, 2000), hız 9 (doğudaki küçük sırtın batısında); sis bölgesi (4980, 2210), yarıçap 320.
- **Denge ölçümü** (§64 ile aynı otomatik oyuncu ve koşullar; kazanma oranı / görev başına kaybedilen uçak; 14. görevde TB2 ve ANKA 12 seed, öteki hücreler 6 seed):

| Görev | TB2 | ANKA | AKINCI | ANKA-3 | KIZILELMA |
|---|---|---|---|---|---|
| 12. Körfez Limanı | %100 / 1,0 | %83 / 1,7 | %100 / 0 | %100 / 0 | %100 / 0 |
| 13. Vadi Baskını | %100 / 1,7 | %33 / 2,7 | %100 / 0,8 | %100 / 0 | %100 / 0,8 |
| 14. Cephe Harekâtı | %41 / 2,5 | %16 / 2,8 | %100 / 1,3 | %100 / 0,5 | %100 / 0,5 |

- Havaalanının canı önce 200'dü: Cephe'de TB2 %0'a düştü (kayıplar havaalanının çevresindeki devriye KORKUT bölgesinde). Can, yerini aldığı komutayla eşitlendi (150). 6 seed'lik ölçümde oynama büyük: TB2'de ilk altı seed 1/6, sonraki altı 4/6 kazandı. Gemi eklenince Körfez Limanı ucuz uçaklar için biraz zorlaştı.

## 66. Hedeflerin net görünmesi (2.0, kullanıcı isteği, 9 Aralık 2026)
Yalnızca görünümdür; keşif, görüş ve vuruş kuralları değişmez. Değerler `data/view3d.json` (`quality`, `overlay_clearing`, `chase_camera` › `attack` ve `height_view`, `target_highlight`).
- **Kenar yumuşatma:** görüntü kalitesine bağlı (§43): Düşük'te yok, Orta ve Yüksek'te SMAA (ekran üzerinde kenar yumuşatma). MSAA 4x denendi: görüntüsü SMAA'ya yakın ama Yüksek'te kare hızını 60'tan yaklaşık 40'a düşürdü (Iris Xe, 1600 × 900); SMAA ile 58–60. Veride `msaa` (0, 2, 4, 8) ve `screen_aa` (`none`, `fxaa`, `smaa`) ayrı ayrı seçilebilir.
- **Örtüler hedefi örtmez:** hava savunmasının kırmızı görüş örtüsü ve sensör yelpazesi, ekranda görünen sağlam hedeflerin çevresinde yumuşak kenarlı bir daire içinde saydamlaşır. Dairenin yarıçapı hedef boyunun 1,6 katının ekrandaki karşılığıdır, en az 28 piksel; kenarın %40'ı yumuşak geçiştir. En çok 16 hedef; saldırılan hedef önce, sonra kameraya yakın olanlar. Menzil halkaları ve koni kenar çizgileri olduğu gibi kalır.
- **Etiketler:** başka bir hedefin yazısı saldırılan hedefin modelinin üstüne düşerse o karede gizlenir (yazıların birbirine binmemesi kuralı, ROADMAP 2.0 HUD-06, aynen sürer).
- **Saldırı kamerası (§57'nin görünümü):** kamera, hedef–uçak doğrultusunun 30° yanında, takip uzaklığının 1,3 katı geride ve doğrultunun 0,45 oranında üstündedir; böylece uçak hedefin önüne geçmez. Bakış noktası hedeften uçağa doğru yolun %15'indedir. Görüş açısı hedefi (70 birimlik pay) ve uçağı (16 birimlik pay) %15 boşlukla kadrajda tutacak kadar daralır; en dar 26°, en geniş takip kamerasının açısı (62°). Saldırı bitince takip kamerasına yumuşakça döner.
- **Takip kamerası yüksekliğe uyar (2.0 UÇTAN-UCA, kullanıcı isteği, 12 Aralık 2026: "uçuş kamerasında yerdeki birimleri daha net görmek isterim"):** önce kamera her yükseklikte uçağın arkasından 21° aşağı bakıyordu; yüksek kademede ekranın yarısı ufuk ve gökyüzüydü, uçak tam önündeki yeri (yaklaşılan hedefi) örtüyordu. Şimdi uçağın yerden yüksekliği 70 birimden 380 birime çıktıkça (yumuşak geçiş; yükseklik saniyede 1,2 oranında yavaş izlenir, sırtların üstünde kamera zıplamaz) kamera 21°'den 42°'ye dikleşir, bakış noktası uçaktan önündeki yere (uçağın yüksekliğinin 1,1 katı ileride) %70 oranında iner ve görüş açısı 62°'den 52°'ye daralır. Uçak ekranın alt yarısında kalır, ilerideki hedefler ve savunmalar ekranın ortasında ve daha büyük görünür. Alçak kademede (60) görünüm değişmez. Elle verilen açı (sürükleme) ve yakınlaştırma eklenerek sürer; saldırı kamerası bunun üstüne geçer. **Sarsıntı düzeltmesi (kullanıcı hatası, 18 Aralık 2026: "yüksek irtifada uçak ileri geri hareket ediyor gibi"):** ilerideki yerin yüksekliği her karede doğrudan okunuyordu; Girit'in sarp arazisinde bakış her karede inip çıkıyor, uçak ekranda sarsılıyordu (60 FPS'te kare başına en çok 3,3 piksel). Bu yükseklik de uçağın altındaki gibi saniyede 1,2 oranında izlenir (en çok 0,12 piksel).
- **Hedef vurgusu:** yer hedefleri ve savunmaların bütün parçalarına bakışa yan duran yüzlerde artan sıcak beyaz bir ışık eklenir (kenar ışığı; güç 0,35, keskinlik 4, ek ışık payı 0). Duvarlar, zemin kenarları ve araç yanları araziden ayrışır; biçim değişmez. Koyu kenar çizgisi denendi ve bırakıldı: küçük parçaları (pist çizgileri, konvoy araçları) koyu lekeye çeviriyordu.
- **Görüş örtüsü tek kat ve gece soluk (2.0 UÇTAN-UCA ÖRTÜ-1, kullanıcı isteği, 12 Aralık 2026):** önce her savunmanın kırmızı örtüsü ayrı çiziliyordu; menzilleri çakışan savunmalarda (Kalkanı Del'de altı savunma) kırmızı katlanarak koyulaşıyordu. Gece ise ışıktan etkilenmeyen kırmızı karanlık arazide ekranı kaplıyor, yerdeki birimler seçilmiyordu. Şimdi örtüyü boyayan her ekran noktası işaretlenir (stencil) ve bir daha boyanmaz: kaç savunma çakışırsa çakışsın kırmızı tek kattır. Örtünün rengi gün saatine göre soluklaşır (`daytime` › `danger_scale`, §47): Öğle'de önceki görünüm, Gece'de %35. Saydamlık ve hedef çevresindeki delikler aynıdır.
- **Sensör yelpazesi gece soluk (2.0 UÇTAN-UCA ÖRTÜ-2, uçtan uca kontrol bulgusu, 13 Aralık 2026):** uçağın burnundan yere inen açık mavi yelpaze dolgusu da ışıktan etkilenmez; gece karanlık arazinin üstünde parlak bir üçgen olarak ekranın ortasını kaplıyordu. Dolgunun saydamlığı gün saatine göre çarpılır (`daytime` › `sensor_scale`, §47): Öğle'de önceki görünüm, Gece'de %35. Kenar çizgileri ve yerdeki koni sınırı değişmez; kural (keşif) aynıdır.
- **Hedef görüntüsü penceresi (2.0 UÇTAN-UCA PENCERE-1, kullanıcı isteği, 13 Aralık 2026):** saldırılan hedef, burun altındaki sensör kamerasının gözünden HUD'un sağ üstünde (süre kutusunun altında) küçük bir ekranda gösterilir; başlığı "SENSÖR · hedef adı". Gerçek İHA operatörünün hedefi kamera görüntüsünden izlemesinin karşılığıdır: yüksekte hedef ana görüntüde birkaç piksel kalırken pencerede ne olduğu, hasarı ve isabet görülür. Açılma koşulu: bir hedefe atak emri verilmiş, hedef keşfedilmiş, uçak orta ya da yüksek kademede (`target_window.min_level` = 1), sensör çalışıyor (§50) ve takip kamerasında (içeriden görünümde kapalı). Hedef düşünce enkaz `linger_seconds` = 4 sn daha gösterilir; saldırı başka türlü biterse pencere hemen kapanır. Kamera sensör noktasının 2 birim önünden hedefe bakar; görüş açısı hedefi `frame_scale` = 3 payıyla kadraja alır (3°–40°). Ekran 400×225 (HUD ölçeğiyle), her 2 karede bir yenilenir. Menzil halkaları, sensör yelpazesi, hedef işareti ve görüş örtüsü pencerede çizilmez; keşif sisi çizilir (sisin arkası görünmez). Yalnızca görünümdür. Kare hızı ölçümü (İlk Sorti, 1920×1080, Intel Iris Xe, 480×270 prototip): pencere yokken 56 FPS, her kare yenilemede 50, üç karede bir yenilemede 54.
- **Sensör ekranı seçimi ve termal görüntü (2.0 SENSÖR-1, kullanıcı isteği, 14 Aralık 2026):** hedef görüntüsü penceresi dört seçeneklidir (`hud_sensor`): **Kapalı**, **Otomatik** (varsayılan), **Kamera**, **Termal**. Ayarlar › HUD sekmesinden, görevde Esc menüsünden ve **T** tuşuyla (Kapalı → Otomatik → Kamera → Termal) değişir; seçim saklanır. Otomatik seçimde gün saati akşam ya da gece ise (`target_window.thermal.auto_daytimes`) pencere termal, sabah ve öğlen renkli kamera gösterir; gerçek İHA'da operatörün gündüz kamerasından kızılötesi kameraya geçmesinin karşılığıdır. Termal görüntü beyaz = sıcak düzenindedir: görüntü gri tona çevrilir, arazi parlaklığı gün saatine göre çarpılır (`gain`: sabah 0,75, öğlen 0,7, akşam 0,9, gece 3) ve `terrain_max` = 0,6 ile sınırlanır; hedeflerin teçhizatı, araçları ve çevresindeki askerler beyaz görünür (en az `hot_min` = 0,7, bakışa dönük yüzey daha parlak). Beton zemin, asfalt, moloz ve toprak yüzeyler soğuk kalır (`cold_surfaces`); köprü bütünüyle soğuktur (`cold_shapes`). Uçan mühimmat (gövde ve motor alevi) beyaz görünür; sıcak renkli çok parlak ışık (patlama, alev; `flare_from` = 0,85 üstü) da beyaza döner (2.0 SENSÖR-1c). Hafif kumlanma ve tarama çizgisi vardır (`grain`, `scanline`). Başlık termalde "TERMAL · hedef adı" olur; hedeflerin ad/can yazıları termal pencerede çizilmez (tarama çizgisinde okunmaz, adı başlık verir). Kare hızı ölçümü (14 Aralık 2026, 1920×1080, Intel Iris Xe, gece): İlk Sorti'de pencere kapalı 54, kamera 51, termal 51 FPS; Kıyı Vadisi'nde kapalı 38–44, kamera 42, termal 42 FPS (termalin kameraya göre ek yükü ölçülemedi). Termal görüntü yalnızca penceredir; ana görüntü, keşif ve bütün kurallar aynı kalır (karanlıkta görüş mesafesi değişmez). Değerler `data/view3d.json` › `target_window.thermal` içindedir.
- **Yerde sensör çizimi yok, durum yazısı kalkış/iniş (2.0 UÇTAN-UCA DURUM-1, kullanıcı onayı, 13 Aralık 2026):** tekerler yerdeyken sensör yelpazesi, yerdeki kamera konisi ve tarama halkası çizilmez: pistte yavaşlarken (ROLLOUT) ve kalkış koşusunun başında (görsel yükselme payı `sensor_view` › `min_lift` = 0,15'in altındayken). Keşif de aynı koşulda kapalıdır (KEŞİF-1, §50); radar göstergesindeki koni ve halka da çizilmez. Gösterge panelindeki durum yazısı kalkışta "Kalkışta" (Taking off), son yaklaşma, pistte yavaşlama ve paraşütle inişte "İnişte" (Landing) yazar; önce bu aşamalarda "Seyirde" yazıyordu.

## 67. Gemilerde hava savunması (2.0, kullanıcı kararı, 11 Aralık 2026: "Görünüm + gerçek ateş", değerler "önerin ile devam et", denge "b")
Değerler `data/ground_targets.json` › `onboard_defense` ve `data/air_defense.json`. Görünüm YER-3 (deniz üssü) ve YER-4 (karakol gemisi) modellerindedir.

| Gemi | Gerçek karşılığı | Oyun değerleri | Susar |
|---|---|---|---|
| Deniz üssündeki hava savunmalı gemi (dikey atış hücreleri) | fırkateyn tipi deniz füzesi (gerçekte ~50 km; sıkıştırmayla ~913 birim olurdu, denge için kısaltıldı) | HİSAR A+ (`hisar_a`): menzil 500, tavan 10.000 m, radar, 10 sn, %65, hasar 30, kilit 3 sn | deniz üssünün canı %25'in altında (ağır hasar; gemi yan yatar) |
| Karakol gemisi (kıçtaki fırlatıcı) | gemiye bağlı kısa menzilli füze | SUNGUR (`sungur`): menzil 360, tavan 4.000 m, kızılötesi, 8 sn, %55, hasar 25, kilit 2 sn | geminin canı %50'nin altında (orta hasar; fırlatıcı yıkılır) |

- **Hedefin parçasıdır:** gemideki savunma ayrıca vurulamaz, canı yoktur, görev hedefi değildir ve ödül vermez; hedefin canı eşiğin altına inince susar ve bir daha açılmaz. Hedefle birlikte hareket eder (karakol gemisinin devriyesi), görünürlüğü hedefinkidir (sis altındaysa uyarı verir ama yerini göstermez, §21).
- Öteki her kural kara savunmalarıyla aynıdır: kilitlenme (§31), tavan, radar izi ve isabet şansı (§55), zorluk (§30), TEHDİT ve KİLİTLENİYOR uyarıları, radar ekranındaki menzil dairesi, 3D görüş çizgisi ve görüş örtüsü (§42). Füze geminin direk hizasından çıkar.
- Hedef bilgisinde "Hava savunması: menzili …" satırı, sustuktan sonra "Hava savunması: sustu" yazar. Ateş mesajı savunmayı "Deniz üssü hava savunması (HİSAR A+)" diye adlandırır.
- **Görevler:** 12. Körfez Limanı (iki gemi de), Girit Limanı (yalnız deniz üssü; ölçülmedi). Körfez Limanı'nda karadaki HİSAR A+ (3600, 3080) kaldırıldı: limanı gemideki füze korur (seçenek B).
- **Denge ölçümü** (§64'teki otomatik oyuncu, 6 seed, yüksek irtifa, açık hava; Körfez Limanı, kazanma oranı / görev başına kaybedilen uçak):

| Durum | TB2 | ANKA | AKINCI | ANKA-3 | KIZILELMA | AKSUNGUR |
|---|---|---|---|---|---|---|
| Gemi savunması yok (önce) | %100 / 1,0 | %83 / 1,7 | — | — | — | — |
| Gemilerde savunma + karadaki HİSAR A+ (denendi) | %100 / 1,7 | %33 / 2,7 | %100 / 0 | %100 / 0 | %100 / 0 | %100 / 0 |
| **Seçilen (B):** gemilerde savunma, karadaki HİSAR A+ yok | %100 / 0,3 | %100 / 0,3 | %100 / 0 | %100 / 0 | %100 / 0 | %100 / 0 |

- Ölçümde farkı deniz üssünün gemisi yarattı; karakol gemisinin SUNGUR'u yüksekten uçan otomatik oyuncuya ulaşmaz (alçaktan uçan oyuncuyu vurabilir). İlk hasarda susan gemi (%75) TB2 %100 / 1,3, ANKA %50 / 2,2; gemide yalnız yakın savunma topu (KORKUT değerleri) gemisizle aynı sonucu verdi. En uzun görev 382 sn (sınır 1200).
- **Bilinen eksik:** fırlatıcı ve dikey atış hücreleri uçağa dönmez (ateş görünümü kara savunmasınınkiyle aynıdır).

## 68. Harita yerleşimi (2.0 HARİTA-YER, kullanıcı onayı, 11 Aralık 2026: "onayliyorum")
Görev konumları 2D döneminde küçük işaretlere göre seçilmişti; 3D modeller büyüyünce bazı yapılar üst üste bindi, nehre ve dik yamaca düştü. Konumlar `data/missions.json`'da en yakın uygun yere kaydırıldı (oyun kuralı değişmedi). Kurallar:
- Hedeflerin, savunmaların, kışla ve yatakhanelerin ayak izleri birbirine girmez; iki hedef yapısı arasında en az 10 birim boşluk kalır.
- Hiçbiri nehir yatağına ve kıyı şevine (orta çizgiden yarım genişliğin 1,5 katı), suya, harita dışına, üs düzlüğüne ve pist koridoruna düşmez; zemin eğimi 0,35'i geçmez.
- Hedefin beton zemini ayak izindeki en yüksek noktaya oturur; altında açıkta kalan kaide en çok 14 birimdir (dağ eteğine yaslanan yapı kaydırılır).
- Devriye rotası duran izlerin içinden geçmez; araç rotası karada, gemi rotası denizde kalır. İstenen bütün kamp binaları yerleşir (§58; binalar nehirden de kaçınır).
- Denetim: `tests/test_map_layout.gd` her görevin 3D sahnesini kurar ve `tests/layout_audit.gd` ile ölçer (iz: modelin ağlarını saran, modelle dönen dikdörtgen). Sınırlar testin değerleridir, oyun değeri değildir.
- **Kaydırılanlar** (2D koordinatı, eski → yeni): İlk Sorti depo (850, 1150) → (833, 1156); Korunan Komuta komuta (1100, 700) → (1086, 712), devriye HİSAR A+ 6 birim batıya; Takımada Baskını HİSAR A+ (1180, 760) → (1184, 764); Takımada Keşfi depo (430, 480) → (412, 504), komuta (980, 720) → (1056, 842), ikinci depo (1440, 1320) → (1437, 1338), HİSAR A+ → (1154, 764), SİPER (1280, 700) → (1315, 733); Girit Keşfi depo (2120, 2668) → (2106, 2628), radar (2792, 2468) → (2818, 2519), KORKUT → (2764, 2514), SUNGUR → (3436, 2634); Liman Baskını depo (2490, 2335) → (2475, 2353), HİSAR A+ → (2585, 2409), KORKUT → (2578, 2374); Batı Dağları komuta (880, 2330) → (985, 2362), depo (560, 2280) → (583, 2274), KORKUT → (921, 2382), SUNGUR → (583, 2318); Ova Baskını depo → (2106, 2628), radar (2440, 2700) → (2449, 2716), KORKUT → (2150, 2728), SUNGUR → (1984, 2604); Kalkanı Del radar (2800, 2490) → (2832, 2541), komuta (2760, 2520) → (2704, 2613), HİSAR A+ → (2715, 2526), KORKUT'lar → (2778, 2572) ve (2875, 2402), SUNGUR → (2814, 2440), HİSAR O+ → (3368, 2635); Kıyı Keşfi KORKUT → (3542, 2760); Vadi Baskını HİSAR O+ → (3221, 2129), KORKUT'lar → (3020, 2152) ve (3489, 2196); Cephe Harekâtı devriye KORKUT'un rotası havaalanının güneyine alındı: (3598, 1204) ↔ (3798, 1104).
- En büyük kaydırmalar: Takımada Keşfi komuta 144 birim, Liman Baskını KORKUT 120 (kayalık sırttan düzlüğe), Batı Dağları komuta 110 (nehir kenarından), Kalkanı Del komuta 109 (dağ eteğinden); diğerleri 6–72 birim. Sis bölgeleri yerinde kaldı; taşınan hedefler yine içindedir.
- **Denge ölçümü** (otomatik oyuncu, 14 görev × 6 uçak, 1 seed, yüksek irtifa): kazanma 76 → 76, kaybedilen uçak 56 → 57. Değişen yalnız üç oyun: Kalkanı Del'de TB2 ve AKSUNGUR (kazanma aynı, kayıp yer değiştirdi), Vadi Baskını'nda ANKA-3 bir uçak fazla kaybetti. Görev süreleri en çok 14 sn değişti.

## 69. Ürün adları (2.0 AD-GERÇEK, kullanıcı kararı, 11 Aralık 2026: "platform isimlerini orjinalleri ile değiştirelim"; hepsi, yeni dört İHA dahil, üretici satırı geri)
Aynı gün yapılan maskeleme (2.0 AD-MASKE: gerçek ürün adları yerine kurgusal adlar) kaldırıldı. Oyuncunun gördüğü adlar yeniden gerçek ürün adlarıdır: uçaklar, hava savunma sistemleri ve mühimmatlar. Bilgi kartlarında "Üretici" satırı ve gerçek mühimmat adları geri geldi; kartın dipnotu yeniden üretici sayfalarını ve açık kaynakları anar. 2.0'da eklenen dört İHA da gerçek adlarıyla ve üretici satırıyla görünür. Değişen yalnızca metinlerdir (`data/locales/*.json`): 3D görünüm, oyun değerleri, kod içi kimlikler, dosya adları ve eski kayıtlar aynı kalır.

| Kimlik | Oyundaki ad | Geliştirme adı (kod ve belgeler) | Kaldırılan kurgusal ad |
|---|---|---|---|
| `uav_tb2` | Bayraktar TB2 | TB2 | KAÇKAR |
| `uav_anka` | TUSAŞ ANKA | ANKA | MUNZUR |
| `uav_anka3` | TUSAŞ ANKA-3 | ANKA-3 | MUNZUR-3 |
| `uav_akinci` | Bayraktar Akıncı | Akıncı | ERCİYES |
| `uav_kizilelma` | Bayraktar Kızılelma | Kızılelma | SÜPHAN |
| `uav_aksungur` | TUSAŞ AKSUNGUR | AKSUNGUR | BOLKAR |
| `uav_mq9b` | MQ-9B SkyGuardian (General Atomics Aeronautical Systems) | MQ-9B | — |
| `uav_wing_loong2` | Wing Loong II (Chengdu Aircraft Industry Group) | Wing Loong II | — |
| `uav_global_hawk` | RQ-4B Global Hawk (Northrop Grumman) | Global Hawk | — |
| `uav_valkyrie` | XQ-58A Valkyrie (Kratos Defense & Security Solutions) | Valkyrie | — |
| `korkut` | KORKUT | KORKUT | YEDİGEN |
| `sungur` | SUNGUR | SUNGUR | ÇOLPAN |
| `hisar_a` | HİSAR A+ | HİSAR A+ | SÜHEYL-A |
| `hisar_o` | HİSAR O+ | HİSAR O+ | SÜHEYL-O |
| `siper` | SİPER | SİPER | DEMİRKAZIK |
| `light` / `standard` / `heavy` | MAM-C / MAM-L / MAM-T | MAM-C / MAM-L / MAM-T | TEMREN-C / TEMREN-L / TEMREN-T |
| `teber` | Teber-82 | Teber-82 | KEMENT |
| `tolun` | TOLUN | TOLUN | YAYLIM |
| `somj` | SOM-J | SOM-J | (2.0 MÜHİMMAT-3 ile eklendi; maskeli adı olmadı) |
| `cirit` / `lumtas` | Cirit / L-UMTAS (Roketsan) | Cirit / L-UMTAS | — |
| `hellfire` / `gbu39` | AGM-114R Hellfire (Lockheed Martin) / GBU-39 SDB (Boeing) | aynı | — |
| `brimstone` / `paveway4` | Brimstone 3 (MBDA) / Paveway IV (Raytheon UK) | aynı | — |
| `ba7` / `ft9` / `ft7` | Blue Arrow 7 / FT-9 / FT-7 (CASC) | aynı | — |

- Yeni dört İHA'nın oyundaki adı kısa ürün adıdır; üretici kartın "Üretici" satırındadır. Kod, dosya ve belgelerde de gerçek adlar kullanılır (kullanıcı kararı, 25 Aralık 2026): eski geliştirme adları kaldırıldı, model ve betik dosyaları `mq9b`, `wing_loong2`, `global_hawk`, `valkyrie` adını taşır. Eski kayıtlardaki uçak kimlikleri §174'teki tabloyla çevrilir. Valkyrie'nin kuyruğunda adın yalnız ilk sözcüğü yazar (XQ-58A); diğer uçaklar tam adı gövde yanına yazar.
- Bu belgenin ve ROADMAP'in AD-MASKE ile AD-GERÇEK arasında yazılmış bölümlerinde kurgusal adlar geçebilir; karşılıkları yukarıdaki tablodadır.
- **Risk:** gerçek ürün ve üretici adları marka hakkına konu olabilir. Ticari yayından önce ad ve görünüm kullanımı için izin ya da hukuki görüş alınmalıdır (GDD §1). Maskelemeye dönmek gerekirse kurgusal adlar tablodadır.

## 70. Valkyrie: rampadan kalkış ve paraşütle iniş (2.0 Valkyrie-0, kullanıcı kararı, 11 Aralık 2026: "devam et")
Yalnız Valkyrie için geçerlidir; diğer uçakların kalkış ve inişi (§25) değişmez. Değerler `data/aircraft.json` (`uav_valkyrie` › `launch`, `recovery`, `flight.landing_speed`) ve `data/maps.json` (`recovery_zone`) içindedir. Basitleştirilmiş oyun hareketidir.
- **Bekleme:** Valkyrie'nin iniş takımı yoktur. Pistte, üs noktasında duran tekerlekli bir fırlatma rampasının üstünde bekler. Üste uçak değişiminde (§51) hangardan bu rampayla çıkar; süre ve yol aynıdır.
- **Kalkış:** ilk hareket komutunda roket ateşlenir (ses: atış sesi). Uçak pist yönünde fırlar, `boost_seconds` (2,5 sn) içinde durgun hâlden seyir hızına (87) eşit ivmeyle çıkar (bu sürede ~109 birim yol) ve kalkış payı boyunca en alçak kademeye tırmanır. Pist başından `takeoff_distance` (160) birim sonra hedefe döner. Roket ücretsizdir.
- **Toplama alanı:** pistin solunda (kalkış yönüne göre), üs noktasına `side` (150) birim uzakta, batı çitinin dışında, `radius` (35) birim yarıçaplı düz alan (üs düzlüğünün içi). Üsse ve piste verilen komut gibi, bu alana verilen komut da üsse dönüştür.
- **Yaklaşma:** üsse dönen Valkyrie piste hizalanmaz; her yönden doğrudan alana gider, yaklaşma yüksekliğine (§42) alçalır ve paraşüt açma noktasına son `slowdown_distance` (450) birimde seyir hızından açma hızına (`landing_speed`, 34) yavaşlar. Açma noktası alanın rüzgâr üstündedir: rüzgârın paraşütü sürükleyeceği yol kadar geride.
- **Pas geçme:** uçak açma noktasına yerden `release_height` (70) birimden yüksekte gelirse ya da noktanın yakınından (bekleme dönüş yarıçapının 3 katı) 45°'den fazla sapmış geçiyorsa paraşüt açılmaz: düz uzaklaşır, dönüş yarıçapının 5 katı açılınca geri döner ve yeniden gelir. Bu, noktanın çevresinde sonsuz daire çizmeyi önler (yüksekten dönen uçak alçalırken bir iki tur atabilir).
- **Paraşüt:** açma noktasına süzülme yolu kadar kala, ona 20°'den az sapmayla yönelmişse motor durur, paraşüt açılır; uçak `descent_seconds` (8 sn) içinde sabit hızla yere iner. Yatay hız `deploy_seconds` (0,8 sn) zaman sabitiyle söner, rüzgâr hızının `wind_drift` (0,15) katı kadar sürüklenir; iniş noktası alanın yarı yarıçapından dışarı düşecekse yol oraya çekilir: uçak hep alana iner. Paraşütteyken komut verilemez, elle yönlendirilemez ve enerji harcanmaz. İnişte hasar almaz.
- **Toplama:** yere inince `collect_seconds` (20 sn) toplama süresi işler; uçak bu sürede alanda yatar. Sonra rampayla üs noktasına getirilir ve normal ikmal (10 sn) başlar: yeniden uçuşa hazır olmak toplam 30 sn sürer (diğer uçaklarda 10 sn). Bu sürede hareket, atış, uçak ve mühimmat değişimi yoktur; durum satırı "Toplama (n sn)" yazar.
- **Görev sonu:** hedefler tamamsa görev uçak yere değdiği anda kazanılır; toplama beklenmez. Puandaki iniş enerjisi yere değdiği andaki enerjidir.
- **Otomatik dönüş:** kural aynıdır (§25); dönüş enerjisi pist yaklaşması yerine doğrudan toplama alanına olan yol ve bir tam dönüş payıyla hesaplanır.
- **Kayıt:** paraşüt inişi, pas geçme ve toplama süresi görev kaydına yazılır; eski kayıtlar açılmaya devam eder (eksik alanlar "paraşüt yok, toplama yok" sayılır). Olay kaydına `parachute_opened` ve `recovered` yazılır.
- **Görünüm (2.0 Valkyrie-2..3):** yalnızca görünümdür, kuralları değiştirmez. Uçak üs noktasında zeytin yeşili iki dingilli bir römorkun eğik çift rayı üstünde, burnu 12° kalkık durur; kuyruğun altında roket güçlendirici takılıdır. Hangar ziyaretinde, ana menü hangarında ve hangar önizlemesinde de römorkun üstündedir; tedarik kartı görselinde uçak tek başına çizilir. Kalkışta güçlendiricinin alevi yanar, arkasında kalın beyaz duman kalır, rampanın arkasında toz kalkar; uçak ray eğimiyle yükselir, römork üs noktasında kalır. Yanma bitince (2,5 sn) güçlendirici bırakılır, takla atarak düşer, bir süre yerde kalıp kaybolur. Paraşüt açılınca turuncu-beyaz dilimli gölgelik sırttaki kapaktan çıkıp yaklaşık bir saniyede şişer; jet izi söner, uçak düz asılı iner, yere yaklaşırken karından iki hava yastığı şişer. Toplamada uçak yastıkların üstünde yatar, paraşüt rüzgâr altına serilir; toplama bitince uçak yeni bir güçlendiriciyle yine römorkun üstündedir. Toplama alanı yalnız bu uçak seçiliyken gösterilir: kenarında turuncu-beyaz işaret panoları, ortada turuncu çarpı, sınırda ince halka ve kenarda rüzgâr tulumu. Rampa eğimi, römork, güçlendirici ve paraşüt ölçüleri tahmindir.

## 71. SAMP/T ve THAAD (2.0 YENİ-SAVUNMA, kullanıcı kararı, 12 Aralık 2026: THAAD "vurulacak hedef", SAMP/T "önerilen değerler", görevler "mevcut zor görevler")
Değerler `data/air_defense.json` (`samp_t`), `data/ground_targets.json` (`thaad`) ve `data/missions.json` içindedir. Kaynaklar `docs/TEKNIK_BILGILER.md` §7. Oyunda gerçek ürün adlarıyla görünürler (§69).
- **SAMP/T** (Fransız-İtalyan uzun menzilli hava savunması, Aster 30 füzesi): §55'teki altıncı savunma türüdür, kuralları öteki radarlı savunmalarla aynıdır. Gerçek menzil ~120 km (Aster 30 B1), irtifa ~20 km; oyun menzili §52 sıkıştırmasıyla 500 × √(120 / 15) ≈ **1410**, tavan **20.000 m**, algılayıcı **radar** (Arabel). Can 120, atış aralığı 14 sn, isabet %75, araca hasar 60, kilit 5 sn: SİPER'e yakın, biraz daha uzun menzilli ve daha çabuk atan bir denge değeridir (oyun değeri; gerçek performans simüle edilmez).
- **THAAD** (ABD, yüksek irtifada balistik füze önleme): gerçek sistem yalnız balistik füzeye karşı 40–150 km irtifada çalışır; uçağa ve İHA'ya atış görevi yoktur. Bu yüzden oyunda **ateş etmeyen yüksek değerli kara hedefidir** (`ground_targets.json` › `thaad`; can 120, görsel boyut 46). Vurulması görev hedefidir; kendini korumaz, çevresindeki savunmalar korur.
- **Yerleşim** (kullanıcı kararı, 12 Aralık 2026: "SAMP/T SİPER'in yerine"): ilk öneri SAMP/T'yi iki göreve ek savunma olarak koyuyordu; ölçümde görevler neredeyse kazanılamaz oldu (aşağıda). Bu yüzden SAMP/T iki görevde de **SİPER'in yerini alır**; SİPER yalnız 5. Takımada Keşfi'nde kalır. Hiçbirinin menzili üsse ulaşmaz.
  - 10. Kalkanı Del: SAMP/T (2760, 2520), platonun içinde (SİPER'in yeri (2830, 2500) bu aracın izine dar ve eğik geldi; en yakın düz yer); THAAD bataryası (2711, 2707), komutanın güneyinde, dağ halkasının içinde (radara yakın yerler kampına ya da eğime engel oldu). Görev artık üç hedeflidir.
  - 14. Cephe Harekâtı: SAMP/T (4300, 720), SİPER'in yerinde, kuzey burnunda.
- **Görünüm:** yalnız görünümdür, kurallar değişmez. SAMP/T (Blender modeli, 2.0 SAMPT-1..3, kullanıcının fotoğraflarından) bir batarya olarak görünür: fırlatma aracı 8x8 kamyon, düz önlü kabin, kabin arkasında üç ayaklı direk ve iki uzun telsiz anteni, kasada cihaz dolapları; arkadan menteşeli, iki pistonla dik kalkan sekiz kare kanisterli blok (yan yana dört, iki sıra; kuşaklı, üstte kapaklı), arkada A-çerçeveli ayaklar. Yanında Arabel radarı: 8x8 kamyonda kasayı dolduran büyük cihaz kabini (yanda dört soğutma fanı ve panjur, tavanda korkuluk, kamera direği), tavanda döner kaide üstünde geriye yatık koyu kutu anten; anten döner. Boya Fransız üç tonlu kamuflaj (zeytin, kahverengi, kara), kanister bloğu düz zeytin. Kapalıyken ya da yürürken blok kasaya yatar (kanister dipleri arkada), pistonlar iner, ayaklar kalkar; açılınca blok ~8 sn'de dikilir. Hasarda anten kopup düşer (orta), pistonlar çöker ve blok öne, kabine doğru yığılır (ağır), araçlar yanar (devre dışı). Kamyon ölçüleri ve blok boyu fotoğraftan tahmindir. THAAD (Blender modeli, 2.0 THAAD-1, kullanıcının fotoğraflarından) bataryası: iki HEMTT tipi 8x8 fırlatma aracı (düz önlü kutu kabin, kabin arkasında cihaz kutusu ve tanklar, iki kaldırma pistonu, ayaklar); arkadan menteşeli, dikeyi geçip hafif arkaya yatan (yürüyüş düzeninden 110°) açık kafes çerçeveli paket, içinde sekiz yuvarlak kanister (yan yana dört, iki sıra), ağızlarında koyu kapaklar; çöl kumu rengi. AN/TPY-2 radarı: römorkta geriye yatık büyük sabit anten (ön yüzde büyük yuvarlak açıklık ve küçük yardımcı açıklıklar), arkasında panjurlu cihaz kabini; orman kamuflajı. Güç ünitesi: iki dingilli römorkta jeneratör kutusu. Hiçbir parça dönmez ya da açılıp kapanmaz. Hasarda anten öne, yüzüstü devrilir (hafif), birinci paket (orta) ve ikinci paket (ağır) menteşesinden öne, kasaya devrilir (piston mili paketle kopar, piston kovanı kasaya öne yatar), güç ünitesi yanar (ağır), araçlar yanar (yok edildi). Ölçüler fotoğraftan tahmindir.
- **Denge ölçümü** (otomatik oyuncu, 5 seed, yüksek irtifa, 3 uçaklık filo; kazanma oranı / görev başına kaybedilen uçak):

| Düzen | Görev | TB2 | AKINCI | KIZILELMA | MQ-9B |
|---|---|---|---|---|---|
| önce (SİPER, THAAD yok) | 10. Kalkanı Del | %60 / 2,2 | %100 / 1,0 | %100 / 1,0 | %100 / 1,0 |
| ilk öneri (SAMP/T ek savunma) | 10. Kalkanı Del | %0 / 3,0 | %0 / 3,0 | %60 / 2,4 | %20 / 2,8 |
| **son (SAMP/T SİPER yerine, THAAD)** | 10. Kalkanı Del | %20 / 2,8 | %100 / 1,8 | %100 / 1,6 | %100 / 1,8 |
| önce | 14. Cephe Harekâtı | %20 / 2,8 | %100 / 1,4 | %100 / 0,4 | %80 / 1,8 |
| ilk öneri | 14. Cephe Harekâtı | %0 / 3,0 | %20 / 2,8 | %40 / 2,6 | %40 / 2,6 |
| **son** | 14. Cephe Harekâtı | %20 / 2,8 | %80 / 1,8 | %100 / 1,0 | %80 / 2,0 |

  Ayrıca denenen: yalnız THAAD (Kalkanı Del %40 / %100 / %100 / %100); SAMP/T HİSAR O+ yerine (Kalkanı Del %0 / %80 / %60 / %80, Cephe %0 / %40 / %100 / %40). Son düzen önceye göre biraz daha zordur: kayıp her uçakta 0,4–0,8 artar; TB2 Kalkanı Del'de %60'tan %20'ye düşer (zor görev, TB2 için zaten önerilmez). Otomatik oyuncu dağların arkasından yaklaşmaz ve alçalmaz.

## 72. Mühimmat deposu ve günlük kredi (2.0 STOK-1, kullanıcı kararları, 13 Aralık 2026: "Satın alırken öde", "Uçak ile aynı mantık", "Ucuz ama bedava değil", "Depoya alınsın", "Üst sınır olsun", günlük kredi "yorum doğru", "Kurallar şimdilik uygun")
Değerler `data/munitions.json` (`supply`) ve `data/game_settings.json` (`economy_settings`) içindedir.
- **Depo:** mühimmat kayıtta adetle tutulur (`munitions`). Yeni oyun dolu depoyla başlar (`starting_stock`); eski kayıtlar (sürüm 1–2) yüklenirken de dolu depo alır, kredileri korunur. Kayıtta olmayan (sonradan eklenen) mühimmat başlangıç stoğunu alır.
- **Satın alma:** paketle alınır, **sipariş anında ödenir**, uçak siparişi gibi `delivery_days` üs günü sonra depoya girer (`munition_deliveries`). Depo + yoldaki + paket `max_stock` değerini aşamaz ("max"); kredi yetmiyorsa "credits". Teslimatta üst sınırı aşan fazlalık kabul edilmez.

| Mühimmat | paket | paket fiyatı | teslim | başlangıç | üst sınır |
|---|---|---|---|---|---|
| MAM-C (light) | 4 | 20 | 1 gün | 160 | 160 |
| MAM-L (standard) | 2 | 40 | 1 gün | 96 | 96 |
| MAM-T (heavy) | 2 | 80 | 2 gün | 64 | 64 |
| Teber-82 (teber) | 2 | 120 | 2 gün | 48 | 48 |
| Tolun (tolun) | 1 | 70 | 3 gün | 48 | 48 |
| Cirit (cirit) | 4 | 20 | 1 gün | 160 | 160 |
| L-UMTAS (lumtas) | 2 | 50 | 1 gün | 96 | 96 |
| AGM-114R Hellfire (hellfire) | 2 | 50 | 1 gün | 96 | 96 |
| Brimstone 3 (brimstone) | 2 | 80 | 2 gün | 64 | 64 |
| Paveway IV (paveway4) | 2 | 130 | 2 gün | 48 | 48 |
| GBU-39 SDB (gbu39) | 1 | 60 | 3 gün | 48 | 48 |
| Blue Arrow 7 (ba7) | 2 | 40 | 1 gün | 96 | 96 |
| FT-9 (ft9) | 2 | 40 | 1 gün | 96 | 96 |
| FT-7 (ft7) | 1 | 60 | 3 gün | 32 | 32 |
| SOM-J (somj) | 1 | 150 | 4 gün | 16 | 16 |

- **Hazırlık:** yükleme depodaki adedi aşamaz ("Depoda kalmadı"); kredi yüklemeyi etkilemez. Hazırlık ekranı yüklemenin değerini (birim değer × adet) bilgi olarak yazar.
- **Görevde:** uçağa yüklenen mühimmat depodan çıkar; depo = stok − yükleme. Üste ikmal eksiği depodan tamamlar, depoda yoksa eksik yükler (uyarı). Yükleme azaltılınca ya da uçak değiştirilince üstündeki mühimmat depoya döner. Hangar penceresinde seçilebilen adet = depo + yerdeki uçağın üstündeki. Hangar dışı (hızlı) görevde depo sınırsızdır ve kayda işlenmez.
- **Görev sonu:** kullanılan (isabet ya da ıska) depodan düşer; dönen uçağın üstündeki depoda kalır; **düşen** uçağın üstündeki yitirilir (görev içinde düşen önceki uçaklar dahil). Mühimmat için kredi ödenmez. Sürdürülen ya da üsten bırakılan görevde aynı kural uygulanır (`munitions_left`, `munitions_lost` görev kaydında taşınır).
- **Tıkanma önlemi (mühimmat):** uçak var ama hiçbiri depodan silahlanamıyor, yolda paket yok ve kredi uçaklardan birinin taşıyabildiği en ucuz pakete yetmiyorsa o paketten 1 tane ücretsiz gönderilir (normal teslim süresiyle). Ücretsiz uçak kuralı yalnız hiç uçak yokken çalışır (§29).
- **Günlük kredi:** oyun bir takvim gününde (gerçek tarih, `YYYY-AA-GG`) ilk kez açıldığında `daily_credits` (100) verilir; aynı gün tekrar verilmez, oyunun açılmadığı günler birikmez (`last_daily_credit`). Ana menü açılışta verir, kaydeder ve "Günlük kredi: +100" bildirir (STOK-3). Yeni oyun o günü verilmiş sayar: başlangıç kredisi (1500) ilk günün kredisini kapsar. Sürüm 3 öncesi kayıt ilk açılışta günlük krediyi alır.
- **Lojistik › Mühimmat sekmesi (STOK-3):** her mühimmat bir kart ("2'li paket · 40 kredi · 1 gün", "DEPODA n/üst sınır", "YOLDA n"); ayrıntıda oyun değerleri (hasar, isabet, menzil, yuva, birim değeri) ve sipariş özeti (fiyat, paket, teslim, sipariş sonrası kredi ve depo); "Paket Sipariş Et" üst sınırda ("Depo sınırı: yoldakilerle en fazla N.") ve kredi yetmezken kapalıdır; askıda görev varken sipariş verilmez. "Yoldaki mühimmat" paneli kalan günü yazar. Gün raporu depoya giren paket sayısını ve ücretsiz acil paketi bildirir. Komuta Merkezi'nde filo özetinin altında "Mühimmat deposu" paneli her mühimmat için "depodaki / üst sınır", yoldakini ve boşsa "DEPODA YOK" uyarısını gösterir; "Mühimmat sipariş et" bağlantısı lojistiğin Mühimmat sekmesini açar.
- **Arayüz (STOK-2):** hazırlık ekranında her mühimmat kartı "N yuva · depoda M" yazar (M = depodaki − bu yüklemeye alınan); görev içi hangar penceresi de aynı sayıyı verir (hangar dışı görevde yalnız yuva). Sonuç ekranı ayrıntılarında "Kullanılan mühimmat", "Depoya dönen" (düşen uçakta "—"), varsa "Uçakla yitirilen", "Depo" (görev sonrası tüm adetler) ve ücretsiz paket bildirimi; kredi dökümü "Ödül · Onarım" (mühimmat satırı kaldırıldı).
- **Sonraki paket:** STOK-4 denge (oyun testi sonrası paket fiyatı, günlük kredi ve başlangıç stoğu ayarı).

## 73. Platforma göre gerçek mühimmatlar (2.0 MÜHİMMAT-1, kullanıcı isteği, 13 Aralık 2026: "Tüm UAV'ler için kullanabildikleri mühimmatları araştırmanı ve eklemeni istiyorum")
Değerler `data/munitions.json` ve `data/aircraft.json` (`equipment_ids`) içindedir; kaynaklar `docs/TEKNIK_BILGILER.md` §8. §34 ve §50'deki mühimmat listelerinin yerine geçer. **Sayılar öneridir; kullanıcı oyun testinden sonra onaylar ya da değiştirir.**

| Uçak | Mühimmat (oyunda) | Dayanak |
|---|---|---|
| Bayraktar TB2 | MAM-C, MAM-L, Cirit | MAM-C/L kullanımda; Cirit birkaç kaynakta |
| TUSAŞ ANKA | MAM-C, MAM-L, Cirit | 2017 silahlı ANKA: MAM-L ve Cirit podu |
| Bayraktar Akıncı | MAM-C, MAM-L, MAM-T, Cirit, L-UMTAS, Teber-82, TOLUN, SOM-J (§75) | üretici ve atış testleri |
| TUSAŞ ANKA-3 | Teber-82, TOLUN, SOM-J (§75) | TOLUN iç istasyondan atıldı |
| Bayraktar Kızılelma | MAM-C, MAM-L, MAM-T, Teber-82, TOLUN, SOM-J (§75) | TOLUN ve Teber-82 atıldı; MAM ailesi planlı |
| TUSAŞ AKSUNGUR | MAM-C, MAM-L, Cirit, L-UMTAS, Teber-82 | TUSAŞ föyü |
| MQ-9B SkyGuardian | AGM-114R Hellfire, Brimstone 3, GBU-39 SDB, Paveway IV | Hindistan satış bildirimi (Hellfire, GBU-39B/B); İngiltere Protector (Brimstone 3, Paveway IV) |
| Wing Loong II | Blue Arrow 7, FT-9, FT-7 | RUSI envanteri ve basın; Blue Arrow 7 kullanımı belgeli |
| RQ-4B Global Hawk | yok (silahsız) | keşif uçağı |
| XQ-58A Valkyrie | GBU-39 SDB | iç istasyon GBU-39'a göre boyutlu (kapasite iddiası; atış testi yalnız küçük İHA ile yapıldı) |

| Mühimmat (kimlik) | Hasar | İsabet | Menzil / asgari | Güdüm | Hız | Yuva | Birim değer | Yayımlanan menzil |
|---|---|---|---|---|---|---|---|---|
| Cirit (`cirit`) | 30 | %85 | 360 / 160 | lazer | 130 | 1 | 5 | 1,5–8 km |
| L-UMTAS (`lumtas`) | 75 | %85 | 360 / 90 | lazer | 130 | 2 | 25 | 0,5–8 km |
| AGM-114R Hellfire (`hellfire`) | 75 | %85 | 360 / 90 | lazer | 130 | 2 | 25 | 0,5–8 km |
| Brimstone 3 (`brimstone`) | 80 | %90 | 580 / 0 | lazer | 130 | 2 | 40 | 20+ km (varsayım) |
| Paveway IV (`paveway4`) | 180 | %80 | 680 / 180 | gps | 80 | 5 | 65 | yayımlanmamış; Teber-82 ile aynı alındı |
| GBU-39 SDB (`gbu39`) | 90 | %85 | 1110 / 0 | gps | 100 | 3 | 60 | 74+ km |
| Blue Arrow 7 (`ba7`) | 70 | %80 | 340 / 180 | lazer | 110 | 2 | 20 | 2–7 km (ikincil kaynak) |
| FT-9 (`ft9`) | 70 | %75 | 290 / 0 | gps | 80 | 2 | 20 | ~5 km (ikincil kaynak) |
| FT-7 (`ft7`) | 90 | %75 | 1220 / 0 | gps | 100 | 4 | 60 | 90 km (ikincil kaynak) |

- **Menzil** §52 kuralıyla türetilir: azami = 500 × √(km / 15), asgari = 130 × √(km). Hasar, isabet, hız, yuva ve fiyat oyun değeridir; aynı sınıftaki mevcut mühimmatlara göre seçildi (füzeler MAM'lardan hızlı ama kısa menzilli).
- **Güdüm sadeleştirmesi:** oyunda yalnız `laser` ve `gps` vardır. Brimstone 3'ün milimetre dalga radarı `laser` (atışta görüş hattı ister), Paveway IV ve GBU-39B/B'nin lazer modu `gps` sayılır.
- **Yabancı uçaklar** artık Türk mühimmatı taşımaz (11 Aralık'taki geçici listelerin yerine; §69'daki gerçek ad kararıyla tutarlı). Eski kayıtta bu uçaklara seçilmiş uyumsuz yükleme hazırlık ekranında düşürülür ("yükleme ayarlandı").
- **Depo:** yeni mühimmatlar da başlangıç stoğuyla gelir (§72 tablosu); eski kayıtlar yüklenirken eksik mühimmat başlangıç stoğunu alır. Komuta Merkezi'ndeki depo paneli yalnız filodaki ya da siparişteki uçakların taşıyabildiği mühimmatları (ve yolda paketi olanları) iki sütunda listeler; Lojistik › Mühimmat sekmesi hepsini gösterir.
- **Kapsam dışı (gerçekte var, oyuna alınmadı):** Bozok, TOGAN, KGK-82 / HGK / LGK-82 (Teber-82 ile aynı gövde ve rol), MK-81/82/83 güdümsüz bombalar, SOM-A/B (SOM-J §75 ile eklendi), Çakır, Şimşek, Kemankeş; hava-hava füzeleri (Gökdoğan, Bozdoğan; oyunda hava hedefi yok); GBU-12 / GBU-38 (yalnız eski MQ-9A için doğrulandı); FT-10, LS-6, TL-2, AG-300/M, GB3; XQ-58A'nın küçük İHA yükleri.

## 74. Uzak menzilli mühimmat dengesi (2.0 STOK-4a, kullanıcı kararı, 13 Aralık 2026: "Fiyatı düşür, sınırı artır")
- **Ölçüm (otomatik oyuncu, 14 görev × 10 uçak × 2 tohum):** XQ-58A görev başına ortalama 370 puan kazanıp 558 kredilik GBU-39 harcıyordu, ANKA-3 475 kazanıp 461 harcıyordu; diğer uçaklarda harcama ödülün yarısı ya da altındaydı. GBU-39 deposu (8) tek koşuda bitiyordu.
- **Değişiklik:** TOLUN 120 → **70**, GBU-39 110 → **60**, FT-7 100 → **60** (paket fiyatı ve birim değeri). TOLUN ve GBU-39 üst sınırı 8 → **12**, başlangıç stoğu 2 → **4**. FT-7 stoğu değişmedi (2 / 8).
- Diğer paket fiyatları, günlük kredi ve başlangıç stokları oyun testinden sonra ayrıca ele alınır (STOK-4).

## 75. SOM-J seyir füzesi (2.0 MÜHİMMAT-3, kullanıcı isteği, 14 Aralık 2026: "SOM-J'yi de ekle")
Değerler `data/munitions.json` (`somj`) içindedir. Sayıları kullanıcı onayladı (14 Aralık 2026: "onaylıyorum").

| Mühimmat (kimlik) | Hasar | İsabet | Menzil / asgari | Güdüm | Hız | Yuva | Birim değer | Paket | Teslimat | Başlangıç | Üst sınır |
|---|---|---|---|---|---|---|---|---|---|---|---|
| SOM-J (`somj`) | 200 | %85 | 1830 / 0 | gps | 140 | 8 | 150 | 1 adet, 150 kredi | 4 gün | 16 (§125) | 16 |

- **Kaynak:** kullanıcının verdiği Roketsan föyü: menzil 200 km, uzunluk 3,9 m, ağırlık 540 kg, 140 kg yüksek patlayıcı parçacık etkili harp başlığı; güdüm INS, karıştırmaya dayanıklı GPS, arazi referanslı seyrüsefer ve kızılötesi görüntüleyici arayıcı; iç silah yuvasında ya da kanat altında taşınır.
- **Menzil** §52 kuralıyla: 500 × √(200 / 15) ≈ 1830. Oyunun en uzun menzilli mühimmatıdır (TOLUN 1300).
- **Hasar 200:** oyunun en yüksek hasarı (Teber-82 180); 140 kg harp başlığına ve seyir füzesinin isabet hassasiyetine göre seçildi. **Hız 140:** motorlu olduğu için süzülen mühimmatlardan (100–110) ve füzelerden (130) hızlıdır.
- Her SOM-J oyunda 8 yuva kullanır. ANKA-3'ün 20 yuvasına iki SOM-J ile bir TOLUN sığar. Uçak başına kapasite `data/aircraft.json` dosyasından okunur.
- **Fiyat ve stok:** oyunun en pahalı mühimmatı (150 kredi, tek tek alınır, 4 günde gelir); depoda en çok 16 adet durur (§125). Acil durum ücretsiz paketi (§72) en ucuz uyumlu mühimmatı verdiği için SOM-J'ye denk gelmez.
- **Taşıyan uçaklar:** Bayraktar Akıncı, Bayraktar Kızılelma, TUSAŞ ANKA-3 (uçak kartlarındaki üretici mühimmat listelerinde SOM / SOM-J geçer; atış testi bu aramada doğrulanmadı).
- **Güdüm sadeleştirmesi:** oyunda `gps` sayılır (görüş hattı istemez, arazinin üstünden aşar). Kızılötesi arayıcı `seeker: true` ile işaretlidir: hareketli hedefe kamera teması istemez (§76).
- Sınıf `standoff`; görünüm §42.

## 76. Kamera teması: lazer işaretleme ve hareketli hedef (2.0 MENZİL-1, kullanıcı kararı, 14 Aralık 2026: "ikisi ile başla"; "Havada iki uçak olmayacak. Öncesinde tespit edilmiş hedefleri uzun menzilli füzeler ile vuracağız")
Yeni sayı yoktur; kural uçağın `sensors.camera_range` değerini ve `view3d.json` › `altitudes` › `sensor_range_factor` çarpanını kullanır. §53'ü tamamlar.

- **Kamera menzili (işaretleme menzili)** = `camera_range` × yükseklik çarpanı (Yüksek %100, Orta %85, Alçak %65). Atakta kamera topu hedefe döner; koni açısı aranmaz.
- **Lazer güdüm:** hedefi uçağın kendi kamerası işaretler. Atış için hedef mühimmat menzilinde, **kamera menzilinde** ve görüş hattında olmalıdır. Mühimmat menzili yetse de kamera menzili yetmiyorsa atış reddedilir ("Kamera menzili dışında"), mühimmat harcanmaz.
- **GPS güdüm, sabit hedef:** değişmedi. Daha önce keşfedilmiş (haritada görünen) hedefe kamera menzilinin dışından ve arazi arkasından atılır; keşfi başka bir uçak daha önce yapmış olabilir (§54). Havada aynı anda tek uçak vardır.
- **GPS güdüm, hareketli hedef** (devriye gezen gemi, konvoy, savunma; §33, §65): eski koordinata atılmaz. Atış anında hedef kamera menzilinde ve görüş hattında olmalıdır (lazerle aynı koşul).
- **Arayıcılı mühimmat (kullanıcı kararı, 14 Aralık 2026: "SOM-J kuraldan muaf"):** `game_stats.seeker` değeri `true` olan mühimmat hareketli hedefi son safhada kendi arayıcısıyla bulur; keşfedilmiş hareketli hedefe de kamera teması olmadan, tam menzilinden atılır. Bugün yalnız SOM-J (kızılötesi görüntüleyici arayıcı, §75).
- **Görünüm:** lazer güdümlü mühimmatın menzil halkası kamera menzilini aşmaz; atak dairesi de buna göre daralır. Hedef bilgisi "kamera menzili dışında" ve "görüş hattı yok" durumlarını da yazar.
- **Etkilenen yüklemeler** (bugünkü değerlerle): yalnız MAM-T. Akıncı'da 700 → 640, Kızılelma'da 700 → 600 (Yüksek kademe). Öteki lazer güdümlü mühimmatların menzili taşıyan uçakların kamera menzilinden kısadır.
- **Sadeleştirmeler:** işaretleme yalnız atış anında aranır (mühimmat yoldayken uçak uzaklaşabilir, §53). Hareketli hedef bir kez keşfedilince haritada canlı izlenmeye devam eder (§65); kural yalnız atışı sınırlar.
- **Denge ölçümü** (§64'teki otomatik oyuncu, kuraldan önce ve sonra; 11 taarruz görevi, 2 tohum, yüksek irtifa, 3 uçaklık filo, depo sınırsız): varsayılan yüklemeyle (9 uçak, 198 oyun) kazanma 181 → 181, kaybedilen uçak 122 → 122, harcanan mühimmat 1483 → 1483. Uzak menzilli GPS yüklemesiyle (TOLUN, GBU-39, FT-7; 6 uçak, 132 oyun) kazanma 131 → 131, kayıp 39 → 39, mühimmat 950 → 950; toplam görev süresi 29 258 → 29 332 sn (gemi ve konvoya yaklaşma payı; en büyük tek fark Körfez Limanı'nda Wing Loong II + FT-7, 435 → 475 sn). **Ölçmediği:** otomatik oyuncu savunmalara ateş etmez; devriye gezen HİSAR A+ ve KORKUT'a uzaktan GPS atışının kalkması ölçülmedi. MAM-T de ölçülmedi (otomatik oyuncu Akıncı ve Kızılelma'ya MAM-L yükler).

## 77. Yeni oyun başlangıcı (2.0 BAŞLANGIÇ-1, kullanıcı kararı, 14 Aralık 2026: "başlangıç bakiyesi 10K olsun, her uçaktan birer adet default verelim, mühimmat stokları dolu olsun")
Değerler `data/game_settings.json` (`economy_settings.starting_credits`, `fleet_settings.starting_aircraft_ids`) ve `data/munitions.json` (`supply.starting_stock`) içindedir. §26, §29 ve §72'deki başlangıç değerlerinin yerine geçer.

- **Kredi:** yeni oyun **10.000** krediyle başlar (önce 1.500).
- **Filo:** her uçak tipinden **bir adet**, katalog sırasıyla (on uçak: `starting_aircraft_ids`); önce üç TB2 idi. Liste yoksa eski kural geçerlidir (`starting_aircraft` adet `aircraft_id`). Hangar sınırı 12'dir; iki boş yer kalır.
- **Depo:** her mühimmatın başlangıç stoğu üst sınırına eşittir (`starting_stock` = `max_stock`; §72 tablosu güncellendi). SOM-J de 4 adetle başlar (§75'te 0'dı).
- **Mevcut kayıtlar değişmez:** kural yalnız yeni oyunu (ilk açılış ve ana menüden "Yeni kariyer") etkiler. Eski sürüm kayıtları (1–2) ve kayıtta olmayan mühimmatlar yüklenirken yeni başlangıç stoğunu, yani dolu depoyu alır.
- **Testler:** filo, kredi ve depo testleri eski başlangıca sabitlenir (`tests/fixed_balance.gd` › `pin_start`); gerçek başlangıç `tests/test_save.gd` içinde doğrulanır.
- **Denge:** bu başlangıçla ekonomi baskısı ölçülmedi; değerler eğitim ve kariyer tasarımıyla (`docs/OYUN_DEGERLENDIRMESI.md`) birlikte yeniden ele alınacak.

## 78. Eğitim görevleri ve görev kategorileri (2.0 EĞİTİM-1, kullanıcı kararı, 14 Aralık 2026: "Mevcut görevleri disable edelim", "oyunu ilk defa açan kullanıcı training adımlarını açık olarak görmeli", "diğer alanları da hazırlayalım")
Değerler `data/missions.json` (`category`, `requires`), `data/game_settings.json` (`mission_settings.available_categories`) ve dil dosyalarındadır (`data.mission.<id>.steps`).

- **Görev kategorileri** `training` ve `operation` olarak tanımlanır. Görev Merkezi, hazırlık ve kayıtlar ekranı `mission_settings.available_categories` ayarını kullanır. Ayar yoksa tüm görevler sunulur.
- **Sıralı kilit:** `requires` yazılı görev, o görev başarıyla tamamlanmadan (en iyi puanı olmadan) hazırlanamaz. Görev Merkezi'nde kartta "Kilitli" yazar, "Göreve Hazırla" kapalıdır ve nedeni söyler; hazırlık ekranı yalnız açık görevleri listeler.
- **Adımlar:** eğitim görevinin adımları Görev Merkezi'nde açıklamanın altında numaralı liste olarak görünür. Eğitim listesinde ekran, sıradaki (açık ve henüz tamamlanmamış) eğitim seçili açılır.
- **Altı eğitim görevi** (hepsi `island_01`, 15 dk, derece kolay):

| Sıra | Kimlik | Tür | Hedefler | Savunma | Öğrettiği |
|---|---|---|---|---|---|
| 1 | `training_flight` | keşif | depo (833, 1156) | yok | kalkış, hareket, yükseklik, tespit, iniş |
| 2 | `training_recon` | keşif | depo, komuta, radar | yok | sensör ve kamera, arazi gölgesi, hedef bilgisi |
| 3 | `training_strike` | taarruz | radar (1240, 1100; 18 Aralık 2026'da beton kaidesi yamaçta açıkta kaldığı için 40 birim doğuya alındı) | yok | mühimmat seçimi, menzil halkaları, atak dairesi, lazer güdüm (§76) |
| 4 | `training_standoff` | taarruz | komuta, depo | yok | keşif uçağıyla haritalama, üste uçak değiştirme (§51), GPS ile uzaktan atış (§54, §76) |
| 5 | `training_defense` | taarruz | komuta (1250, 800) | KORKUT (1300, 650) | savunma menzili ve tavanı, kilit, yükseklik ve arazi arkası (§42, §55) |
| 6 | `training_graduation` | taarruz | depo, radar | SUNGUR (1000, 1000) | uçak ve yükleme seçimi, depo, sonuç raporu |

- **Sınama:** otomatik oyuncu (§64) altı görevi TB2 ve Akıncı ile, ikişer tohumda, uçak kaybetmeden tamamladı. Yerleşimler `tests/test_map_layout.gd`, kilit ve liste `tests/test_training.gd` ile doğrulanır. Eski görev listesi testleri `pin_start` ile `career` kategorisine sabitlenir.
- **Bu pakette olmayanlar:** görev içi yönlendirme §79 ile eklendi; eğitime özel ödünç filo ve ayrı envanter (eğitim oyuncunun kendi filosunu, deposunu ve kredisini kullanır, ödül ve gider normal işler); mezuniyet ekranı ve kariyere geçiş.

## 79. Eğitimde görev içi adımlar (2.0 EĞİTİM-2, kullanıcı kararı, 14 Aralık 2026: "commit et, devam et")
Değerler `data/missions.json` (`tasks`) ve dil dosyalarındadır (`data.mission.<id>.tasks`, koşullarla aynı sayıda ve sırada).

- **Adım listesi:** `tasks` yazılı görevde (bugün altı eğitim) adımlar görev ekranının sol üstündeki görev kutusunda, hedef sayacının altında listelenir. Tamamlanan adım `[x]`, öbürleri `[ ]` ile yazılır; sıradaki (ilk tamamlanmamış) adım belirgin, diğerleri soluktur.
- **Koşullar** (`scripts/systems/training_guide.gd`): `airborne` (uçak havada), `moved` (kalkıştan sonra hareket komutuyla uçuyor), `altitude_changed` (yükseklik kademesi başlangıçtakinden farklı), `any_spotted` / `all_spotted` (hedeflerden biri / hepsi tespit edildi), `defense_spotted` (bir savunma tespit edildi), `target_inspected` (hedef bilgisi paneli açık), `shot_fired` (bir mühimmat atıldı), `any_disabled` / `all_disabled` (hedeflerden biri / hepsi devre dışı), `aircraft_swapped` (üste başka uçağa geçildi), `returned` (görev başarıyla bitti). Bilinmeyen koşul katalog hatasıdır.
- **Kural:** koşul bir kez sağlanınca adım tamam sayılır ve öyle kalır; adımlar sırayla yapılmak zorunda değildir. Adımlar **yalnız yol gösterir**: görevin başarı koşulunu (§7), puanı ve ödülü değiştirmez. Örneğin 4. eğitimde uçak değiştirmeden de görev tamamlanır; o adım işaretsiz kalır.
- **Altı eğitimin adımları:**

| Eğitim | Koşullar (sırayla) |
|---|---|
| 1. İlk Uçuş | `airborne`, `altitude_changed`, `all_spotted`, `returned` |
| 2. Keşif | `airborne`, `any_spotted`, `target_inspected`, `all_spotted`, `returned` |
| 3. İlk Atış | `airborne`, `all_spotted`, `shot_fired`, `all_disabled`, `returned` |
| 4. Uzaktan Atış | `all_spotted`, `aircraft_swapped`, `shot_fired`, `all_disabled`, `returned` |
| 5. Hava Savunması | `defense_spotted`, `all_spotted`, `shot_fired`, `all_disabled`, `returned` |
| 6. Mezuniyet | `all_spotted`, `any_disabled`, `all_disabled`, `returned` |

- **Not:** uçak kendiliğinden kalkmaz; ilk hareket komutuyla kalkar (ilk adımların metni buna göredir).
- **Bilinen eksikler:** adım durumu görev kaydına (§61) yazılmaz; kaydedilip sürdürülen görevde anlık koşullara bağlı adımlar (`altitude_changed`, `target_inspected`, `shot_fired`) işaretsiz başlar. Sinematik HUD modunda liste (bütün HUD gibi) gizlidir. Ekranda işaret ya da ok gösteren yönlendirme yoktur.

## 80. Büyük harita denemesi: Sınır Bölgesi (2.0 KARİYER-1, kullanıcı kararı, 14–15 Aralık 2026: "Tek büyük bir harita", "Kurgusal", "Her seviye farklı haritalar")
Değerler `data/maps.json` (`border_01`), `data/view3d.json` › `maps` › `border_01` ve `data/missions.json` (`border_preview`). Tasarım `docs/KARIYER_TASARIMI.md` içindedir.

- **Harita:** `border_01`, kurgusal, **12.000 × 12.000 birim** (Kıyı Cephesi 6.000). Tek anakara; batı ve güney deniz. Üs güneybatıda (1800, 10200). Kuzeybatı–güneydoğu doğrultulu sıradağ iki parçadır, ortasında geçit vardır (yaklaşık 7350, 5350); bir nehir geçitten güneybatıya denize akar. Yedi sırt, on dört orman.
- **Arazi çözünürlüğü:** örnek aralığı 16 birim (750 × 750 örnek). Kıyı Cephesi'nde 12 birimdir; büyük haritada arazi ayrıntısı biraz kabalaşır.
- **Deneme görevi:** `border_preview` (kategori `preview`, keşif, savunmasız, üç hedef, sis bölgesi yarıçap 800). Yalnız haritayı uçup görmek içindir; kariyerin parçası değildir ve kariyer görevleri gelince kaldırılır. Görev Merkezi'nde eğitimlerin ardından listelenir, kilitsizdir. `mission_settings.available_categories` artık `["training", "preview"]`.
- **Ölçüm (ekransız, bu makinede; aynı betik):**

| Harita | Örnek aralığı | Örnek sayısı | Görev ekranı açılışı | 300 oyun saniyesi benzetim | Bellek |
|---|---|---|---|---|---|
| Kıyı Cephesi (6.000) | 12 | 250.000 | 8,1 sn | 2,3 sn | 131 MB |
| Sınır Bölgesi (12.000) | 24 | 250.000 | 8,5 sn | 1,6 sn | 134 MB |
| Sınır Bölgesi (12.000) | **16** | 562.500 | 10,8 sn | 1,7 sn | 141 MB |
| Sınır Bölgesi (12.000) | 12 | 1.000.000 | 13,5 sn | 1,7 sn | 152 MB |

- TB2 üsten (9600, 3000) noktasına, yani kuzeydoğu platosuna 300 oyun saniyesinden kısa sürede varır.
- **Ölçülmeyen:** ekransız çalıştırma çizim yapmaz; kare hızı, ekran kartı belleği, arazi dokusu ve görünüm kalitesi ölçülmedi. Bunlar oyun açılarak sınanmalıdır.

## 81. Görev yükleme ekranı (2.0 YÜKLEME-1, kullanıcı isteği, 15 Aralık 2026: "Görev yüklenirken bir loading kullanabiliriz")
- Görev başlatılırken ya da askıdaki görev sürdürülürken önce koyu zeminde "Görev yükleniyor…" yazısı ve görevin adı çizilir, sonra görev sahnesi kurulur; sahne hazır olunca yükleme ekranı kalkar. Arazi üretimi sürerken (büyük haritada yaklaşık 10 sn, §80) ekran donmuş görünmez.
- Yükleme ekranı girdiyi engeller; yükleme sürerken ikinci bir başlatma isteği yok sayılır. İlerleme çubuğu yoktur: sahne tek adımda kurulduğu için ilerleme ölçülemez.
- Yalnızca görünümdür (`scripts/ui/kit/loading_overlay.gd`, `SceneFlow.switch_with_loading`); oyun kurallarını etkilemez.

## 82. Kalıcı bölge (2.0 KARİYER-2a, kullanıcı kararı, 15 Aralık 2026: "Tespit edilen/vurulan hedefler aynı şekilde devam etmeli. Oyuncu kaldığı yerden devam edebilmeli")
- **Bölge**, bir haritadaki bütün hedefleri, savunmaları ve sis alanlarını tek yerde tanımlar (`data/missions.json › worlds`). Bölge harekâtı (`world_id`) kendi yerleşimini yazmaz; bölgenin haritasını ve bütün nesnelerini alır, yalnız hangi hedeflerin görev hedefi olduğunu seçer (`objective_ids`). Hedef olmayan nesneler de haritadadır, vurulabilir ve savunmalar ateş eder; ama görevin bitişini etkilemez.
- Bölgenin durumu kariyer kaydında tutulur (`worlds`; kayıt sürümü 4). Nesne başına can, tespit bilgisi ve savunmada parça hasarı (sensör, rampa), ayrıca açılmış sis taşınır. Konum (devriye), kilit ve atış beklemesi taşınmaz.
- Durum, harekât her bittiğinde yazılır: başarı, bırakma ve uçak kaybı dahil. Sonraki harekât aynı bölgede bu durumla açılır: tespit edilen hedef görünür, vurulan hedef vurulmuş, hasarlı hedef hasarlı başlar. Keşif harekâtında tespit edilen hedefler taarruz harekâtında haritadadır.
- Harekâtı bırakmak ara vermektir: oyuncu Komuta Merkezi'ne döner ve aynı harekâtı yeniden açınca kaldığı yerden sürdürür. Bırakılan harekât ödül vermez (§85).
- Askıya alınan görev (§61) kendi kaydıyla sürer; menüden bırakılırsa bölge durumu görev kaydından alınır.
- Hangarsız doğrudan açılışta (kariyer kaydı yok) bölge durumu okunmaz ve yazılmaz.
- Sürüm 3 ve öncesi kayıtlar açılır; bölgeler baştan başlar.
- İlk bölge: **Seviye 1, Sınır Bölgesi** (`border_level_1`, harita `border_01`). Şimdilik yalnız A kesimi (sınır karakolları) yerleşiktir:

| Kimlik | Tür | Konum |
|---|---|---|
| a_depot_01 | Depo | (3600, 8600) |
| a_radar_01 | Radar | (3250, 8150) |
| a_command_01 | Komuta merkezi | (4050, 8250) |
| a_depot_02 | Depo | (2900, 8900) |
| a_depot_03 | Depo | (4350, 8850) |
| a_korkut_01 | KORKUT | (3400, 8300) |
| a_korkut_02 | KORKUT | (4200, 8600) |
| a_sungur_01 | SUNGUR | (2800, 8700) |

Sis: §89 (önce tek alan: merkez (3650, 8500), yarıçap 1200). Savunmaların menzilleri birbirini örtmez.

| Harekât | Tür | Hedefler | Açılma koşulu |
|---|---|---|---|
| Harekât 1: Sınır Gözetleme (`border_watch`) | keşif | beş tesisin hepsi | Eğitim 6: Mezuniyet |
| Harekât 2: Karakol Baskını (`border_raid`) | taarruz | radar, komuta merkezi, a_depot_01, a_depot_03 | Harekât 1 |

- Görev kategorisi `operation`'dır; sunulan kategoriler `training` ve `operation` (§78). Harita denemesi görevi (`border_preview`, §80) kaldırıldı.

## 83. Düşman onarımı ve savunmaların yeniden konuşlanması
- Her üs gününde bütün bölgelerdeki hasarlı hedef ve savunmalar onarılır. Görev de bir üs günü sayıldığı için (§28) harekâtın bittiği gün ilk onarım yapılır.
- Günlük onarım = tam can × `percent_per_day` / 100 × (1 − `damage_slowdown` × hasar oranı); en az 1 can, tam canı aşmaz. Hasar oranı = eksik can / tam can. Yani ağır hasarlı sistem daha yavaş toparlanır.
- Canı sıfırlanan sabit hedef kalıcı olarak yıkılır. Tam canlı nesne değişmez. Yerinde onarım tespit bilgisini ve sisi değiştirmez.
- İmha edilen bağımsız hava savunmasının yerine üçüncü üs gününde tam donanımlı, etkin bir batarya gelir. Görevin bittiği gün ilk gün sayılır. Varsayılan üç günlük süreyi değiştirmek için `enemy_repair` bölümüne pozitif tam sayı olarak `defense_return_days` eklenebilir.
- Yeni mevzi enkazdan 120–240 harita birimi uzakta seçilir. Devriye hattı da taşınır. Uygun yer bulunamazsa ertesi gün yeniden denenir. Eski keşif bilgisi yeni bataryanın konumunu göstermez. Gemilere ve tesislere bağlı silahlar kendi taşıyıcılarının durumuna bağlı kalır.
- Savunmanın parça hasarı (§55) onarılan can kadar azalır.
- Değerler (`data/game_settings.json › enemy_repair`): `percent_per_day` 15, `damage_slowdown` 0,6. Örnek: 100 canlı depo 90 candayken günde 14, 20 candayken günde 8 can onarılır; 60 candan tam cana 4 günde döner. Değerler ilk tahmindir, oyun testiyle ayarlanır.

## 84. Süre sınırsız harekât (2.0 KARİYER-2a, kullanıcı kararı, 15 Aralık 2026: "Süre sınırı kalksın")
- `time_limit_seconds` 0 ise görevde süre sınırı yoktur: "süre doldu" başarısızlığı oluşmaz. Görev ekranında yalnız geçen süre yazar; Görev Merkezi'nde "Süre sınırı: Yok" görünür.
- Bölge harekâtlarında süre sınırı yoktur. Eğitim görevleri ve eski görevler kendi sürelerini korur.
- Uçağın enerjisi (havada kalma süresi) geçerlidir: enerji biterse uçak kaybedilir.

## 85. Dört uçaklı başlangıç ve harekât ödülü (2.0 KARİYER-2a, kullanıcı kararı, 15 Aralık 2026: "Başlangıçta 4 uçak açık kalsın", "Ödül harekât bitince verilmeli")
- Yeni oyun dört uçakla başlar: Bayraktar TB2, TUSAŞ ANKA, TUSAŞ AKSUNGUR, Bayraktar Akıncı (`fleet_settings.starting_aircraft_ids`). §77'deki on uçaklı başlangıcın yerine geçer; kredi (10.000) ve dolu depo aynı kalır. Var olan kayıtlar değişmez.
- Ödül yalnız harekât tamamlanınca verilir (bütün hedefler tamam ve uçak üste). Bırakılan ya da uçak kaybıyla biten harekât ödül vermez; ama bölge durumu korunur (§82).
- Seviye, uçak kilidi ve acil durum: §86, §87.

## 86. Kariyer seviyesi, uçak kilidi ve seviye hediyesi (2.0 KARİYER-2b, kullanıcı kararı, 14–15 Aralık 2026: "seviyeler atlandıkça diğer uçaklar da açılsın", "Filoya bir uçak hediye edilsin")
- Seviyeler `data/game_settings.json › career_levels` içindedir: her seviyenin uçakları (`aircraft_ids`), son harekâtı (`final_mission_id`) ve o seviyeye geçince verilen hediye uçak (`gift_aircraft_id`).
- Oyuncu Seviye 1'de başlar. Bir seviyenin son harekâtı ilk kez tamamlanınca sonraki seviyeye geçilir.
- Bir uçak tipi ancak kendi seviyesine gelince sipariş edilebilir; Lojistik ekranı kilitli tipte "Bu uçak Seviye N'de açılır" yazar. Hangardaki uçaklar kilitten etkilenmez.
- Seviye atlanınca yeni seviyenin hediye uçağı filoya hemen ve ücretsiz katılır (filo sınırı aranmaz); sonuç ekranı bunu yazar. Aynı harekât yeniden tamamlanınca hediye yinelenmez.

| Seviye | Uçaklar | Hediye | Son harekât |
|---|---|---|---|
| 1 | TB2, ANKA, AKSUNGUR, Akıncı | — | Komutanlığı Sustur (§95) |
| 2 | ANKA-3, MQ-9B, Wing Loong II | ANKA-3 | henüz yok |
| 3 | Kızılelma, Global Hawk, Valkyrie | Kızılelma | henüz yok |

- **Geçici:** Seviye 1'in son harekâtı şimdilik eldeki son harekâttır (Geçidi Aç, §88). D kesimi gelince son harekât D kesiminin taarruzu olacak (KARİYER-4).
- Seviye ayarı yoksa bütün uçaklar açıktır (eski testler böyle çalışır).

## 87. Acil durum (2.0 KARİYER-2b, kullanıcı kararı, 15 Aralık 2026: "Kullanıcıya TB2 ve ANKA uçakları ücretsiz olarak verilecek. En ucuz mühimmat ise full stok olarak hediye edilir")
- Koşul: hangarda (tamirdekiler dahil) hiç uçak yok, yolda sipariş yok ve kredi, seviyesi açık en ucuz uçağa yetmiyor. Gün geçişinde ve görev sonunda denetlenir.
- Bir TB2 ve bir ANKA hemen ve ücretsiz verilir (`fleet_settings.emergency_aircraft_ids`); teslim beklenmez.
- Bu iki uçağın taşıyabildiği, adet fiyatı en düşük mühimmatın (bugün MAM-C) deposu üst sınırına doldurulur.
- Kullanım sınırı yoktur: koşul her oluştuğunda işler. Gün raporu ve sonuç ekranı verilenleri yazar.
- §28'deki "ücretsiz yedek uçak 5 gün sonra gelir" kuralının yerine geçer. §72'deki ücretsiz mühimmat paketi kuralı korunur: uçağı olup hiç silahlanamayan ve krediye sahip olmayan oyuncu için tek çıkış odur.
- Bölge harekâtını bırakınca sonuç ekranı "GÖREV BAŞARISIZ" yerine "HAREKÂTA ARA VERİLDİ" yazar (§82).
- **Askıdaki görev ve gün geçişi:** uçuşun ortasında "Kaydet ve Çık" ile askıya alınan görev varken "Sonraki Gün" kapalı kalır (§61; sipariş açıktır, §176); çünkü o kayıt uçağı havada tutar. Harekât sırasında gün geçirmenin yolu harekâta ara vermektir (görevi bırakmak): bölge durumu korunur, gün ilerler, onarım ve teslimat işler.

## 88. Sınır Bölgesi B ve C kesimleri (2.0 KARİYER-3, `docs/KARIYER_TASARIMI.md` 4. bölümdeki onaylı düzen; kullanıcı: "devam et", 15 Aralık 2026)
Bölge `border_level_1`'e (§82) iki kesim eklendi. Bütün kesimler aynı bölgededir: A kesiminde vurulanlar B ve C harekâtlarında da vurulmuş görünür.

**B kesimi, nehir hattı** (üsse 4.100–5.900 birim). Sis: §89.

| Kimlik | Tür | Konum |
|---|---|---|
| b_bridge_01 | Köprü | (5676, 6737) |
| b_bridge_02 | Köprü | (5100, 7700) |
| b_convoy_01 | Konvoy (hareketli, hız 9) | (5900, 7600) ↔ (6200, 6850) |
| b_depot_01 | Depo | (5650, 7250) |
| b_depot_02 | Depo | (6150, 6450) |
| b_radar_01 | Radar | (6500, 6700) |
| b_korkut_01 | KORKUT | (5880, 6820) |
| b_sungur_01 | SUNGUR | (5480, 6520) |
| b_korkut_02 | KORKUT (devriye, hız 8) | (5350, 7900) ↔ (5600, 7600) |
| b_sungur_02 | SUNGUR | (4850, 7550) |

Her köprüyü bir KORKUT ve bir SUNGUR birlikte örter.

**C kesimi, dağ geçidi** (üsse 7.600–8.500 birim; geçidin kuzeydoğusu). Sis: §89.

| Kimlik | Tür | Konum |
|---|---|---|
| c_radar_01 | Radar | (7700, 4900) |
| c_command_01 | Komuta merkezi | (8000, 5100) |
| c_depot_01 | Depo | (8300, 4800) |
| c_depot_02 | Depo | (7900, 4500) |
| c_depot_03 | Depo | (8350, 5350) |
| c_hisar_01 | HİSAR A+ | (7950, 4850) |
| c_korkut_01 | KORKUT | (7600, 5150) |
| c_sungur_01 | SUNGUR | (8250, 5100) |

HİSAR A+ (menzil 500, tavan 10.000 m) beş tesisin hepsini örter; yüksekten uçmak yetmez.

| Harekât | Tür | Hedefler | Derece | Açılma koşulu |
|---|---|---|---|---|
| Harekât 3: Nehir Keşfi (`border_river_watch`) | keşif | B'nin altı hedefi | orta | Harekât 2 |
| Harekât 4: Köprüleri Kes (`border_bridges`) | taarruz | iki köprü, konvoy, iki depo | orta | Harekât 3 |
| Harekât 5: Geçit Keşfi (`border_pass_watch`) | keşif | C'nin beş hedefi | orta | Harekât 4 |
| Harekât 6: Geçidi Aç (`border_pass_open`) | taarruz | C'nin beş hedefi | zor | Harekât 5 |

- KARİYER-3 sürümünde Harekât 6 geçici finaldi. Güncel final ve eski kayıtların geçişi §95'te açıklanıyor.
- Konumlar yerleşim denetiminden (`tests/test_map_layout.gd`) geçti: su, eğim, nehir, üst üste binme yok.
- Harekât 6 zor derecelidir ve diğer zor görevler gibi ödülü ×2'dir (`reward_multiplier`, §30).
- **Otomatik oyuncu ölçümü (15 Aralık 2026, 2 deneme):** otomatik oyuncu bölgedeki bütün sis alanlarını gezip gördüğü her hedefi vurur; bu yüzden sonuç tek harekâtı değil bütün bölgeyi (A+B+C) ölçer ve her deneme temiz bölgeyle başlar.

| Harekât | TB2 | ANKA | Akıncı |
|---|---|---|---|
| Nehir Keşfi | tamam, 1 uçak kaybı | tamam, kayıpsız (423 sn) | tamamlanamadı (5/6) |
| Geçit Keşfi | tamamlanamadı (4/5), 1–2 kayıp | tamam, kayıpsız (423 sn) | tamamlanamadı (4/5) |
| Köprüleri Kes (MAM-L) | tamam, 0–2 kayıp | tamam, 0–2 kayıp | tamam, kayıpsız |
| Geçidi Aç (MAM-L) | tamam, 1–2 kayıp | tamam, 2 kayıp | tamam, kayıpsız |

  Uzak menzilli yükle (Akıncı TOLUN, AKSUNGUR TEBER) iki taarruz da tamamlandı; yalnız bir AKSUNGUR denemesinde 1 kayıp. Okuma: keşif için ANKA belirgin biçimde doğru uçak; taarruzda hafif uçaklar kayıp veriyor, Akıncı vermiyor. Otomatik oyuncu savunmaya saldırmaz ve arazi arkasından yaklaşmaz; insan oyuncu için zorluk oyun testiyle görülmeli.

## 89. Büyük haritada kare hızı ve görüntü (2.0 PERF-1, kullanıcı gözlemi, 15 Aralık 2026: "FPS düşük gibi görünüyor. Harita çok büyük gelmiş olabilir mi? Sanki göz yoruyor")
Ölçüm gerçek çizimle yapıldı (`tests/bench_map.gd`, `tests/bench_route.gd`): Intel Iris Xe tümleşik ekran kartı, 1920×1080 pencere, dikey eşitleme kapalı, 5x hız, orta yükseklik, üsten A, B ve C kesimlerine uçuş.

| Durum | Kalite | Kare hızı (medyan) | Karedeki üçgen | Çizim çağrısı |
|---|---|---|---|---|
| Sınır Bölgesi, önce | yüksek | 37–41 | 2,2–3,8 milyon | 2.100–3.000 |
| Sınır Bölgesi, önce | orta | 49–61 | 1,2–3,4 milyon | 1.100–2.750 |
| Sınır Bölgesi, önce | düşük | 49–85 | 1,0–3,1 milyon | 860–2.470 |
| Kıyı Cephesi (karşılaştırma) | yüksek | 43 | 1,4 milyon | 1.670 |
| Sınır Bölgesi, sonra | yüksek | 43–46 | 1,2–1,7 milyon | 1.100–1.580 |
| Sınır Bölgesi, sonra | orta | 55–66 | 1,0–1,3 milyon | 660–1.080 |

- **Bulgu 1, ağaçlar:** bitki örtüsü Sınır Bölgesi'nde 3,3 milyon üçgen ve 1.211 parçaydı (Kıyı Cephesi'nde 0,95 milyon, 271 parça). Ağaçların görünme sınırı yoktu; kamera haritanın çaprazına bakınca bütün ormanlar çiziliyordu.
- **Değişiklik:** ağaçlar kameradan `tree_draw_distance` (2600 birim, `data/view3d.json › vegetation`) öteden çizilmez; çalılar eskisi gibi 1100 birimde kesilir. Yalnızca görünümdür, kuralları etkilemez.
- **Bulgu 2, kalite ayarı:** bu ekran kartında "Yüksek" kalite her haritada 40–45 kare verir (Kıyı Cephesi dahil); "Orta" 55–66 verir. Yani düşüklüğün büyük kısmı harita boyundan değil kalite düzeyindendir.
- **Bulgu 3, sis:** her kesim için tek büyük sis alanı (yarıçap 1100–1200) ekranın büyük kısmını düz gri bir örtüyle kaplıyordu. **Değişiklik:** sis, hedef kümelerinin çevresinde on küçük alana bölündü:

| Kesim | Sis alanları (merkez, yarıçap) |
|---|---|
| A | (3350, 8250) 330 · (4100, 8400) 380 · (3600, 8600) 250 · (2850, 8800) 300 · (4350, 8850) 250 |
| B | (5680, 6700) 400 · (6330, 6580) 350 · (6050, 7225) 520 · (5200, 7720) 480 |
| C | (7980, 4950) 600 |

- **Açık kalan:** hedef kesimlerinin arası düz ve ayrıntısız bir ova; Kıyı Cephesi'ndeki kıyı, dağ ve nehir çeşitliliği yok. Harita boyu kare hızını artık az etkiliyor (orta kalitede Kıyı Cephesi ile fark birkaç kare), ama boş ova uzun uçuşlarda tekdüze görünüyor. Seçenekler kullanıcıyla konuşulacak: araziyi zenginleştirmek ya da haritayı küçültmek.
- **Ölçülmeyen:** tam ekran, daha yüksek çözünürlük, gece ve yağmur; editör açıkken oyun (editör de ekran kartını kullanır).

## 90. Arazi dalgası ve tesis tesviyesi (2.0 ARAZİ-1, kullanıcı isteği, 15 Aralık 2026: "Araziyi zenginleştirelim")
- **Arazi dalgası:** `data/view3d.json › maps › <harita> › relief` ovanın iniş çıkışını büyütür (yazılmazsa 1). Sınır Bölgesi'nde 1,6. Haritaya ayrıca yeni sırtlar, ormanlar ve iki nehir eklendi (`data/maps.json`).
- **Tesviye** (`level_sites: true` olan haritada; şimdi yalnız Sınır Bölgesi): hedeflerin, savunmaların ve bataryaların altındaki arazi, sahanın ortasındaki doğal yüksekliğe getirilir. Dalga 1,6 iken tesislerin beton kaidesi 16–17 birim açıkta kalıyordu; tesviyeyle düz oturur. Değerler `view3d.json › site_leveling`: geçiş payı `blend` 70 birim, beton saha payı `pad_margin` 1,1.
- Eski haritaların (ada, Girit, Kıyı Cephesi) arazisi değişmedi.

## 91. Yol ağı ve trafik (2.0 ARAZİ-1)
Yalnızca görünümdür: yol, taşıt ve yürüyen asker vurulamaz, oyun kuralını etkilemez, kaydedilmez. `maps › <harita> › roads: true` olan haritada çizilir (şimdi yalnız Sınır Bölgesi).

- **Yollar hazır çizim değildir, görevin yerleşiminden hesaplanır:** hedef eklenir ya da taşınırsa yol kendiliğinden ona göre değişir. Aynı görev her zaman aynı yolları üretir. Tesisler asfaltla (7 m), bataryalar ve dağ depoları toprak yolla (4 m) bağlanır.
- Yol denizden, nehir yatağından, dik yamaçtan, üsten, yapılardan ve bataryalardan kaçınır; nehri yalnız köprü hedeflerinden geçer. Nehrin iki yakası böylece köprülerle bağlıdır.
- Hava savunma birlikleri, gemiler ve deniz üssü yola bağlanmaz. Konvoyun gidip geldiği hat da yoldur.
- **Trafik:** kamyon, tanker ve zırhlı araç sağdan gider, kavşakta yol seçer, çıkmazda döner, konvoya yol verir. Askerler yolun kenarında 2–4 kişilik gruplarla yürür. Yakına (170 birim) patlama düşünce taşıtlar hızlanır, askerler yoldan çıkıp yere yatar.
- **Yıkık köprüden taşıt geçmez**, geri döner. Keşfedilmemiş (sisli) yerdeki taşıt, asker ve batarya görünmez.

| Ayar (`view3d.json`) | Değer |
|---|---|
| `traffic.vehicles_per_km` / `max_vehicles` | 11 / 90 (Sınır Bölgesi'nde 73 taşıt) |
| `traffic.walker_groups_per_km` / `max_walker_groups` | 5 / 36 (33 grup) |
| `traffic.draw_distance` / `walker_distance` | 1500 / 420 birim |
| Hız: kamyon, tanker, zırhlı | 20–27, 18–23, 24–34 birim/sn |
| `roads.max_grade` | %16 (köprü ve saha girişinde daha dik olabilir, en çok %30) |

- **Kare hızı** (`tests/bench_map.gd`, Intel Iris Xe, 1920×1080, orta kalite, Sınır Gözetleme): önce 58 / 55, sonra 68 / 64 (alçak / yüksek). Tek ölçümdür; artış ölçüm oynaması olabilir, düşüş görülmedi.

## 92. Dağ deposu (2.0 ARAZİ-2, kullanıcı isteği: "Dağ içine gizlenmiş mühimmat depoları olsun ve vurulması zorlaştırılsın")
Yeni hedef türü `mountain_depot` (`data/ground_targets.json`): yamaca oyulmuş mühimmat deposu; dışarıda yalnız beton ön duvar, çelik kapı ve avlu görünür. Can 180. Yerleşimde `facing_deg` kapının baktığı yönü verir (pusula açısı).

| Kural (`protection`) | Değer | Etkisi |
|---|---|---|
| `front_arc_deg` | 110° | Yalnız kapının önündeki bu yaydan vurulur. Başka yönden atış yapılmaz; GPS güdümlü mühimmat da kayayı geçemez. |
| `armor` | 25 | Her isabetin hasarından düşer, en az 1 kalır. |
| `hit_penalty` | 10 | İsabet şansından düşer (yüzde puanı). |

- **Gizli:** bulunduğu yerin sisi açılsa da depo görünmez; uçağın kapıyı önden, kamera menzilinde ve arada arazi olmadan görmesi gerekir.
- **Atak dairesi (§57):** uçak depoya yan ya da arkadan saldırırsa dairede döner, kapının önüne gelince kendiliğinden atar.

Yıkmak için gereken isabet: MAM-C ve Cirit 36, MAM-L 6, MAM-T 3, TEBER 2, SOM-J 2.

| Depo | Konum | Kapı yönü |
|---|---|---|
| `a_mountain_01` | (3292, 7262), A kesimi sırtının kuzey yüzü | 337,5° |
| `c_mountain_01` | (8032, 5816), C kesimi sırtının kuzeydoğu yüzü | 22,5° |

İki kapı da üsse arkasını döner: oyuncu sırtın arkasına dolanmalıdır. Depolar şimdilik hiçbir harekâtın zorunlu hedefi değildir (`objective_ids`'e girmedi). A kesimine üçüncü köprü de eklendi: `a_bridge_01` (4567, 8800). Yeni sis alanları: (3260, 7200) 300 · (8060, 5760) 320 · (2580, 8380) 220 · (3900, 8820) 220 · (6830, 6380) 220 · (8680, 5120) 220.

## 93. Tank ve topçu bataryaları (2.0 ARAZİ-2, kullanıcı isteği: "şimdilik görsel olarak çiz, iyileştirmeyi sonra yaparız")
- Her kesimde bir tank, bir topçu bataryası (`data/missions.json › worlds › scenery`; türler `tank_battery`, `artillery_battery`). Batarya: toprak siperde dört tank ya da namlusu 38° kalkık dört kundağı motorlu obüs, arkada kamyon, tanker, zırhlı araç, mühimmat sandıkları. Dizilişleri `view3d.json › scenery` içindedir.
- **Şimdilik yalnız görüntüdür:** vurulamaz, ateş etmez, hedef sayılmaz. Sisi açılmadan görünmez; termal görüntüde araçlar sıcaktır.

| Batarya | Tür | Konum |
|---|---|---|
| `a_tanks_01` / `a_guns_01` | tank / topçu | (2580, 8380) / (3900, 8820) |
| `b_tanks_01` / `b_guns_01` | tank / topçu | (6290, 7110) / (6830, 6380) |
| `c_tanks_01` / `c_guns_01` | tank / topçu | (7700, 5400) / (8680, 5120) |

## 94. Hedefleri baştan tamam harekât ve sonradan eklenen sis (2.0 KARİYER-3a, kullanıcı hatası, 15 Aralık 2026: "Loading Mission ekranından sonra görev tamamlandı ekranı geliyor")
- **Açılır açılmaz bitmez:** kalıcı bölgede (§82) hedeflerin hepsi önceki harekâtlardan tamam olabilir (bitmiş harekâtı yeniden açmak gibi). Bu durumda görev ancak uçak bir kez uçup üsse inince tamamlanır; üsteyken ekranda "Hedefler tamam — görevi bitirmek için kalkış yapıp üsse in" yazar. Düşen uçağın yedeğindeki kuralın (§51) aynısıdır.
- **Sonradan eklenen sis alanı:** bölge kaydı hangi sis alanlarıyla alındığını yazar (`fog.zones`). Kayıttan sonra bölgeye eklenen ya da yeri/yarıçapı değişen sis alanı kapalı başlar; eskiden kayıttaki açık sis üstüne yazılıyor ve yeni kesimler baştan keşfedilmiş görünüyordu.
- **Alanlarını yazmayan eski kayıt:** ilk açılışta bir kez düzeltilir. İçinde hasarlı, vurulmuş ya da tamamlanmış bir harekâtın hedefi olan alan açık kalır; diğer alanlar kapanır ve içlerindeki nesneler yeniden aranır. Can ve vurulma bilgisi değişmez.
- Kredi ödülü yalnızca ilk başarıda verilir. Tekrar uçuşu en iyi puanı güncelleyebilir.

## 95. D kesimi ve Seviye 1 kapanışı (2.0 KARİYER-4)

Geçidi Aç tamamlanınca Plato Keşfi (`border_plateau_watch`) açılır. Bu harekâtta oyuncu yedi noktayı keşfedip üsse döner. Ardından aynı yedi noktayı kullanan Komutanlığı Sustur (`border_final`) açılır. İki harekât da Sınır Bölgesi'nin kalıcı durumunu paylaşır. D kesiminin yedi sis alanı önceki alanların sonuna eklenir.

| Harekât | İlk başarı ödül çarpanı | Sonuç |
|---|---|---|
| 7. Plato Keşfi | 2 | Final açılır |
| 8. Komutanlığı Sustur | 3 | Seviye 2 açılır ve seviye hediyesi bir kez verilir |

Çarpanlar görev puanına uygulanır ve oyuncu testi için başlangıç değerleridir. Depo sınırları değişmedi.

**Kayıt uyumluluğu.** Eski kayıtta Geçidi Aç başarısı varsa oyuncu kazandığı Seviye 2'yi korur. Bu hak `legacy_level_two` alanına yazılır. Yeni kariyerlerde alan baştan kapalıdır. Eski oyuncu D kesimini yine sırayla oynar ve ilk başarı kredilerini kazanır. Finalde ikinci kez seviye hediyesi almaz.

## 96. Görev Merkezi (2.0 KARİYER-5)

Eğitimler tek grupta, harekâtlar ise bölge kimliğine göre ayrı gruplarda gösterilir. Başlıklarda tamamlanan görev sayısı ve toplam görev sayısı yer alır. Başarı kaydı bulunan görev sıfır puanla da tamamlanmış sayılır. Tekrarlar sayacı artırmaz. Önceden seçilmiş görev korunur. Eğitimle başlayan listede seçim yoksa ilk açık ve tamamlanmamış görev seçilir.

## 97. Etkin görevler ve eski kayıtlar (2.0 KARİYER-6)

| Harita | İçerik | Başlangıç |
|---|---|---|
| `island_01` | 6 eğitim | İlk Uçuş |
| `border_01` | 8 harekât | Eğitim mezuniyeti |

Eski 14 bağımsız görev ve yalnızca bu görevlerin kullandığı Takımada, Girit ve Kıyı Cephesi haritaları katalogdan kaldırıldı. Yeni oyunun başlangıç görevi `training_flight`. Hazırlık ekranına artık bulunmayan bir görev kimliği gelirse sıradaki açık ve tamamlanmamış görev seçilir. Hepsi bittiyse ilk açık görev seçilir.

Kariyer kaydındaki geçmiş ve en iyi puanlar korunur. Katalogda bulunmayan görevler geçmişte kimlikleriyle görünebilir. Askıdaki görev kayıtları için §61’deki veri uyumluluğu kontrolü geçerlidir. Katalog değiştiğinde önceki sürümden kalan askı kaydı geçersiz sayılabilir.

## 98. Kıyı ve Liman (2.0 KIYI-1)

Güncel katalogda 6 eğitim, 8 Sınır Bölgesi harekâtı ve 2 Kıyı ve Liman harekâtı bulunur. Yeni harita `harbor_02` 12.000 × 12.000 birimdir. `harbor_level_2` dünyasının sisi ve nesne durumları Sınır Bölgesi’nden ayrı kaydedilir. Kırmızı beyaz fener görsel bir işarettir ve görev sayacına girmez.

| Harekât | Erişim | Amaç ve tamamlanma | İlk başarı çarpanı |
|---|---|---|---:|
| Fener Burnu (`harbor_beacon`) | `border_final` başarısı veya korunmuş Seviye 2 hakkı | Dört keşif noktası ve üsse dönüş | 1,5 |
| Kıyı Hattı (`harbor_shore`) | Fener Burnu başarısı | Dört görev hedefi ve üsse dönüş | 2 |

İki harekât da orta derecelidir ve süre sınırı yoktur. Önceki kaydın Seviye 2 hakkı ikinci harekâtın koşulunu atlamaz. Harita değişiminde filo, bakiye ve envanter korunur. Kıyı Hattı geçici final sayılmaz ve Seviye 3’ü açmaz.

## 99. Dış Adalar (2.0 KIYI-2)

Katalogda altı eğitim ve on iki harekât bulunur. Dış Adalar, Fener Burnu ile aynı kalıcı dünyayı paylaşır. A kesiminin dört noktası ve B kesiminin beş noktası ayrı sayaçlara sahiptir.

| Harekât | Ön koşul | Derece | İlk başarı çarpanı |
|---|---|---|---:|
| Üç Ada (`harbor_islets`) | Kıyı Hattı | Orta | 1,5 |
| Açık Deniz (`harbor_channel`) | Üç Ada | Zor | 2 |

İki harekâtta da süre sınırı yoktur. Beş amacı tamamlayıp üsse dönmek gerekir. Açık Deniz henüz Seviye 3’ü açmaz.

Fırkateyn ve korvet İç Liman’daki ayrı rıhtımlardan çıkar, büyük adanın etrafını dolaşır ve üsse döner. [Harita verisindeki](../data/maps.json) `visual.naval_route` bir turu 900 saniye seyir ve 60 saniye liman molası olarak belirler. Gemiler arasında sekiz oyun dakikası vardır. Konum, yön ve radar dönüşü görev saatine bağlıdır.

Fırkateyn HİSAR O+, korvet HİSAR A+ oyun değerlerini kullanır. Radar hedefi algılayıp kilitlenince baş güvertedeki hücrelerden füze atılır. Gemiler limanda da savunma yapar. Can %50’nin altına düşünce radar ve füze sistemi devre dışı kalır. Gemiler keşfedilip vurulabilir. Ada görevlerinde zorunlu hedef sayısını artırmazlar. Hasar ve batık konumu bölge kaydında tutulur.

## 100. Kuzey Havaalanı (2.0 KIYI-3)

Açık Deniz tamamlandığında Sırtın Ardında (`harbor_ridge`) açılır. Oyuncu havaalanı çevresindeki beş noktayı keşfedip üsse döner. Kuzey Pisti (`harbor_airfield`) bu keşfi devralır ve havaalanını altıncı amaç olarak ekler. Her iki harekât zor sınıfındadır ve süresizdir.

İlk başarı çarpanları sırasıyla 2 ve 2,5’tir. Normal zorlukta 50 enerjiyle dönüşte 600 ve 700 puan, 1.200 ve 1.750 kredi getirir. Kuzey Pisti ile Seviye 2 devam eder.

Kuzeydeki altı nokta aynı bölge kaydını kullanır. Eski dokuz noktanın kimlikleri ve sis alanlarının sırası korunur. Haritanın `road_site_prefix` ayarı servis yollarını yalnızca `north_` kimlikli tesislere bağlar.

## 101. İç Liman ve Seviye 2 finali (2.0 KIYI-4)

Kuzey Pisti tamamlanınca Liman Işıkları açılır. Oyuncu altı noktayı keşfedip üsse döner. Körfezin Sonu bu keşfi devralır ve yedinci amacı ekler. İki harekât da zor sınıfındadır ve süre sınırı yoktur. İskeleler, vinçler ve konteynerler yalnızca çevre öğesidir.

Normal zorlukta 50 enerjiyle dönüşte ilk başarı ödülleri 1.400 ve 2.400 kredidir. Yarım bırakılan final seviye atlatmaz. İlk başarıda Seviye 3 uçakları Lojistik’te açılır ve filoya bir Kızılelma eklenir. Tekrar oynandığında ilk başarı kredisi ve hediye yinelenmez. Körfezin Sonu tamamlandığında Turna Havzası açılır.

## 102. Kıyı ek hedefleri

Son dört harekâtta hazırlık ekranı seçilen zorluğa ait ek hedefi ve kredi tutarını gösterir. [Eşik tablosu](seviye2-kontrol/README.md#ek-hedefler) görev kataloğundaki bonus_goals alanını izler. İniş enerjisi ikmalden önce ölçülür. Süre o görevin oyun saatinden alınır. Sınır değerler dahildir. Süre aşımı görevi bitirmez.

Ek kredi yalnız ilk başarıda, temel ödül hesaplandıktan sonra eklenir. Puan ve seviye koşulları değişmez. Başarısız deneme hakkı tüketmez. Sonuç ekranındaki kredi toplamı kazanılan ek krediyi içerir. İlk başarıdan sonraki tekrarlar ek kredi vermez.

## 103. Turna Havzası ve kariyer kapanışı

Körfezin Sonu’nun ardından sekiz [rota görevi](SEVIYE_3_STRATEJIK_DERINLIK.md) sırayla açılır. Haritada bir noktanın görünmesi o noktayı ziyaret edilmiş saymaz. Uçak işaretin 185 birim çevresine girdiğinde geçerli ziyaret kaydedilir. Sıra dışı geçiş önceki ilerlemeyi silmez. Seçmeli görevler istenen sayıda durur.

Yayla Hattı’nda üç sahaya ikişer paket teslim edilir. Bir kalkışta üç paket taşınır. Askıda yük korunur. Üsse dönüşte veya yeni uçuşta yük yenilenir, teslim edilen paketler korunur. Tüm görevler üsse dönünce tamamlanır. Tekrarda rota sıfırlanır ve ilk başarı kredisi yinelenmez.

Dört Ufuk’ta üsse dörder İHA’dan oluşan iki dalga gelir. İlk dalga 29. oyun saniyesinde bataryanın dört füzesini tüketir. Oyuncu bataryayı hemen doldurabilir. Erken ikmal yapılmazsa üs ekibi 90. saniyede bataryayı otomatik doldurur. İkinci alarm 98. saniyede çalar. Diğer seviye finallerinde ikmal kararı oyuncuda kalır.

Dört Ufuk tamamlanınca sonuç ekranı 8/8 ilerlemeyi ve kariyerin tamamlandığını gösterir. Filo erişimi Seviye 3’te kalır.

## 104. Girit serbest uçuşu ve içerik paketleri (kullanıcı kararı, 18 Aralık 2026: "Girit haritası default olarak oyunun içinde olacak")
- Girit haritası (`content/girit_v2`) ve serbest uçuş görevi (`content/girit_recon_v2`) oyunun varsayılan içeriğidir; her Windows dağıtımına kurulur ([içerik paketleri](icerik-paketleri.md)). Arazi gerçek yükseklik verisidir; bir oyun birimi 10 metredir. Gerçek coğrafya yalnız gerçekçi görünüm içindir.
- **Ana menü › Girit · Serbest Uçuş:** eğitim gerektirmez, Bayraktar TB2 ile uçulur. Harita paketi yoksa kısayol görünmez.
- **Görev Merkezi › Girit · Serbest uçuş:** iki paket kurulu ve altı eğitim tamamlanmış olmalıdır. Uçak hangardan seçilir, hava koşulu ayarlanır, uçuş İHA ana üssünde pistte başlar (§109).
- Serbest uçuşta hedef, keşif noktası ve puan yoktur. Uçuş kariyer gününü, puanı ve krediyi değiştirmez. Esc menüsünden kaydedilip sürdürülebilir.
- Paketler betik ya da eklenti yüklemez. Kimlik, sürüm ve dosya özetleri açılışta denetlenir; aynı kimliğin geçerli en yüksek sürümü kullanılır. Paket yoksa eğitim ve kariyer etkilenmez.

## 105. Sivil yapı yok (kullanıcı kararı, 18 Aralık 2026: "Sivil yapıları kaldıralım")
- Bu bir savaş oyunudur: haritalarda sivil bina, köy, kasaba ya da meydan kurulmaz (`AGENTS.md`). Yeni yapılar askerî tema ve görev ihtiyacına göre planlanır.
- Kaldırılanlar: Turna Havzası'ndaki çiftlik, yel değirmenleri, gözlemevi, saat kulesi ve Çanlıtepe meydanı; Sınır Bölgesi yollarının kenarındaki köyler. Rota durakları ve görev kuralları değişmedi.
- `tests/test_roads.gd` ve `tests/test_basin_scene.gd` sivil yerleşim üretilmediğini denetler.

## 106. Girit bitki kuşakları (GİRİT-3 adım 1, kullanıcı kararı, 18 Aralık 2026: "Yaz mevsimi olsun", çam "zenginleştirebilirsin")
Bitki dağılımı yalnız görünümdür; oyun kuralını etkilemez. Kurallar `data/terrain_defaults.json › vegetation` içindedir; bir harita paketi kendi `vegetation.json` dosyasıyla bunların üzerine yazabilir. Açılışta denetlenir (`content_packages.gd › vegetation_valid`); geçersiz kural haritayı reddeder. Yükseklikler metredir (1 oyun birimi = 10 m).

| Kuşak | Ağaç ağırlıkları | Çalı ağırlıkları |
|---|---|---|
| 0–300 m | çam 3, keçiboynuzu 1,5, meşe 1,5, selvi 1 | frigana 4, maki 3, funda 1 |
| 300–800 m | meşe 4, çam 3,5, selvi 2, keçiboynuzu 1 | frigana 3, maki 3, funda 1 |
| 800–1.800 m | selvi 5, meşe 2, akçaağaç 1,5, çam 1 | frigana 1, maki 2, funda 2 |
| 1.800–2.200 m | yok (ağaç sınırı) | dikenli yastık çalı 1 |
| 2.200 m üstü | yok | yok (çıplak kalker) |

- **Ağaç sınırları:** keçiboynuzu 600 m, çam 1.400 m, meşe 1.700 m, selvi ve Girit akçaağacı 1.800 m. Kümenin içindeki her bitki kendi noktasının kuşağına ve sınırına uymalıdır.
- **Zeytinlik:** 650 m altında, eğimi 0,18'den az yerde, %48 olasılıkla 7 × 10 dizi (§150; önce 6 × 8).
- **Nem:** gürültü + batı–doğu eğimi (`moisture.west` 0,18: batı nemli, doğu kurak) + kuzey–güney eğimi (`moisture.north` 0,06). Ağacın ağırlığı nemle çarpılır: `1 + yanıt × nem` (en az `response_floor` 0,1). Yanıtlar: çam −1,4 ve keçiboynuzu −0,8 (kurakta artar), selvi 0,9, akçaağaç 0,8, meşe 0,6.
- **Hurmalıklar (GİRİT-3 adım 3):** Girit hurması (Phoenix theophrasti) yalnız gerçek yerlerinde: Vai (35,254K 26,263D → oyun 12402, −18; 30 birim yarıçap, 320 deneme) ve Preveli (35,153K 24,474D → oyun −3888, 1176; 40 birim, 220 deneme). Yalnız 0,5–60 m yükseklikte ve eğimi 0,35'ten az noktalara dikilir.
- **Kumul bitkileri (kum zambağı):** her 3.000 birim²'de bir örnek; 6 m altında, eğimi 0,12'den az kumsalda 6 birim yarıçapta 7'li öbek.
- **Adım 3 sayımı** (aynı tohum, tüm ada): zeytin 53.389, meşe 59.607, selvi 49.399, çam 49.072, keçiboynuzu 18.885, akçaağaç 4.998, hurma 322; frigana 41.795, maki 41.333, funda 19.114, yastık çalı 1.588, kum zambağı 1.028.
- **Ölçüm** (aynı tohum, tüm ada, km² başına): 800–1.800 m'de selvi 16,2, meşe 6,8, çam 2,6; 300–800 m'de meşe 11,7, çam 8,0. 1.800 m üstünde ağaç yok. Ağaçlar içinde çam payı batıda %29, ortada %33, doğuda %35; selvi payı batıda %33, doğuda %28.
- Modeller prosedüreldir (`package_trees.gd`), yeni dosya kullanılmaz. Ağaçlar havadan görünsün diye gerçeğinden büyüktür (zeytinlik aralığı 63–72 m); hurmalar diğerlerinden küçük tutuldu ki koru içinde tek tek seçilsin. **Kayalar** (`rocks`): her 9.600 birim²'de bir örnek; 3 m üstünde, eğimi kıyıda (75 m altı) 0,08'den, içeride 0,56'dan fazla yerde yamaca enine 9 taş (±19 birim, yarıçap 1–4,5; içeride 1,8 kat). Çizim uzaklığı kıyıda 1.500, içeride 2.300 birim.

## 107. Girit yaz zemini (GİRİT-3 adım 2, kullanıcı kararı, 18 Aralık 2026: "Yaz mevsimi olsun")
Zemin rengi yalnız görünümdür. Kurallar `data/terrain_defaults.json › ground` içindedir ve yalnız paket haritalarının (Girit) arazisine uygulanır; eğitim, kıyı ve havza haritaları değişmez. Açılışta denetlenir (`content_packages.gd › ground_valid`); geçersiz kural haritayı reddeder. Doku dosyaları değişmez: yükleme sırasında rengi soldurulur (`saturation`, 1 = olduğu gibi), parlaklığı çarpılır (`brightness`) ve katman rengi `tint` [r, g, b] ile çarpılır.

| Katman | Doygunluk | Parlaklık | Ton | Görünüm |
|---|---|---|---|---|
| Çimen (`grass`) | 0,1 | 1,0 | 1,78 / 1,62 / 1,32 | kurumuş saman ve haki çayır |
| Kaya (`rock`) | 0,4 | 1,0 | 1,6 / 1,57 / 1,5 | açık gri kireçtaşı |

- Kum ve kar katmanları değişmez.
- **Yükseklik renk rampası** (`tools/map/terrain.py`, renkler `tools/maps/girit.json › surface`; `terrain.bin` içine pişirilir; Girit haritası sürüm 2, 18 Aralık 2026): önce 300–800 m arası belirgin yeşildi (300 m: 206/219/178, 800 m: 178/205/179). Şimdi her yükseklikte kuru, sıcak gri-bej: 0 m 222/214/190, 8 m 246/230/198, 100 m 244/224/190, 300 m 232/222/192, 800 m 216/215/194 (frigana için hafif gri-yeşil), 1.300 m 230/222/196, 1.800 m 246/236/214; zirveler değişmedi. Çimen tonu yeni rampaya göre 1,86/1,62/1,26'dan 1,78/1,62/1,32'ye soldu.
- Harita paketi `girit_v2`, görev paketi `girit_recon_v2` oldu (arazi verisi değişti, sürüm artırıldı). Eski Girit serbest uçuşu ara kayıtları açılmaz; içerik değişti uyarısı verir.

## 108. Girit bitki çizimi ve kare hızı (GİRİT-3 adım 4)
Yalnız görünümdür. Değerler `data/terrain_defaults.json › vegetation.draw` içindedir; açılışta denetlenir.

- **Üç model:** ağaçlar kameraya yakın bölgelerde ayrıntılı (zeytin, çam, meşe 1.120 üçgen), orta uzaklıkta ara modelle (gövde ve altı düzensiz taç parçası, altı koyu üstü açık; çamda basık şemsiye; en çok 158 üçgen; ilk sürümdeki dört parçalı ara model top gibi görünüyordu), uzakta tek taçla (20 üçgen) çizilir. Ayrıntılı model yalnız en yakın kenarı kameraya 120 birimden (`detail_reach`) yakın bölgelerde kullanılır; içinde bulunulan bölge hep ayrıntılıdır.
- **Geçiş uzaklığı:** uzak modele geçiş, görüntü kalitesinin ağaç uzaklığının (`tree_lod`, §43) 0,4 katıdır (`lod_scale`): Ultra'da 500, Orta'da 360 birim. Girit'te ağaç sayısı eski haritalardan çok fazla olduğu için eski uzaklıklar kullanılamaz.
- **Gölge:** uzak modele geçen bölgeler gölge haritasına çizilmez (bütün haritalarda); bu uzaklıktaki taçların gölgesi ekranda bir pikselden küçüktür.
- **Çizim uzaklıkları:** ağaçlar 2.350, çalılar 600 (önce 820), kum zambağı 350 birim (önce 600).
- **Kalite ayarı:** Girit inceleme ve serbest uçuş sahnesi de kayıtlı görüntü kalitesinin bitki sıklığını ve ağaç uzaklığını uygular (önce hep tam sıklıktaydı).
- **Ölçüm** (1280 × 720, dikey eşitleme kapalı, aynı bilgisayar; aynı anda açık başka bir Godot penceresi ölçümü ±%20 oynatıyor):

| Bakış | Önce (tam sıklık) | Ultra | Orta |
|---|---|---|---|
| Genel görünüm | 102 | 90 | 91 |
| Lefka Ori, İda, Samarya | 47–50 | 64–72 | 66–72 |
| Zeytinlik (alçak, yakın) | 19 | 42 | 52 |
| Vai hurmalığı | 35 | 71 | 88 |

Genel görünümde bitki çizilmez; 102 ile 90 arasındaki fark ölçüm oynamasıdır (aynı ayarla iki ölçüm 71 ve 90 verdi).

## 109. Girit İHA ana üssü (kullanıcı kararı, 18 Aralık 2026: "UAV'lar için ana üs, Girit doğusunda bir ada olsun ve önceki haritalarımızda kullandığımız gibi olsun. 10 sn'lik bir uçuştan sonra Girit adasının doğu ucuna ulaşabileyim")
- **Kurgusal ada:** Girit'in doğusunda gerçekte bu büyüklükte ada yoktur (en yakını Elasa, 1,9 km²; Kasos harita dışında). Üs için kurgusal bir ada eklenir; diğer bütün arazi ölçülmüş veridir. Ada yükseklik verisine pişirme sırasında eklenir (`tools/map/terrain.py`); ölçülmüş karaya dokunmaz.
- **Değerler** `content/girit_v2/map.json › base` içindedir: üs noktası (28630, 6494) (harita merkezine göre 13.270 birim doğu, 350 birim güney; Girit kıyısından ~760 birim, yani ~7,6 km doğuda), pist yönü 270° (batı, Girit'e doğru). Ada: yarıçaplar 660 × 520 birim, merkez üsün 270 birim gerisinde (doğuda), üs ve pist 40 m'de, tepeler pistten uzaklaştıkça yükselir ve doğuda en yüksektir (`hill_m` 380), ayrıntı katmanları 20/8/3 örneklik ızgarada 90/45/18 m, kıyı dalgası 0,14.
- **Üs:** eski haritalardaki üs modelinin (pist, hangar, kule, rüzgâr tulumu) aynısıdır. Pist uzunluğu ve düzlük ölçüleri eski haritalarla aynıdır (`terrain_defaults.json › runway_length`, `view3d.json › runway_flat`, `base_flat_core`, `base_flat_radius`). Üs alanında ve pist şeridinde bitki ve kaya yoktur.
- **Kalkış:** görev paketinde `"start": "base"` ile uçak üste, yerde başlar; kalkış eski haritalardaki gibidir. Haritada üs yoksa bu görev yüklenmez. `"start"` verilmezse görev havada başlar.
- **Uzaklık:** pistin batı ucundan Girit'in doğu kıyısına ~10 gerçek saniye: başlangıç hızında (2x) kalkış komutundan Girit kıyısına 9,9 s (`tests/test_girit_base.gd`, kabul aralığı 8–12 s).
- **İnceleme sahnesi** (Ana menü › Girit): üs gösterilir, 9. bakış "İHA üssü". Bu sahnedeki serbest uçuş da pistte başlar: uçak kalkış uzaklığı (`aircraft.json › flight.takeoff_distance`, 120 birim) boyunca düz koşar, dümen kapalıdır, yerden yüksekliği bu sürede 0'dan seyir payına (120 m) çıkar. Bakış düğmeleriyle uçak yine istenen yere havada taşınır.
- **Kayıt:** havadayken kaydedilen uçuş, havada ve aynı yerde sürer; üs yerindedir. Arazi değiştiği için bu değişiklikten önce kaydedilmiş yarım Girit uçuşları açılmaz, `.content` uzantısıyla saklanır (§104 paket denetimi; yanlış araziyle açılmaması için bilerek böyledir).
- **Önizleme:** Görev Merkezi'ndeki harita resmi (`preview.png`) adayla birlikte yeniden üretildi (arayüzsüz genel görünüm).

## 110. Girit deniz üsleri (kullanıcı kararı, 18 Aralık 2026: "Adadaki askeri yapıyı oluşturmak için deniz üslerinden başlayalım"; ölçek: "Gerçek ölçek", rol: "Şimdilik yalnız görüntü")
- **Yerler:** Suda Körfezi'nin kuzey kıyısında Yunan deniz üssü (Souda) ve doğusunda Marathi NATO iskele tesisi; adanın kuzeydoğu ucunda, Sideros Burnu'nun orta yarımadasındaki Kyriamadi ileri deniz üssü. Konumlar kamuya açık koordinatlardan (Wikipedia: Crete Naval Base 35,4963 K 24,1476 D; Palaiosouda/Marathi 35,499 K 24,179 D; Kyriamadi 35,295 K 26,293 D) arazi projeksiyonuyla oyun birimine çevrildi. İskele, bina ve gemilerin dizilişi gerçek planın kopyası değildir; ölçülmüş kıyı şekline oturtulmuş temsili bir yerleşimdir.
- **Ölçek:** gerçek boyut, bir oyun birimi 10 m (arazi gibi). Fırkateyn 117–130 m, muhrip 155 m, korvet 62 m, devriye botu 50–56 m; iskeleler 150–300 m. Uçak ve İHA ana üssü eski haritaların görsel ölçeğinde kaldığı için deniz üsleri onlara göre küçük görünür.
- **Suda:** kıyıdan güneye uzanan üç iskele (biri ölçülmüş mendirek üstünde, 90 m eninde), 2 fırkateyn, 1 korvet, 1 ikmal (akaryakıt) gemisi (146 m; §115 ile 7 gemiden 4'e indirildi), iki depo, yönetim binası, kule ve iki rıhtım vinci.
- **Marathi:** derin su rıhtımı (250 m + 200 m, L biçimli), yanında bir muhrip ve bir fırkateyn; kuzeydeki düzlükte iki lojistik deposu, yönetim binası ve üç yakıt tankı.
- **Kyriamadi:** kıstağın batısındaki Kyriamadi koyunda 150 m iskele ve 140 m dalgakıran, iki devriye botu, iki helikopter pisti, depo, yönetim binası, iki yakıt tankı.
- **Rol:** yalnız görüntü. Yapılar ve gemiler vurulamaz, ateş etmez, görev hedefi değildir. Bayrak ve ulusal işaret yoktur.
- **Veri:** `content/girit_v2/map.json › naval_bases` (yer kimliği, `piers`, `ships`, `buildings`; konum oyun birimi tam sayı, boyutlar metre, yön derece: 0 kuzey, 90 doğu). Gemi sınıfları: frigate, destroyer, corvette, patrol, supply (ikmal gemisi); iskele türleri: pier, breakwater; bina türleri: warehouse, office, hangar, tank, helipad, tower, crane. Açılışta denetlenir; bozuk kayıt haritayı yükletmez.
- **Yerleşim kuralları:** bina en yüksek köşesinin zeminine oturur, temeli en alçak köşeye iner; vinç iskele üstünde durur; iskele üstü deniz seviyesinin 3,5 m üstündedir; gemi su hattı deniz seviyesindedir. Bina ve iskele kökleri çevresine bitki ve kaya dikilmez.
- **Gece:** görevin gün saati gece ise iskele kenarlarında 50 m arayla sarı rıhtım lambaları, bina köşelerinde duvar lambaları, helikopter pistlerinde kenar ışıkları, gemilerde direk ve kıç ışıkları, dalgakıran ucunda yeşil fener yanar (üsteki ışık halesiyle aynı çizim). Gündüz görünmez.
- **İnceleme sahnesi:** 10. bakış "Suda Körfezi" (0 tuşu), 11. bakış "Kyriamadi" (yalnız düğme).
- **Uçak gemisi:** Marathi rıhtımı uçak gemisi alabilir, ama orada kalıcı bir uçak gemisi yoktur; modellenmedi.

## 111. Büyük haritada yakıt menzili (kullanıcı hatası, 18 Aralık 2026: "Uçak fuel miktarları harita ile orantısı doğru değil")
- **Sorun:** uçak enerjileri 12.000 birimlik haritalara göre ayarlıdır. Girit 30.720 × 12.288 birimdir. Girit uçuşu üsten (yerden) başlayınca yakıt kuralı devreye girdi: TB2 üsten en çok ~22.000 birim, KIZILELMA ~17.800 birim uzağa gidip dönebiliyordu. Adanın batı ucu üsten 26.500 birimdir; batının üçte biri ulaşılmazdı. Bu, §62'deki "hiçbir uçak menzil yüzünden görev yapamaz durumda kalmaz" ilkesine aykırıydı.
- **Kural:** haritada isteğe bağlı `endurance_scale` (0,5–10; yoksa 1). Uçağın enerji tüketimi bu sayıya bölünür: dayanım ve menzil bu kat uzar. Uçak verisi (`aircraft.json`) değişmez; hangar ve lojistik ekranları uçağın kendi dayanımını gösterir, görevdeki gösterge haritanınkini.
- **Girit:** `endurance_scale` 2 (§117 ile artık haritaya yazılmaz, haritanın boyundan türetilir; sonuç aynıdır). Ölçüt: her uçak, yakıt uyarısına (%20) düşmeden üsten haritanın en uzak köşesine (29.357 birim) gidip dönebilmeli. En kısa menzilli uçak KIZILELMA için gereken en küçük değer 1,9'dur; 2 seçildi. TB2'nin dayanımı oyun saatiyle 20 dk'dan 40 dk'ya, başlangıç hızında (2x) gerçek 10 dk'dan 20 dk'ya çıkar.
- **Denetim:** `tests/test_content_packages.gd` (bütün uçaklar için köşeye gidiş-dönüş), `tests/test_girit_base.gd` (görevde dayanım iki kat).

## 112. Girit hava üssü: Suda (kullanıcı kararı, 18 Aralık 2026: deniz üsleri "gerçek ölçekte kalsın, 2x büyütmüyoruz"; "devam edelim")
- **Yer:** Akrotiri yarımadasındaki Suda Hava Üssü (115. Muharebe Filosu, ortak kullanılan Hanya havalimanı, kuzeyinde ABD NSA Souda Bay hava tesisi). Pist 11/29: eşikler 35,5368 K 24,1340 D ve 35,5257 K 24,1683 D'den arazi projeksiyonuyla çevrildi; oyunda 3.346 m (gerçek 3.348 m), yön 112°. Pist DEM'de zaten vardır (129 → 148 m düzgün eğim), arazi düzleştirilmez.
- **Yerleşim:** kamuya açık uydu görüntüsünden (Esri World Imagery, yalnız ölçü için; oyuna resim girmez) pist eksenine göre ölçüldü: pist 45 m ve uçlarda 370/274 m uzatma; kuzey paralel taksi yolu (23 m) pistin 190 m kuzeyinde, güney paralel taksi yolu (38 m, yedek pist genişliğinde) 210 m güneyinde; bağlantı yolları; NSA'nın yarım daire apronu ve hangar önü; sivil apron (bina yok, §105 ve AGENTS.md); doğu apronu ve silahlandırma alanı; güneyde iki halka taksi yolu çevresinde 28 sertleştirilmiş uçak sığınağı (kaynak 31 der; ağaç altındaki birkaçı seçilemedi), kapıları en yakın taksi yoluna bakar, önlerinde dönüş alanı; 115. Filo bakım hangarları, filo binaları, mühimmat depoları; NSA hangarı, kule, ofis ve depolar, iki yakıt tankı. Konum hassasiyeti 1 m (0,1 birim).
- **Ölçek:** gerçek boyut (§110 ile aynı). Sığınak 23 × 38 × 8 m (TAB-VEE). Uçaklar eski haritaların görsel ölçeğinde kaldığından üs onlara göre küçük görünür; görünürlük gece ışıkları ve yakınlaştırma kamerasıyla sağlanır (kullanıcı kararı: 2x büyütme yok).
- **Kaplama:** pist, taksi yolları ve apronlar tek dokuya çizilir (1,5 m/piksel) ve araziye izdüşen bir Decal ile gösterilir; eğimli zemine birebir oturur. Decal yalnız arazinin ek görünürlük katmanına (5) düşer; binalara, sığınaklara ve bitkilere boya taşmaz. Pist işaretleri ICAO Ek 14 ölçülerine göredir: 12 şeritli eşik, 30 m çizgi / 20 m boşluk orta çizgi, 300 m'de nişan noktası, 150/450/600 m'de temas bölgesi şeritleri, kenar çizgileri, uzatmada sarı oklar; taksi yollarında sarı orta çizgi. Beton düz ve mattır; hafif leke deseni vardır.
- **Bitki:** kaplama, pist ile paralel taksi yolları arasındaki şerit ve bina/sığınak ayak izleri (5 m pay) bitkisiz kalır (aynı çizimden çıkan maske).
- **Rol:** yalnız görüntü. Vurulamaz, ateş etmez, görev hedefi değildir; uçaklar buraya inmez ve buradan kalkmaz. Bayrak ve ulusal işaret yoktur.
- **Gece:** pist kenarında 60 m arayla beyaz, eşiklerde yeşil, taksi yolu kenarında 80 m arayla mavi ışıklar (kavşak içinde yok), apron köşelerinde ışık direkleri, bina köşelerinde ve sığınak kapılarının üstünde sarı lambalar. Gündüz görünmez.
- **Veri:** `content/girit_v2/map.json › air_bases` (en çok 4 yer; `runways` [`from`, `to` eşikler, `width_m`, `overrun_m`], `taxiways` [`width_m`, `points`], `aprons` ve `clear` [`points` çokgen], `shelter_size_m`, `shelters` [`at`, `heading_deg` kapı yönü], `buildings` [warehouse, office, hangar, tank, tower]). Açılışta denetlenir; bozuk kayıt haritayı yükletmez.
- **İnceleme sahnesi:** 12. bakış "Suda Hava Üssü" (yalnız düğme).
- **Denetim:** `tests/test_content_packages.gd` (veri ve bozuk kayıtlar), `tests/test_girit.gd` (5 sığınak; §115 öncesi 28, decal katmanı, kaplama ve maske, gece ışıkları), `tests/test_girit_base.gd` (görevde kurulur).

## 113. Girit hava üssü: Kastelli (kullanıcı kararı, 19 Aralık 2026: "devam et")
- **Yer:** Heraklion'un ~39 km güneydoğusundaki Kastelli Hava Üssü (Yunan Hava Kuvvetleri 133. Muharebe Grubu). Pist 02/20: eşikler 35,1818 K 25,3225 D ve 35,2022 K 25,3315 D (SkyVector) arazi projeksiyonuyla çevrildi; eşikler arası oyunda 2.401 m (kaynak 2.406 m), genişlik 50 m, yön 20°; uçlarda 300/312 m uzatma.
- **Yerleşim:** uydu görüntüsünden §112'deki yöntemle ölçüldü: pistin 200 m güneydoğusunda paralel taksi yolu, beş bağlantı yolu (biri çapraz), batı ucunda silahlandırma alanı, askeri alanda üç apron, halka taksi yolu (içindeki toprak setli dağıtım alanı çizilmedi), iki bakım hangarı (87 × 39 m, 57 × 35 m), filo binaları ve depo. Sığınak yoktur (görüntüde beton sığınak görünmüyor).
- **Sivil yapı yok:** pistin kuzeybatısında inşa edilen yeni sivil havalimanı (§105, AGENTS.md) çizilmedi.
- **Kurallar:** §112 ile aynı (gerçek ölçek, yalnız görüntü, decal kaplama, bitkisiz şerit, gece ışıkları). Veri: `map.json › air_bases › kastelli`.
- **İnceleme sahnesi:** 13. bakış "Kastelli Hava Üssü" (yalnız düğme). Hava üslerinin bakış noktası ilk pistin ortasıdır.

## 114. Girit hava üssü: Tympaki (kullanıcı kararı, 19 Aralık 2026: "devam et")
- **Yer:** Messara Ovası'nın batı ucunda, Libya Denizi kıyısındaki Tympaki Hava Üssü (Yunan Hava Kuvvetleri; kaynaklar 138. Muharebe Grubu ve Patriot bataryaları der, doğrulanamadı). Eşik koordinatı yayımlanmadığı için pist uydu görüntüsünden ölçüldü: referans noktası 35,0635 K 24,7659 D; kaplama 2,78 km, eşikler arası 2.700 m (kaynak 8.900 ft = 2.713 m), genişlik 49 m, yön 88,6° (kaynak 88°).
- **Yerleşim:** pistin 230 m kuzeyinde paralel taksi yolu, iki bağlantı ve iki uçta kıvrımlı dönüş yolları; batı ucunda geniş dönüş alanı, kuzeyde apron, doğu ucunda alan; kıyı boyunca kapalı 16/34 pisti (kaplama olarak, işaretsiz).
- **Bina yok:** askeri tesisler görüntüden kesin seçilemedi; pistin hemen kuzeyindeki Tympaki kasabası ve güneydeki seralar sivildir (§105, AGENTS.md), çizilmedi.
- **Kurallar:** §112 ile aynı. Veri: `map.json › air_bases › tympaki`. İnceleme sahnesi: 14. bakış "Tympaki Hava Üssü" (yalnız düğme).

## 115. Girit Harekâtı: üs parçaları ayrı hedef (kullanıcı kararı, 19 Aralık 2026: "Havaalanındaki pist, uçaklar, hangarlar, yakıt depoları ve kule ayrı ayrı hedef olmalı"; "tek bir operasyon ve çoklu UAV saldırısı yapılacak. Oyuncu oyunu tamamlayana kadar saldırabilecek")
- **Tek harekât:** `content/girit_strike_v1` paketi (`mode: strike`). Üç hava üssü ve üç deniz üssündeki parçalar ve devriye gemileri hedeftir (50 idi; §123 ile 38); hepsi devre dışı kalınca ve uçak üsse dönünce harekât biter. Süre sınırı yok. Serbest uçuş (`girit_recon`) hedefsiz kalır.
- **Kalıcılık:** harekâtın kendi bölge kaydı vardır (§82, `world_id` = paket kimliği): vurulan hedef, görev bırakılsa ya da uçak düşse de sonraki denemede vurulmuş kalır. Hasarlı sabit hedefler görevler arasında onarılır (§123).
- **Çoklu İHA:** görev içindeki hangar kuralı (§51) geçerlidir: uçak üste yeniden silahlanır, hangardaki diğer İHA'larla sortiye devam edilir.
- **Hedef türleri** (`data/ground_targets.json`, `shape: base_part`; karşılaştırma: havaalanı 150, karakol gemisi 120):

| Tür | Can | Görünüm boyu (birim) | İmha görüntüsü |
|---|---|---|---|
| `base_runway` pist kesme noktası | 200 | 6 | krater ve beton parçaları |
| `base_shelter` uçak sığınağı | 220 | 4 | çöker, kararır |
| `base_aircraft` park halindeki F-16 | 60 | 1,5 | yana yatar, kararır |
| `base_hangar` hangar | 150 | 7 | çöker |
| `base_fuel_tank` yakıt tankı | 80 | 3 | çöker, yakıt patlaması |
| `base_tower` kule | 90 | 2 | çöker |
| `base_ship` demirli gemi | 120 | 12 | yana yatıp batar |
| `base_pier` iskele | 180 | 15 | kararır |
| `base_crane` liman vinci | 70 | 3 | çöker |

- **Pist:** her pistte eksen üzerinde iki kesme noktası (`along` 0,3 ve 0,7); ikisi de vurulunca pist kapanmış sayılır.
- **Sayılar** (kullanıcı: "Suda hava üssünde 5 sığınak yeterli olur... çoklu sayıları uygun şekilde azaltalım, birebir olması gerekmez"): Suda Hava Üssü 5 sığınak (28 idi), 11 bina (26 idi), silahlandırma alanında 4 F-16; Kastelli'ye kule, 2 yakıt tankı ve apronunda 4 F-16 eklendi; Suda Deniz Üssü 4 gemi (7 idi). Hedef dağılımı: 6 pist noktası, 5 sığınak, 8 F-16, 5 hangar, 9 yakıt tankı, 2 kule, 8 gemi, 5 iskele, 2 vinç. Tympaki'de yalnız pist hedeftir (§114: bina yok).
- **F-16:** yalnız görüntü modeli (`base_buildings.gd › fighter`): boy 15 m, kanat 10 m; bayrak ve işaret taşımaz. Veri: `map.json › air_bases › aircraft` (`at`, `heading_deg`).
- **Savunma** (kullanıcı: "Şimdilik savunmasız"): üsler ateş etmez; devriye gemilerinin savunması vardır (§123).
- **Görünürlük:** üsler bilinen sabit tesislerdir; haritada sis alanı olmadığı için hedefler görev başında görünür.
- **Hasar:** alan hasarı yoktur (§4): her atış yalnız seçilen parçaya işler. Sığınak zırhı uygulanmadı (can yüksek tutuldu).
- **Ödül:** görev çarpanı 3 (`mission.json › reward_multiplier`), derece "zor".
- **Efekt ölçeği:** parçalar gerçek ölçekte (1 birim = 10 m) olduğundan patlama, alev ve duman `view3d.json › base_part_effects_scale` (0,12) ile küçültülmüş ayrı katmanda çizilir.
- **Paket biçimi:** `targets: [{id, target_id, part, along?}]`; `part` = `<üs>/<liste>/<sıra>` (hava: `runways`, `shelters`, `buildings`, `aircraft`; deniz: `piers`, `ships`, `buildings`). Konum haritadan türetilir; en çok 96 hedef. Hedef türü çekirdek katalogda yoksa görev yüklenmez.

## 116. Girit'te gerçek menzil (kullanıcı kararı, 19 Aralık 2026: "eksiklikleri gider"; bulgu: alçakta MAM-C menzili 130–216 birim = 1,3–2,2 km çıkıyordu)
- **Sorun:** mühimmat ve kamera menzilleri eski haritalar için sıkıştırılmıştır (§52: gerçek uzaklık = 15 km × (değer / 500)²). Girit gerçek ölçektedir (1 birim = 10 m); sıkıştırılmış değer birim olarak kullanılınca menziller gerçeğin çok altında kalıyordu.
- **Kural:** harita `unit_m` (bir birimin metre karşılığı; Girit 10; §117) verirse mühimmatın azami ve asgari menzili ile uçağın kamera menzili gerçek uzaklığın birim karşılığına çevrilir: `birim = reference_km × (değer / reference_units)² × 1000 / range_unit_m` (`view3d.json › range_scale`). Yükseklik çarpanları (§52) sonra uygulanır. Ayar yoksa (eski haritalar) hiçbir şey değişmez.
- **Örnek (Girit):** MAM-C 360 → 7,8 km = 778 birim; MAM-L 500 → 15 km = 1.500; MAM-T 700 → 29 km = 2.940; TOLUN 1.300 → 101 km = 10.140; SOM-J 1.830 → 201 km = 20.093; asgari menzil 130 → 1 km = 101; TB2 kamerası 700 → 2.940 birim.
- **Değişmeyenler:** katalogdaki sayılar, sensör tarama yarıçapı, hava savunması menzilleri (Girit'te savunma yok), mühimmat hızı (uçuş süresi uzaklıkla uzar). Hangar ve hazırlık ekranları katalog değerini gösterir; görev içi HUD haritadaki menzili gösterir.
- **Kod:** `scripts/systems/real_range.gd`; `CombatSystem.range_convert`, `Aircraft.range_convert`. Denetim: `tests/test_girit_strike.gd` (4 km'den MAM-C atışı).
- **Yangın kaydı (§115 eki):** üs parçalarının yangın yaşı görev kaydına yazılır; önceki sortilerde vurulmuş parçalar yeni sortide yeniden tutuşmaz.

## 117. Harita ölçeği: tek ayar (kullanıcı kararı, 19 Aralık 2026: "Girit gibi farklı büyüklüklerde haritalar üreteceğiz. Bu sorunu şimdiden global olarak çözebilir miyiz?" — "Uygula")
- **Tek ayar:** harita paketi `map.json › unit_m` verir (1–100): bir oyun biriminin metre karşılığı. Girit 10. §116'daki `range_unit_m` bu ada taşındı. Aşağıdakilerin hepsi bu sayıdan türer; ayar yoksa (çekirdek haritalar) hiçbir şey değişmez.
- **Menziller (§116):** mühimmat azami/asgari menzili, uçağın kamera menzili ve sensör tarama yarıçapı, hava savunması menzili ve etkinleşme menzili gerçek uzaklığın birim karşılığına çevrilir. Eğik menzil (§55) gerçek ölçekte sıkıştırmasız hesaplanır: yerdeki erişim = √(R² − h²).
- **Üs yapıları (§110, §112):** deniz ve hava üsleri 10 m/birim ölçeğinde kurulur; başka ölçekli haritada veri bu ölçeğe çevrilir ve görünümün kökü `10 / unit_m` ile ölçeklenir. Bina, gemi, pist, F-16, ışık aralığı, kaplama dokusu, bitki maskesi ve temizlik daireleri aynı gerçek boyda kalır. Hava/deniz üssü olan haritada `unit_m` yoksa 10 sayılır.
- **Hedef boyu (§115):** `ground_targets.json › visual › size_m` (metre) olan hedef türünde görünüm boyu `size_m / unit_m` olur; `size` eski haritalar içindir. Krater ve yazı payı da metreden türer.
- **Efektler (§115):** üs parçalarının efekt katmanı `view3d.json › base_part_effects_unit_m` (1,2 m) / `unit_m` ile ölçeklenir (Girit'te 0,12).
- **Dayanım (§111):** üssü olan paket haritası `endurance_scale` vermezse çarpan haritanın boyundan türer: en kısa menzilli uçak, yakıt uyarısına düşmeden üsten en uzak köşeye gidip dönebilmeli; sonuç `terrain_defaults.json › endurance › step` (0,5) katına yukarı yuvarlanır, en az 1, en çok `max` (10). Girit'te elle yazılan 2 kaldırıldı; türetilen değer yine 2'dir. Elle verilen değer korunur.
- **Hazırlık ekranı:** `unit_m` olan haritanın görevinde mühimmat menzili kilometre olarak gösterilir.
- **Ölçeğe bağlanmayanlar:** uçak hızı (birim/sn; ölçek küçüldükçe uçak gerçekte daha yavaş uçar, dayanım çarpanı bunu telafi eder), mühimmat hızı, uçuş yükseklik kademeleri, İHA ve ana üs modelinin görsel ölçeği, arazi dosyasının örnek aralığı (3 birim). Hangar ve lojistik ekranları harita bağlamı olmadığı için katalog değerini gösterir.
- **Denetim:** `tests/test_map_unit.gd` (aynı üs 10 ve 20 m/birimde: konum, boy, maske, menzil, eğik menzil, dayanım türetme).

## 118. Harita üretim referansı (kullanıcı kararı, 19 Aralık 2026: "Gelecekte üreteceğimiz haritalar için referans oluşturacak global yapıyı oluşturmaya çalışalım"; "Gelecek haritalar da gerçek yerler olacak")
- **Tek kaynak:** her haritanın bir ayar dosyası vardır (`tools/maps/<id>.json`): paket klasörü, `unit_m`, izdüşüm, kuzeybatı köşe, boy, zemin tonu, üs yerleşim dosyaları. Arazi (`tools/map/dem.py`, `terrain.py`) ve üs araçları (`tools/base/layout.py`, `imagery.py`) yalnız bunu okur. Adımlar ve alanlar `docs/HARITA_REHBERI.md` içindedir.
- **Arazi ızgarası:** örnek aralığı her haritada 3 birimdir; bir örnek `3 × unit_m` metre, yükseklik `metre / unit_m` birimdir. Boy her eksende 3072 birimin katıdır.
- **Girit aynı kaldı:** genel araçlar Girit için depodaki `girit-height.png`, `girit-relief.png` ve `terrain.bin` dosyalarını bayt bayt aynı üretir. `map.json › air_bases` yerleşim dosyalarından yeniden yazıldı; değerler aynı, tam sayılar ondalıksız yazılır (8399,0 → 8399).
- **Üs yerleşimi:** hava üsleri pist çerçevesinde metreyle tutulur (`tools/base/layouts/<id>/`); `layout.py apply` pakete yazar, `check` farkı yakalar. Uydu görüntüsü yalnız ölçüm içindir, depoya ve pakete girmez.
- **Koddan çıkan Girit'e özel kısımlar:** harita boyu denetimi (`girit` = 30720 × 12288) ve `girit_recon` kip denetimi kaldırıldı; inceleme sahnesi harita kimliği alır, boyu ve hazır bakışları paketten okur (`map.json › views`, adlar `locales › views`; Girit'in 14 bakışı pakete taşındı, konumlar ve açılar aynı). Ana menüdeki serbest uçuş kimlik sırasıyla ilk kurulu haritayı, eğitim sonrası öneri ilk paket görevini açar; metinlerde harita adı paketten gelir ("%s · Serbest Uçuş").
- **Deneme haritası:** Meis, 5 m/birim, 3072 × 3072 birim (15,4 km), tek pist (893 m, uydu görüntüsünden). `tests/fixtures/content/` altındadır, oyuna kurulmaz; `tests/test_trial_map.gd` farklı ölçekte yüklemeyi, inceleme sahnesini ve görev sahnesini sınar (zirve 620 m = 124 birim, MAM-L 15 km = 3000 birim, pist 178,6 birim).
- **Adlar:** inceleme sahnesi ve paket arazisi dosyaları haritadan bağımsız adlandırıldı (`map_explorer`, `explorer_flight`, `package_terrain`, `package_nature`, `package_trees`, `package_sea`, `package_foliage`); çeviri anahtarları `explore.*`, `menu2.explore`, `error.map_data`; ana menü öğesi `explore`.
- **Bitki örtüsü ve ölçek:** kuşak, ağaç sınırı, kumul ve kaya yükseklikleri `unit_m` ile metreye çevrilir (önce 10 sabitti; 5 m/birimlik haritada kuşaklar yarı yükseklikte başlıyordu). Bitki boyu ve aralığı birimle kalır: ağaçlar okunabilirlik için abartılıdır, gerçek boya çekilmez. İnceleme sahnesindeki rakım ve irtifa yazıları da `unit_m` kullanır.
- **Hurmalıklar pakette:** Vai ve Preveli hurmalıkları `terrain_defaults.json › vegetation › palm_groves` içinden `content/girit_v2/vegetation.json` dosyasına taşındı (konum ve sayılar aynı; varsayılan artık boş). Girit bitki sayıları değişmedi (`tests/test_girit.gd`).
- **Bakış hedefleri pakette:** "Zeytinlik" ve "Kıyı" bakışlarının aradığı nokta koddaki sabit Girit koordinatıydı; artık `vegetation.json › landmarks` (tür → harita ortasına göre nokta). Girit'te değerler aynı; verilmeyen haritada harita ortasına en yakın örnek seçilir.
- **Kapsam dışı:** deniz üssü ölçüm aracı; ağaç, İHA ve üs modeli boylarının ölçeğe bağlanması (§117).

## 119. Serbest uçuşta harita seçimi (kullanıcı kararı, 19 Aralık 2026: sıradaki iş sorusuna "Harita seçme ekranı")
- **Tek harita:** ana menü satırı "<harita adı> · Serbest Uçuş" yazar ve haritayı doğrudan açar (önceki davranış).
- **Birden çok harita:** satır "Serbest Uçuş" yazar ve seçim penceresi açar. Her kurulu paket haritası bir karttır: paket önizlemesi, ad ve gerçek boy (`world_size × unit_m`, km; Girit 307 × 123 km). Kartlar kimlik sırasıyladır; Esc veya Geri pencereyi kapatır.
- **Ayrım:** pencere yalnız seçimi bildirir (`chosen` sinyali); sahneyi ana menü açar (`SceneFlow.explore_map`). Bileşen `scripts/ui/screens/map_picker.gd`.
- **Denetim:** `tests/test_main_menu.gd` (tek haritada doğrudan açılış; Girit + Meis ile pencere, kart metinleri, Esc, seçilen haritanın açılması).
- **Kapsam dışı:** Görev Merkezi'nde harita süzgeci; eğitim sonrası öneri yine ilk paket görevidir.

## 120. Tor-M1, S-300 PMU1 ve Patriot PAC-3 (kullanıcı kararı, 19 Aralık 2026: "S-300, TOR-M1, Patriot ekleyelim. Harita üzerine henüz yerleştirmeyelim.")
Değerler `data/air_defense.json` (`tor_m1`, `s300`, `patriot`) içindedir; kaynak kullanıcının sağladığı teknik notlardır (`docs/TEKNIK_BILGILER.md` §9). Üçü de Girit'te gerçekte bulunan sistemlerdir (S-300 ve Tor-M1: 11. Güdümlü Füze Filosu; Patriot: 350. Güdümlü Füze Kanadı). Oyunda gerçek adlarıyla görünürler (§69). Kuralları öteki radarlı savunmalarla aynıdır (§55).
- **Yerleşim:** Patriot, Tor-M1 ve S-300 Girit Harekâtı'ndadır (§127). Çekirdek görevlerde ve bölgelerde yokturlar.
- **Tor-M1** (kısa menzil, paletli tek araç): gerçek angajman 1–12 km (Yunan kaynağı; başka kaynak 15 km), irtifa 6 km. Oyun menzili 500 × √(12 / 15) ≈ **447**, tavan **6.000 m**. Can 70, atış aralığı 8 sn, isabet %45, hasar 30, kilit 3,5 sn (§131): kısa menzilli yakın koruma (oyun değeri).
- **S-300 PMU1** (uzun menzil, 48N6E füzesi): gerçek menzil 150 km (uçağa karşı), tavan ~30 km. Oyun menzili 500 × √(150 / 15) ≈ **1581** (oyundaki en uzun), tavan **30.000 m**. Can 130, atış aralığı 16 sn, isabet %70, hasar 70, kilit 6 sn: en uzun menzil ve en ağır harp başlığı; isabet SİPER ve SAMP/T'den düşük (yarı aktif güdüm, notlardaki "manevra yapan hedefe karşı etkili menzil daha düşük" ve düşük güvenilirlik değerlendirmesi).
- **Patriot PAC-3** (uzun menzil): notlar uçağa karşı oyun değeri olarak ~100 km verir (Yunan Hava Kuvvetleri azami angajmanı 150–160 km, füze için kaynaklar 20–60 km arasında çelişir). Oyun menzili 500 × √(100 / 15) ≈ **1291**, tavan **24.000 m** (notlarda yok; yaygın yayımlanan değer, varsayım). Can 120, atış aralığı 12 sn, isabet %80 (doğrudan çarpma, tek füzeyle yüksek öldürme olasılığı; oyundaki en yüksek), hasar 60, kilit 5 sn.
- **Uygulanmayanlar:** asgari menzil (S-300 ölü bölgesi 3–5 km; §55 hiçbir sistemde uygulamaz), eşzamanlı hedef sınırı (Tor 2, S-300 6–12), fırlatıcı başına füze sayısı ve doygunluk, ayrı radar katmanları (64N6E arama, 76N6 alçak irtifa) ve "radar vurulursa fırlatıcılar kör kalır" kuralı. Bunlar notlarda önerilir; mevcut savunma kurallarında karşılığı yoktur ve ayrı iş paketidir.
- **Görünüm:** üçünün de Blender modeli henüz yoktur; kod çizimi gerçek ölçektedir (model birimi 2,5 / m). Tor-M1: paletli şasi, uçağa dönen kule, önde yuvarlak izleme radarı, tavanda sekiz fırlatma kapağı, arkada dönen arama radarı. S-300: dört akslı fırlatma aracında dikilmiş dört kanister ve yanında dönen panelli 30N6E1 radar aracı. Patriot: çekici ve yarı römorkta ~38° kalkık dört kutu kanister, yanında sabit panelli AN/MPQ-65 radar römorku. Renkler: Tor ve S-300 koyu yeşil, Patriot kum rengi.
- **Denetim:** `tests/test_air_defense.gd` (değerler ve menzil sıkıştırması, görevlerde bulunmadıkları), `tests/test_ground_kit.gd` (modeller ortak malzemeyi kullanır).

## 121. Hedeflerin görülmesi ve seçilmesi (2.0, kullanıcı isteği, 19 Aralık 2026: "Hedefler çok küçük görünüyor ve hedeflemesi zor")
Ölçüm (Girit, 1600 × 900, TB2): F-16 5 km'den ekranda 2 piksel, sığınak 5 piksel; bir üsteki dört F-16'nın işaretleri 5–6 piksel arayla duruyordu. **Hedef modelleri büyütülmez** (üsler gerçek ölçüde kalır); görünürlük işaret ve sensör penceresiyle sağlanır. Yalnızca görünüm ve seçimdir; keşif ve vuruş kuralları değişmez. Değerler `data/view3d.json › target_marks`.
- **İşaret türü:** uçak üçgen; pist ve köprü yatay çubuk; bina, sığınak, depo, tank kare; gemi ve iskele tekne; araç, hava savunması ve radar daire; eşleşmeyen eşkenar dörtgen.
- **Küme açma:** birbirine `spacing` (26 piksel) kadar yakın işaretler, hedeflerin soldan sağa sırasıyla yan yana dizilir (en çok `row_max` = 8, fazlası üst sıraya); her işaret ince bir çizgiyle hedefine bağlanır.
- **Seçim:** işaretin `pick_radius` (13 piksel) içine tıklamak o hedefi seçer; işaret dışında eski kural geçerlidir (nişan noktasına en yakın hedef, en az 24 piksel).
- **Fare üstünde:** işaret büyür ve dolar; hedefin adı yazısı gizliyse işaretin yanında yazılır.
- **Sensör penceresi (§66'yı genişletir):** atışı beklemeden açılır; sırayla saldırılan, farenin üstündeki ve sol tıkla bilgisi açılan hedefi gösterir (yine orta ve yüksek kademede). En dar görüş açısı 3°'den 1°'ye indi. Hedef ad yazıları bu pencerede hiç çizilmez (dar açıda görüntüyü kapatıyordu); ad pencerenin başlığındadır.

## 122. Bırakma zarfı ve gerçek irtifa (kullanıcı kararı, 19 Aralık 2026: "yüksekten bırakılan mühimmatta serbest düşüş veya uçma parametrelerini göz ardı ediyor olabiliriz" — "hepsini uygula")
Yalnız gerçek ölçekli haritada (`map.json › unit_m`, §117); eski haritalarda §52 ve §53 aynen geçerlidir. Değerler `data/munitions.json › flight` ve `data/view3d.json › release`, `real_altitude`.
- **Azami uzaklık** hedeften yüksekliğe bağlıdır; §52'deki %60 / %85 / %100 çarpanı uygulanmaz. `range` yine üreticinin yayımladığı azamidir.
  - **Süzülen** (`glide`): yatay erişim = `glide_ratio` × hedeften yükseklik, en çok azami. Hedefin hizasından veya altından atılamaz.
  - **Motorlu ve seyir** (`rocket`, `cruise`): eğik menzil = azami × (`rocket_low_factor` 0,75 → `full_height_m` 6.000 m'de 1); yatay erişim = √(R² − h²).
- **İrtifa uygun değil** (`too_low`): erişim asgari menzilin altındaysa hiçbir uzaklıktan atılamaz; saldırı komutunda uçak bekler, irtifa uygun olunca atar. Süzülende alçakta, kısa menzilli motorluda çok yüksekte olur (ör. 12 km'den 8 km menzilli L-UMTAS).
- **Uçuş süresi** = eğik mesafe / `speed_ms` / `time_compression` (8). Sıkıştırma oyundaki harekettekiyle aynıdır (TB2 göstergede ~185 km/sa, haritada ~1.450 km/sa ilerler); gerçek hız tek başına kullanılsa süzülen mühimmat uçaktan yavaş kalırdı.
- **İrtifa:** sahne yüksekliği göstergedeki metreyle aynıdır (`metre / unit_m`); TB2 Alçak 1.000 m, Orta 3.050 m, Yüksek 6.100 m (Girit'te 100, 305, 610 birim). Önce 600, 1.400, 3.600 m idi.

| Mühimmat | Tip | `speed_ms` | `glide_ratio` | 1.000 m'den | 6.100 m'den (deniz seviyesindeki hedef) |
|---|---|---|---|---|---|
| MAM-C | süzülen | 180 | 1,3 | 1,3 km | 7,8 km (7,8) |
| MAM-L | süzülen | 180 | 2,0 | 2 km | 12,2 km (15) |
| MAM-T | süzülen | 220 | 3,5 | 3,5 km | 21 km (29) |
| Teber-82 | süzülen | 250 | 2,3 | 2,3 km | 14 km (28) |
| TOLUN | süzülen | 250 | 7,0 | 7 km | 43 km (101) |
| Paveway IV | süzülen | 250 | 2,5 | 2,5 km | 15 km (28) |
| GBU-39 | süzülen | 250 | 8,0 | 8 km | 49 km (74) |
| FT-9 | süzülen | 220 | 2,0 | 2 km | 5 km (5) |
| FT-7 | süzülen | 250 | 7,0 | 7 km | 43 km (89) |
| Cirit, Hellfire, Brimstone | motorlu | 400 | — | | |
| L-UMTAS | motorlu | 230 | — | | |
| BA-7 | motorlu | 330 | — | | |
| SOM-J | seyir | 270 | — | | |

Süzülme oranları ve hızlar **oyun varsayımıdır**: üreticiler azami menzili verir, bırakma koşulu tablosu yayımlamaz (kaynaklar `docs/TEKNIK_BILGILER.md`).
- **Görev hazırlığı:** gerçek ölçekli haritada mühimmat kartı seçili uçağın Alçak–Yüksek erişimini yazar (ör. MAM-L 2–12 km); ipucu iki irtifayı açıklar.
- **Kod:** `scripts/systems/release_envelope.gd`; `CombatSystem.release_rules`, `height_above`. Denetim: `tests/test_release.gd`.

## 123. Girit: toplu hedefler, devriye filosu, uçak gemisi ve lojistik gemileri (kullanıcı kararı, 19 Aralık 2026: "Pistteki F-16'ları ve tek hedef yapalım... Hedef sayısı çok fazla görünüyor")
- **Toplu hedef:** bir üsteki park halindeki F-16'lar tek hedeftir (Suda, Kastelli); bir üsteki yakıt tankları tek hedeftir (Suda Hava Üssü, Kastelli, Marathi, Kyriamadi; hiçbir üste 4 tanktan fazlası yoktur, "4'ü tek hedef" üs başına uygulandı). Hasar aldıkça parçalar canla orantılı olarak tek tek yıkılır. Paket biçimi: `part` yerine `parts` (en çok 12); konum parçaların ortasıdır.
- **Hedef sayısı:** 50 → 38 (33 sabit + 5 devriye gemisi).
- **Devriye filosu:** `mission.json › ships`: `{id, target_id, class (carrier | frigate | corvette), speed, route}`; rota 3–16 noktalı kapalı döngüdür ve sudadır. Gemiler rotayı sürekli döner, imha edilen durur, yanar ve batar. Rotalar ana üsten en az 12 km uzaktadır. 1 uçak gemisi ve 2 fırkateyn, 1 korvet Suda–Marathi açıklarında; 1 korvet Kyriamadi yakınındadır. Suda ve Marathi'de demirli savaş gemileri ve Kyriamadi'nin iki devriye botu kaldırıldı; yerlerini devriyedekiler aldı.
- **Gemi savunması:** `ground_targets.json › onboard_defense` (`own: true`): savunma gemiyle birlikte gider, geminin canı `active_min_hp_percent` (%50) altına inince susar. Değerler `data/air_defense.json`:

| Savunma | Gemi | Menzil | Tavan | Güdüm | Atış aralığı | İsabet | Hasar | Kilit |
|---|---|---|---|---|---|---|---|---|
| ESSM (`sea_sparrow`) | fırkateyn | 563 birim (≈19 km) | 15.000 m | radar | 14 s | %45 | 35 | 4 s |
| RAM (`ram`) | korvet, uçak gemisi | 408 birim (≈10 km) | 5.000 m | kızılötesi | 8 s | %50 | 30 | 2 s |

- **Hedef türleri** (`data/ground_targets.json`):

| Tür | Can | Gerçek boy | Not |
|---|---|---|---|
| `base_aircraft_park` F-16 parkı | 180 | 110 m | 4 uçak |
| `base_fuel_farm` yakıt deposu | 160 | 90 m | art arda patlama |
| `carrier` uçak gemisi | 1800 (§183; önce 600) | 330 m | ESSM + RAM (§170) |
| `escort_frigate` fırkateyn | 480 (önce 160) | 135 m | ESSM |
| `escort_corvette` korvet | 300 (önce 100) | 90 m | RAM |
| `supply_ship` lojistik destek gemisi | 180 (önce 60) | 150 m | savunmasız, büyük patlama |

| `submarine` denizaltı (§197) | 260 | 68 m | su üstünde seyreder, hava savunması yok |
- **Lojistik gemileri:** Suda ve Marathi rıhtımlarında birer tane, demirlidir. İçindeki mühimmat ve yakıt art arda patlar (`blast`: patlama sayısı, süre, yarıçap; lojistik gemisi 12 / 5 s / 60 m, yakıt deposu 5 / 2,5 s / 60 m). Patlamalar görüntüdür, komşu hedefe hasar vermez (§4).
- **Onarım:** Girit Harekâtı'nda hasarlı (yıkılmamış) sabit hedefler artık §83'e göre görevler arasında onarılır (günde en çok canın %15'i; ağır hasarda yavaş). Yıkılan hedef yıkık kalır. §115'teki "düşman onarmaz" bu kuralla kalkmıştır.
- **Sayılar oyun değeridir:** can, atış aralığı, isabet, hasar ve patlama değerleri denge için seçildi; oynanarak dengelenmedi.
- **Denetim:** `tests/test_girit_strike.gd`, `tests/test_girit_fleet.gd`.

## 124. Hedeflerin görsel büyütülmesi (kullanıcı kararı, 19 Aralık 2026: "Hedefleri büyütüp kontrol edelim", "2x yapalım")
- Gerçek ölçekli haritadaki kara hedefleri (üs savunmaları dahil) ve gemiler (devriye filosu ve rıhtımdaki lojistik gemileri) gerçek boylarının **4 katı** çizilir (kara hedefleri önce 2 kattı; kullanıcı: "kara unsurlarını da 4x yapalım"): `data/view3d.json › target_visual_scale` (`factor`, `ships`, `skip`). (Kullanıcı: "gemiler 4 kat çizilsin"; bulgu: 2 katta fırkateyn takip kamerasında yaklaşık 25×8 piksel ve denizle aynı tondaydı.)
- **Gemi görünürlüğü:** gövde renkleri beyaza `ship_lighten` (0,45) oranında açılır, dümen suyu `wake_length` (1,6) kat uzar. Rıhtımdaki lojistik gemisi 4 katta iskele ve vinçle kısmen iç içe görünür. §110 ve §115'teki "gerçek ölçek" bu hedefler için böylece değişti.
- **İskeleler büyümez** (`skip: ["piers"]`): iç içe girerlerdi. Hedef olmayan binalar, pistler ve arazi aynıdır. Yakıt sahasındaki tankların ve park halindeki uçakların arası, orta noktadan, yalnız birbirine değmeyecek kadar açılır (parça boyunun 1,1 katı).
- **Yapı sığdırma:** büyütülen hangar, sığınak ve bina komşu yapıya ya da uçağa giriyorsa yalnız o yapı, sığana kadar `fit_step` (0,25) adımlarla, en az `fit_min` (2) kata küçülür; yeri olan 4 katta kalır.
- **Ağaçsız alan:** bina ve sığınak çevresinde bitki dikilmeyen alan `factor` kadar geniş tutulur.
- **Tor-M1** küçük göründüğü için 10 kat çizilir (`tor_m1`; yaklaşık 80 m).
- Yalnız görüntüdür: konum, can, menzil, isabet ve rotalar değişmez. Yazı yüksekliği, sensör penceresi kadrajı ve tıklama payı büyük boya göredir.
- Kyriamadi korvetinin rotası büyüyen gövde karaya değmesin diye doğuya alındı.

## 125. Depo kapasitesi 4 katı (kullanıcı kararı, 19 Aralık 2026: "stok mühimmat kapasitesini 4 katına çıkaralım")
- `data/munitions.json › supply`: her mühimmatta `max_stock` 4 katı (§72 tablosu güncel). `starting_stock` de 4 katıdır: §77'deki "yeni oyun dolu depoyla başlar" kuralı korunur.
- Paket boyu, fiyat, teslim süresi ve uçağın yuva kapasitesi değişmez.
- Mevcut kayıtlardaki adetler değişmez; yalnız üst sınır yükselir, fark satın alınarak doldurulur.
- Depoyu üst sınıra dolduran ücretsiz acil mühimmat (§87) de artık 4 kat verir.

## 126. Ani hareketlerin yumuşatılması (kullanıcı kararı, 19 Aralık 2026: "hareket için yumuşatmayı yap"; bulgu: atışla birlikte uçak 1,5 saniyede 67° dönüyor, hızı bir anda 38'den 23'e düşüyordu)
- **Hız:** yolda, beklemede, atak dairesinde, elle uçuşta ve paraşütsüz yaklaşmada hız saniyede en çok `speed_change` (6 birim/s²) değişir. Kalkış ve iniş hızları eskisi gibi kendi kurallarıyla hesaplanır.
- **Daireye giriş:** atak dairesine yönelirken dönüş hızı `orbit_entry_turn_share` (0,5) ile çarpılır; uçak daire yönüne oturunca (fark 5°'nin altı) normal dönüşe geçer.
- **Değerler:** `data/game_settings.json › flight_feel`. Atışın kendisi, menzil ve mühimmat ağırlığı etkilenmez (oyunda ağırlık hesabı yoktur). Bütün haritalarda geçerlidir.
- **Denetim:** `tests/test_flight_feel.gd`.

## 127. Girit üs savunmaları (kullanıcı kararı, 19 Aralık 2026: "Deniz üsleri ve havaalanının savunması için HMARS, PATRIOT PAC-3 ve TOR-M1 uygun konumlara konumlandıralım")
| Kimlik | Sistem | Koruduğu yer |
|---|---|---|
| `patriot_souda` | Patriot PAC-3 (100 km) | Suda çevresi; Tympaki de menzildedir, Kastelli ve ana üs değildir |
| `tor_souda_ab` | Tor-M1 (12 km) | Suda Hava Üssü |
| `tor_souda_nb` | Tor-M1 | Suda ve Marathi Deniz Üsleri |
| `tor_kastelli` | Tor-M1 | Kastelli Hava Üssü |
| `tor_tympaki` | Tor-M1 | Tympaki Hava Üssü |
| `tor_kyriamadi` | Tor-M1 | Kyriamadi Deniz Üssü (10 km batısında: ana üs ve kalkış hattı menzil dışında kalsın diye) |
| `s300_south` | S-300 PMU1 (150 km) | Kuzey kıyıda, Suda'nın güneydoğusundaki körfezin kıyı düzlüğü [10140, 5260] (kullanıcı kararı, 22 Aralık 2026: "tüm yer istasyonları ile etkin"; deniz mevziin kuzeyindedir, kimlikteki "south" eski bir adlandırmadır): batı ve orta Girit ile kuzey deniz yaklaşması; Suda, Tympaki ve Kastelli menzildedir, ana üs ve kalkış hattı değildir (en yakın nokta ~155 km) |

- **Paket biçimi:** `mission.json › defenses: [{id, defense_id, position}]`. Savunmalar görev hedefi değildir (sayaç değişmez; §162 ile 45, §164 ile 53); vurulunca kalıcı olarak yok olur, hasarlı olan §83'e göre onarılır. Yıkılanın birkaç gün sonra başka yerde dönmesi §137'de tanımlıdır.
- **Boy:** `air_defense.json › visual › size_m` (Tor 8 m, Patriot 30 m, S-300 bataryası 40 m) gerçek ölçekli haritada kullanılır ve §124'teki büyütme uygulanır (Patriot 4 kat, Tor-M1 10 kat). Sağlam savunmalar da hedef işareti alır.
- **S-300 sahası:** `visual.size` 46 → 64 (düzlenen saha yarı kenarı): dört fırlatma aracı ayrı köşelere sığsın diye (§158).
- **HMARS yerleştirilmedi:** hava savunması değil, karadan karaya roket topçusudur.
- **Denge:** oynanarak denenmedi. Patriot menzilinde TB2 iki isabette düşer; menzil dışından yalnız SOM-J (200 km) Patriot'a ulaşır.
- **Denetim:** `tests/test_girit_defenses.gd`.

- **S-300 kapsaması ölçüldü (22 Aralık 2026, kullanıcı: "S-300 dengesi"); sayılar değiştirilmedi.** Radar izi 1 olan uçak için, menzil ve arazi görüş hattıyla: **500 m**'de yalnız kendi körfezini ve kuzeyindeki denizi görür, Suda bile kapsam dışıdır; **1000 m**'de buna Suda ve batı kuzey kıyısı eklenir; **3050 m**'de adanın batı üçte biri ve Tympaki kapsamdadır, Kastelli değildir; **6100 m**'de Kastelli dahil x ≈ 25.000'e kadar bütün ada kapsamdadır. Ana üs hiçbir yükseklikte kapsamda değildir. Sonuç: denge irtifa ve arazi üzerinden işler; alçak uçan ya da radar izi düşük uçak (menzil izle çarpılır, §55) bataryaya yaklaşabilir, yüksekten gelen yaklaşamaz. İsabet %70, hasar 70, atış aralığı 16 sn, kilit 6 sn aynı kaldı.

## 128. Yağmur yoğunluğu yarıya (kullanıcı kararı, 19 Aralık 2026: "yağmur şiddeti %50 daha az olsun. Şu anda ekranda çizgiler kayıyor gibi görünüyor")
- Ekrandaki damla sayısı `data/view3d.json › atmosphere › rain › rain_drops` 5.000 → **2.500**. Yalnız görüntüdür: yağmurun isabet, görüş ve deniz etkileri, sesi ve bulutlar değişmez.
- Ek (kullanıcı: "çizgiler uzun, daha hafif yağmur"): damla çizgisinin boyu `rain_length` 5,5 → **2,2** birim, saydamlığı `rain_opacity` 0,49 → **0,32**.

## 129. Üs hedeflerinin geniş alana yayılması (kullanıcı kararı, 19 Aralık 2026: "lokasyonlar aynı kalsın ama yer üniteleri bulundukları alanı daha geniş kullansın")
- Bulgu: aynı üsteki bina hedefleri birbirine 100–240 m uzaklıktaydı; §124 büyütmesiyle binalar aralarındaki boşluktan büyüktü.
- **Suda ve Kastelli hava üsleri:** pist yerinde kalır; sığınak, bina, uçak, apron ve taksi yolları pist eksenine dik **2,5 kat**, pist boyunca **1,3 kat** açılır (orta nokta pistin ortası). Tympaki değişmez (bina hedefi yok).
- **Deniz üsleri:** iskele ve gemiler kıyıda kalır; karadaki binalar Suda ve Kyriamadi'de 1,8, Marathi'de 2 kata kadar uzaklaştırılır, suya düşecekse daha az.
- Konumlar gerçekten değişti (`content/girit_v2/map.json`): nişan, isabet ve hasar yeni yerlere göredir. Gerçek üs düzeninden bu ölçüde ayrılır (§112).

## 130. Radar alanında işaret, büyük harita, üsse dönüş, savunma uyarısı (kullanıcı kararı, 19 Aralık 2026: "işaretleri hedefler radar alanına girince çıkarsak", "diğerlerini yapabiliriz")
Yalnız gerçek ölçekli haritada.
- **İşaret ve ad yazısı** yalnız hedef radar alanındayken görünür: radar dairesi (`scan_radius`) ile kamera erişiminden (`camera_range`) büyüğü × yükseklik çarpanı × `target_marks.radar_factor` (1). TB2 alçakta yaklaşık 4,5 km, yüksekte 7 km. Saldırılan ve fare altındaki hedef her zaman görünür.
- **Büyük harita (J):** tıklanan yere rota verilir. Keşfedilmiş hedefler ve savunma menzilleri görünür.
- **Üsse dön (U):** uçak üsse gider ve iner.
- **Savunma:** mühimmat menzili yetiyorsa atak dairesi keşfedilmiş savunmanın menzili dışında kalacak kadar büyür (`attack.standoff_margin` 1,08, menzilin en çok `standoff_reach_share` 0,97 katı); yetmiyorsa uyarı yazılır. Yol üstündeki savunmalardan kaçılmaz.

## 131. Kilitleyen hedef görünür; yavaş ve görünmez uçak avantajı (kullanıcı kararı, 19 Aralık 2026: "locklayan yer hedefi direkt belirsin", "yavaş uçan UAV lerin ve görünmezlik özelliği olan uçakların avantajlarını yükseltelim. TOR mevcut durumda çok isabetli")
- **Kilit:** bir savunma uçağa kilitlenmeye başlayınca keşfedilmemiş olsa da görünür; kilit sürdükçe §130 radar alanı şartı aranmaz. Gemideki savunmada gemi görünür.
- **Tor-M1:** isabet %70 → **%45**, atış aralığı 6 → **8 sn**, kilitlenme 2,5 → **3,5 sn** (§6, §55).
- **Yavaş uçak:** radarlı savunmada hız (`move_speed`) 40 ve altında **20 puan** düşer, 60 ve üstünde düşmez (`defense_hit.slow_penalty`, `slow_speed`, `fast_speed`). Gerçekte yavaş hedef genelde daha kolaydır; oyun dengesi için kabul edildi. Kızılötesi etkilenmez.
- **Görünmezlik:** `signature_penalty` 30 → **45**; radar izi ANKA-3 0,5 → **0,35**, KIZILELMA 0,7 → **0,45**, Valkyrie 0,6 → **0,4** (fark edilme menzili de bu oranda kısalır, §55).

## 132. Hedef üsler ana üs ölçeğinde (kullanıcı kararı, 19 Aralık 2026: "hedef üsleri benim üssüm ile aynı boyutta kuralım; arazi veya harita değişebilir; deniz üslerini de değiştirelim")
- **Ölçek:** üs kaydındaki `scale` (`map.json`) genişlik, boyut ve pist işaretlerini büyütür; konumlar ve kurallardaki uzaklıklar değişmez. Hava üsleri **25** (pist 360 × 110 birim, F-16 kanadı 25 birim; TB2 30), deniz üsleri **10** (rıhtımlar 150–300 birim, lojistik gemisi 146 birim).
- **Hava üssü şablonu** (`tools/base/layouts/girit`): pist, paralel ve bağlantı yolları, apron, 4 F-16, hangarlar, kule, ofisler, depo, yakıt tankları; Suda'da ayrıca 5 sığınak. Tympaki'de sığınak ve depo yoktur. Gerçek yerleşim planlarının yerini alır (§112–§114).
- **Yerler:** Suda Hava Üssü liman için biraz kuzeye, Tympaki pisti denize taşmasın diye yaklaşık 1 km doğuya alındı. Patriot ve Tor-M1'ler üs alanlarının dışına taşındı (§127).
- **Arazi:** `tools/maps/girit.json › pads` alanları üsleri düzler, limanların önünü denize açar (`python tools/map/level.py tools/maps/girit.json`; `terrain.py` sonunda da uygulanır).
- **Hedef büyütmesi (§124, §129 yerine):** `target_visual_scale`: üs parçaları üssün ölçeğindedir (`factor` 1), pist krateri `runways` 10, devriye gemileri `ships` 10 (uçak gemisi 330 birim), `tor_m1` ve `patriot` 25.
- **Kayıt:** harita ve görev paketi değiştiği için eski askıdaki görev kaydı açılmaz.

## 133. Hedef hava üslerinin görünümü (kullanıcı kararı, 19 Aralık 2026: "UAV üslerinden de esinlenerek hedef üslerin görsel kalitesini arttıralım; önce havaalanı")
- **Modeller** (`base_kit.gd`): hangar, kule, ofis, depo, itfaiye, radar, gözetleme kulesi ve projektör direği ana üssün modelinden (`airbase.glb`); sığınak, savaş uçağı ve yakıt tankı `airfield.glb`'den. Hangarlar kapalı sürgülü kapılıdır. Model yoksa eski kutu çizimi.
- **Zemin:** koyu asfalt pist, derzli beton apron, sarı taksi çizgileri, çit içinde sıkıştırılmış toprak.
- **Süsler** (`map.json › air_bases › props`, `fence`; `tools/base/layouts`): çevre çiti, dört gözetleme kulesi, projektör direkleri (gece ışıklı), radar, itfaiye, kamyon, tanker, zırhlı araç ve sandıklar. Vurulmazlar, hedef sayılmazlar.
- Yalnız görünümdür: hedef sayısı, can, konum ve kurallar değişmez. Deniz üsleri sonraki iştir.

## 134. Daha yumuşak zemin (kullanıcı geri bildirimi, 20 Aralık 2026: "arazi yüzeyi kayalık gibi görünüyor")
Paket haritalarında (§107) zemin katmanı artık `uv_scale` ve `normal_depth` de alır. Çim dokusu: doygunluk 0,1 → **0,45**, ton [1,78 1,62 1,32] → **[1,62 1,44 1,2]**, döşeme 0,09 → **0,22** (daha ince benek), kabartma **0,2**. Kaya: ton **[1,85 1,75 1,5]** (zemine yakın), kabartma **0,35**. Yalnız görünümdür.

## 135. Üsse dönüşte mühimmat seçimi (kullanıcı kararı, 20 Aralık 2026: "uçak üsse döndükten sonra yeni yüklenecek mühimmatları seçebilmeliyim")
Uçak sortiden dönüp üste durunca (paraşütle inen araçta toplama bitince) §51 hangar penceresi **kendiliğinden açılır**: mühimmat ve uçak seçilir, "Uygula" ikmali seçilen yüklemeyle yeniden başlatır. "Vazgeç" eski yüklemeyle sürdürür; pencere sonraki inişe kadar yeniden açılmaz, **Hangar** düğmesiyle açılabilir. Görev başında açılmaz; depo sınırlıysa yalnız stoktaki mühimmat yüklenir.

## 136. Deniz üslerinin görünümü (kullanıcı kararı, 20 Aralık 2026: "deniz üssüne geçelim")
Büyütülmüş deniz üssünde (`scale` > 1, §132) kutu çizimler yerine §133'teki gibi ayrıntılı modeller kullanılır; konumlar, hedef parçaları ve oyun kuralları değişmez.
- Ambar ve liman ofisi (`naval.glb`) denize döner; geniş cephe yan yana birkaç yapıya bölünür. Vinç, yakıt tankı ve kule de modeldendir; helikopter pisti eski çizimdir.
- İskelelerde sarı şerit, babalar, usturmaçalar ve lamba direkleri.
- `map.json › naval_bases`: `yards` ([x0, y0, x1, y1] derzli beton saha; sahada bitki olmaz), `fence` (çit), `props` (gözetleme kulesi, ışık direği, radar, konteyner, araç, sandık). Süsler vurulamaz.

## 137. Savunmaların dönüşü ve fırkateyn devriyesi (kullanıcı kararı, 20 Aralık 2026: "görev sırasında üsse dönmek bir gün sayılmasın; mevcut iyileşme kalsın")
- **Gün:** üs günü yalnız görev bitince ya da "Sonraki Gün" ile geçer. Görev sırasında üsse dönüp ikmal almak gün saymaz.
- **İyileşme:** değişmedi; yıkılmamış hasarlı hedef §83 hızıyla onarılır (§123).
- **Savunma dönüşü:** Girit Harekâtı'nda da §83 geçerlidir: imha edilen kara savunması 3. üs gününde tam canlı ve açık olarak geri gelir. Yeni mevzi enkazdan 1,2–2,4 km uzakta, düz karada (180 m çevresi), üs çiti ve beton sahalarının dışında, pistlerden 600 m, ana üsten 6 km ve diğer hedeflerden 900 m uzaktadır; yeniden keşfedilir. Uygun yer yoksa ertesi gün denenir.
- **Fırkateynler:** `mission.json › ships` kaydında `dock_seconds` varsa rotanın ilk noktası rıhtımdır; gemi her turda yanaşıp bekler (180 sn). `frigate_1` Marathi'den çıkıp kuzey kıyısında doğuya (tur ~25 dk), `frigate_2` Suda'dan çıkıp kuzeybatı kıyısında (tur ~30 dk) dolaşır. Radar ve hava savunma füzeleri §67'deki gibidir. Korvetler ve uçak gemisi değişmedi.

## 138. Oyuncuya Patriot ve boşa atış uyarıları (kullanıcı onayı, 20 Aralık 2026: oynanış testi sonrası "uygula")
- **Kilit öğüdü:** uzun menzilli kara savunması (menzil ≥ `ui_settings.terrain_hint_range` = 3000 birim; Girit'te Patriot ve S-300) kilitlendiğinde uçak alçak kademede değilse "Alçal: dağlar seni gizleyebilir" yazar.
- **Boşa atış:** hedefe yoldaki mühimmatın toplam hasarı kalan cana yetiyorsa tıklama atış yapmaz, "mühimmat yolda" yazar; `ui_settings.confirm_shot_seconds` = 6 sn içinde yeniden tıklanırsa atılır. İsabet zarı açığa vurulmaz: mühimmat ıskalarsa uyarı varışta kalkar.
- **Brifing:** Girit Harekâtı açıklamasında alçaktan sızma ve SOM-J anlatılır.

## 139. Yeşil Girit zemini (GİRİT-3, kullanıcı kararı, 20 Aralık 2026: "Girit çok kayalık ve soluk duruyor" → "uygula")
§107 ve §134'ün yaz zemini yerine eski harekât haritalarının renk düzeni kullanılır. Yalnız görünümdür; yükseklik, görüş ve savunma kuralları değişmez.
- **Renk** (`tools/maps/girit.json › surface.paint`, `tools/map/paint.py`): gölge 0,92 ± 0,22 (leke boyu 100 birim), nemli yeşil [0,64 0,91 0,84] ile kuru toprak [1,04 0,83 0,69] arasında nem lekeleri (400 birim); 80–380 m altındaki vadiler daha nemli. Kıyı kumu gölge renginde kalır.
- **Kaya:** eğim eşiği 0,3 (×1,7) → **0,45 (×1,2)**, yükseklik 830–1850 m → **1500–2100 m**.
- **Doku** (`data/terrain_defaults.json › ground`): çim kendi rengiyle, döşeme 0,09, kabartma 0,6; kaya tonu [1,45 1,38 1,25], kabartma 0,8. §107 tablosu ve §134 değerleri geçersizdir.
- Paket yeniden mühürlendiği için eski yarım Girit görev kaydı açılmaz.

## 140. Orman kümeleri, yüksek zirveler ve kar (GİRİT-3, kullanıcı kararı, 20 Aralık 2026: "orman kümeleri ve dağ zirvelerinde kar ile devam et, zirveleri biraz daha yükseltebilirsin")
- **Zirveler** (`surface.peaks`, `tools/map/peaks.py`): 1000 m üstü yumuşak eğriyle yükselir; 2450 m'lik nokta 362 m kazanır. Oyundaki zirveler: Lefka Ori ve İda **≈2.810 m** (gerçek 2.453 / 2.456), Dikti ≈2.365 m (gerçek 2.141). Bu, "gerçeğe uygunluk" tercihinden bilinçli bir sapmadır. Yükseklik görüş hattını da etkiler: dağ arkası biraz daha iyi gizler.
- **Kar:** 1700 m'de başlar, 2050 m'de tam örter (±150 m leke); eğim 0,95–1,7 arasında kar tutunmaz (ilk değerler 2000–2400 m ve 0,6–1,2 idi; kullanıcı: "karları daha da yoğunlaştıralım"). Kaya 1700 m'de tamdır.
- **Orman kümeleri** (`tools/maps/girit.json › forests`, `tools/map/forests.py` → `vegetation.json › forests`): 130 orman, her biri 60–125 birim yarıçaplı 4 daire; 40–1200 m, eğim ≤ 0,45, üs alanlarından ≥ 7 km. Ağaç aralığı 8,5 birim (`terrain_defaults.json › vegetation.forest_spacing`), altındaki zemin %42'ye kadar koyulaşır. Yalnız görünümdür.

## 141. Deniz araçlarının görünümü (kullanıcı kararı, 20 Aralık 2026: "deniz araçlarını daha belirgin ve net yapalım; maket gibi duruyorlar")
Yalnız görünümdür (`scripts/view3d/ship_models.gd`); boylar, can, silah ve rotalar değişmez. Devriye gemileri, limandaki gemiler ve eski harekât limanları aynı modeli kullanır.
- **Beyazlatma kaldırıldı:** `view3d.json › target_visual_scale.ship_lighten` 0,45 → **0** (§124'teki açma geçersiz); gemi koyu deniz üstünde kızıl karina, siyah su hattı şeridi, korkuluk ve borda numarasıyla seçilir.
- Deniz grisi boyalı çelik (levha dikişi ve akıntı izli doku), koyu güverte, baş topu, yakın savunma topları, radomlar, antenler, can filikaları; uçak gemisinde ayrıntılı uçaklar ve güverte işaretleri.
- Sabit parçalar malzemeye göre tek ağda birleşir.

## 142. Arayüz düzeni, 1. adım (kullanıcı kararı, 20 Aralık 2026: "sırası ile devam et, Inter'e geçebiliriz, parametrik değişkenleri global bir dosyadan okuyabiliriz")
Yalnız görünümdür.
- **Ortak değerler:** renk, yazı boyutu, boşluk, ölçü, hareket süresi ve yazı tipi yolları `data/ui_theme.json` içindedir (`ui_tokens.gd` okur). Uçuş ekranının renk temaları ayrıdır.
- **Yazı tipi:** Consolas yerine **Inter** (SIL OFL; `assets/fonts/`), eş genişlikli rakamlarla. Gövde 18 → 19, küçük 15 → 16 (1080p ölçüsü); soluk metin `9CB1BF` → `AFC2CF`; üst şerit 72 → 74 (büyüyen yazı sığsın).
- **Ana menü:** kamera hangar kapı kanatlarının içinde kalıyordu; uçağa yaklaştırıldı.
- **Görev Merkezi:** kilitli kart hangi görevin beklendiğini yazar; Girit resmi yeni zeminden üretilir (`tools/map/preview.py`).

## 143. Arayüz düzeni, 2. adım: ortak yan menü (kullanıcı onayı, 20 Aralık 2026: "commit et, devam et")
Yalnız gezinmedir. Hangar, Görev Merkezi, Tedarik ve Bakım ile Görev Kayıtları ekranları da Komuta Merkezi'nin yan menüsünü gösterir (`scripts/ui/kit/main_nav.gd`); seçili girdi ekrana (ve sekmeye) uyar. Aynı ekranın sekmeleri (Tedarik/Bakım, Geçmiş/İstatistik) sahneyi yeniden kurmaz. Ayarlar girdisi Komuta Merkezi'nde ayar katmanını açar. Görev Hazırlığı menüsüzdür: seçimler yarıda kalmasın diye tek akış olarak kalır. Geri düğmesi ve Esc eskisi gibidir.

## 144. Arayüz düzeni, 4. adım: Genel Bakış ve Geçmiş (kullanıcı onayı, 20 Aralık 2026: "commit et, devam et")
- **Sıradaki görev:** Genel Bakış'ın üstünde, açık olan ve henüz puanı olmayan ilk görev (katalog sırası) tek satır açıklama ve **Göreve Hazırla** düğmesiyle gösterilir. Askıda görev varken gizlidir (yeni görev başlatılamaz).
- **Tekrar:** üst şeritteki filo sayısı kaldırıldı (hangar göstergesi aynı sayıyı veriyor).
- **En iyi puanlar:** yalnız puanı olan görevler listelenir; kalanlar "Henüz puanı olmayan görev: N" satırında sayılır. §UI-08'deki "puanı yoksa —" listesi geçersizdir.

## 145. Uçuş ekranı (HUD) okunabilirliği

- Hız, irtifa ve yön şeritlerinin arkasında saydam koyu zemin vardır (`hud.tape_alpha`).
- "Harita (J)" ve "Üsse Dön (U)" düğmeleri görev kutusunun altında, HUD'un parçasıdır: ölçek, renk teması ve sinematik mod onlara da uygulanır; duraklatma menüsü üstlerini örter.
- Gerçek ölçekli haritada uçuş ekranındaki mesafeler (üs mesafesi, mini harita menzili, hedef mesafesi, "çok yakın" mesajı) 1 km altında metre, üstünde kilometre olarak yazılır (`unit_m`, §117). Ölçeksiz eski haritada "birim" yazar.
- Hangar, tedarik, hazırlık ipucu ve bilgi kartındaki kamera ve mühimmat menzilleri de km (1 km altında m) yazılır: katalog değeri §117 formülüyle gerçek uzaklığa çevrilir; oyun değerleri değişmez.
- Hedef bilgisi kutusu HUD yazı tipi, ölçeği ve zeminiyle çizilir; savunma ve gemi silah menzilleri de km (m) yazar.
- Kalan uçuş süresi dakika:saniye biçimindedir.
- HUD renkleri, renk temaları ve yazı ölçüleri `data/ui_theme.json` › `hud` bölümündedir; yalnız görünümdür.

## 146. Yükseltilen zirvelerin savunmadan saklanmaya etkisi (ölçüm)

Girit Harekâtı'ndaki altı savunma için, menzil içindeki noktalarda arazinin görüşü kestiği pay (eski arazi → yeni arazi, TB2):

- Alçak kademe (1.000 m): toplam %6,88 → %6,89.
- Orta kademe (3.050 m): toplam %2,19 → %2,32 (yalnız Patriot: %17,8 → %18,9).

Sonuç: zirveleri yükseltmek oynanışı pratikte değiştirmiyor. Tor bataryalarının 12 km'lik çevresi düz olduğu için onlara karşı alçakta da saklanılamaz. Hiçbir oyun değeri değiştirilmedi.

## 147. Girit askerî servis yolları (kullanıcı onayı, 20 Aralık 2026)

- Askerî tesisleri birbirine bağlayan toprak yollar: Souda Hava Üssü – Patriot mevzisi, Souda Deniz Üssü ve Marathi; Souda – Kastelli (146 km); Kastelli – Tympaki (58 km).
- Doğudaki Kyriamadi deniz üssü ayrı bir adacıktadır; yolu yoktur. İHA ana üssü adasında da yol çizilmez.
- Yollar `tools/map/roads.py` ile araziye göre hesaplanır (denizden, dik yamaçtan ve üs alanlarından kaçınır; üs kapısında biter) ve paketin `vegetation.json › service_roads` listesine yazılır. Uçlar ve ayarlar `tools/maps/girit.json › roads`.
- Görünüm `terrain_defaults.json › vegetation.service_road`: genişlik 1,6 birim (16 m), yolun altında ve yanında bitki dikilmez.
- Yalnız görüntüdür: görüş, savunma, hedef ve puan kuralları değişmez; trafik ve sivil yapı yoktur.
- Saldırı çemberi bir savunmanın menzilinden geçiyorsa uyarı, en alçak kademede yükselmeyi de önerir (yalnız bırakma zarfı olan haritada, §122); menzil ve atış kuralları değişmez.

## 148. Geniş bekleme dairesi ve jet buhar bulutu (kullanıcı kararı, 20 Aralık 2026)

- Tıklanan noktaya varan uçağın bekleme dairesi 3 kat geniştir (`game_settings.json › flight_feel.loiter_radius_factor`): hız aynı, dönüş hızı üçte bir. Saldırı çemberi (mühimmat menziline bağlı) ve iniş dönüşleri değişmez.
- Jet motorlu uçakların kanatları çevresinde, havadayken ve oyun hızı 5x iken çok hafif bir buhar bulutu belirir (`view3d.json › jet_vapor`; saydamlık 0,22, kanat açıklığının %95'i, gövde boyunun %45'i). Kanat açıklığı gövde boyunun `max_span_ratio` (2,2) katını aşan uçakta (RQ-4B Global Hawk) bulut oluşmaz. Bulut ışık yaymaz: gün saatine (`daytime_light`; gece 0,3) ve havaya (`weather_light`; yağmur 0,55) göre soluklaşır. Amaç yalnız hız hissi vermektir (kullanıcı kararı: kanat ucu çizgileri yerine; İHA'lar ses üstü uçmuyor). Yalnız görüntüdür. **ANKA-3 ve KIZILELMA'da bulut yoktur** (kullanıcı kararı, 22 Aralık 2026: "ANKA-3'te kanatlardaki rüzgâr efektini kaldıralım", "KIZILELMA'dakini de kaldıralım"; `jet_vapor › skip`); yalnız Valkyrie'de sürer.

## 149. Görev görüntüsü serbest uçuş netliğinde (kullanıcı kararı, 21 Aralık 2026)

Serbest uçuş ekranı görevden daha net görünüyordu; farklar ölçüldü ve görev görüntüsü ona yaklaştırıldı. Hepsi yalnız görünümdür.

- **Sis:** açık havada `weather.clear.fog_density` 0,00016 → **0,000055** (serbest uçuşla aynı). 50 km uzaktaki arazi %45 yerine %76 görünür.
- **Görüş uzaklığı:** `chase_camera.far` 20.000 → **70.000** birim (700 km); Girit'in (307 km) uzak ucu da çizilir. Ölçülen kare hızı farkı yok.
- **Açık havada hafif bulut:** `weather.clear.cloud_cover` 0 → **0,2**. Bedeli yaklaşık 2 FPS (29,4 → 27,4).
- **Uçak ölçeği:** görevdeki uçak `aircraft_scale` **2,0** ile çizilir (önce `model_scale` 2,5). Hedefler, askerler, araçlar ve menü önizlemeleri `model_scale` 2,5 ile kalır.
- **Keskinleştirerek büyütme:** 3D çözünürlüğü %100'ün altındaki kademelerde görüntü FSR 1 ile büyütülür (`quality.upscale`: `mode` "fsr", `sharpness` 0,2). Orta kademe %75'te kalır: %100'e çıkarmak ölçümde kare hızını düşürdü (iki ölçüm: 29,5 → 22,2 ve 26,1 → 24,9 FPS), FSR ise ölçülebilir bedel getirmeden (26,1 → 26,3) tam çözünürlüğe yakın netlik verdi.
- Ölçüm: 21 Aralık 2026, Intel Iris Xe, 1920×1080 tam ekran, Girit taarruz görevi, açık hava, öğle, takip kamerası, oyun duraklatılmış, Godot editörü açık. Ölçümler arası sapma yaklaşık ±3 FPS.
- Değişmeyenler: gün saati rastgeleliği ve sensör konisi (oynanışa bağlı).

## 150. Yaprak kartlı, küçük ve sık ağaçlar (kullanıcı kararı, 21 Aralık 2026)

Ağaçlar "top yığını" gibi görünüyordu. Yalnız görünüm değişti; oyun kuralı etkilenmez.

- **Yaprak kartı:** ağaç taçları (zeytin, selvi, çam, meşe, keçiboynuzu, akçaağaç) dolu toplar yerine yaprak dokulu ince dörtgenlerden kurulur: yakın modelde öbek başına 6, ara modelde 3 kart ve ortada küçük koyu bir çekirdek. Doku kodla üretilir (128 × 128, 46 yaprak; `package_trees.gd › leaf_card_texture`), yeni varlık ya da bağımlılık yoktur. Çalılar, hurma ve en uzak model eskisi gibidir.
- **Taç ışığı:** öbeklerin ışığı tacın ortasına göre hesaplanır (`CROWN_PULL` 0,7). Uzak modelde iri yaprak lekeleri ve taç altı gölgesi vardır; uzak ağaçlar düz, soluk renkte kalmaz.
- **Küçük ve sık:** `terrain_defaults.json › vegetation`: `tree_scale` **0,75** (ağaçlar dörtte bir küçük); ormanlık küme ağaç sayısı `woodland.trees` [66, 50] → **[90, 68]**; orman kümeleri `forest_spacing` 8,5 → **7,2**; zeytinlik 6 × 8 dizi, aralık [6,3, 7,2] → **7 × 10**, aralık **[5,2, 5,9]**. Girit'te ağaç sayısı yaklaşık 427 bin → 591 bin. Ağaçların yeri değişti (aynı seed, farklı sayı).
- **Denenen ve bırakılan:** `tree_scale` 0,65 ve iki kat ağaç kare hızını üçte bir düşürdü (aynı açılarda 50–63 → 34–43 FPS).
- **Ölçüm** (21 Aralık 2026, Intel Iris Xe, 1920×1080 tam ekran, orta kalite, sabit kamera, dört açı): önce 63 / 50 / 60 / 60 FPS ve 2,5 milyon üçgen; sonra 56 / 50 / 60 / 56 FPS ve 1,6 milyon üçgen. Uçuşta takip kamerası 54–55 FPS. Not: §149'daki uçuş ölçümleri (26–29 FPS) aynı gün daha yüklü bir anda alınmıştı; mutlak değerler karşılaştırılamaz, yalnız aynı koşudaki farklar anlamlıdır (%100 çözünürlük bu koşuda 54 → 46 FPS).

## 151. Büyütülmüş hava üssünde ince pist işaretleri (kullanıcı kararı, 21 Aralık 2026)

- Büyütülmüş hedef üslerde (§132–§133) pist işaretlerinin kalınlığı `view3d.json › airbase.enlarged_marking_scale` = **0,35** ile çarpılır: kenar ve orta çizgi, eşik şeritleri, nişan blokları ve temas bölgesi şeritleri. İşaretlerin yeri, uzunluğu ve pistin genişliği değişmez.
- Neden: pist hedef görünürlüğü için büyütülmüş çizilir, yanındaki jetler gerçek ölçektedir; kalın beyaz işaretler jetleri minyatür gösteriyordu (çevre incelemesi, `docs/OPERATION_CRETE_CEVRE_INCELEMESI.md`). Pist daraltılmadı: hedefin seçilmesi ve vurulması etkilenmesin.
- Yalnız görüntüdür. Ana üs (İHA üssü) ve büyütülmemiş üsler etkilenmez.

## 152. Deniz üssü sahasında çakıl kuşağı ve zeytin tonu (çevre incelemesi, 21 Aralık 2026)

- **Çakıl kuşağı:** büyütülmüş deniz üslerinde (Suda, Marathi, Kyriamadi) beton sahanın (`yards`, §136) çevresine sıkışmış toprak ve çakıl kuşağı boyanır. Genişlik `view3d.json › naval_base.yard_apron` = **22** birim (220 m); dış kenar gürültüyle girintili çıkıntılıdır (`yard_apron_rough` **0,75**: 0 düz, 1 çok girintili) ve zemin `yard_apron_shore` = **0,15** birimin (1,5 m) altına inerken solar, denize taşmaz.
- Neden: arazideki düz üs zemini sahadan geniştir; sahanın çevresinde cetvelle çizilmiş gibi düz, çıplak bir çim şeridi kalıyordu (`docs/OPERATION_CRETE_CEVRE_INCELEMESI.md`). Arazi ve harita paketi değişmedi (kayıtlı görevler geçerli kalır); kuşak, beton sahayla aynı kaplamanın (Decal) parçasıdır.
- **Zeytin tonu:** zeytin yaprağı `727f58` → **`586b44`** (`package_trees.gd › LEAVES`). Eski ton parlak güneşte neredeyse beyaz görünüyordu; yenisi meşeden biraz daha gri bir adaçayı yeşilidir. Daha açık bir gri-yeşil (`869272`) denendi ve bırakıldı: ekranda beyaza kaçtı.
- Yalnız görüntüdür: hedefler, isabet alanları ve bitki yerleşimi değişmez.

## 153. Zeytinlik kenarında seyrek çalılar (çevre incelemesi, 21 Aralık 2026)

- Her zeytinliğin (§150) çevresine o yükseklik kuşağının çalılarından (maki, funda, frigana) dikilir: `terrain_defaults.json › vegetation.groves.edge` = `count` **26**, `reach` **[0,3, 3,0]** (dizinin kenarından dışarı, ağaç aralığı cinsinden; yakında sık, uzakta seyrek), `scale` **[0,8, 1,45]**.
- Neden: zeytinlik çıplak yamaca birden kesiliyordu (`docs/OPERATION_CRETE_CEVRE_INCELEMESI.md`).
- Kenar çalıları ana zar sırasını ilerletmez: ağaçların ve öbür bitkilerin yeri değişmedi (ağaç sayıları aynı; çalı sayısı yaklaşık 125 bin → 150 bin). Yalnız görüntüdür.

## 154. Kıyı şeridi eğime göre (çevre incelemesi, kullanıcı onayı, 21 Aralık 2026)

- Önce: deniz seviyesinden `sand_below_m` (8 m) yüksekliğe kadar her yer, eğime bakılmadan kumdu; dik yamaçların altında da aynı genişlikte açık bir şerit uzanıyordu.
- **Kum:** `tools/maps/girit.json › surface.sand_slope` = **[0,10, 0,28]**: eğim 0,10'un altında kum sınırı 8 m'de kalır, 0,28'in üstünde kum olmaz (arası yumuşak geçiş). Su altı kum kalır.
- **Kıyı kayası:** `surface.shore_rock` = `below_m` **45**, `slope` **[0,16, 0,40]**: 45 m'nin altındaki dik kıyıda (eğim 0,16'dan başlayıp 0,40'ta tam) zemin kaya dokusuna geçer; kaya suya kadar iner.
- Ayarlar isteğe bağlıdır: bulunmayan haritada (Meis) boyama eskisi gibidir.
- Yalnız yüzey boyasıdır (`tools/map/paint.py`): yükseklikler, hedefler, üsler ve bitki yerleşimi değişmedi. `terrain.bin` değiştiği için Girit paketi yeniden mühürlendi; **askıya alınmış Girit görev kayıtları geçersizdir**, kariyer kaydı etkilenmez. Paket önizleme görseli (`preview.png`) §155 ile birlikte yenilendi.

## 155. Sığ su kuşağı kıyının dikliğine göre (çevre incelemesi, kullanıcı onayı, 21 Aralık 2026)

- Önce: turkuaz sığ su kuşağı her kıyıda aynı genişlikteydi (kıyı uzaklığı haritası, yalnız su rengi).
- `tools/maps/girit.json › surface.shelf` = `reach` **5** hücre (bir hücre 4 arazi örneği = 120 m; 600 m), `slope` **[0,06, 0,30]**, `narrow` **52**: kara hücresinin dikliği, 600 m içindeki en yüksek noktanın bu uzaklığa oranıdır. Dik kıyıda kıyı uzaklığı 52 birim ileriden başlar (ölçek: komşu hücre 12); turkuaz kuşak incelir, koyu deniz kıyıya yaklaşır. Yatık kıyı ve koylarda kuşak eskisi gibidir.
- Denenen: `narrow` 70 dik kıyıda açık suyu tümüyle sildi; 52'de ince bir açık şerit kalır.
- Denetim: `narrow` 0 ile yeni hesap eski haritayı verir (hiçbir hücrede fark 12'yi aşmaz).
- Hesap `tools/map/paint.py › shelf` içindedir, boyamayla birlikte çalışır; ayar bulunmayan haritada (Meis) harita olduğu gibi kalır. Yalnız su rengidir; paket yeniden mühürlendi (§154'teki kayıt notu geçerli).

## 156. Patriot PAC-3 bataryası 3B modeli (kullanıcı isteği, 21 Aralık 2026: "resimleri incele ve mevcut grafiği geliştir, 3D olarak çiz"; "PAC-3 birkaç üniteden oluşuyor")

- §120'deki kod çizimi (tek fırlatıcı ve radar, düz kutular) yerine Blender modeli: `tools/blender/patriot_model.py` → `assets/models/ground/patriot.glb`. Kaynak: kullanıcının topladığı görüntüler ve notlar (`Desktop/SavunmaSistemleri/PATRIOT PAC-3`). Model dosyası yoksa eski kod çizimi kullanılır.
- **Birimler** (gerçek ölçek, metre; oyunda 1 m = 2,5 model birimi):
  - İki **fırlatma istasyonu** (M901 yarı römork): önde jeneratör kutusu, döner tabla, 38° kalkık 2 × 2 kanister paketi (6,1 m). Karışık yük: solda iki tekli PAC-2 kutusu (yeşil, yuvarlak kapak), sağda dörder füzeli iki PAC-3 kutusu (bej, dört kare kapak); dört dengeleme ayağı.
  - **Radar seti** (AN/MPQ-65): yarı römorkta cihaz kabini ve 22° geriye yatık anten (büyük yuvarlak ana dizi, altında beş küçük dizi). Oyunda anten ve iki rampa uçağı gördüklerinde yatayda ona döner, temas kesildiğinde son yönlerini korur.
  - **Angajman kontrol istasyonu** (ECS): üç dingilli kamyonda kapalı kabin, klima kutuları, iki kamçı anten.
  - **Güç ünitesi** (EPP): üç dingilli kamyonda iki jeneratör ve dağıtım panosu.
  - **Anten direği grubu** (AMG): üç dingilli kamyonda dikilmiş iki teleskopik direk (12 m), tepelerinde davul antenler.
- **Düzen** (`target_models.gd › PATRIOT_*`): dağınık mevzi (kullanıcı isteği, 21 Aralık 2026: "radar, komuta istasyonu merkezi bir konumda ve füze rampaları farklı lokasyonlarda"). Radar ve kontrol istasyonu ortada, güç ünitesi ve anten direği hemen yanlarında; A rampası sol önde, B rampası sağ yanda, birbirinden ve merkezden uzakta, farklı açılarla. Hepsi düzlenmiş sahanın içindedir (model biriminde yaklaşık ±40; `size_m` 30 değişmedi). Gerçek ölçekli haritada sabit bataryanın mevzisinde ağaç ve çalı dikilmez: yarıçap = görsel boyut × büyütme × `view3d.json › target_visual_scale.site_clear` (0,7; Patriot'ta ~52 birim).
- **Boya:** NATO yeşili; PAC-3 kutuları bej. Yazı, logo ve işaret yoktur.
- **Hasar:** direkler devrilir (1), anten yüzüstü düşer ve A paketi römorka çöker (2), B paketi çöker ve güç ünitesi yanar (3), araçlar yanar (4).
- Yalnız görüntüdür: menzil, can, isabet ve öbür oyun değerleri (§120) değişmedi.
- **Uçuştaki füze (PAC-3 MSE):** Patriot atışında ortak füze yerine kendi biçimi çizilir: ince uzun açık gri gövde, sivri koyu burun, burnun ardında yönelim motorları kuşağı, gövde ortasında dört kısa sabit kanat, kuyrukta çapraz dört kumanda kanadı; motor alevi ve duman izi öteki füzelerle aynıdır. Füze radar direğinden değil **kanister ağzından** çıkar; ayakta kalan fırlatıcılar sırayla atar (A paketi 2., B paketi 3. hasarda devrilir; ikisi de devrilince çıkış noktası eski direk noktasıdır). Çıkış anında kanister ağzında kısa bir parlama ve alev, fırlatıcının çevresinde açık renk duman bulutu görünür. Öteki savunmaların füzesi ve çıkış noktası değişmedi. Yalnız görüntüdür.

## 157. Çok alçak uçuş kademesi: 500 m (kullanıcı kararı, 21 Aralık 2026: "500 m'lik bir çok alçak seviyesi belirleyelim")

Kademeler dörde çıktı (`data/view3d.json › altitudes`): **Çok alçak** 500 m, **Alçak** 1000 m, **Orta** tavanın yarısı, **Yüksek** tavan. §42'deki üç kademeli düzenin altına bir kademe eklendi; öteki kademelerin değerleri değişmedi.

| Kademe | Gösterge | Sahne yüksekliği (eski haritalar) | Savunmanın fark etme menzili | Sensör menzili | Silah menzili |
|---|---|---|---|---|---|
| Çok alçak | 500 m | 30 | %55 | %50 | %45 |
| Alçak | 1000 m | 60 | %70 | %65 | %60 |
| Orta | tavan / 2 | uçağa göre | %85 | %85 | %85 |
| Yüksek | tavan | uçağa göre | %100 | %100 | %100 |

- **Yükseklik deniz seviyesinden ölçülür**, arazinin üstünden değil. Gerçek ölçekli haritada (§122) sahne yüksekliği göstergedeki metredir (Girit'te 500 m = 50 birim).
- **Arazi payı değişmedi** (`terrain_clearance` 28 birim): uçak öndeki arazinin bu kadar üstünde kalır. Girit'te Çok alçak kademe yalnız deniz üstünde ve 220 m'den alçak arazide tutulur; daha yüksek arazide uçak kendiliğinden tırmanır.
- **Kalkış kademesi Alçak'tır** (`start_altitude` 1): uçak eskisi gibi 1000 m'ye çıkar, Çok alçağa oyuncu iner (Q). İnişten sonra yine Alçak seçilir. Üsse dönüş (meydan turu) yüksekliği Alçak kademeye göredir; değişmedi.
- **Çarpanlar kademeler arasında ara değerlenir** (§55): 750 m'de iki kademenin ortası uygulanır. Bu yüzden kalkış ve inişte 1000 m'nin altındaki çarpanlar eskisinden düşüktür (önceden Alçak değerinde sabitti).
- **Hedef penceresi** eskisi gibi Orta ve üstünde açılır (`target_window.min_level` 2). "Alçaktan atışta menzil kısalır" uyarısı Alçak ve Çok alçakta, "dağların arkasına in" ipucu Orta ve üstünde gösterilir. Hazırlık ekranındaki alçak/yüksek erişim satırı Alçak (1000 m) ve tavana göredir.
- **Görev kaydı:** kayıt kademe sayısını da saklar; üç kademeli eski kayıttaki numara bir kaydırılır, askıdaki görev aynı kademede açılır.
- Kademe adları dil dosyasındadır (`data.altitude.0–3.name`).

## 158. S-300 PMU1 bataryası 3B modeli (kullanıcı isteği, 22 Aralık 2026: "S-300'ü geliştirelim")

Kaynak: kullanıcının topladığı görüntüler ve notlar (`Desktop/SavunmaSistemleri/S-300`); yalnız ölçü ve biçim alındı. Model `tools/blender/s300_model.py` → `assets/models/ground/s300.glb` (863 parça, ~21,5 bin yüz). Dosya yoksa eski kod çizimi kullanılır.

- **Birimler** (gerçek ölçek, metre):
  - Dört **fırlatma aracı** (5P85SE): dört dingilli MAZ-543M (11,6 m), motorun iki yanında ayrı kabinler, cihaz kabı ve güç ünitesi. Atış düzeninde dört kanister (7,8 m, çap 1 m) aracın arkasında dik durur, tabanları yere dayanır; kaldırma kolu ve iki piston.
  - **Angajman radarı** (30N6E1): aynı şaside cihaz kabini ve arkada dönen anten kabini; üstünde 28° geriye yatık düz faz dizisi. Oyunda anten uçağı görünce yatayda ona döner.
  - **Arama radarı** (64N6E): yarı römorkta dönen kabin ve iki yüzlü büyük dizi; sürekli döner.
  - **Komuta aracı** (54K6E): aynı şaside uzun kapalı kabin, klima kutuları, kamçı antenler, veri bağı direği.
  - **Alçak irtifa radarı** (76N6, 40V6M direğinde): yarı römork tabanında 24 m kare kesitli kafes direk, gergi halatları, tepede platform, verici kabini ve üst üste iki düz anten. Anten oyunda dönmez.
- **Düzen** (`target_models.gd › S300_*`): dağınık mevzi; radarlar ve komuta ortada, fırlatma araçları dört köşede. Düzlenen saha bunun için büyütüldü (`air_defense.json › s300 › visual.size` 64, `size_m` 40; §127). Mevzideki paket bitkileri temizlenir (§156).
- **Boya:** Rus yeşili; yazı, logo ve işaret yoktur.
- **Hasar:** arama radarı durur ve düşer, kafes direk devrilir (1), angajman anteni öne yatar ve A, D kanisterleri araçlarının üstüne devrilir (2), B, C kanisterleri devrilir ve komuta aracı yanar (3), araçlar yanar (4).
- **Atış:** füze sırayla sağlam fırlatma araçlarının kanister tepesinden **dik** çıkar, yolu yay çizer; çıkış alevi ve dumanı yukarı doğrudur (§156'daki efekt). Uçuştaki füze 48N6E biçimindedir: kalın uzun gri gövde, uzun açık renk sivri burun, iki koyu kuşak, kuyrukta dört küçük kanat.
- Yalnız görüntüdür: menzil, can, isabet ve öbür oyun değerleri (§120) değişmedi.
- **Bilinen eksik:** kanister kapakları açılmaz; araçlar tek zemin yüksekliğinde durur.
- **Denetim:** `tests/test_ground_kit.gd`, `tests/test_mission3d.gd`.
- **Kanister kapakları** (ek, kullanıcı: "1, 2, 3 sırası ile yapalım"): her kanisterin kapağı ayrı parçadır. Atışta sıradaki kanisterin kapağı fırlar ve füze o kanisterin ağzından çıkar; açık ağız karanlık görünür. Araçlar sırayla, her araçta kanisterler çapraz sırayla atar; Kapak yukarı ve yana fırlar, 1,4 sn sonra kaybolur. Bir araç dört kanisterini atınca 45 sn (oyun zamanı) sonra yeniden dolar, kapakları kapanır; dolu kanisteri kalan araç öne geçer. Bu yalnız görüntüdür: atış kuralını (aralık 16 sn) etkilemez, bütün kanisterler boşken de atış sürer. Süreler `view3d.json › canister`. Kayıtta tutulmaz: görev yeniden açılınca kapaklar kapalıdır.

## 159. Girit serbest uçuşunda bütün yer ve deniz unsurları etkin (kullanıcı kararı, 22 Aralık 2026: "tüm yapı aktif olsun, tüm yer ve deniz araçları")

- Girit · Serbest uçuş (`content/girit_recon_v2`) artık Girit Harekâtı'ndaki bütün unsurlarla açılır: 33 üs parçası hedefi, 5 gemi (uçak gemisi, iki fırkateyn, iki korvet) ve 7 kara savunması (Patriot, S-300, 5 Tor-M1). Hepsi etkindir: savunmalar ve gemiler kilitlenir ve ateş eder, hedefler vurulabilir.
- **Paket biçimi:** `mode: "free_flight"` görevinde `targets`, `ships`, `defenses` isteğe bağlıdır (biçim §115, §123, §127 ile aynı). Verilmezse görev eskisi gibi boş haritadır.
- **Puansızdır:** görev sayacı, ödül ve geçmiş kaydı yoktur; hasar bir sonraki uçuşa kalmaz (harekât dünyası `world_id` kullanılmaz); uçak kaybı ve harcanan mühimmat kariyere işlenmez (§104).
- İki paketteki liste aynıdır; harekâta eklenen birim serbest uçuşa da elle eklenir.
- Ana menüdeki harita gezgini (§119) değişmedi: orada birim yoktur.
- **Denetim:** `tests/test_mission_center.gd`.

## 160. Harekâtı Sıfırla (kullanıcı kararı, 22 Aralık 2026: "Harekâtı sıfırla düğmesi koyalım")

- Girit Harekâtı'nda hasar kalıcıdır (§115): yıkılan hedef ve batan gemi sonraki sortilerde de öyle görünür. Görev Merkezi'nde harekât seçiliyken "Göreve Hazırla"nın altında **Harekâtı Sıfırla** düğmesi vardır; onay penceresinden sonra harekâtın kalıcı dünya kaydı (`save.json › worlds › <world_id>`) silinir.
- **Sonuç:** bütün hedefler, gemiler ve savunmalar sağlam ve ilk yerlerinde döner; keşfedilen alanlar kapanır. Gün, kredi, filo, mühimmat stoğu, görev geçmişi ve öteki bölgeler değişmez. Geri alınamaz.
- **Kapalı olduğu durumlar** (gerekçe düğmede yazar): sıfırlanacak kayıt yoksa (harekâtta hiç sorti yapılmamış ya da yeni sıfırlanmış); askıda bir görev varsa (önce göreve devam edilir ya da görev bırakılır).
- Yalnız içerik paketinden gelen ve kalıcı dünyası olan görevlerde görünür; çekirdek bölgelerde (Sınır, Liman, Havza) ve serbest uçuşta yoktur.
- Komut `scripts/ui/operation_reset.gd`; ekran durumu doğrudan değiştirmez. **Denetim:** `tests/test_mission_center.gd`.

## 161. S-300 bataryasını koruyan birlikler (kullanıcı kararı, 22 Aralık 2026: "S-300 bataryasını koruyan tank, top ve piyade tümenleri coğrafi olarak uygun noktalara yerleştirelim")
- S-300 mevziinin [10140, 5260] çevresinde yedi birlik vardır. Deniz mevziin kuzeyindedir; birlikler kıyı düzlüğüne ve güneydoğudaki yumuşak eğimli araziye konmuştur, sarp yamaçlar boş bırakılmıştır.

| Kimlik | Tür | Konum | Yön | Görev |
|---|---|---|---|---|
| `s300_tanks_w` | Tank bataryası | [9800, 5330] | 350° | Batıdaki kumsal ve Suda yönü |
| `s300_tanks_e` | Tank bataryası | [10620, 5500] | 10° | Doğu kıyı yaklaşması |
| `s300_guns_1` | Topçu bataryası | [10440, 5680] | 0° | Geride, körfeze ateş desteği |
| `s300_guns_2` | Topçu bataryası | [10590, 5860] | 5° | Geride, yüksekte ikinci batarya |
| `s300_infantry_n` | Piyade mevzii | [10390, 5320] | 15° | Mevziin doğusunda kıyı sırtı |
| `s300_infantry_w` | Piyade mevzii | [10020, 5440] | 345° | Mevziin güneybatısı |
| `s300_infantry_s` | Piyade mevzii | [10230, 5500] | 0° | Mevziin güneyi, topçu ile arası |

- **Vurulabilir hedeftir (§162).** Tank ve topçu ateş etmez; piyade mevziinde Stinger vardır (§163).
- **Piyade mevzii** yeni türdür (`infantry_position`): dört toprak siper, iki zırhlı araç, iki kamyon, mühimmat sandıkları, kamuflaj ağı ve çevrede dolaşan 16 asker (`view3d.json › scenery › infantry_position`; askerler `view3d.json › soldiers` ayarlarıyla, `soldier_group.gd`).
- **Paket biçimi:** görev paketinde isteğe bağlı `scenery` listesi; her öğe `id`, `kind` (`tank_battery`, `artillery_battery`, `infantry_position`), `position`, `facing_deg`; isteğe bağlı `target_id` (§162); en çok 32 (`content_packages.gd › _scenery`). Harekât ve serbest uçuş paketlerinde aynı liste vardır.
- Birliklerin oturduğu alan düzlenir ve paket haritasındaki ağaçlar oradan kaldırılır. Sisle kapalıyken görünmezler (§93).
- Kabul: `tests/test_girit_defenses.gd` (sayılar, karada, çakışma yok, askerler).

## 162. Koruma birlikleri gerçek hedef (kullanıcı kararı, 22 Aralık 2026: "koruma birliklerini gerçek hedef yapalım")
- §161'deki yedi birlik artık görev hedefidir: kilitlenir, vurulur, puan verir (hedef başına §2 puanı), harekâtta hasarı kalıcıdır ve öteki sabit hedefler gibi günde %15 onarılır (§123). Girit Harekâtı **45 hedef** olur (38 + 7); serbest uçuşta da vurulabilirler (puansız, §159).
- Tank ve topçu bataryaları **ateş etmez** (gerçeklik: tank ve obüs uçağa ateş edemez). Piyade mevzilerinde omuzdan atılan füze vardır (§163).

| Hedef (`ground_targets.json`) | Can | Boy | Tek tek vurulan araçlar |
|---|---|---|---|
| ~~`tank_battery` Tank bataryası~~ | — | — | §166 ile kalktı: her tank ayrı hedef (`tank`, 30) |
| ~~`artillery_battery` Topçu bataryası~~ | — | — | §166 ile kalktı: her obüs ayrı hedef (`howitzer`, 30) |
| `infantry_position` Piyade mevzii | 90 | 110 m | 2 zırhlı araç |

- **Hasar görüntüsü:** can düştükçe araçlar sırayla yanar (kararır, süspansiyonu çöker, yana yatar); hasar 2. kademeden sonra duman çıkar. İmha edilen piyade mevziinde asker kalmaz. Siperler, kamyonlar, sandıklar ve ağ yerinde kalır.
- **Paket:** birliğin `scenery` kaydına `target_id` yazılır; yükleyici hedef kaydını kendisi üretir (parça yolu `field/units/<kimlik>`). `target_id` yazılmamış birlik §93'teki gibi yalnız görüntüdür; çekirdek haritalardaki bataryalar değişmedi.
- Haritadaki işaret: baklava (`target_marks › icons › units`).
- Kabul: `tests/test_girit_defenses.gd`, `tests/test_girit_strike.gd` (45 hedef), `tests/test_mission_center.gd`.

## 163. Piyade mevziinde omuzdan atılan füze: FIM-92 Stinger (kullanıcı kararı, 22 Aralık 2026: "push et, sonrasında 1, 2")
- Her piyade mevziinde (S-300 çevresinde üç, Kastelli ve Tympaki'de ikişer; §164) bir Stinger timi vardır (Yunan kara kuvvetlerinin kullandığı sistem). Gemilerdeki savunmayla aynı kuraldır (§67): mevziin parçasıdır, ayrıca vurulamaz, hedef ya da ödül değildir; mevzi **%50 canın altına** düşünce susar ve geri açılmaz.

| Savunma (`air_defense.json`) | Gerçek menzil / irtifa | Oyun menzili | Girit'te | Tavan | Algılayıcı | Atış aralığı | İsabet | Hasar | Kilit |
|---|---|---|---|---|---|---|---|---|---|
| `stinger` FIM-92 Stinger | 4,8 km / 3,8 km | 283 | 480 birim | 3.800 m | kızılötesi | 10 sn | %45 | 25 | 2,5 sn |

- **Etkisi:** S-300'den kaçmak için alçalan uçak (§127 kapsama ölçümü) bataryanın çevresinde Stinger menziline girer; 3.800 m'nin üstünde Stinger ulaşamaz ama orada S-300 görür. Kızılötesi olduğu için düşük radar izi ve yavaş uçuş indirimi işlemez (§55, §131); yağmur isabeti düşürür.
- Kilitlenen Stinger mevzii görünür yapar (§131). Füze **nişancının** omzundaki fırlatıcıdan çıkar: mevziin önünde ayakta duran, öteki askerlerle aynı modelde bir asker; omzunda 1,5 m'lik fırlatma tüpü 35° yukarı bakar, asker uçağa döner. Mevzi susunca nişancı da kalkar. Ölçüler `view3d.json › scenery › infantry_position › gunner`; çizim `scenery_view.gd`.
- Tanım `ground_targets.json › infantry_position › onboard_defense`. Kabul: `tests/test_girit_defenses.gd`.

## 164. Kastelli ve Tympaki çevresinde koruma birlikleri (kullanıcı kararı, 22 Aralık 2026: "1, 2 yapalım")
- İki hava üssünün çevresine dörder birlik eklendi; hepsi §162'deki gibi vurulabilir hedeftir, piyade mevzilerinde Stinger vardır (§163). Girit Harekâtı **53 hedef** olur (45 + 8); toplam 15 birlik. (§166 ile 77 hedef.)
- Yerler arazi ölçülerek seçildi: Kastelli'de doğu dağlıktır, düzlük batıda ve güneydedir; Tympaki'de deniz batıdadır, düzlük güneyde ve doğudadır.

| Kimlik | Tür | Konum | Yön | Görev |
|---|---|---|---|---|
| `kastelli_tanks_w` | Tank bataryası | [18770, 7010] | 270° | Batı düzlüğü, Tor-M1'in güneyi |
| `kastelli_guns_s` | Topçu bataryası | [18830, 7490] | 0° | Üssün güneybatısında geride |
| `kastelli_infantry_n` | Piyade mevzii | [18830, 6680] | 0° | Kuzeybatı yaklaşması |
| `kastelli_infantry_s` | Piyade mevzii | [19130, 7280] | 180° | Pistin güney ucu |
| `tympaki_tanks_s` | Tank bataryası | [14230, 8660] | 250° | Üssün güneyinde kıyıya dönük |
| `tympaki_guns_e` | Topçu bataryası | [14980, 8620] | 270° | Doğu düzlüğünde geride, denize dönük |
| `tympaki_infantry_n` | Piyade mevzii | [14450, 8130] | 0° | Pistin kuzeydoğusu |
| `tympaki_infantry_s` | Piyade mevzii | [14680, 8590] | 200° | Güneydoğu, topçu ile üs arası |

- Suda Hava Üssü ve deniz üslerine birlik konmadı (Suda'yı Patriot, iki Tor-M1 ve filo korur).
- Kabul: `tests/test_girit_defenses.gd` (üs başına sayılar, karada, kaplama dışında, birbirine ve savunmalara girmez), `tests/test_girit_strike.gd` (53 hedef).

## 165. Tank tipleri: M60A3, Leopard 2A4, M1A2 Abrams (kullanıcı kararı, 22 Aralık 2026: "Kara araçlarındaki tankları M60, Leopar ve Abrams tankları ile değiştirelim")

- Eski tek tank modeli kalktı; yerine üç tip geldi (`tools/blender/armor_model.py` → `assets/models/ground/armor.glb`, düğümler `TankM60`, `TankLeopard`, `TankAbrams`; `unit_meshes.gd` türleri `tank_m60`, `tank_leopard`, `tank_abrams`).
  - **M60A3:** yüksek gövde, yuvarlak döküm kule, büyük komutan kubbesi, 105 mm top.
  - **Leopard 2A4:** köşeli, dik yüzlü kutu kule, 120 mm top.
  - **M1A2 Abrams:** alçak ve geniş kule, boydan boya yan etekler, 120 mm top.
- Bir bataryadaki dört tank aynı tiptir. Görev paketinde tank bataryasına isteğe bağlı `tank` alanı yazılır (`leopard`, `m60`, `abrams`; `content_packages.gd › TANK_TYPES`); yazılmazsa bataryalar sırayla Leopard, M60, Abrams olur (eski görevlerdeki süs bataryaları dahil).
- Girit: `s300_tanks_w` Leopard 2A4, `s300_tanks_e` M1A2 Abrams, `kastelli_tanks_w` M60A3, `tympaki_tanks_s` Leopard 2A4.
- Hedef etiketinde tip adı yazar ("Tank · Leopard 2A4"); adlar `data/view3d.json › scenery › tank_names`.
- Gerçeklik notu: Yunanistan M60A3 ve Leopard 2A4 kullanmıştır; M1A2 Abrams kullanmaz, kullanıcı kararıyla eklendi.
- Tipler yalnız görünüştür; üçünün de sağlamlığı aynıdır (§166).

## 166. Her tank ve her obüs ayrı hedef (kullanıcı kararı, 22 Aralık 2026: "Her bir tank ve top tek bir Cirit ile disable edilebilecek şekilde hedef olarak yapalım")

- Tank ve topçu bataryası artık tek hedef değildir: bataryadaki **dört tankın ya da dört obüsün her biri ayrı hedeftir**. §162'deki `tank_battery` ve `artillery_battery` hedef türleri kalktı; yerlerine `tank` ve `howitzer` geldi (`data/ground_targets.json`).

| Hedef türü | Sağlamlık | Boy (`size_m`) |
|---|---|---|
| `tank` Tank | 30 | 10 m |
| `howitzer` Kundağı motorlu obüs | 30 | 12 m |

- **Tek Cirit:** Cirit hasarı 30'dur (`data/munitions.json`), yani isabet eden tek Cirit bir tankı ya da obüsü devre dışı bırakır. Cirit'in isabet olasılığı %85 olduğundan ıskalayabilir; isabet garantisi yoktur.
- Hedef kimliği `<birlik>_<1..4>` (örnek `s300_tanks_w_3`), parça yolu `field/units/<birlik>/<sıra>`; yeri batarya dizilişinden hesaplanır (`content_packages.gd › _unit_targets`, diziliş `data/view3d.json › scenery`). Vurulan araç yanar, yanındakiler sağlam kalır.
- Bataryadaki zırhlı araç, kamyon ve tanker artık hedef değil, süstür. Piyade mevzii değişmedi: tek hedef (90), Stinger'ı ile (§163).
- Girit Harekâtı **77 hedef** olur: 8 batarya × 4 araç = 32 hedef, eski 8 batarya hedefinin yerine (53 − 8 + 32). Paket biçimi değişmedi: bataryada `target_id` `tank` ya da `howitzer` yazılır.
- Kabul: `tests/test_girit_defenses.gd` (19 hedef S-300 çevresinde, tek araç tek model, tek Cirit, komşu sağlam), `tests/test_girit_strike.gd` (77 hedef, 84 nesne), `tests/test_target_marks.gd` (Kastelli 17 işaret).

## 167. Oynanış testi düzeltmeleri (kullanıcı kararı, 22 Aralık 2026: "hepsini sırası ile düzelt")

Oyun baştan sona oynanarak bulunan 24 eksik için yapılanlar. Savaş kuralı ve denge sayısı değişmedi; aşağıdakiler arayüz, görünüm ve bir yardımcı kuraldır.

- **Kilitli paket görevi:** kart "Önce: eğitimler n/6", ayrıntı "Önce 6 eğitimin hepsini tamamla (n/6). Sıradaki: …" yazar. Önce yalnız sıradaki eğitimin adı yazıyordu.
- **Hava savunma kapsaması:** örtünün saydamlığı `data/view3d.json` › `coverage_alpha` = **0,025** (önce kodda 0,16). Parlak kırmızı koyu arazinin üstünde doğrusal renk uzayında karıştığı için 0,06 bile araziyi turuncuya boyuyordu.
- **Uçak düşünce kamera:** takip kamerası düştüğü noktaya döner, yukarıdan bakar (`chase_camera.wreck`: eğim 40°, uzaklık ×2,4). Düşen uçağın eylem düğmeleri gizlenir.
- **Savunma ateşi bildirimi:** atan sistemin adı, hasar ve kalan can yazılır ("Tor-M1 isabet etti: −30 (araç canı 70/100)"); ıskada isabet şansı yazılır. Görünmeyen savunma "Bilinmeyen savunma" diye geçer.
- **Ateş altında yavaşlama:** oyun 1×'ten hızlıyken uçağa ateş açılırsa hız 1×'e iner ve bildirilir; `data/game_settings.json` › `ui_settings.slow_under_fire_seconds` = **90** sn boyunca yeniden indirilmez (oyuncu hızı geri açabilsin).
- **Rota uyarısı:** hareket emrinin vardığı nokta bilinen bir savunmanın menzilindeyse uyarı yazılır. Emir yine uygulanır.
- **Sorti sonu:** kalıcı harekâtta (Girit) uçak kaybı ya da yakıt bitimi "GÖREV BAŞARISIZ" değil **"SORTİ SONA ERDİ"** başlığıyla gösterilir; harekât sürer. Yedek uçak penceresi gösterildiyse sonuç ekranı enkaz beklemesi olmadan açılır.
- **Hedefe atış düğmesi:** bilgi penceresi açık hedefe **R** tuşu ya da penceredeki "Ateş et (R)" düğmesiyle atılır. Düğme yalnız mühimmat seçiliyken ve hedef sağlamken görünür. Sağ tık çalışmaya devam eder.
- **Büyük harita (J):** arazi eğim gölgeli çizilir; üs ve tesis adları, savunmaların adı ve menzili (km), ana üs, açıklama kutusu ve ölçek çubuğu vardır. Yazılar üst üste binmeyecek biçimde yerleşir.
- **Görev hazırlığı:** uzun görev açıklaması kaydırılan kutuda durur (en çok 104 piksel), zorluk düğmeleri 720p'de ekranda kalır. Mühimmat menzili "alçak … / yüksek … km" diye yazılır.
- **Görev içi hangar:** mühimmat satırı hasarı ve güdümü de yazar. Yedek uçak onayından sonra pencere yeniden açılmaz.
- **Hız birimi:** Türkçe metinlerde "km/s" yerine "km/sa" (saatte kilometre). Değer değişmedi.
- **Etiketler:** hedef etiketi modelin hemen üstünde durur (boyun 1,05 katı; önce 1,45); etiketler arası boşluk 10 piksel (önce 4).
- **Pist:** lastik izleri ince (0,3–0,8 m) ve soluktur, uçları kademeli açılır. Önce kalın kutular bloklu gölge gibi görünüyordu.
- **Ana menü ve uçak önizlemesi:** küçük sahneler tam çözünürlükte ve kenar yumuşatmalı çizilir (görev içi `render_scale` uygulanmaz). Hangar zeminindeki mavi kılavuz lambaları küçültüldü (0,26 m).
- **Yardım (H):** çizgilerin renk açıklaması eklendi (yeşil: seçili mühimmat menzili, soluk beyaz: öteki mühimmatlar, turuncu: asgari menzil, mavi: sensör ve kamera, kırmızı: savunma kapsaması). J ve U'nun yalnız gerçek ölçekli haritada olduğu yazılır.
- **Hız ve irtifa göstergesi (kural değişmedi):** hız gerçek seyir hızıdır, yol sıkıştırılmış sürede alınır; irtifa gerçektir, yapılar ve araçlar büyütülerek çizildiği için uçak yere yakın görünür. İkisi de yardım metninde açıklanır.
- **Sürüm:** `project.godot` › `config/version` = 2.0.0 (önce 0.8.0).
- Değiştirilmeyenler: görev merkezi ilk açılışta sıradaki açık harekâtı seçer (bulgu test aracının yanlış tıklamasıydı); "Sınır Bölgesi" ve "Kıyı ve Liman" güncel kariyer seviyeleridir; sonuç ekranındaki tohum satırı kalır; düşen uçak için enkaz modeli yoktur.

## 168. Girit tam oynanış testi bulguları (kullanıcı isteği, 22 Aralık 2026: "eksiklikleri gider, Girit haritasında full test yap")

Girit Harekâtı gerçek pencerede, 5× hızda, otomatik test oyuncusuyla iki kez baştan sona oynandı. Düzeltilenler:

- **Pistte atış yok:** uçak yerdeyken ya da kalkış / iniş koşusundayken mühimmat bırakılmaz. Atış emri kabul edilir, "… kalkıştan sonra atılacak" yazılır ve uçak havalanınca atılır. Önce SOM-J pistten atılabiliyordu. Kural yalnız 3D görev sahnesindedir (`mission_scene_3d.gd › _on_runway`); isabet ve menzil hesabı değişmedi.
- **İrtifa uygun değil bildirimi:** atış emri verildiğinde engel irtifaysa "Bu irtifadan atılamaz: yüksekliğini değiştir" yazılır. Önce "atış menziline gidiliyor" yazıyor, uçak hedefin çevresinde boşuna dönüyordu.
- **Ara verilen harekât:** sonuç ekranında "HAREKÂTA ARA VERİLDİ" başlığı sarı ve bilgi simgesiyle gösterilir (önce kırmızı çarpı). "SORTİ SONA ERDİ" de aynı simgeyi kullanır.
- **Yardım penceresi:** metin 760 piksel genişlikte sarılır, pencere ekran yüksekliğinin en çok %82'sini kaplar, fazlası kaydırılır (720p'de başlık ve son satırlar kesiliyordu).
- **Büyük harita:** aynı yerdeki aynı tür savunmalar tek satırda "×n" ile yazılır; dairesi haritanın üstünden taşan savunmanın yazısı sistemin yanında durur.
- **Pist lastik izleri:** koyuluk açık tonlu döşemeye göre ölçülür (önce koyu taban rengine göre ölçüldüğü için izler hep belirgindi).

Denge gözlemleri (sayı değiştirilmedi, karar kullanıcıda):

- SOM-J erişimi (yaklaşık 151 km) S-300 menzilini (150 km) 1 km aşıyor; S-300 (can 130) ve Patriot (can 120) tek SOM-J (hasar 200) ile, menzil dışından, ilk dört dakikada imha edilebiliyor.
- İkisi düştükten sonra Akıncı Yüksek kademede (12.200 m) Tor-M1 (tavan 6.000 m) ve Stinger'ın üstünde kalıyor: 150 oyun dakikasında 9 sorti, 46 imha, tek isabet, kayıp yok.
- Ters oynanış: 1.000 m'de Kastelli üstünde Stinger Akıncı'yı beş isabetle düşürdü; S-300 sağken yüksekten kalkan üç yedek uçak ada ortasına varmadan vuruldu.

## 169. Hedef çerçevesinin rengi ve otomatik mühimmat seçimi (kullanıcı kararı, 22 Aralık 2026: "hedef atış menzili dışında ise çerçeve kırmızı, değilse yeşil olsun; hedef menziline göre en uygun füze tipi otomatik seçilsin")

**Çerçeve rengi** (yalnız görünüm; `data/view3d.json` › `target_marks.state_colors`). Hedef işareti, saldırılan hedefin köşeli nişangahı ve ekran kenarındaki yön oku atış durumunun rengini alır:

| Durum | Renk | Anlamı |
|---|---|---|
| `ready` | yeşil (5fe08a) | şu an atılabilir |
| `out_of_range` | kırmızı (ff5a47) | menzil dışı: yaklaşmak gerekir |
| `blocked` | sarı (ffc04d) | menzilde, ama başka engel var: irtifa uygun değil, çok yakın, kamera menzili dışı, görüş hattı yok, yanlış taraf |
| `none` | açık gri (d8dde2) | uçakta mühimmat yok |

Durum, o hedef için seçilecek mühimmata göre hesaplanır (elle seçimde seçili mühimmata göre) ve `data/game_settings.json` › `targeting.state_refresh_frames` = **12** karede bir yenilenir.

**Otomatik seçim** (`scripts/systems/munition_choice.gd`). Atış emrinde (sağ tık, R, "Ateş et") ve hedef bilgisi açılırken uçaktaki mühimmatlar arasından biri seçilir:

1. Hasarı hedefin kalan canının `targeting.overkill_factor` = **4** katından büyük olan mühimmat israf sayılır ve ayrılır (30 canlı tanka 200 hasarlı SOM-J harcanmaz). Uçakta başka mühimmat yoksa o da kullanılır.
2. Şu an atılabilenler içinde hedefi tek atışta imha etmeye yeten **en ucuzu** seçilir (eşitlikte az yuva tutan, sonra az hasarlı).
3. Atılabilenlerin hiçbiri yetmiyorsa **en hasarlısı** seçilir (eşitlikte ucuz olan).
4. Hiçbiri şu an atılamıyorsa **en uzun erişimlisi** seçilir; uçak ona göre yaklaşır.

- **Elle seçim önceliklidir:** oyuncu mühimmat düğmesine basarsa seçimi, o sırada saldırdığı ya da bilgisini açtığı hedef için (yoksa vereceği ilk emrin hedefi için) korunur. Başka bir hedefe emir verince otomatik seçim döner.
- **Kapatılabilir:** Ayarlar › HUD › "Otomatik mühimmat seçimi" (varsayılan açık; `options.json` › `auto_munition`). Kapalıyken çerçeve yalnız seçili mühimmata bakar.
- İsabet, hasar, menzil ve zar kuralları değişmedi; seçim yalnız oyuncunun yapacağı tıklamayı yapar. Bilgi açılırken seçim değişirse "Otomatik seçim: …" yazılır.
- Mühimmat düğmeleri: seçim kodla değişince yalnız seçili düğme basılı görünür (önce iki düğme birden basılı kalabiliyordu).
- Kabul: `tests/test_munition_choice.gd` (17 kontrol).

## 170. Uçak gemisi: Ford sınıfı model, ESSM dikey fırlatma ve RAM yakın savunma (kullanıcı kararı, 22 Aralık 2026: "uçak gemimizi iyileştirelim, detaylandıralım; dikey atış füzeleri ve yakın savunma füzelerini de ekleyelim")

**Model** (`scripts/view3d/ship_models.gd › build_carrier`, yalnız görünüm; kaynak: USS Gerald R. Ford fotoğrafları ve çizimleri). Boy 330 m değişmedi.

- Su hattı gövdesi uçuş güvertesinden dardır (41 m'ye 78 m); borda güverte kenarına doğru dışa açılır, başta balb vardır.
- Uçuş güvertesi su hattından ~20 m yukarıdadır; iskelede açılı iniş pisti (kenar, orta ve emniyet çizgileri, üç tutma teli).
- Dört mancınık (ikisi başta, ikisi açılı pistte) ve jet egzoz saptırıcıları; üç güverte kenarı asansörü (ikisi sancakta adanın önünde, biri iskele kıçta) ve altlarında hangar ağızları.
- Ada küçüktür ve kıça yakındır (boyun ~%70'i): sabit radar panelleri, köprüüstü camı, direk, radomlar ve döner radar.
- Güvertede 15 jet, bir erken uyarı uçağı ve bir helikopter park halindedir (hedef değildir).
- Bordada dört silah sponsonu: iki ESSM dikey fırlatma bloğu (2 × 4 hücre), iki RAM lançeri, üç yakın savunma topu (top yalnız görüntüdür).

**Savunma.** Uçak gemisi artık iki savunma taşır (`data/ground_targets.json › carrier`): `onboard_defense` ESSM (`sea_sparrow`, `mount: vls`) ve `onboard_extra` RAM (`ram`, `mount: launcher`). Değerler §123'teki tablodan değişmedi; yalnız uçak gemisine ESSM eklendi:

| Savunma | Menzil | Tavan | Güdüm | Atış aralığı | İsabet | Hasar | Kilit |
|---|---|---|---|---|---|---|---|
| ESSM | ≈19 km | 15.000 m | radar | 14 s | %45 | 35 | 4 s |
| RAM | ≈10 km | 5.000 m | kızılötesi | 8 s | %50 | 30 | 2 s |

- İki savunma ayrı ayrı kilitlenir ve ateş eder; ikisi de gemiyle gider ve geminin canı %50'nin altına inince susar. Ayrıca vurulamazlar (§67).
- `onboard_extra` yalnız `own: true` olan gemilerde okunur; ek savunmanın kimliği `<gemi>_defense_2` biçimindedir. Geminin `onboard_defense` alanı ilk (uzun menzilli) savunmadır; radar ekranındaki daire ona aittir. Hedef bilgisinde her savunma ayrı satırdır.
- ESSM, uçağa yakın taraftaki hücreden dikey çıkar; RAM yakın taraftaki lançerden çıkar.
- Sonuç: Yüksek kademede (12.200 m) uçan uçak artık uçak gemisinin 19 km yakınında ESSM menzilindedir (önceden yalnız RAM vardı, tavanı 5.000 m).
- Gerçeklik notu: Ford sınıfında ESSM dikey hücreden değil Mk 29 kutu lançerinden atılır; kullanıcı isteğiyle dikey fırlatma hücresi olarak modellendi.

**Kabul testi:** `tests/test_girit_fleet.gd` (iki savunma, menzil ve tavan, çıkış noktaları, model ölçüsü, hasarda susma).

## 171. Girit: kara birliklerine yollar ve yol köprüleri (kullanıcı kararı, 23 Aralık 2026: "yer üniteleri arasında yol ve köprüleri ekleyelim; köprüler hedef olabilir; yol ve köprüler geniş olsun")

**Yollar** (yalnız görüntü, §147'nin devamı).
- Genişlik 1,6 → **5 birim (50 m)** (`terrain_defaults.json › vegetation.service_road.width`). Ölçek gerçek değildir: araçlar ve birlikler de büyütülmüş çizildiği için yol onlarla orantılıdır.
- Her kara birliği (tank ve topçu bataryası, piyade mevzii) ve S-300 mevzii yola bağlıdır: 15 yeni kol. Kollar her kümede en kısa ağaçla seçildi (S-300 kümesi Souda–Kastelli ana yoluna, Kastelli ve Tympaki birlikleri üs kapısındaki yola bağlanır) ve `tools/maps/girit.json › roads.links` içinde "birlik …" adıyla durur.
- `tympaki_infantry_n` üs alanının içinde ve ana yolun kenarındadır; ayrı kolu yoktur. Kyriamadi adacığında yol yoktur (§147).

**Köprüler.** Ana yolların vadi geçişlerinde köprüler vardır (ilk sürümde 8; güzergâh düzleştirilince 7 oldu, güncel liste §173'tedir; aşağıdaki tablo ilk sürümündür).
- Yerleri `tools/map/roads.py` bulur (`roads.bridges`): yolun 4 nokta arayla (≈480 m) iki ucu düz bir tabliyeyle bağlanır; altındaki arazi en az 24 m aşağıda, iki uç arasındaki kot farkı en çok 30 m, köprüler arasında yol boyunca en az 150 nokta (≈18 km) olmalıdır. Sonuç `tools/maps/girit_bridges.json` dosyasına yazılır ve görev paketlerinin (`girit_strike_v1`, `girit_recon_v2`) `scenery` listesine `kind: "bridge"` olarak işlenir: `{id, kind, position, facing_deg, span, target_id}`.
- Yol köprünün iki yakasında ayrı parçalara bölünür; tabliyenin altında yol çizilmez (5 ana yol + 15 kol, köprülerde bölününce 28 parça; tünellerle birlikte 35, §172).

| Köprü | Konum | Boy | Vadi derinliği |
|---|---|---|---|
| `bridge_1` | (8224, 3798) | 453 m | 47 m |
| `bridge_2` | (10859, 5044) | 455 m | 39 m |
| `bridge_3` | (12666, 4848) | 480 m | 46 m |
| `bridge_4` | (14748, 5299) | 461 m | 39 m |
| `bridge_5` | (16424, 5348) | 425 m | 36 m |
| `bridge_6` | (18016, 6110) | 475 m | 75 m |
| `bridge_7` | (18180, 8028) | 481 m | 28 m |
| `bridge_8` | (16563, 8474) | 482 m | 25 m |

- **Hedef:** yeni tür `road_bridge` (`data/ground_targets.json`), can **140** (eski haritalardaki köprüyle aynı, §65). Görev hedefidir: Girit Harekâtı'nın hedef sayısı 77 → 85 (7 köprüyle güncel sayı **84**, §173). Savunması yoktur; onarım kuralı öbür sabit hedeflerle aynıdır.
- **Görünüm** (`view3d.json › scenery.bridge`, birim): genişlik 6,4 (yoldan geniş), üç açıklık, iki şeritli asfalt, korkuluk, orta açıklıkta çelik kafes (yükseklik 2,4), açıklık birleşimlerinde araziye inen çift kolonlu ayaklar ve iki uçta kenar ayağı.
- **Yıkılış:** açıklıklar hasarla sırayla iner (önce orta, sonra iki yan): canın üçte biri gidince biri, üçte ikisi gidince ikisi, imhada üçü. İnen açıklığın bir ucu ayakta kalır, öbür ucu vadiye iner (`collapse_deg` 18); ayaklar yerinde kalır.
- Köprünün yıkılması başka bir kuralı değiştirmez (Girit'te yol trafiği yoktur).

**Kabul testi:** `tests/test_girit_bridges.gd`.

## 172. Girit: otoban, arazi tesviyesi ve tüneller (kullanıcı kararı, 23 Aralık 2026: "yollar otoban gibi olmalı, köprü ve tüneller daha düzgün görünmeli; gerekirse araziyi düzelt")

Hepsi görünüm ve arazidir; hedef, savunma ve puan kuralları değişmez. §171'deki sayılar şöyle düzeltildi: birlik kolu 15'tir (S-300 kümesi 8, Kastelli 4, Tympaki 3); yol parçası sayısı köprü ve tünellerde bölününce 35'tir.

- **Yol sınıfları** (`vegetation.json › service_road_classes`, her yol parçası için bir sınıf): `motorway` ana yollar (Souda–Kastelli, Kastelli–Tympaki), `road` üs bağlantıları ve birlik kolları, `track` toprak yol (Girit'te kalmadı; sınıf listesi olmayan pakette hepsi toprak yoldur).
- **Otoban:** bölünmüş asfalt, genişlik 5 birim; ortada beton refüj, iki yanında sürekli çizgi, her yönde iki şerit ve kesikli şerit çizgisi (tekrar boyu `service_road.dash` 6 birim), dışta kenar çizgisi ve banket. Asfalt kol 3 birim (`road_width`), tek kesikli orta çizgi. Yol enine düzdür: kenarlar ortanın kotundadır.
- **Arazi tesviyesi** (`tools/map/roads.py`, `tools/maps/girit.json › roads.grade`): yolun kotu arazi kesitinin yumuşatılmışıdır (ana yolda 120, kollarda 30 geçiş). Yarma ve dolgu en çok 2 birimdir (20 m). Yolun 4 birim yakınındaki arazi yol kotuna getirilir, sonraki 9 birimde eski araziye karışır. Deniz, üs alanları, köprü açıklıkları ve tünel içi değişmez. 74.078 arazi örneği değişti; `terrain.bin` yeniden yazıldı.
- **Tüneller:** ana yolda yumuşatılmış kotun arazinin 32 m'den fazla altında kaldığı sırtlar tünel olur (ağız, yarmanın 20 m'yi geçtiği yerdedir; en az 4 nokta; köprülere en az 4 nokta uzak). 7 tünel bulundu (`vegetation.json › road_tunnels`: [x1, y1, x2, y2], harita ortasına göre): Souda–Kastelli yolunda 4 (962, 926, 577, 480 m), Kastelli–Tympaki yolunda 3 (481, 368, 481 m). Tünelin içinde arazi değişmez ve yol çizilmez; iki ucunda çift tüplü beton portal ve kanat duvarları vardır (`service_road.portal`). Tüneller hedef değildir.
- **Köprü tabliyesi** otoban düzenindedir: ortada beton bariyer, iki yanında sürekli çizgi, her yönde kesikli şerit çizgisi. Köprülerin yeri, canı ve yıkılışı §171'deki gibidir.
- Araç tesviye edilmemiş araziyle çalıştırılmalıdır (önce `terrain.py` ve `level.py`): tesviyeli araziyle yeniden çalıştırılırsa köprü ve tünel yerleri kayabilir.

**Kabul testi:** `tests/test_girit_bridges.gd` (yol sınıfları, tünel ve portal sayısı, tünel üstündeki arazi, tesviye ölçümü).

## 173. Girit: düz güzergâh (kullanıcı kararı, 23 Aralık 2026: "yollar gereksiz miktarda kıvrımlı olmuş; araziyi değiştirerek yolları daha düz ve modern hale getir")

Yollar arazinin kıvrımını izlemez; uzun düz hatlardan ve geniş kurplardan oluşur, fark arazi tesviyesi, köprü ve tünelle kapatılır. §171 ve §172'deki sayıların güncel hali buradadır.

- **Düzleştirme** (`tools/map/roads.py › straighten`, `tools/maps/girit.json › roads.straight`): arazi güzergâhı bulunduktan sonra her noktadan, arazisi iki ucu birleştiren doğrudan en çok `relief` **10 birim (100 m)** sapan en uzak noktaya düz gidilir; bir düz hat en çok `max_segment` **2500 birim (25 km)** olur. Hat denize, üs alanına ve kıyıya (48 birimden yakın) giremez. Köşeler `curve` 120 birim (her iki yandan 1,2 km) kesilip eğriyle yuvarlatılır. Bir bağlantı 10 birimle kurulamazsa sırayla 6, 4 ve 2,5 denenir; hiçbiri olmazsa arazi güzergâhı kalır (Girit'te her bağlantı 10 ile kuruldu).
- **Güzergâh araması** eğimi daha az cezalandırır: `roads.slope_cost` 60 → **5** (yol sırtlardan kaçmak için dolanmaz).
- **Tesviye sınırları** (`roads.grade`): yarma en çok 2 → **3,5 birim (35 m)**, dolgu en çok 2 → **4 birim (40 m)**; yol kotuna getirilen şerit 4 birim, eski araziye karışma 9 → **12 birim**. 80.827 arazi örneği değişti.
- **Tüneller:** yumuşatılmış kotun arazinin **45 m**'den fazla altında kaldığı sırtlar tünel olur (ağız, yarmanın 25 m'yi geçtiği yerdedir). **14 tünel:** Souda–Kastelli yolunda 12 (710, 484, 1080, 720, 361, 473, 364, 474, 481, 1197, 716, 604 m), Kastelli–Tympaki yolunda 2 (954, 605 m).
- **Köprüler** yolun kotundan ölçülür (`roads.bridges`): 4 nokta (≈480 m) açıklığın iki ucu yumuşatılmış yol kotunda düz bağlanır; altındaki arazi en az `min_depth` **32 m** aşağıda olmalı, açıklık boyunca tabliyeyle arazi arasında en az `min_clearance` 3 m kalmalıdır. Böylece köprü, tesviyeden sonra da altı boş kalan gerçek vadilere kurulur. **7 köprü** (hedef sayısı 85 → **84**):

| Köprü | Konum | Boy | Vadi derinliği |
|---|---|---|---|
| `bridge_1` | (8442, 4016) | 481 m | 67 m |
| `bridge_2` | (10861, 5136) | 480 m | 89 m |
| `bridge_3` | (14607, 5278) | 483 m | 98 m |
| `bridge_4` | (16706, 5858) | 478 m | 85 m |
| `bridge_5` | (18327, 6622) | 483 m | 46 m |
| `bridge_6` | (16815, 7334) | 484 m | 106 m |
| `bridge_7` | (14914, 7923) | 474 m | 34 m |

- **Sonuç:** Souda–Kastelli 147,5 → **135,3 km**, toplam dönüş 2626° → 1078°; Kastelli–Tympaki 56,6 → **50,4 km**. 5 ana yol + 15 kol, köprü ve tünellerde bölününce **41 yol parçası**. Birlik kollarının ana yola bağlandığı noktalar yeni güzergâha taşındı (S-300 kümesi [10141, 5136], Tympaki [14499, 8073]).
- Araç her zaman tesviye edilmemiş araziyle çalıştırılır: `python tools/map/roads.py tools/maps/girit.json <tesviyesiz terrain.bin>` (Girit için `git show d952100:content/girit_v2/terrain.bin`).

**Kabul testi:** `tests/test_girit_bridges.gd` (7 köprü, 41 yol parçası, 14 tünel ve 28 portal, tesviye ölçümü).

## 174. Uçak kimlikleri gerçek ürün adlarına göre (kullanıcı kararı, 23 Aralık 2026: "eski isimde kalmış UAV'ler olabilir; kimlikleri yeniden adlandır ve çeviri kimliklerini ekle")

Oyunda görünen adlar zaten gerçek ürün adlarıdır; bu karar yalnızca verideki iç kimlikleri (`data/aircraft.json › id`) değiştirir. Uçakların değerleri ve kuralları değişmez.

| Eski kimlik | Yeni kimlik | Uçak |
|---|---|---|
| `uav_01` | `uav_tb2` | Bayraktar TB2 |
| `uav_scout` | `uav_anka` | TUSAŞ ANKA |
| `uav_heavy` | `uav_akinci` | Bayraktar Akıncı |
| `uav_agri` | `uav_mq9b` | MQ-9B SkyGuardian |
| `uav_aladag` | `uav_wing_loong2` | Wing Loong II |
| `uav_hasandag` | `uav_global_hawk` | RQ-4B Global Hawk |
| `uav_honaz` | `uav_valkyrie` | XQ-58A Valkyrie |

- `uav_anka3`, `uav_kizilelma`, `uav_aksungur` değişmedi.
- **Eski kayıtlar:** `data/game_settings.json › fleet_settings.legacy_aircraft_ids` eski kimliği güncel kimliğe eşler. Kariyer kaydı yüklenirken filodaki uçakların ve bekleyen teslimatların `type_id` değeri bu tabloyla çevrilir (`fleet_state.gd › from_dict`); sonraki kayıtta dosyaya yeni kimlik yazılır. Veri yüklenirken tablo doğrulanır: eski kimlik kullanımda olmamalı, hedefi var olan bir uçak olmalıdır.
- Görev içi kayıt (askıdaki görev) oyun verisi değiştiği için zaten geçersiz sayılır (katalog özeti); ayrıca çevrilmez.
- Görünüm kodunun `shape` adları ve model dosyaları (`mq9b`, `wing_loong2`, `global_hawk`, `valkyrie`) iç dosya adlarıdır, değişmedi.

**Kabul testi:** `tests/test_save.gd` (eski kimlikli kayıt yüklenir; yedi eşlemenin hepsi geçerli).

## 175. Kızılelma: flaplar (kullanıcı kararı, 23 Aralık 2026: "Kızılelma flaplarını hareket ettirelim")

Yalnız görünümdür; uçuş değerleri değişmez.

- Kızılelma'nın iç kanat yüzeyleri (`FlapL`, `FlapR`) yeni `flaperon` türündedir (önce `aileron` idi, yalnız yatışta oynuyordu).
- **Flap:** kalkış koşusunda, tırmanışın başında ve inişte takım açıkken iki flaperon birlikte **20°** aşağı iner (`view3d.json › aircraft_motion.flap_down_deg`); takım toplanırken onunla birlikte toplanır, inişte takım açılırken yeniden iner. Parkta topludur.
- **Yatış:** flaperon dış kanatçıkla birlikte çalışmaya devam eder (sınır `flaperon_deg` 25°); flap açıkken yatış payı yarıya iner (`flap_roll_share` 0,5).
- Öbür uçakların yüzeyleri değişmedi.

**Kabul testi:** `tests/test_mission3d.gd` (parkta toplu, kalkışta 20° aşağı, takım toplanınca toplu, dönüşte kanatçıkla aynı yön).

## 176. Görev askıdayken satın alma (kullanıcı kararı, 23 Aralık 2026: "Mission Suspended olduğunda ya da kaydedip çıktığımda mühimmat veya uçak satın alabilmeliyim"; teslimat: "Anında teslim"; "Sonraki Gün düğmesi test amaçlıdır, son kullanıcıda olmayacak")

- Hangardan uçulan bir görev askıdayken ("Kaydet ve Çık") Lojistik'te **uçak ve mühimmat siparişi açıktır**. Engel kuralları değişmez: seviye kilidi, filo sınırı, depo üst sınırı, kredi.
- **Teslimat anındadır:** kredi hemen ödenir, uçak beklemeden filoya, paket beklemeden depoya girer (`FleetRules.order_aircraft` / `order_munitions`, `immediate`). Gerekçe: oyunda gün yalnız görev bitince ilerler; tek uzun harekâtta gün sayan teslimat hiç gelmezdi. Görev askıda **değilken** teslimat süreleri eskisi gibidir (§72).
- **Göreve dönünce:** satın alınan mühimmat görev içi hangarın deposunda, satın alınan uçak yedek uçak listesinde hazırdır. Kariyer kaydı teslim edilenleri `mission_supply` ({munitions, aircraft}) içinde tutar; görev kaydı işlediklerini `state.supply_applied` içinde saklar, böylece aynı teslim iki kez eklenmez. Görev bitince ya da bırakılınca liste boşalır.
- Askıdaki kayıt serbest uçuşsa (hangarsız) anında teslim yoktur; sipariş normal süresiyle verilir.
- **Sonraki Gün** askıdayken kapalı kalır. Bu düğme test aracıdır; son kullanıcı sürümünde bulunmayacaktır.
- Lojistik ekranındaki sipariş özeti askıdayken teslim süresi yerine "Hemen (askıdaki görev)" yazar; sipariş sonrası bildirim de anında teslimi söyler.

**Kabul testi:** `tests/test_mission_save.gd` (askıdayken sipariş anında teslim, göreve dönünce depoda ve yedek listede, teslim bir kez işlenir, Sonraki Gün kapalı).

## 177. Duraklatılmış oyunda hangar seçimi (kullanıcı bildirimi, 23 Aralık 2026: askıdan dönülen görevde uçak "hangarda" kalıyor, hareket edilemiyor)

- Hangar işlemi (yükleme değişimi, uçak değişimi) oyun zamanıyla ilerler. Askıdan dönülen görev duraklatılmış açıldığı için hangarda seçim yapılınca uçak ikmalde bekliyor ve komut almıyordu.
- Kural: oyun duraklatılmışken hangarda bir seçim kabul edilirse oyun son çalışan hızında kendiliğinden sürer (`mission_scene.gd › _run_for_hangar`). Düşen uçağın yerine yedek seçme zaten böyleydi (§51).

**Kabul testi:** `tests/test_mission_save.gd`.

## 178. Girit: vurulan hedefte orantılı yangın ve duman (kullanıcı kararı, 24 Aralık 2026: "hedefin vurulma sonrası yangın ve duman efektleri")

- Gerçek ölçekli haritada hedefler büyütülerek çizilir (§124), efekt katmanı ise küçültülmüştür (§117): yangın ve duman vardı ama hedefin yanında nokta kadar kalıyordu.
- Kural: küçültülmüş katmanda alev boyu hedefin görünen boyunun `fire_size_share` katına getirilir; ölçek 1'den küçük olmaz, `fire_max_scale` ile sınırlıdır (`effects_3d.gd › fire_scale_for`). Duman, kıvılcım, isabet patlaması ve yakıt patlaması aynı ölçekle büyür; isabet toz bulutu `impact_max_scale` ile sınırlıdır.
- Gemilerde yangın ve nişan noktası güvertededir (gemi boyunun %5'i yükseklikte); önceden boyun %30'u kadar yukarıda, havada duruyordu.
- Eski haritalar etkilenmez (ölçek 1). Yalnız görüntüdür; hasar kuralı değişmez.

| Değer (`data/view3d.json › effects`) | Başlangıç |
|---|---|
| `fire_size_share` | 0.25 |
| `fire_max_scale` | 6 |
| `impact_max_scale` | 3 |

**Kabul testi:** `tests/test_girit_field.gd`, `tests/test_visuals.gd`.

## 179. Girit: dağ depoları ve konvoylar (kullanıcı kararı, 24 Aralık 2026: "dağ içerisine gizlenmiş depolar; yollarda hareket eden kamyonlar, konvoylar")

- Paket görevine yeni alan: `field_targets` — üs parçasına bağlı olmayan arazi hedefleri. Kayıt: `{id, target_id, position, facing_deg?, patrol?: {to, speed}}`; en çok 16. Taarruz ve serbest uçuş görevlerinde geçerlidir (`content_packages.gd › _field_targets`).
- **Dağ deposu** (`mountain_depot`, §92 kuralları aynen): can 180, kaya zırhı 25, yalnız kapısının önündeki 110° yaydan görülür ve vurulur. Görev başında gizlidir; öteki Girit hedefleri gibi "bilinen tesis" değildir, uçak kapı yönünden görünce ortaya çıkar. Dört depo dağ yamaçlarına gömülüdür (yerleri §181).
- **Konvoy** (`convoy`, §65 kuralları aynen): can 90; otobanın düz bir kesiminde iki nokta arasında gidip gelir. İki konvoy: S-300 mevziinin kuzeyindeki kıyı otobanında (5,8 km) ve Kastelli'nin batısında (2,6 km). Hız 2,2 birim/sn (≈ 80 km/sa).
- Görev hedefi sayısı 84'ten 90'a çıktı. Hasar öteki hedefler gibi harekât boyunca kalır.
- Modeller öteki Girit kara hedefleri gibi büyütülmüş çizilir (eski harita ölçüsü: depo 40, konvoy 30 birim).

**Kabul testi:** `tests/test_girit_field.gd`, `tests/test_girit_strike.gd`.

## 180. Girit: yol trafiği (kullanıcı kararı, 24 Aralık 2026: "yollarda hareket eden kamyonlar")

- Paket haritasının servis yollarında (otoban ve kollar, §147, §172) kamyon, tanker ve zırhlı araç dolaşır. §91'deki trafik sınıfı kullanılır; yol ağı paket yollarından kurulur (`package_roads.gd`): kol, bağlandığı yolu yol ağzında böler; köprü ve tünel ayrı yol parçasıdır.
- Araçlar sağdan gider (otobanda kendi şeridinde), yol ağzında yeni yol seçer, çıkmazda geri döner. Tüneldeki araç çizilmez, öbür ağızdan çıkar. Köprü hedefi yıkılınca köprüden geçilmez; yıkılırken üstünde olan araç kaybolur. Yakına patlama düşünce araçlar hızlanır.
- Yalnız görüntüdür: vurulamaz, kaydedilmez, oyun kuralını etkilemez. Yerleşim harita seed'inden gelir. Paket haritasında yürüyen asker yoktur.

| Değer (`data/view3d.json › package_traffic`) | Başlangıç |
|---|---|
| `vehicles_per_km` | 0.45 |
| `max_vehicles` | 80 |
| `vehicle_scale` (eski harita ölçüsüne göre; şeride sığar) | 0.4 |
| Hız: kamyon / tanker / zırhlı (birim/sn) | 2.0–2.6 / 1.8–2.3 / 2.2–3.0 |
| `gap` (araç arası, birim) | 14 |
| `blast_radius` (birim) | 60 |
| `draw_distance` (birim) | 2600 |

**Kabul testi:** `tests/test_girit_field.gd`.

## 181. Girit: dağ depoları dağın içinde, yolları var (kullanıcı kararı, 24 Aralık 2026: "Mountain Depot'lar dağların içerisinde olmalı, yolları da yapalım; mevcutta sahilde bile görünüyor")

- İlk yerleşimde depolar alçak yamaçlarda, kıyıya yakın duruyor ve kaya kabuğu arazinin üstünde höyük gibi kalıyordu. Depolar dağlara taşındı ve arazi depoya göre işlendi.
- Yer seçimi: avlu en az 250 m yükseklikte, arkasındaki yamaç dik (40 birimde en az 15 birim yükselir), kıyıdan en az 2 km içeride, önü yola elverişli.

| Depo | Konum (birim) | Kapı yönü | Avlu kotu | Yol |
|---|---|---|---|---|
| `depot_lefka` (Lefka Ori etekleri, S-300'ün güneyi) | 10210, 6260 | 30° | ≈ 440 m | kıyı otobanından 11,1 km |
| `depot_kouloukonas` (kuzey sıradağı) | 14710, 4910 | 120° | ≈ 700 m | otobandan 4,4 km |
| `depot_psiloritis` (Psiloritis güney eteği) | 15430, 7400 | 240° | ≈ 480 m | Kastelli–Tympaki otobanından 3,1 km |
| `depot_dikti` (Dikti, Kastelli'nin doğusu) | 20020, 7160 | 120° | ≈ 1070 m | Kastelli kavşağından 14,5 km |

- Arazi (`tools/map/roads.py › bury`, ayar `tools/maps/girit.json › roads.depots`, `roads.depot_yard`): kapının önündeki avlu doğal kotuna düzlenir; modelin kaya kabuğunun çevresinde arazi kabartılır, kaya dağın parçası olur. Depo çevresinde ağaç dikilmez.
- Her deponun avlusuna asfalt bir kol gelir (`roads.links`, "depo …"); kol, bağlandığı yolun tesviye kotundan başlar (yol ağzında basamak olmaz). Yol parçası sayısı 41'den 45'e çıktı; otoban, köprüler ve tüneller değişmedi. Trafik (§180) bu kollara da girer.

| Değer (`roads.depot_yard`, birim) | Başlangıç |
|---|---|
| `yard_half_width` / `yard_back` / `yard_front` | 36 / 12 / 32 |
| `blend` | 12 |
| `rock_half_width` / `rock_half_depth` / `rock_center` / `rock_height` | 62 / 58 / −20 / 27 |

**Kabul testi:** `tests/test_girit_field.gd`, `tests/test_girit_bridges.gd`.

## 182. Vurulan park uçakları parçalanır (kullanıcı bildirimi, 24 Aralık 2026: "F-16'lar vuruluyor ama hâlâ tek parça görünüyorlar")

- Üsteki park uçakları (`base_aircraft_park`, dört F-16 tek hedef) vurulunca yalnız kararıyor ve hafif yana yatıyordu; gövde bütün kalıyordu.
- Kural: yıkılan uçak boyuna üç dilime ayrılır (burun, kanatlı orta gövde, kuyruk); dilimler yere çöker, birbirinden ayrılır ve yana yatar, kırık uçtan içi koyu görünür (`base_part_view.gd › _break_aircraft`, `wreck_piece.gdshader`). Diziliş sabittir, uçaktan uçağa sırayla değişir (rastgelelik yok).
- Hasar sırası aynıdır (§123): hedefin canı düştükçe uçaklar tek tek parçalanır. Yalnız görüntüdür.

**Kabul testi:** `tests/test_girit_field.gd`.

## 183. Deniz araçları: üç kat dayanıklılık, limana dönüş ve onarım (kullanıcı kararı, 24 Aralık 2026: "deniz araçları dayanıklılığını 3 katına çıkartalım; canı %60 altına inerse limana gitsin ve tamir olmaya başlasın; günlük %1 artsın; hasar alan gemi limana giderken daha yavaş ilerlesin; canı %20 altına inerse hayatta kalsın ve hangi konumda ise hareketsiz kalsın; yanma ve duman efektlerini gözden geçirelim")

- **Can:** Girit'in gemi hedefleri üç kat dayanıklıdır (§123 tablosu): uçak gemisi 1800, fırkateyn 480, korvet 300, lojistik gemisi 180. Eski haritaların `patrol_ship` ve `base_ship` hedefleri değişmedi. Gemi yalnız canı sıfıra inince batar; aradaki eşikler gemiyi durdurur ama batırmaz.
- **Limana dönüş:** devriyedeki geminin canı `return_below_percent` altına inince gemi devriyeyi bırakır: rota boyunca kısa yoldan rotanın başına, oradan liman yoluyla (`mission.json › ships › port`, en çok 6 nokta) limandaki yerine gider ve durur. Dönüş hızı seyir hızının `return_speed_factor` katıdır. Fırkateynlerin limanı kendi rıhtımıdır (rotanın başı, §137); uçak gemisi Marathi açığında demirler (9400, 3300), `corvette_1` Suda Deniz Üssü'ne (8700, 3640), `corvette_2` Kyriamadi'ye (27800, 5650) gider.
- **Hareketsiz gemi:** canı `immobile_below_percent` altına inen gemi nerede olursa olsun (denizde, dönüş yolunda, limanda) olduğu yerde kalır; batmaz, hedef olmayı sürdürür. Yeri bölge kaydına yazılır, sonraki görevde de oradadır.
- **Onarım:** gemiler §83 yerine kendi kuralıyla onarılır: her üs gününde tam canın `repair_percent_per_day` yüzdesi (en az 1 can). Batık onarılmaz. Görev sırasında onarım yoktur (gün yalnız görev bitince geçer, §137).
- **Görev başı:** canı dönüş eşiğinin altındaki gemi göreve limandaki yerinde, onarımda başlar; eşiğin üstüne çıkınca devriyeye döner. Hareketsizlik eşiğinin altındaki gemi kaldığı yerde başlar; onarımla eşiği aşınca (denizde kaldıysa) sonraki görevde limanda görünür.
- **Gemi savunması** değişmedi: canı %50 altına inen geminin füzeleri susar (§123).
- **Hedef yazısı** durumu söyler: "limana dönüyor", "limanda onarımda", "hareketsiz". Dönüş durumu görev kaydına yazılır (askıdan dönülen görevde gemi yolunun kaldığı yerinden sürer).
- **Yangın ve duman (gözden geçirme):** gemide yangın tek noktada ve gemiye göre çok küçüktü (uçak gemisinde zor seçiliyordu), hafif hasarda hiç duman yoktu. Artık hasar arttıkça güvertede daha çok noktada yanar: hafif hasarda (%75 altı) tek noktadan duman; orta hasarda (%50 altı) iki nokta, biri alevli; ağır hasarda (%25 altı) ve batarken üç nokta. Noktalar gemi boyunca `ship_fire_points` paylarındadır ve gemiyle birlikte gider. Alev boyu gemi boyunun `ship_fire_share` katıdır (en çok `ship_fire_max_scale` kat).

| Değer | Dosya | Başlangıç |
|---|---|---|
| `return_below_percent` | `data/game_settings.json › naval_damage` | 60 |
| `immobile_below_percent` | aynı | 20 |
| `return_speed_factor` | aynı | 0,5 |
| `repair_percent_per_day` | aynı | 1 |
| `ship_fire_share` | `data/view3d.json › effects` | 0,14 |
| `ship_fire_max_scale` | aynı | 16 |
| `ship_fire_points` | aynı | 0; −0,28; 0,24 |

- **Sayılar oyun değeridir:** günde %1 onarımla %20'deki bir gemi dönüş eşiğine 40 günde çıkar; oynanarak dengelenmedi.

**Kabul testi:** `tests/test_naval_damage.gd`.

## 184. HUD 2.0: altyapı ve normal uçuş ekranı (kullanıcı kararı, 24 Aralık 2026: "dört renk teması korunacak, beyaz tema varsayılan; ilk uygulama Inter ile; font ve renk yönetimi merkezi; mevcut fonksiyonların hiçbiri kaldırılmayacak; önce temel HUD altyapısı ve normal uçuş ekranı")

Kaynak: `UAV_STRIKE_HUD_2.0/UAV_STRIKE_HUD_2.0.md` ve `UAV-01-Cruise.png` (görsel referans). Bu bölüm ilk adımdır: seçim paneli (Contact), kritik enerji bandı (Low Energy), açılır denetimler ve maketlerde eksik olan bileşenlerin (mühimmat, kilit, tehdit, hedef penceresi) nihai yerleşimi güncel maketler gelince yapılır.

- **Hiçbir işlev kalkmadı:** mühimmat düğmeleri, Hangar, dört irtifa kademesi, zaman hızı düğmeleri, uyarılar, mesaj bandı, hedef penceresi, mini harita, HUD modları (Minimal / Standart / Detaylı / sinematik), ölçek ve Esc menüsü aynen çalışır; yalnız görünüm ve yerleşim değişti.
- **Renk rolleri tek yerde** (`data/ui_theme.json › hud`, okuyan `scripts/ui/hud/hud_style.gd`): ana veri seçili temanın rengidir (hız, irtifa, görev adı, süre); ikincil bilgi (birim, alan adı) `secondary`; olağan durum (gövde, enerji, uçuş modu) `normal`; sabit işaretçiler (yön ve ölçek okları, sayısal yön, görev vurgusu, ana yön harfleri) `reference`; kritik durum `critical`; boş çubuk `track`. Düşük enerji uyarısında enerji çubuğu ve yüzdesi kritik renge döner (eşik §145'teki mevcut uyarıdır, HUD kendi eşiğini üretmez).
- **Tema:** dört tema durur (yeşil, buz, kehribar, beyaz); ayar yokken beyaz (`default_theme`). Daha önce tema seçmiş oyuncunun seçimi değişmez.
- **Yazı tipi:** Inter (yeni dosya eklenmedi). Başlıklar (görev adı, uçuş modu, alan adları, kısayol açıklamaları) aynı yazı tipinin harf aralığı açılmış hâlidir (`title_spacing`); büyük harfe çevirme Türkçe i/ı kuralını uygular.
- **Zeminsiz göstergeler:** görev, süre, şeritler ve uçak durumu kutusuzdur; okunurluğu üst ve alt kenarda ortaya doğru kaybolan koyu geçiş (`shade`) ve ince yazı konturu sağlar. Ekipman kutusu koyu panel olarak kalır.
- **Hız ve irtifa şeridi:** işaretçi sabit, ölçek kayar; ölçek ekranın iç tarafına bakar. Hızda küçük aralık 5 km/h, yazılı aralık 20 km/h; irtifada 10 m ve 40 m. Büyük sayının çevresine ölçek yazısı gelmez; sıfırın altı yazılmaz.
- **Yön şeridi:** 3°'de bir çentik, 15°'de bir yazı, 45°'de bir yön harfi; işaretçi ve üç haneli yön işaretçi rengindedir.
- **Üst satırlar:** görev adı ile hedef sayacı, süre ile zaman hızı ve hava yan yana durur; yön şeridine (Minimal modda mesaj bandına) değecekse alt alta geçer.
- **Kısayol satırı (sağ alt):** Harita, Üsse Dön ve Menü; tuş adı gerçek atamadan okunur, öğeler tıklanabilir. Büyük haritanın eski "Harita" ve "Üsse dön" düğmeleri bu satıra taşındı. Yer daralınca açıklamalar gizlenir, tuş kutuları kalır. Minimal modda satır gizlidir.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `themes.white`, `default_theme` | `data/ui_theme.json › hud` | FFFFFF, white |
| `colors.secondary / critical / surface` | aynı | BDD2E0 / FF9384 / 051728 |
| `colors.normal / reference / track` | aynı | 88E3DA / FFC477 / 456175 |
| `value_size`, `panel_alpha` | aynı | 40, 0,84 |
| `title_spacing` | aynı | 2 |
| `shade.alpha / top / bottom` | aynı | 0,72 / 150 / 220 |

- **Bilinçli farklar (maketten):** şeritler 108 × 240 (makette 112 × 310) ve yön şeridi 500 × 72 (makette 600 × 84): Standart HUD alanı %10 sınırında ve büyük mini harita %150 ölçekte de sığsın diye. Zaman hızı düğmelerinin dördü de görünür (makette yalnız etkin çarpan). Kamera kadrajı ve menzil yayları değişmedi.

**Kabul testi:** `tests/test_modern_hud.gd` (varsayılan beyaz tema, şerit ve durum değerleri, 5 çözünürlük × 4 ölçek × 3 modda çakışma yok, Standart alan ≤ %10).

## 185. HUD 2.0: seçim paneli, kritik enerji bandı ve mini harita görünümü (kullanıcı kararı, 24 Aralık 2026: "devam et"; kaynak `UAV-02-Contact.png`, `UAV-03-Low-Energy.png`)

- **Seçim paneli (Contact):** hedef bilgisi penceresi sağ altta, ekipman kutusunun üstünde açılır. Başlıkta solda "TEMAS", sağda hedefin durumu (olağan renkte; devre dışıysa kritik renkte), altında ince ayraç ve hedef adı. Eski pencerenin bütün satırları durur (can, mesafe, menzil durumu, koruma, savunma değerleri, gemideki savunmalar) ve "Ateş" düğmesi yerindedir; yalnız ad ve durum başlığa taşındı. Panel açılınca hız, irtifa, mini harita ve kısayollar yerinden oynamaz.
- **Kritik enerji bandı (Low Energy):** mevcut enerji uyarısı (§145; eşik `instrument_display.energy_warning`, HUD kendi eşiğini üretmez) sürdükçe yön şeridinin altında koyu zeminli, solunda kritik renkli şerit olan bant görünür: "DÜŞÜK ENERJİ %N" ve yanında "U — ÜSSE DÖN". Yüzde, sol alttaki enerji çubuğuyla aynı veriden gelir. Eylem önerisi yalnız üsse dönüş komutu varsa (büyük harita) ve uçak zaten dönmüyorsa yazılır; uçak dönüşe geçince öneri kalkar, uyarı sürer. Eski "DÜŞÜK ENERJİ" etiketi bu banda dönüştü; kilitlenme, arazi ve tehdit etiketleri aynıdır.
- **Mesaj bandı** yan sütunların (hız şeridi; irtifa şeridi ve kademe düğmeleri) arasındaki koridordan taşmaz; yer daralınca daha erken alt satıra geçer.
- **Mini harita:** zemin panel rengi, ince açık çerçeve ve kuzeyle dönen çevre çentikleri (10°'de bir, ana yönlerde uzun). İçeriği (sensör, menzil halkaları, üs, hedefler) aynıdır.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `colors.alert` | `data/ui_theme.json › hud` | 201E29 |

**Kabul testi:** `tests/test_modern_hud.gd` (enerji uyarısı bandı, bant dahil çakışma denetimi).

## 186. HUD 2.0: yardımcı çizgiler ayarı ve varsayılana dön (kullanıcı kararı, 24 Aralık 2026: "menzil yayları varsayılan kapalı; Esc → HUD ayarı; tuşla açılıp kapansın; tercih kaydedilsin; açıldığında şeffaflık ayarlanabilsin; Ayarlar'a Varsayılana Dön eklensin")

- **Yardımcı çizgiler** tek ayardır: mühimmat menzil yayları, asgari menzil halkası ve mavi sensör / kamera alanı (halka, koni, ışınlar). **Varsayılan kapalı.** Yalnız çizimdir: menzil, tespit ve atış kuralları, mini haritadaki halkalar ve hedef çerçevesinin yeşil/kırmızı rengi (§169) değişmez.
- **Tuş G** (eskiden yalnız mavi çizgileri o oturum için kapatırdı). İstenen **R tuşu kullanılmadı: R "seçili hedefe ateş" komutudur.** Seçim `options.json` içinde saklanır (`hud_guides`), ekrana kısa mesaj düşer.
- **Opaklık** %40 / %70 / %100 (`hud_guides_alpha`, varsayılan %100 = eski görünüm).
- **Ayar yeri:** görevde Esc → HUD ("Yardımcı çizgiler", "Çizgi opaklığı") ve ana menü Ayarlar → HUD.
- **Varsayılana dön** (Esc → HUD ve Ayarlar → HUD): mod Standart, renk beyaz, ölçek %100, mini harita normal, sensör ekranı otomatik, yardımcı çizgiler kapalı, opaklık %100. Otomatik mühimmat seçimine dokunmaz.
- Sinematik modda çizgiler eskisi gibi gizlidir.

**Kabul testi:** `tests/test_modern_hud.gd` (varsayılan kapalı, G ile açılır ve saklanır, opaklık, varsayılana dön), `tests/test_settings.gd`, `tests/test_mission3d.gd` (çizgiler açıkken halkalar).

## 187. Hasarlı gemide yangın ve yatma belirgin (kullanıcı bildirimi, 24 Aralık 2026: "hasar alıp limana dönen fırkateynlerde yangın ve hasar net görülmüyor")

Neden: gemi canı %60'ın altında limana döner (§183), ama %50–60 arası "hafif hasar"dır ve §183'te bu durumda tek noktadan ince duman çıkıyordu; gövdede de hasar izi yoktu.

- **Yangın noktaları (§183'teki tablo yerine):** hafif hasarda iki alev (biri büyük), orta hasarda üç nokta (ikisi büyük alev), ağır hasarda üç büyük alev, batarken üç nokta. Limana dönen ve limanda onarılan gemi de canı %75'in üstüne çıkana kadar yanar.
- **Yana yatma:** hasarlı gemi hasar durumuna göre yatar (batan gemi eskisi gibi devrilir). Yalnız görünümdür; hız, rota ve nişan noktası değişmez.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `ship_fire_share` | `data/view3d.json › effects` | 0,22 (önce 0,14) |
| `ship_list_deg` | aynı | 0 / 4 / 8 / 13 (sağlam / hafif / orta / ağır) |

**Kabul testi:** `tests/test_naval_damage.gd`.

## 188. HUD 2.0: uçak durumu mini haritanın altında, kademeler dikey (kullanıcı kararı, 24 Aralık 2026: "bilgileri sol alt köşedeki mini haritanın altına alalım, daha küçük olsun"; "seçenekleri sadece baş harfleri ile dikine yerleştirebiliriz")

- **Uçak durumu** (ad, gövde, enerji) mini haritanın altında, onunla aynı genişlikte ve küçük yazıyla durur; her çubuk tek satırdır (alan adı, çubuk, yüzde). Mini harita hız şeridi ile durum kutusu arasına sığacak kadar küçülür; en küçük boyda bile sığmıyorsa (büyük ölçek, Detaylı mod) durum kutusu eskisi gibi mini haritanın sağına geçer. Mini harita kapalıyken kutu sol alt köşededir.
- **Yükseklik kademeleri** irtifa şeridinin yanında dikey sütundur: baş harfli düğmeler (ÇA / A / O / Y; İngilizcede VL / L / M / H), en yüksek kademe üstte, tam ad ipucunda. Q / E ve düğmelerin işlevi aynıdır.
- Hız ve irtifa şeritleri 108 × 220'dir (§184'te 240): mini haritaya yer açmak için.
- Bilinçli sonuç: "Büyük" mini harita %100 ölçekte artık tam boyuna ulaşamaz (altındaki kutu yer alır); "Normal" boy etkilenmez.

**Kabul testi:** `tests/test_modern_hud.gd`.

## 189. Vurulan araçta sıra: yangın, duman, kalıcı hasar görüntüsü (kullanıcı bildirimi, 24 Aralık 2026: "korvet vurulduktan sonra da çok sağlam görünüyor; tüm araçlar önce yangın, sonrasında duman, sonrasında hasarlı bir şekilde görünmeli")

Neden: yangın efekti birkaç saniye alev ve yarım dakika kadar duman çıkarıp söner; gemide ardından hiçbir iz kalmıyordu. Canı %75'in üstünde kalan hedef (tek isabet almış korvet) ise hiç efekt göstermiyordu.

- **Her isabette yangın:** canı azalan her hedef (gemi, üs parçası, kara hedefi) önce alevle yanar, alev sönünce duman tüter, duman da biter. Eskiden yalnız orta hasardan (canın yarısı) itibaren başlardı. Şiddet hasarla büyür (§178).
- **Gemide** canı %75'in üstündeki isabette tek noktada küçük yangın çıkar; daha ağır hasarda §187'deki noktalar yanar. Gemi yangını ve dumanı `ship_burn_factor` kat uzun sürer. Yeni isabet sönmüş yangını yeniden başlatır. **§187'deki "onarılana kadar yanar" ifadesi geçersizdir:** yangın ve duman biter, kalıcı iz kalır.
- **Kalıcı hasar görüntüsü (gemi):** yangın noktalarının çevresindeki üst yapı (köprü, baca, direk, silahlar) yanık renge döner ve öyle kalır; hasar arttıkça daha çok nokta kararır. Tekne ve güverte kararmaz. Yana yatma (§187) sürer. Canı tamamen dolan gemi eski görünümüne döner. Kara hedeflerinin hasar görünümü (§92 ve sonrası: aşınma, is, devrilen parçalar) ve üs parçalarının sırayla yıkılması (§123) zaten kalıcıdır, değişmedi.
- Yalnız görünümdür; can, onarım ve savunma kuralları aynıdır.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `ship_burn_factor` | `data/view3d.json › effects` | 4 (ağır hasarda alev ~72 sn, ardından duman ~96 sn; oyun saniyesi) |

**Kabul testi:** `tests/test_naval_damage.gd`.


## 190. Takip kamerası kadrajı kanat açıklığına göre (HUD 2.0 — kamera kadrajı, 24 Aralık 2026)

Ölçüm (1080p, düz uçuş, Alçak kademe): kamera uzaklığı sabit olduğu için uçak büyüdükçe ekranı dolduruyordu — TB2 ekran genişliğinin %26'sı, ANKA %37, AKINCI %46, AKSUNGUR %55; yüksek kademede görüş açısı daraldığı için AKINCI %51, AKSUNGUR %62. Tasarım hedefi %35–40.

- **Uzaklık kanat açıklığıyla orantılıdır:** kamera uzaklığı ve ileri bakış payı `kanat açıklığı / frame.span` ile çarpılır (`min_scale` … `max_scale` arasında). Küçük uçakta kamera yaklaşır, büyük uçakta uzaklaşır; hepsi ekranda aynı genişliği kaplar.
- **Yüksekte boyut korunur:** yükseklik uyumunda (§ takip kamerası yüksekliğe uyar) görüş açısı 62° → 52° daralırken kamera `hold_size` payı kadar geri çekilir; uçak büyümez.
- Ölçülen sonuç: TB2 %37,5 · AKSUNGUR %39 · AKINCI %40 (Alçak); yüksek kademelerde %34–37.
- Oyuncunun tekerlekle yaptığı yakınlaştırma bu ölçeğin üstüne uygulanır. Burun kamerası, üstten bakış, atak ve enkaz kadrajı aynı kurallarla çalışır (atak ve enkaz uzaklığı ölçekli uzaklıktan türetilir).
- Yalnız görünümdür; keşif, görüş ve vuruş kuralları değişmez.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `frame.span` | `data/view3d.json › chase_camera` | 39 birim (bu açıklıktaki uçak temel uzaklıkta, 72 birim) |
| `frame.min_scale` / `max_scale` | aynı | 0,7 / 2,5 |
| `frame.hold_size` | aynı | 0,6 (0: yüksekte uçak büyür … 1: tam telafi) |

**Kabul testi:** `tests/test_camera_rig.gd`.


## 191. Girit: yollar üç kat geniş (kullanıcı isteği, 24 Aralık 2026: "kamyonlar yolda çok büyük görünüyor, yol genişliklerini 3 katına çıkart")

Araçlar büyütülmüş çizildiği için 5 birimlik otobanda bir kamyon yolun yarısını kaplıyordu. Yollar üç kat genişletildi; bir kamyon artık yaklaşık tek şeride sığar. §147 ve §172'deki genişlik değerleri geçersizdir.

- **Otoban ve birlik yolu** 5 → **15 birim**; **kol yolları** (depo, mevzi) 3 → **9 birim**. Şerit düzeni aynıdır (refüj, her yönde iki şerit); kesikli çizginin tekrar boyu 6 → 18 birim.
- **Arazi tesviyesi** yolun yeni genişliğine göre yeniden üretildi (`tools/maps/girit.json › roads.grade`: `core` 4 → 9, `blend` 12 → 14 birim). Güzergâh, köprü ve tünel yerleri değişmedi; yalnız `terrain.bin` yenilendi.
- **Köprü tabliyesi** 6,4 → 17 birim, kafes yüksekliği 2,4 → 4 birim. Köprünün canı, yeri ve yıkılışı §171'deki gibidir.
- **Tünel ağzı** yolla birlikte genişler; açıklık 3 → 5, portal 4,2 → 7, kanat duvarı 5 → 8 birim.
- Araçların şeridi, ağaç temizliği ve konvoyun kenara çekilmesi yol genişliğinden hesaplandığı için kendiliğinden uyar.
- Yalnız görünümdür; araçların, konvoyların ve köprülerin kuralları aynıdır.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `service_road.width` / `road_width` / `dash` | `data/terrain_defaults.json › vegetation` | 15 / 9 / 18 birim |
| `service_road.portal` | aynı | yükseklik 7, açıklık 5, kanat 8 |
| `scenery.bridge.width` / `truss_height` / `half` | `data/view3d.json` | 17 / 4 / [10, 6] |
| `roads.grade.core` / `blend` | `tools/maps/girit.json` | 9 / 14 birim |


## 192. Girit: yol çizgisi dalgalanmaz, köprü boyası tabliyeyle orantılı (kullanıcı isteği, 24 Aralık 2026: "eksiklikleri gider")

Yollar genişleyince (§191) iki kusur göze battı.

- **Yol noktaları ondalıklı saklanır.** `tools/map/roads.py` noktaları tam sayıya yuvarlıyordu; 12 birimlik adımda yarım birimlik kayma her noktada ±3–7° sağa sola dönüş demekti, çizgiler dalgalı görünüyordu. Noktalar artık 0,1 birim duyarlıkla yazılır (`vegetation.json › service_roads`). Ölçüm: ardışık ters dönüş 721 → 10.
- **Köprü boyası ve bariyeri** tabliye genişliğiyle orantılıdır (kenar çizgisi, refüj bariyeri, şerit çizgileri); geniş köprüde yolun çizgilerinden ince kalmaz.
- Bu adımda güzergâh, tünel sayısı (14) ve yedi köprü aynı kaldı; ters kurplar §193'te giderildi.
- Yalnız görünümdür.


## 193. Girit: ters kurplar düzleştirildi, köprüler ve konvoylar yeni güzergâhta (kullanıcı onayı, 24 Aralık 2026: köprü sayısının değişmesi "kabul ediyorum")

Kalan kıvrımların nedeni arazi değil kıyı payıydı: düz hat kurarken yolun iki yanında 48 birim deniz olmaması aranıyordu; kıyıya yakın kesimlerde (otobanın Souda çıkışı, S-300 mevziinin batısı) hat kurulamıyor, güzergâh ızgara zikzağına düşüyordu (art arda ±40°, bir yerde 129° dönüş).

- **Birleştirme geçişi** (`tools/maps/girit.json › roads.straight.merge`): düz hatlar kurulduktan sonra bir köşe, komşularını birleştiren doğru `shore` birimlik kıyı payıyla ve `relief` katı arazi sapmasıyla geçerliyse atılır. Deniz ve üs alanı yasağı aynen sürer.
- Ölçüm: 250 birim içinde art arda gelen ters kurp 14 → 3 (kalanlar kol yollarındaki geniş dönüşler). Yol parçası 45 → 47, tünel 14 → 16.
- **Köprüler:** sayı yine 7 (toplam hedef 90, değişmedi), yerleri yeni güzergâha göre değişti: (8023, 3104), (9117, 4655), (12023, 5158), (14611, 5278), (16706, 5871), (18443, 6926), (16669, 7362). Can ve yıkılış §171'deki gibidir.
- **Konvoylar** yeni otobanın düz kesimlerine taşındı: batı (9930, 5157) ↔ (10481, 5145); doğu (18380, 6574) ↔ (18620, 6676). Hız ve can aynıdır (§ konvoy).
- **Köprü boyunca ağaç dikilmez:** tabliyenin tamamı (genişliğin yarısı + `roads.tree_clearance`) temizlenir; vadideki ağaç köprünün içinden çıkmaz.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `roads.straight.merge.relief` | `tools/maps/girit.json` | 2,0 (düz hat sapma sınırının katı) |
| `roads.straight.merge.shore` | aynı | 12 birim |

**Kabul testi:** `tests/test_girit_field.gd`, `tests/test_content_packages.gd`.


## 194. Girit: kollar yeni otobana bağlanır, eski kayıtlar yeni güzergâha uyar (kullanıcı isteği, 24 Aralık 2026: "eksiklikleri de gider")

§193'te otoban yer değiştirince ortaya çıkan kusurlar giderildi.

- **Kol başlangıçları otobana oturur.** Kolların başlangıç noktaları (`links` içinde adı ": hub" geçenler) eski otobanın üstüne elle yazılmıştı; otoban kayınca kol 5–55 birim açıkta başlıyor, kavşakta arazi bozuluyordu. Araç artık başlangıcı, `roads.hub_snap` (150 birim) içindeki en yakın yol noktasına taşır.
- **Tympaki kuzey piyadesi** yeni güzergâhta yola 65 birim uzak kalmıştı; ona kısa bir kol eklendi (`birlik tympaki: hub - tympaki_infantry_n`). Yol parçası 47 → 48, kol sayısı 22 → 23.
- **Tünel yaklaşımı:** yarma ve dolgu sınırı biraz açıldı (`max_cut` 3,5 → 4,4; `max_fill` 4 → 6 birim), yaklaşım rampaları yumuşadı. Oyun arazisinde otobanın boyuna eğimi en çok **%16,1** (1570 örnekte tek yer, bir tünel ağzının önü); §172'deki %16 sınırı **%17** olarak güncellendi.
- **Eski sefer kayıtları:** kayıttaki konum yalnız gerçekten serbest hareket eden hedeflerde (gemiler, yer değiştiren savunmalar) kullanılır. Köprü, görev paketindeki yerinde durur; devriye gezen hedef (konvoy) kaydedilen ilerleme payıyla görevin bugünkü hattına oturur. Paket güzergâhı değişince eski kayıt hedefi yolun dışında bırakmaz.
- **Tünele giren araç** aynı karede gizlenir (önceden bir kare görünüyordu).
- Köprü sayısı 7, tünel 16, toplam hedef 90: değişmedi.

| Değer | Dosya | Başlangıç |
|---|---|---|
| `roads.hub_snap` | `tools/maps/girit.json` | 150 birim |
| `roads.grade.max_cut` / `max_fill` | aynı | 4,4 / 6 birim |

**Kabul testi:** `tests/test_girit_bridges.gd`, `tests/test_girit_field.gd`, `tests/test_mission_save.gd`.

## 195. Girit: liman ayrıntıları (kullanıcı isteği, 25 Aralık 2026: "limanları daha da detaylandırabiliyor muyuz" → "başla")

Üç deniz üssü (§110, §136) az parçalı ve birbirine benzer duruyordu. Eklenenlerin hepsi **yalnız görüntüdür**: vurulamaz, hedef sayısı (90) değişmez.

- **İskele** (`naval_base_view.gd › _detail_pier`, büyütülmüş üste): kenar bordürü, 12 birimde bir beton derzi, ortada asfalt şerit ve kesik çizgi, 20 birimden geniş iskelede çift vinç rayı ve yük istifleri, uçta sarı şerit ve kırmızı beyaz fener (gece kırmızı ışık). Hepsi iskele başına tek ağdır.
- **Yakıt iskelesi** (`piers[].use: "fuel"`; varsayılan `"cargo"`): asfalt ve ray yerine ikiz boru hattı ve dolum kolları. Marathi'nin güney iskelesi yakıt iskelesidir.
- **Dalgakıran**: düz kutunun üstüne taş dolgu (tek MultiMesh; kayaların yeri sıra numarasından türetilir, rastgelelik yok) ve ucunda yeşil beyaz fener.
- **Saha boyaları** (`naval_bases[].marks`, en çok 32): `road` (`points`; 14 birim asfalt, kenar çizgisi, kesik orta çizgi; bütün yollar birlikte boyanır, kavşakta çizgi şeridi kesmez), `parking` ve `hatch` (`from`, `to` köşeli dikdörtgen; 7 birimlik park yerleri / sarı taralı yükleme alanı). Beton saha dokusuna boyanır.
- **Yeni süs türleri** (`props`, `harbour_kit.gd`; kodla çizilir, tür başına paylaşılan tek ağ): `gate` (bariyer kollu giriş kapısı, nöbetçi kulübesi, zikzak beton bloklar), `barrier`, `pipes`, `mast` (haberleşme direği, gece kırmızı ışık), `generator`, `boat` (hizmet botu), `buoy_red` / `buoy_green` (gece ışıklı), `boom` (yüzer liman bariyeri). Yüzenler zemine değil deniz yüzeyine oturur. Süs üst sınırı üs başına 64'ten 96'ya çıktı.
- **Limanlar arası fark:** Suda ana üs (dört vinç, iki kapı, üç iskeleye inen yol ağı, araç parkı, giriş şamandıraları); Marathi yakıt ve ikmal limanı (tanklardan yakıt iskelesine boru hattı, tanker parkı, batı kapısı); Kyriamadi küçük bot ve helikopter üssü (taş dalgakıran, üç bot, liman ağzında yüzer bariyer, beton bariyerler).
- Çit, kapıların önünde açıktır. Suda'da kamyonlar park yerine, Marathi'de yola alındı; yolun üstünde kalan konteynerler kaydırıldı. Suda'nın 3. iskelesindeki vinç raya çekildi (hedef kaydı `souda/buildings/4` aynı parçadır).

## 196. Girit: liman tesisleri ve kapı bağlantı yolları (kullanıcı isteği, 25 Aralık 2026: "commitle, devam et")

§195'in devamı; hepsi **yalnız görüntüdür**, hedef sayısı değişmez.

- **Yeni süs türleri** (`harbour_kit.gd`): `drydock` (yüzer havuz: ponton, iki yan duvar, duvar üstü vinçler, içinde astar boyalı bakımdaki gemi; gece çalışma ışığı), `slipway` (denize inen kızak, kızak arabasında bot, karada sundurma), `bunker` (toprak örtülü mühimmat sığınağı; çevresinde bitki ve kaya dikilmez), `flag` (bayrak direği; gerçek bir ülke bayrağı değildir). Yüzer havuz ve kızak deniz seviyesine oturur.
- **Kapı bağlantı yolu** (`naval_bases[].links`, en çok 8; `points` 2–6 nokta): kapıyı arazideki yola bağlayan kısa asfalt. Sahanın dışında ayrı bir kaplamadır; `yards` gibi üs alanı sayılmaz (birlik yerleşimini ve yol aracını etkilemez).
- **Yerleşim:** Suda'da batı iskelesinin açığında yüzer havuz, sahanın kuzeyindeki yamaçta üç sığınak, iki kapıya bağlantı yolu; Marathi'de batı kapısına bağlantı yolu; Kyriamadi'de güney kıyıda kızak. Üç üste birer bayrak direği.
- Yapılmadı: dönen vinç bomu. Vinç modeli tek parçadır ve vurulabilir hedeftir; bomu ayrı döndürmek için modelin Blender'da bölünmesi gerekir.

## 197. Girit: uçak gemisi görev grubu (kullanıcı isteği, 25 Aralık 2026: "uçak gemisi, 2 fırkateyn, 2 korvet, 1 denizaltı takım hâlinde adanın batı ucunda sürekli hareket hâlinde olsun")

Uçak gemisi artık tek başına değil, refakat gemileriyle **tek grup** olarak dolaşır. Kullanıcı kararları: grup "karma" kurulur (uçak gemisi, bir fırkateyn ve bir korvet eski yerinden gelir, bir fırkateyn ve bir korvet yeni eklenir; limanlarda birer gemi kalır); denizaltı su üstünde seyreden, vurulabilir bir hedeftir.

- **Grup hareketi** (`naval_patrol.gd`, `ships[].offset`): gruptaki bütün gemiler aynı rotayı ve aynı hızı paylaşır; her birinin rota noktasına göre sabit bir yeri vardır (`offset`: sancak, ileri; birim). Konum yine yalnız görev saatinden hesaplanır. `offset` verilen gemi rıhtıma uğrayamaz (`dock_seconds` 0 olmalı).
- **Dizilim** (uçak gemisi merkezde):

| Gemi | Yer (sancak, ileri) |
|---|---|
| `carrier_1` uçak gemisi | 0, 0 |
| `frigate_2`, `frigate_3` fırkateyn | ∓260, +280 (iki yanda önde) |
| `corvette_1`, `corvette_3` korvet | ∓260, −300 (iki yanda arkada) |
| `submarine_1` denizaltı | 0, +520 (en önde) |

- **Rota:** adanın batı açığında kapalı tur, (1500, 2600) → (2100, 3200) → (2100, 5800) → (1500, 6400) → (900, 5800) → (900, 3200); hız 6 birim/sn. Batı kıyısına en yakın nokta yaklaşık 9 km açıktadır.
- **Limanlarda kalanlar:** `frigate_1` (Marathi) ve `corvette_2` (Kyriamadi) eski rotalarında.
- **Denizaltı** (`ground_targets.json › submarine`, gemi sınıfı `submarine`): can 260, boy 68 m, hava savunması yok (`unarmed: true`; eski "her devriye gemisi HİSAR taşır" varsayılanı uygulanmaz). Su üstünde seyreder; dalmaz.
- **Hasar kuralı (§183) aynen geçerli:** canı %60'ın altına inen gemi gruptan ayrılır, kuzey kıyısı boyunca Suda / Marathi'deki yerine döner; ayrılırken yerinden rota çizgisine süzülür (sıçramaz). Kalan gemiler dizilimdeki yerlerini korur.
- **Hedef sayısı 90 → 93** (yeni fırkateyn, yeni korvet, denizaltı). Eski kayıtlardaki gemi canları kimlikle eşleştiği için korunur; yeni gemiler tam canla başlar.

## 198. Girit: görev grubu gemileri limana seyir hızıyla döner (kullanıcı kararı, 25 Aralık 2026: "çıkart, yalnızca görev grubu için")

Görev grubu (§197) batı açığında, limanı ise Suda / Marathi'dedir: dönüş yolu 10.000–15.000 birimdir ve yarı hızla (§183) oyun saatiyle 55–85 dakika sürüyordu.

- `mission.json › ships[].return_factor` (0,1–2; isteğe bağlı): hasarlı geminin limana dönüş hızı çarpanı. Verilmezse genel kural (`game_settings.json › naval_damage.return_speed_factor`, 0,5) geçerlidir.
- Görev grubunun altı gemisinde `return_factor` **1,0**: hasarlıyken seyir hızıyla (6 birim/sn) dönerler; dönüş 28–42 dakikaya iner.
- Limanlarda kalan `frigate_1` ve `corvette_2` yine yarı hızla döner; §183'ün "hasarlı gemi daha yavaş ilerler" kuralı onlar için değişmedi.

## 199. Girit: üsse yakın liman güneybatıya taşındı — Palaiochora (kullanıcı isteği, 25 Aralık 2026: "UAV üs bölgesine yakın olan liman, TOR ve korveti adanın güneybatı bölgesindeki uygun bir noktaya taşıyalım")

Kyriamadi deniz üssü İHA ana üssüne yaklaşık 7 km uzaktaydı. Liman, TOR'u ve korvetiyle birlikte güneybatı kıyısındaki **Palaiochora** yarımadasına taşındı (gerçek bir liman kasabası; harita izdüşümünde yaklaşık (4266, 6477)).

- **Liman** (`map.json › naval_bases › palaiochora`, eski kimlik `kyriamadi`): bütün yerleşim (saha, iskele, dalgakıran, yapılar, süsler, saha boyaları) aynı düzende (−23730, +600) birim kaydırıldı. Saha (4178, 6290)–(4330, 6520). Ad: "Palaiochora Deniz Üssü".
- **Arazi** (`tools/maps/girit.json › pads`): Kyriamadi'nin iki düzleme alanı listeden çıkarıldı; yerine deniz alanı (4040, 6440; yarı boyut 135 × 110; kot 0) ve saha alanı (4260, 6405; 85 × 130; kot 2,5 birim) eklendi. Yalnız yeni iki alan araziye işlendi; yollar, tüneller ve köprüler değişmedi. Eski adadaki düzlük 26 Aralık 2026'da doğal araziye döndürüldü: (27603–28104, 5625–5979) aralığındaki 10 783 örneğin yüksekliği düzleme öncesi araziden (`e5889b4` öncesi `terrain.bin`) alındı, iki arazi bölgesi `paint.py` kuralıyla yeniden boyandı, kıyı uzaklığı yalnız adacığın çevresinde yenilendi. Yol tesviyesinin ham arazisi de aynı biçimde düzeltildi; yollar, tüneller, köprüler ve diğer alanlar değişmedi.
- **TOR-M1** `tor_palaiochora` (eski `tor_kyriamadi`): (3800, 6310), limanın yaklaşık 4 km batısındaki kıyı düzlüğünde; 12 km menzili limanı örter.
- **Korvet** `corvette_2`: limanın güneyindeki açıkta dolaşır, (3600, 6650) → (4500, 6700) → (4600, 7100) → (3700, 7050); liman yolu (3800, 6520) → (3960, 6420), yüzer bariyerin dışında demirler.
- **Hedef kimlikleri:** `kyriamadi_nb_pier_1` → `palaiochora_nb_pier_1`, `kyriamadi_nb_fuel` → `palaiochora_nb_fuel`. Eski harekât kayıtlarında bu iki hedefin ve TOR'un hasarı yeni kimlikle eşleşmez (tam canla başlarlar). Hedef sayısı değişmedi (93).

## 200. Girit: Palaiochora limanı kara yoluna bağlandı (25 Aralık 2026)

Liman ana adaya taşınınca (§199) yol ağına bağlandı.

- **Yol** (`tools/maps/girit.json › roads.links › "souda_ab - palaiochora"`): Suda hava üssü kavşağından (8515, 2795) liman kapısının önüne (4356, 6386), 56,3 km. Sınıfı `road` (asfalt kol): köprü hedefi eklemez, hedef sayısı 93 kalır. En yüksek nokta yaklaşık 900 m, en büyük eğim %21, tünel yok. Eski 48 yol parçası ve 16 tünel değişmedi; yol parçası sayısı 49.
- **Kapı** (`map.json › naval_bases › palaiochora`): doğu çitinde (4330, 6386) kapı, çitte 24 birimlik boşluk, kapıdan iç yola saha yolu ve dışarıdaki yola bağlantı (`links`).

## 201. Mühimmatın uçaktan çıkış noktası ve askı düzeni (yapılacaklar: "füzelerin İHA üzerinden çıkış noktaları kontrol edilsin", 25 Aralık 2026)

Ölçüm ve görüntü: çıkış noktası yalnızca "az önce boşalan askı" idi ve kalan mühimmat her atıştan sonra içten dışa yeniden diziliyordu. Üç kusur vardı: askı sayısından fazla mühimmat taşınırken (TB2: 4 askı, 24 yuva) hiçbir askı boşalmadığı için mühimmat gövdenin altından çıkıyordu; karışık yükte atılan tipin değil en dıştaki askının konumundan çıkıyordu; bir kanattan mühimmat çıkarken öbür kanattaki siliniyordu.

- **Mühimmat uçuş boyunca kendi askısında kalır** (`aircraft_view.gd › show_stores`). Atılan mühimmatın askısı boşalır, diğerleri yer değiştirmez. Askılar yalnız ilk gösterimde, ikmalde ve yük değişince yeniden dağıtılır.
- **Dağıtım:** büyük mühimmat içte. Yük askıdan fazlaysa her tip sırayla ikişer askı alır (iki kanat dengeli dolar), kalanı yedekte bekler.
- **Çıkış noktası:** atılan tipi taşıyan askı. Aynı tipi birden çok askı taşıyorsa atışlar askıları sırayla kullanır (sol, sağ; içten dışa). O tipin yedeği varsa askı aynı tiple dolu kalır, yoksa boşalır.
- Atılan tip hiçbir askıda değilse (yalnız yedekte) ve askısı olmayan XQ-58A Valkyrie'de çıkış gövdenin 3 birim altındandır. ANKA-3'ün özel askı ve iç hazne kuralları değişmedi.
- Hangar ve hazırlık önizlemesi aynı dağıtımı kullanır (`kit.gd › slots_of`; uçuş ve önizleme tek kuraldan beslenir). Askıdan fazla karışık yükte önizleme de her tipten ikişer askı gösterir.

## 202. Oynanış testi bulguları: atak sonrası bekleme, beklerken mühimmat seçimi, bildirim yeri (25 Aralık 2026, "bulguları gider")

Ekrandan oynanış testinde üç kusur görüldü.

- **Hedef vurulunca uçak bulunduğu yerde bekler** (`mission_scene_3d.gd › _update_attack`). Önceden uçak, vurulan hedefin çevresindeki atak dairesinde kalıyordu; dairenin yarıçapı seçili mühimmatın menziline bağlı olduğu için (§57) SOM-J ile yaklaşık 85–90 km oluyor, uçak açık denize sürükleniyordu. Artık hedef devre dışı kalınca uçak o anki konumunda bekleme dairesine (§148) geçer.
- **Atış beklerken mühimmat yeniden seçilir.** Otomatik seçim (§169) yalnız atış emri verilirken yapılıyordu; pistte verilen emirde seçilen MAM-C, hedefe varıldığında alçak irtifada hiç atılamıyor (`too_low`), uçak atış yapmadan savunmanın altında dönüyordu. Artık bekleyen atışta engel sürdükçe seçim yinelenir; elle seçim yine korunur. Hiçbiri atılamıyorken bu irtifada hiç atılamayan mühimmat, atılabilecek bir başkasının önüne geçmez (`munition_choice.gd`).
- Beklerken engel "bu irtifadan atılamaz"a dönerse oyuncuya bir kez bildirilir (`attack.too_low`).
- **Bildirim (toast) üst şeridin içinde gösterilir** (`toast.gd`): önceden şeridin hemen altında, tedarik ekranındaki sekmelerin üstüne biniyordu.

## 203. İHA üssü: hangarların içi dolduruldu (26 Aralık 2026, "hangarın içi boş görünüyor; personel de ekleyelim")

Yalnız görüntüdür; oyun kuralı ve sayı değişmez (`base_model.gd › _hangar_fill`, iki büyük hangar).

- **Bakım hattının karşısındaki yan duvar:** iki katlı parça rafı (sandıklar, variller), sehpada yedek motor, tekerlekli yer güç ünitesi, iki mühimmat arabası, yangın dolabı ve söndürücüler.
- **Arka duvar boydan boya:** altı gözlü üç katlı palet rafı, ortada soyunma dolapları ve oturma sırası, üstünde duvara asılı camlı vardiya odası.
- **Tavan:** iki ray üzerinde köprü vinç ve kanca (uçakların üstünde, yere engel değil). Duvarlarda sarı uyarı kuşağı, zeminde park yeri köşe işaretleri.
- **Personel:** hangar başına üç yeni teknisyen (raf, yedek motor, güç ünitesi); tezgâhtakiyle birlikte dört kişi, eğilip doğrularak çalışır.
- **Açıklık:** bütün donanım duvar şeridindedir ve engel listesine yazılır; en geniş kanat (yarı açıklık 50,15) ve en uzun gövde (yarı boy 20,29) giriş ve çıkış yolunda hiçbirine değmez (`test_hangar`). Arka duvar donanımı en uzun uçağın ucuna yaklaşık 0,3 birim kalır; derinliği artırılamaz.

## 204. Ortak araç yapısı, 1. adım: tek ölçek kuralı (27 Aralık 2026, "her aracı bir kez hazırlayıp her haritada kullanmak istiyorum")

Amaç (ROADMAP › Ortak Araç Yapısı): bir araç bir kez hazırlanır (model, ölçü, hasar aşamaları, yanma ve parçalanma, fırlatma) ve gerçek ölçekli her haritada tek satırla kullanılır. Eski sıkıştırılmış ölçekli harekât haritaları olduğu gibi kalır. Üs parçaları (pist, sığınak, iskele) kapsam dışıdır: haritanın üs yerleşimine bağlıdır.

**Tek ölçek kuralı** (`mission_scene_3d.gd › _unit_draw`): gerçek ölçekli haritada bir aracın çizim ölçeği (birim / metre) = `view3d.json › target_visual_scale.units` ÷ haritanın ölçeği (`unit_m`). `units` = **25** (görsel büyütme; kuralları etkilemez). Türe özel katsayı gerekirse aynı sözlüğe aracın kimliğiyle yazılır. Eski haritada ölçek `model_scale` olarak kalır.

- Önceden yalnız TOR-M1, S-300 ve Patriot bu hesabı kullanıyordu (üç ayrı `25` satırı); genel hedefler (depo, radar, komuta, konvoy, THAAD, dağ deposu) ve kara birlikleri (tank, top, piyade) sabit 2,5 birim/metre çiziliyordu. Girit'te (`unit_m` 10) sonuç aynıdır: 25 ÷ 10 = 2,5; görünüm değişmedi. Başka ölçekte bir haritada artık hepsi birlikte ölçeklenir.
- Genel hedefte model, görünen boy (seçim çerçevesi, yazı) ve nişan/duman noktası aynı katsayıyla büyür (`ground_target_view.gd › unit_scale`). Kara birliğinde araç ağları ve diziliş aralıkları aynı sayıyı kullanır (`scenery_view.gd`).
- Hedefin çevresindeki askerler ve kışla binaları henüz bu katsayıya bağlı değildir (2. adımda).

**Savunmaların gerçek boyu** (`data/air_defense.json › visual.size_m`, metre; gerçek ölçekli haritada hedef boyu = `size_m` ÷ `unit_m`): yeni eklenenler KORKUT 7, SUNGUR 6, HİSAR A+ 8, HİSAR O+ 12, SİPER 14, SAMP/T 30 (batarya yerleşimi, Patriot gibi). Önceden yalnız TOR-M1 8, S-300 40, Patriot 30 vardı; diğerleri gerçek ölçekli haritaya konsa eski ölçekte ve yanlış efekt katmanında çizilirdi. Gemi üstü (Sea Sparrow, RAM) ve omuzdan atılan (Stinger) savunmaların ayrı modeli yoktur, ölçü taşımazlar.

**Düzeltilen hata:** gerçek ölçekli haritada hasarlı kara savunmasının duman ve alevi küçültülmüş efekt katmanına bölünmemiş koordinatla veriliyor, yangın boyutu her karede 1'e dönüyordu (`defense_view.gd`).

## 205. Ortak araç yapısı, 2. adım: tek hasar ve efekt bileşeni (27 Aralık 2026)

Yalnız görüntüdür; sayı ve oyun kuralı değişmez. Hasar görüntüsünün kuralları tek dosyadadır: `scripts/view3d/unit_damage.gd`. Dört hedef görünümü (genel hedef, hava savunması, üs parçası, dolaşan gemi) bu bileşeni çağırır; bir aracın hasar görüntüsü hangi listeden yerleştirildiğine ya da haritaya göre değişmez.

- **Hedef yazısı** (`caption`): sağken ad ve can, imha edilince çarpı, ad ve hasar durumu. Önceden iki sınıfta ayrı yazılıydı.
- **Yangın ve duman** (`burn`): şiddet = en az 1 (duman), hasar durumu − 1 (2 alev, 3 büyük alev; §189). Boyut hedefin ekrandaki boyundan türer (`effects_3d.gd › fire_scale_for`). Konum görünümün `get_fire_point` noktasıdır: küçültülmüş efekt katmanında koordinat ölçeğe bölünür. Canı tam hedef yanmaz.
- **Yanık renk** (`char_meshes`, `BURNT` = `2b2826`) ve **araç enkazı** (`wreck_vehicle`: 0,14 rad yana yatma, yükseklik × 0,85) tek tanımdan.
- Dolaşan geminin çok noktalı güverte yangını (§183) kendi kuralında kalır; yanık rengi ortak bileşenden alır.

**Düzeltilen hatalar:** hareketli hedeflerde (konvoy, eski haritalardaki gemi, hava savunması) yangın her karede boyutsuz yeniden veriliyor, hedefin boyuna göre hesaplanan yangın boyutu 1'e dönüyordu. Artık her çağrı aynı boyutu verir.

Kapsam dışı kalan: parça parça çökme (`target_models.gd › apply_state`), üs parçalarının yıkımı (krater, uçağın üçe bölünmesi) ve geminin yana yatıp batması kendi yerlerinde durur; bunlar 3. adımda araç tanımına bağlanacaktır.

## 206. Ortak araç yapısı, 3. ve 4. adım: araç kaydı ve tek yerleştirme listesi (27 Aralık 2026)

Amaç: bir araç bir kez tanımlanır, her gerçek ölçekli haritada tek satırla yerleştirilir.

**Araç kaydı (`data/units.json`).** Her aracın tek kimliği vardır; kayıt onu ailesine ve var olan katalog girdisine bağlar. Sayısal değerler (can, menzil, boy) yine kendi dosyasında durur (`air_defense.json`, `ground_targets.json`); kayıt onları tekrarlamaz.

| Aile | Araçlar | Bağlandığı kayıt |
|---|---|---|
| `defense` | korkut, sungur, hisar_a, hisar_o, siper, samp_t, tor_m1, s300, patriot | `air_defense.json` › `defense_id` |
| `field` | tank_leopard, tank_m60, tank_abrams, artillery, infantry, road_bridge | birlik türü `kind`, hedef `target_id`, tankta `tank` |
| `target` | mountain_depot, convoy, depot, radar, command_center, thaad | `ground_targets.json` › `target_id` |
| `ship` | carrier, frigate, corvette, submarine | `target_id`, `class`, varsayılan `speed` |

**Tek yerleştirme listesi.** Görev dosyasında (`mission.json`) `units` listesi; her satır `id`, `unit` ve ailesinin alanlarını taşır:

- `{"id": "sam_1", "unit": "s300", "position": [8330, 2720]}`
- `{"id": "tanks_north", "unit": "tank_leopard", "position": [9800, 5330], "facing_deg": 350}` (isteğe bağlı `span`)
- `{"id": "depot_1", "unit": "mountain_depot", "position": [10210, 6260], "facing_deg": 30}` (isteğe bağlı `patrol`)
- `{"id": "fleet_1", "unit": "frigate", "route": [[1500, 2600], [2100, 3200]]}` (isteğe bağlı `speed`, `port`, `offset`, `dock_seconds`, `return_factor`)

Kurallar:

- Liste yüklenirken ailesine göre eski dört listeye (`defenses`, `scenery`, `field_targets`, `ships`) açılır; sonraki bütün doğrulama (kara/deniz, harita sınırı, kimlik çakışması) aynıdır. Eski listeler okunmaya devam eder ve yeni listeyle birleşir.
- Bilinmeyen araç tipi, aileye ait olmayan alan veya 128'den fazla satır görevi geçersiz kılar.
- Üs parçası (`targets`) artık zorunlu değildir: yalnız `units` ile kurulan taarruz görevi geçerlidir; hiç hedef yoksa görev reddedilir.
- Tank ve top bataryalarındaki tek tek araç hedeflerinin yeri, görünümle aynı ölçek kuralından (§204) gelir; harita ölçeği değişince birlikte kayar.
- Girit'in görev dosyası bilerek çevrilmedi: dosya özeti görev parmak izine girdiği için değişmesi süren harekât kayıtlarını geçersiz kılabilir. Test, Girit'in yeni şemayla yazılınca aynı listeleri verdiğini doğrular (`tests/test_units.gd`).
- Üs parçaları (pist, hangar, liman yapıları) bu yapının dışındadır; haritaya özgü kalır.

## 207. Ortak araç yapısı, 5. adım: fırlatma ağzı ve kademeli yanık (27 Aralık 2026)

Yalnız görüntüdür; atış ve hasar kuralları değişmedi.

**Fırlatma ağzı.** Önceden yalnız S-300 ve Patriot'un füzesi kendi kanisterinden çıkıyordu; öbür savunmalarda füze aracın üstündeki direk noktasından çıkıyordu. Artık her kara savunmasında füzenin çıktığı parça modelde işaretlidir (`muzzle`):

| Savunma | Füzenin çıktığı yer | Çıkış | Ağızda parlama ve duman |
|---|---|---|---|
| KORKUT | iki silah aracının namlu ucu (sırayla) | hedefe doğru | yok (top) |
| SUNGUR | kuledeki tüplerin ağzı | hedefe doğru | var |
| HİSAR-A+ | iki kanister bloğunun tepesi (sırayla) | dik | var |
| HİSAR-O+ | kanister bloğunun tepesi | dik | var |
| SİPER | eğik kalkan bloğun üst ucu | hedefe doğru | var |
| SAMP/T | dik bloğun tepesi | dik | var |
| Tor-M1 | kule tavanındaki kapaklar | dik | var |
| S-300, Patriot | değişmedi (§158) | | |

- Ağız noktası elle ölçülmez: işaret bir yöndür ("yukarı bakan yüz", "öne bakan yüz") ve nokta modelin ağlarından hesaplanır (`TargetModels.mouth_point`). Blok dikilirken ağız da onunla yükselir. Yeni bir fırlatıcı eklerken tek satır yeter.
- Yıkılan fırlatıcı ateş etmez; hepsi yıkıldıysa eski direk noktası kullanılır (değişmedi).

**Kademeli yanık.** Tank, obüs ve zırhlı araç önceden imha edilene kadar boyası hiç bozulmadan duruyordu (yalnız duman vardı). Artık hasar durumu ilerledikçe boya kararır; pay, savunma modelleriyle aynı tablodan gelir (durum 1–4: 0,12 / 0,24 / 0,38 / 0,52). İmhada eskisi gibi tamamen kararır, süspansiyonu çöker ve yana yatar. Kararma araca özeldir; aynı bataryadaki sağlam araçlar etkilenmez (`UnitDamage.wear_meshes`).

Test: `tests/test_launch_points.gd`.

## 208. Ortak araç yapısı: fırlatma tanımları veri dosyasında (27 Aralık 2026)

§207'deki fırlatma bilgisi model kodundan `data/units.json` › `launchers` tablosuna taşındı. Anahtar savunmanın model türüdür (`air_defense.json` › `visual.model`); aynı modeli kullanan bütün savunmalar aynı tanımı alır.

| Alan | Anlamı |
|---|---|
| `parts` | füzenin çıktığı parçaların adı (adı bununla başlayan bütün parçalar; birden çoksa sırayla atarlar) |
| `mouth` | ağzın yönü: `up` (yukarı bakan yüz) ya da `forward` (öne bakan yüz) |
| `vertical` | füze dik çıkıp sonra hedefe döner |
| `blast` | ağızda parlama ve duman |
| `missile` | uçan füzenin özel biçimi (`48n6`, `pac3`); yoksa ortak füze |

| Model | Parça | Ağız | Dik | Parlama |
|---|---|---|---|---|
| gun (KORKUT) | Gun | forward | hayır | hayır |
| manpads (SUNGUR) | Turret | forward | hayır | evet |
| tracked (HİSAR-A+) | Launcher | up | evet | evet |
| vls (HİSAR-O+) | Launcher | up | evet | evet |
| long_range (SİPER) | Launcher | up | hayır | evet |
| samp_t | Launcher | up | evet | evet |
| tor_m1 | Turret | up | evet | evet |
| s300 | Tube | up | evet | evet |
| patriot | Pack | up | hayır | evet |

Tor-M1, S-300 ve Patriot'ta ağız noktası modelde elle ölçülmüş olarak durur (kapak ve kanister yerleri); tablo onlarda yalnız çıkış biçimini belirler. Parça parça çökme sıraları model kodunda kalmaya devam ediyor.

## 209. Ortak araç yapısı: hasar sıraları ve ölçülü ağız noktaları veri dosyasında (27 Aralık 2026)

§208'de kodda kalan iki bilgi de `data/units.json` dosyasına taşındı. Değerler değişmedi; yalnız yeri değişti.

**Hasar sırası (`damage_stages`).** Model türüne göre, her adlı parçanın hangi hasar durumunda yıkılacağı (1 hafif hasar … 4 devre dışı). Parçanın *nasıl* yıkılacağı (eğilme, devrilme yönü) modelde kalır.

| Model | Sıra |
|---|---|
| gun (KORKUT) | A aracı: namlu ve takip radarı 2, kule 3, gövde 4 · B aracı: namlu ve takip radarı 3, kule 3, gövde 4 · komuta aracı: radar 2, gövde 4 |
| manpads (SUNGUR) | kule 2 |
| tracked (HİSAR-A+) | radar ve E/O 2, sol blok ve direk 3, sağ blok ve gövde 4 |
| vls (HİSAR-O+) | direk ve E/O 2, kanister bloğu 3, gövde 4 · radar aracı: anten 2, gövde 4 |
| long_range (SİPER), samp_t | blok ve pistonlar 3, gövde 4 · radar aracı: anten 2, gövde 4 |
| tor_m1 | arama radarı 2, kule 3 |
| s300 | arama radarı ve alçak irtifa direği 1, A ve D kanisterleri ve angajman radarı 2, B ve C kanisterleri ve komuta aracı 3, gövdeler 4 |
| patriot | anten direği 1, A paketi ve radar 2, B paketi ve güç ünitesi 3, gövdeler 4 |

**Ölçülü ağız (`launchers` › `mouth_m`).** Tor-M1 `[0, 1.58, 0]`, S-300 `[0, 6.9, 1.19]`, Patriot `[0, 4.65, 2.36]`: parçanın ekseninden metre. Verilirse yön (`mouth`) yerine bu nokta kullanılır.

Kodda kalan: adsız küçük parçaların (kod çizimi modellerde teker, tüp gibi) sırası ve model dosyası bulunamazsa kullanılan yedek çizimler.

## 210. Malta haritası ve deneme harekâtı (2.0 MALTA-1; kullanıcı kararı, 27 Aralık 2026: "Malta adasının benzeri bir harita oluşturalım, testlerimizi yapalım")

Amaç: ortak araç yapısını (§204–§209) Girit'ten farklı ölçekte, gerçek bir haritada sınamak.

**Harita (`content/malta_v1`).**

| Özellik | Değer |
|---|---|
| Kaynak | Copernicus GLO-30 ölçülmüş yükseklik (Girit ile aynı yol, `docs/HARITA_REHBERI.md`) |
| Ölçek | 5 m/birim (Girit 10) |
| Boy | 9216 × 9216 birim = 46 × 46 km; Malta, Gozo, Comino ve Filfla |
| En yüksek nokta | 251,8 m (gerçek: Ta' Dmejrek 253 m) |
| İzdüşüm merkezi | 35,94° K, 14,38° D |
| İHA ana üssü | güneybatı köşesinde kurgusal adacık, konum [1400, 8100], pist yönü 060° (Malta'ya doğru) |
| Bitki yoğunluğu | 0,6; 14 orman kümesi (Malta'nın %4'ü ormanlık) |

Sivil yerleşim kurulmadı (AGENTS.md); hava ve deniz üsleri bu adımda yok.

**Görevler.** `malta_recon_v1` serbest uçuş (üsten kalkış). `malta_strike_v1` "Malta Harekâtı": üs parçası yok, bütün birlikler yeni tek `units` listesiyle yazıldı (§206). Ödül çarpanı 2.

| Aile | Birlikler |
|---|---|
| Hava savunması (8) | Tor-M1: Luqa, Büyük Liman, Gozo · HİSAR-A+: Rabat · KORKUT: Luqa, Hal Far · SUNGUR: Dingli, Mellieħa |
| Kara birliği (8) | Tank: Ta' Qali (Leopard), Luqa (Abrams), Gozo (M60) · Top: Mellieħa, Hal Far · Piyade: Dingli, Marsaxlokk, Mġarr |
| Genel hedef (7) | Radar: Dingli, Gozo · Komuta merkezi: Rabat · Depo: Hal Far, Ta' Qali · THAAD: Mosta · Konvoy: ada ortası |
| Gemi (4) | Fırkateyn (kuzeydoğu kıyısı), korvet (Gozo kanalı), uçak gemisi (güneydoğu), denizaltı (güney) |

- Uzun menzilli sistemler (S-300 150 km, Patriot 100 km, SAMP/T, SİPER, HİSAR-O+ 40 km) bilerek konmadı: harita 46 km olduğu için ana üssü kalkışta menzile alırlardı. En uzun menzilli kara savunması HİSAR-A+ (15 km); ana üs hiçbirinin menzilinde değil.
- Konumlar gerçek yerlerin yakınındaki en düz noktalara oturtuldu (ölçülmüş yükseklikten); birlikler arası en az 320 birim.

**Bu haritanın bulduğu ve giderilen hatalar.**

- Kışlalar paket haritasında arazi yüklenmeden planlanıyordu (Girit'te kışlalı hedef olmadığı için görünmemişti); yükseklik okunamıyor, betik hatası veriyordu. Paket haritasında kışlalar artık arazi yüklendikten sonra yerleşir; ağaçlar önceden hedefin çevresindeki halkadan temizlenir.
- Kışla ve askerler tek ölçek kuralına (§204) bağlandı: halka uzaklığı, bina boyu, aralık ve devriye yarıçapı araçlarla aynı ölçekle büyür. Eski haritalarda ve Girit'te değer aynı kalır.
- `tools/map/terrain.py` Windows'ta orman kümesi olan haritada bozuk dosya yazabiliyordu (işçi süreçler betiği yeniden çalıştırıp aynı dosyaya yazıyordu); düzeltildi.

**Bilinen durum.** 5 m/birimde her şey uçağa göre Girit'tekinin iki katı büyük görünür (uçak modeli ölçeğe bağlı değil, §117); 46 km'lik haritada 25 kat büyütülmüş depo ve 10 kat büyütülmüş uçak gemisi adaya göre iri durur. Bu durum §211 ile giderildi (haritanın büyütme payı 0,5).

Test: `tests/test_malta.gd` (17 denetim).

## 211. Malta üsleri ve haritaya özel büyütme payı (2.0 MALTA-2; kullanıcı onayı, 27 Aralık 2026: gerçek Luqa ölçüsü, Malta'da büyütme yarıya)

**Büyütme payı.** `map.json › visual_scale` (0,2–3; yazılmazsa 1): haritadaki araç, gemi ve pist hedefi katsayıları (`view3d.json › target_visual_scale`) bu payla çarpılır. Malta 0,5.

| Ne | Girit (10 m/birim, pay 1) | Malta (5 m/birim, pay 0,5) |
|---|---|---|
| Araç büyütmesi | 25 kat | 12,5 kat |
| Gemi büyütmesi | 10 kat | 5 kat |
| Araç çizim ölçeği | 2,5 birim/metre | 2,5 birim/metre |

- Uçak modeli ölçeğe bağlı olmadığı için (§117) hedefler uçağa göre iki haritada aynı boyda görünür.
- Üs efektleri ve üslerin sabit boylu ayrıntıları (çit, direk, kamyon, saha boyası) da aynı payı izler. Üslerin `scale` değeri gerçek katsayıdır: Luqa 12,5, limanlar 5.
- Yalnız görüntüdür: menzil, hasar ve isabet kuralları değişmez.

**Üsler.**

| Üs | Kaynak | İçerik |
|---|---|---|
| Luqa hava üssü | pist uçları uydu görüntüsünden ölçüldü | Ana pist 3364 m (yön 134°), ikinci pist 2397 m (yön 234°), 5 sığınak, 3 hangar, kule, 3 yakıt tankı, 4 F-16 |
| Büyük Liman deniz üssü | yer gerçek, yerleşim kurgusal | 3 iskele, 3 vinç, 2 depo, kule, ikmal gemisi |
| Marsaxlokk deniz üssü | yer gerçek, yerleşim Girit'teki Marathi'den | 2 iskele (biri yakıt), 2 depo, 3 yakıt tankı, ikmal gemisi |

- Luqa'nın ana pisti gerçekte ikinci pistle kesişir. Pist enleri büyütüldüğü için iki pist üst üste binmesin diye ana pistin başı 180 m ileri alındı.
- Arazi: Luqa çevresi 75 m kotunda düzlendi; Büyük Liman'da rıhtım sahası Üç Şehir burunlarının yerine kuruldu, Marsaxlokk'ta iki kara çıkıntısının ucu iskeleler için denize açıldı (`tools/maps/malta.json › pads`).
- Harekâta 25 üs hedefi eklendi; toplam 59 hedef. Tor-M1 (Luqa, Büyük Liman), KORKUT (Luqa) ve Abrams bataryası üslerin çevresine taşındı.

**Giderilen hata.** Ölçeği 10 m/birimden farklı haritada deniz üssünün beton sahası (`yards`) yanlış yere çiziliyordu (Girit'te görünmez).

Test: `tests/test_malta.gd` (25 denetim).

## 212. Malta yolları, köprüleri ve oynanış ölçümü (2.0 MALTA-3, 27 Aralık 2026)

Yollar Girit'teki araçla üretildi (`tools/map/roads.py`, §147, §171–§173; ayar: `tools/maps/malta.json › roads`). Yol genişliği, köprü ve araç boyları birimle tanımlı olduğu için iki haritada aynı görünür.

| Tür | Güzergâh | Boy |
|---|---|---|
| Ana yol | Luqa – Büyük Liman | 3,7 km |
| Ana yol | Luqa – Marsaxlokk | 3,0 km (1 köprü) |
| Ana yol | Luqa – Ta' Qali | 7,6 km (1 köprü) |
| Ana yol | Ta' Qali – Mellieħa | 8,7 km (2 köprü, 300 m tünel) |
| Kol | Rabat komuta merkezi, Dingli radarı, Mosta THAAD, Hal Far KORKUT | 12,2 km |
| Kol (Gozo) | radar – Tor-M1 – Mġarr piyadesi | 6,2 km |

- Dört köprü (240 m, vadi derinliği 20–29 m) hedeftir; harekât toplam 63 hedef.
- Konvoy Ta' Qali – Luqa ana yolunda gider gelir. Yolun dibinde kalan iki Tor-M1 (Büyük Liman, Gozo) kaydırıldı.
- Luqa çitinin kuzeydoğu kapısı yolun ucuna açılır.
- `roads.py` tesviye edilmemiş araziyle çalışmalıdır: sıra `terrain.py` → (terrain.bin kopyası) → `roads.py <ayar> <kopya>` → `forests.py` → `paint.py` → `preview.py` → mühür.

**Oynanış ölçümü.** Uçak üsten kalkıp Rabat – Luqa – Büyük Liman – Rabat üstünden düz uçurulup üsse döndürüldü (kaçınma yok, mühimmat atılmadı, tek uçuş; isabet rastgeledir, sayılar yaklaşıktır):

| Uçak | İrtifa | Sonuç |
|---|---|---|
| Akıncı | 500 m | Rabat'a varmadan düştü (74. sn) |
| Akıncı | 1000 m | Rabat'a varmadan düştü (72. sn) |
| Akıncı | 6100 m | Luqa'ya kadar gitti (103. sn) |
| Akıncı | 9800 m ve üstü | bütün üsleri geçti, dönüşte düştü (193. sn) |
| TB2 | 1000 m | Rabat'a varmadan düştü (80. sn) |
| TB2 | 6100 m | Rabat'ta düştü (106. sn) |

Sonuç: ada üstünden düz geçiş her irtifada ölümcüldür; önce HİSAR-A+ ve SUNGUR uzaktan susturulmalıdır. Yüksekte asıl tehdit kara savunması değil fırkateyn ve uçak gemisidir. Değerler değiştirilmedi.

Test: `tests/test_malta.gd` (33 denetim).

## 213. Malta zemin rengi: kurak kireçtaşı (2.0 MALTA-4, 27 Aralık 2026)

Malta'nın zemini Girit'in yeşil/kuru lekeleriyle boyanıyordu; ada olduğundan yeşil duruyordu. Uydu görüntüsünde kırsal alanın ortalama rengi soluk bejdir (131, 125, 103).

- `surface.paint.bare` (isteğe bağlı): düz arazide de kireçtaşı otların arasından görünür. `share` en yüksek kaya payı, `from`–`to` leke gürültüsünün geçiş aralığı, `damp` nemli yerde taşın ne kadar azalacağı. Kumsalda uygulanmaz.
- `surface.paint.stone` (isteğe bağlı, varsayılan [1, 1, 1]): kaya payı arttıkça zemin rengi bu çarpana yaklaşır.
- İki ayar da yoksa sonuç eskisiyle aynıdır; Girit'in 77 bölgesi eski ve yeni kodla birebir aynı çıktı.

| Malta değeri | Eski | Yeni |
|---|---|---|
| `bare` | yok | pay 0,75; −0,5 – 0,5; nem 0,5 |
| `stone` | yok | 0,93 / 1,0 / 0,8 |
| `dry` | 1,04 / 0,83 / 0,69 | 1,06 / 0,93 / 1,0 |
| `damp` | 0,64 / 0,91 / 0,84 | 0,97 / 0,9 / 0,98 |
| `shade`, `shade_blue` | 0,92 / 0,22; 0,96 | 0,96 / 0,16; 1,0 |
| `valley_m` | 15–110 m | 8–45 m |
| `patch_units` | 100 | 60 |

Yalnız renk ve kaya dokusu değişti; yükseklikler, yollar, hedefler ve denge aynıdır.
