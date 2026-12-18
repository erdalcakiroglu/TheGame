# Seviye 3 — Stratejik Derinlik

17 Aralık 2026 · Uygulanan görev akışı · [Kariyer planı](KARIYER_TASARIMI.md) · [Seviye 2 ölçümleri](seviye2-kontrol/README.md)

**Oyuncu, kurgusal Turna Havzası’nda dört kesimi birbirine bağlayan bir hava ulaşım ağı kurar.** İlk görevde havzayı tanır. Sonra hangi noktaları ziyaret edeceğine, teslimatları kaç uçuşa böleceğine ve nerede ara vereceğine kendisi karar verir. Finalde daha önce açtığı sahaları yeniden kullanır.

Sekiz harekât oyun kataloğunda. [3D görüntüler, süreler ve kontrol sonuçları](seviye3-kontrol/README.md) ayrı raporda.

## Giriş ve kapanış

Körfezin Sonu (`harbor_final`) tamamlanınca oyuncunun mevcut kariyerinde Seviye 3 uçakları açılır ve Kızılelma hediyesi verilir. Önceki sürümde kıyı finalini tamamlamış bir kayıt da ilk görevi açar. Haritaya ilk girişte tekrar hediye verilmez. Belirli bir uçağa sahip olma veya satın alma şartı yoktur.

Her harekât bir öncekinin başarısıyla açılır. Oyuncu görev amaçlarını tamamladıktan sonra üsse döner. Ana görevlerde süre sınırı yoktur. Oyuncu ara verebilir, üs günü ilerletebilir ve hazır başka bir uçakla devam edebilir.

Sonuç ekranı son görevde **Turna Havzası · 8/8** ve **Kariyer tamamlandı** satırlarını gösterir. Önceki görevler tekrar oynanabilir. [Kariyer kuralları](../scripts/systems/career_rules.gd) final kimliği tanımlanan seviyeyi bir artırdığı için mevcut üç seviyeli katalogda Seviye 3’e `final_mission_id` eklemek yanlışlıkla Seviye 4 açar. Kapanış durumu doğrudan `basin_final` başarı kaydından okunur. Filo erişimi Seviye 3’te kalır.

## Turna Havzası

Harita `basin_03`, kalıcı bölge `basin_level_3`. Haritanın kenar uzunluğu 12.000 oyun birimi. Önceki haritayla aynı ölçekte başlamak, çoklu uçuşların etkisini harita büyüklüğünden ayrı değerlendirmeyi sağlar.

```text
                             KUZEY
       ┌─────────────────────────────────────────┐
       │ B · Yel Geçidi       C · Ak Yayla      │
       │     kayalık geçit        yüksek yayla  │
       │          ╲                   ╱          │
       │           ╲   Turna Gölü    ╱           │
       │            ╲      ◯        ╱            │
       │ A · Söğüt Ovası      D · Çanlıtepe     │
       │     açık ova             tepe sırtı    │
       │                 ANA ÜS                  │
       └─────────────────────────────────────────┘
                             GÜNEY
```

Şema ölçekli değildir. Çizgiler vadileri gösterir. Kesimler A → B → C → D sırasıyla açılır. Göl her kesimden görülebilen ortak işarettir. Ova yeşil, geçit kızıl kayalık, yayla açık renkli, Çanlıtepe ise sırtlarıyla ayırt edilir. Haritada sivil yapı yoktur; kesimler arazi biçimi ve rota işaretleriyle tanınır. Harita önizlemesinde harf ve simge birlikte kullanılır.

## Sekiz harekât

| No | Kesim ve görev | Oyuncunun tamamlayacağı iş | Çarpan | Temel kredi |
|---:|---|---|---:|---:|
| 1 | A · Gölün Kıyısı | Ovadaki beş noktayı keşfet. | 2 | 1.200 |
| 2 | A · İlk Posta | Sekiz posta noktasından istediğin altısını ziyaret et. | 2 | 1.400 |
| 3 | B · Yel Geçidi | Beş işaret kapısından gösterilen sırayla geç. | 2,5 | 1.500 |
| 4 | B · İki Vadi | İki vadinin her birinde dört noktadan üçünü seç. | 2,5 | 1.750 |
| 5 | C · Yayla Hattı | Üç sahaya ikişer paket teslim et. Her kalkışta üç paket taşı. | 2,5 | 1.750 |
| 6 | C · Yayla Gözetimi | Önce iki istasyonu ziyaret et. Ardından açılan yedi ölçüm noktasından beşini kaydet. | 2,5 | 2.000 |
| 7 | D · Sırt Kapıları | Üç sırt hattını istediğin sırada tamamla. Her hatta önce giriş, sonra çıkış kapısından geç. | 3 | 2.100 |
| 8 | D · Dört Ufuk | Dört kesimin her birinde bir posta noktası seç. Ardından dört kapanış kapısını sırayla geç. | 3 | 2.700 |

**Zorluk nasıl artıyor?** İlk iki görev serbest seçimle başlar. Geçitte oyuncu önce sıra takibini, sonra iki ayrı sayacı öğrenir. Yaylada teslimat kapasitesi en az iki kalkış gerektirir. Son iki görev, önceki kuralları birleştirir. Finalde yeni bir kural tanıtılmaz.

