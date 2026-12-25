# Seviye 2 — Kıyı ve Liman

16 Aralık 2026 · Uygulanan görev akışı · [Kariyer tasarımı](KARIYER_TASARIMI.md) · [Seviye 1 ölçümü](seviye1-kontrol/README.md)

**Oyuncunun amacı** kurgusal Yelken Körfezi’nde dış adalardan iç limana kadar ilerlemek. İlk uçuşta kıyı feneri ve adalar yön bulmayı kolaylaştırır. Son harekâtta oyuncu önceki uçuşlarda tanıdığı kıyıyı, limanı ve havaalanını aynı haritada görür.

**Dört kesimde sekiz harekât oynanabilir.** [Fener Burnu kontrolü](kiyi-1/README.md) · [Dış Adalar kontrolü](kiyi-2/README.md) · [Kuzey Havaalanı kontrolü](kiyi-3/README.md) · [İç Liman kontrolü](kiyi-4/README.md)

## Harita ve ilerleme

Tek harita için önerilen kimlik `harbor_02`, kalıcı dünya için `harbor_level_2`. İlk prototipte Sınır Bölgesi ile aynı 12.000 × 12.000 birimlik alan kullanılır. Bu ölçü, uçuş süresi ve kare hızını ilk seviyeyle karşılaştırmayı kolaylaştırır.

```text
                          KUZEY
       ┌───────────────────────────────────────┐
       │ Açık deniz          C · Havaalanı     │
       │                 ╭──── kıyı sırtı ─────┤
       │ B · Dış Adalar  │   D · İç Liman      │
       │    ○   ○        ╰──╮   iskeleler      │
       │       ○   körfez   ╰──────────────────┤
       │ A · Fener Burnu          ana kara     │
       │ ────────────────── Oyuncu üssü ───────┤
       └───────────────────────────────────────┘
```

Şema görsel yönlendirme içindir. Fener, kayalık adalar, pist ve vinçler her kesime uzaktan seçilebilen bir siluet verir. Görev Merkezi’nde aynı kesimin iki kartı benzer bir alan gösterir. Diğer kesimler kendi önizlemelerini kullanır.

## Sekiz harekât

Her kesim keşifle açılır. Tablodaki sayı, o harekâtın başarı sayacını ifade eder. Bütün harekâtlarda oyuncu amaçları tamamladıktan sonra üsse döner. Süre sınırı yoktur.

| No | Kesim ve harekât | Kimlik | Tür | Sayaç | Derece | Çarpan | Normal kredi |
|---|---|---|---|---:|---|---:|---:|
| 1 | A · Fener Burnu | `harbor_beacon` | Keşif | 4 | Orta | 1,5 | 750 |
| 2 | A · Kıyı Hattı | `harbor_shore` | Taarruz | 4 | Orta | 2 | 1.000 |
| 3 | B · Üç Ada | `harbor_islets` | Keşif | 5 | Orta | 1,5 | 900 |
| 4 | B · Açık Deniz | `harbor_channel` | Taarruz | 5 | Zor | 2 | 1.200 |
| 5 | C · Sırtın Ardında | `harbor_ridge` | Keşif | 5 | Zor | 2 | 1.200 |
| 6 | C · Kuzey Pisti | `harbor_airfield` | Taarruz | 6 | Zor | 2,5 | 1.750 |
| 7 | D · Liman Işıkları | `harbor_docks` | Keşif | 6 | Zor | 2 | 1.400 |
| 8 | D · Körfezin Sonu | `harbor_final` | Taarruz | 7 | Zor | 3 | 2.400 |

### Kesimler oyuncuya ne öğretiyor?

- **A — Fener Burnu.** İlk uçuşta kıyı çizgisi, fener ve üs aynı kadraja sığar. Oyuncu ikinci harekâta geçtiğinde önceki keşfin haritada kaldığını görür. Yeni uçak satın almak gerekmez.
- **B — Dış Adalar.** Fırkateyn ve korvet büyük adayı dolaşır, farklı zamanlarda İç Liman’a döner. Radarları ve hava savunma füzeleri İHA’lara karşı etkindir. Görev sayacı yalnızca adalardaki beş noktayı izler. [Devriye görüntüleri](kiyi-2/README.md)
- **C — Havaalanı.** Beş keşif noktasının ardından altı amaç içeren harekât açılır. Hazırlık ekranı iki sayacın farklı olduğunu açıkça gösterir. Oyuncu birden fazla uçuş yapabilir ve arada üs günü ilerletebilir.
- **D — İç Liman.** İskeleler ve vinçler önceki kesimlerden daha yoğun bir çevre oluşturur. Sonuç ekranında sekiz harekâtın tamamlandığı, açılan seviye ve tek seferlik filo hediyesi ayrı satırlarda görünür.

## Kilitler ve kayıtlar

1. Yeni kariyerde `border_final` başarısı A kesimini açar. Mevcut Seviye 2 hediyesi ANKA-3 bir kez verilir. MQ-9B ve Wing Loong II satın alınabilir.
2. Geçici finalden kalan `legacy_level_two` hakkı olan oyuncu da A kesimine girebilir. Bunun için ilk harekâtın erişimi [kariyer seviyesinden](../scripts/systems/career_rules.gd) hesaplanmalı. Yalnızca `requires: border_final` kullanmak bu kayıtları dışarıda bırakır. Eski kayda sahte başarı puanı eklenmez.
3. İkinci harekâttan itibaren her kayıt bir önceki kimliği `requires` olarak kullanır. Görev Merkezi ve hazırlık aynı erişim kararını gösterir. İki seviye aynı anda açıksa son seçilen erişilebilir görev korunur.
4. Seviye 1 ve 2 ayrı dünya anahtarları kullanır. Aynı seviye içinde sis ve görev ilerlemesi korunur. Oyuncu eski haritaya dönünce kıyıdaki durum değişmez.
5. [Kariyer ayarlarında](../data/game_settings.json) Seviye 2 için `final_mission_id` değeri `harbor_final` olur. Başarı Seviye 3 filo erişimini ve mevcut Kızılelma hediyesini açar. [Turna Havzası](SEVIYE_3_STRATEJIK_DERINLIK.md) aynı kariyer kaydından açılır.

## Ekonomi

50 enerjiyle dönüş, tam başarı ve sıfır gider varsayımıyla sekiz harekâtın temel ödülü **10.600 kredidir**. Son dört harekâtta seçilen zorluğa göre [isteğe bağlı ek hedefler](seviye2-kontrol/README.md#ek-hedefler) bulunur. Hesapta her amaç 100 puan, başarı 50 puan ve kalan enerji 50 puan getirir. Toplam puan görev çarpanıyla çarpılır. Eğitim ve günlük gelir bu hesaba dahil değildir.

| Karşılaştırma | Seviye 1 ölçümü | Seviye 2 önerisi |
|---|---:|---:|
| İlk altı harekât | 4.200 | 6.800 |
| Son iki harekât | 4.000 | 3.800 |
| Son ikisinin payı | %48,8 | %35,8 |
| Toplam | 8.200 | 10.600 |

Ödül dağılımı, artan giderleri karşılamak için kredinin daha büyük bölümünü ilk altı harekâta taşır. Yeni seviyede bakiye sıfırlanmaz. [Ekonomi senaryoları](seviye2-kontrol/README.md) hesaplandı. Gerçek oyuncu giderleri henüz ölçülmedi. İlk denemede her kesim için giriş bakiyesi, net kredi değişimi, uçuş sayısı ve onarım için geçen üs günü kaydedilmeli. Tekrar oynama ve yarım bırakma ek başarı ödülü vermemeli.

## Uygulama paketleri ve kabul ölçütleri

**KIYI-1** yalnızca harita iskeletini ve A kesimindeki iki harekâtı kapsar. İlk hedef mezun bir oyuncunun Sınır Bölgesi’nden kıyıya geçmesi, keşfi tamamlaması ve kaydı yeniden açtığında ilerlemesini görmesidir.

| Kontrol | Beklenen davranış |
|---|---|
| Yeni kariyer | Eğitim ve Sınır Bölgesi açık olma koşulları değişmez. Kıyı kartı kilit nedenini gösterir. |
| Normal geçiş ve eski geçici final | İki kayıt da ilk kıyı harekâtını açar. Yeniden yükleme ikinci hediye vermez. |
| İlk keşif | Dört nokta ve üsse dönüş sonrası ikinci harekât açılır. Normal zorluk ve 50 enerjiyle ilk ödül 750 kredidir. |
| Ara ver ve devam et | Kaydı yükledikten sonra tamamlanan amaçlar korunur. Diğer seviyenin sis ve ilerleme bilgisi değişmez. |
| Final | İlk yedi harekât Seviye 3’ü açmaz. Sekizinci harekâtın başarısı kayıttan geri yüklenir. Tekrarda kredi ve hediye yinelenmez. |
| Arayüz ve performans | Türkçe ve İngilizce 1280 × 720’de başlık, sayaç ve seçili kart görünür. Aynı cihazda iki haritanın açılış süresi ve kare süreleri karşılaştırılır. |

**KIYI-2** adaları ve deniz trafiğini, **KIYI-3** havaalanını, **KIYI-4** iç limanı ve seviye kapanışını ekler. Her pakette önceki kayıtlarla devam etme ve ilk başarı ödülü yeniden sınanır.