### Oyuncunun göreceği geri bildirim

- **İlk Posta** ekranında sayaç `4/6` iken ziyaret edilmiş dört işaret soluklaşır. Kalan dört noktadan herhangi ikisi yeterlidir. Altıncı noktada dönüş mesajı çıkar.
- **Yel Geçidi** ekranında sıradaki kapı numarası görünür. Oyuncu üçüncü kapıdan önce dördüncüye girerse ilerleme silinmez. Üçüncü kapı vurgulanır.
- **İki Vadi** ekranında `Batı 3/3 · Doğu 2/3` görünür. Batıdaki dördüncü nokta doğudaki eksiği kapatmaz.
- **Yayla Hattı** ekranında kalan yük ve her sahanın aldığı paket sayısı gösterilir. Yük bitince oyuncu üsse yönlendirilir. İkinci kalkışta yalnız eksik teslimatlar işaretlenir.
- **Dört Ufuk** ekranında ilk aşamada dört kesim için birer sayaç görünür. Her kesimde bir nokta ziyaret edildiğinde ikinci aşama açılır ve genel ilerleme 4/8 olarak korunur.

## Kalıcılık ve kapsam

[Katalog](../scripts/data/catalog_loader.gd) sekiz görevi keşif kategorisinde tutar. [Rota sistemi](../scripts/systems/flight_route.gd) ilerlemeyi her bir işaretin 185 oyun birimi çevresine girildiğinde hesaplar. Kapıdan geçiş için de bu mesafe kullanılır. Uçuş yönü veya yükseklik ayrıca sınanmaz.

| Paket | Görev kimlikleri | Uygulama ve geçiş ölçütü |
|---|---|---|
| DERİNLİK-1 | `basin_lake`, `basin_post` | Harita, dört görsel işaret, ilk keşif ve seçim sayacı. Sekiz seçenekten altısı yeterli olmalı. |
| DERİNLİK-2 | `basin_pass`, `basin_valleys` | Sıralı kapılar ve kesim başına ayrı sayaçlar. Yanlış sırada geçiş ilerlemeyi bozmamalı. |
| DERİNLİK-3 | `basin_supply`, `basin_observatory` | Teslimat kapasitesi ve aşamalı görevler. Kayıt yüklenince paketler çoğalmamalı ve tamamlanmış aşama tekrar açılmamalı. |
| DERİNLİK-4 | `basin_city`, `basin_final` | Bağımsız kapı çiftleri, kesimler arası final ve kariyer kapanışı. Tekrarda kredi veya hediye verilmemeli. |

Yeni görevlerde noktanın haritada görünmesi ile ziyaret edilmesi ayrı kaydedilir. Önceden keşfedilmiş bir yer yeni görevin sayacını kendiliğinden artırmaz. Aynı noktada beklemek tek ziyaret sayılır. Teslimatta bir ziyaret, sahadaki açık ve eldeki yük kadar paket bırakır. Sahadan çıkıp geri gelmek tamamlanmış teslimatı tekrarlamaz.

Bölge kaydı her görev için ziyaret ve teslimat sayılarını tutar. Sıra ve aşama bu sayılardan yeniden hesaplanır. Askı kaydı uçaktaki kalan yükü de korur. Görevi bırakıp yeni uçuşa başlarken teslim edilmiş paketler kalır, araçtaki yük yeni kalkış kapasitesine sıfırlanır. Eski kayıtta bu alanlar yoksa boş başlatılır. Diğer iki bölgenin ilerlemesi değiştirilmez.

## Ekonomi ve oyuncu testi

Tablodaki kredi, normal zorlukta ilk başarı ve 50 enerjiyle dönüş varsayımına dayanır. [Puan ayarlarına](../data/game_settings.json) göre her tamamlanan amaç 100 puan, başarı ve kalan enerji toplam 100 puan getirir. Seçmeli görevlerde puan gerekli sayıda durur. Örneğin İlk Posta altı amaç üzerinden 700 puan ve 1.400 kredi verir. Teslimatta her kabul edilen paket bir amaçtır.

Sekiz görevin temel toplamı **14.400 kredi**. İlk altısı 9.600, son ikisi 4.800 kredi getirir. Toplam, Seviye 2’nin 10.600 kredisine göre yaklaşık %35,8 daha yüksektir. Bu hesap ek ödül, alışveriş veya onarım içermez. İlk oyuncu testinden önce yeni ek ödül tutarı önerilmiyor.

İlk oyuncu testinde her görev için ilk başarıya kadar toplam oyun süresini, kalkış sayısını, yarım kalan denemeleri ve net kredi değişimini kaydedin. [Görev geçmişi](seviye2-kontrol/README.md#gerçek-uçuşları-ölçme) süre ve net krediyi gösterir. Kalkış sayısını ayrıca saymak gerekir. Özellikle şu üç soruyu inceleyin.

1. İlk Posta’da oyuncu sekiz noktanın tamamına gitmeden dönebileceğini anlıyor mu?
2. Yayla Hattı’nda ikinci kalkış bir planlama kararı gibi mi hissettiriyor, yoksa ilk uçuşu tekrarlatıyor mu?
3. Finalde oyuncu dört kesimi görsel işaretlerden ayırt edip aşama değişimini fark ediyor mu?
