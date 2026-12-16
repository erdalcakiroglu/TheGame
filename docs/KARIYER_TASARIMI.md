# Air Force Commander — Kariyer tasarımı (taslak)

14 Aralık 2026 · 2.0 çalışması · Tasarım taslağı; temel kararlar alındı (1. bölüm), ayrıntılar onay bekliyor · Kod değişikliği içermez

Bu belge eğitimden sonraki kariyerin nasıl kurulacağını anlatır. `docs/OYUN_DEGERLENDIRMESI.md` içindeki "Ana kariyer" bölümünün yerine geçer; o bölüm eski 14 göreve dayanıyordu.

## 1. Alınan kararlar

Kullanıcı kararları (14 Aralık 2026):

1. Eski 14 görev kullanılmayacak.
2. Kariyer tek, büyük ve organize bir haritada geçecek. Harita kurgusal olacak.
3. Mevcut haritalardan yalnız eğitim adası (`island_01`) kalacak; ikinci ada, Girit ve Kıyı Cephesi kaldırılacak.
4. Görevler bugünkünden uzun olacak: birden fazla sorti ve göreve göre farklı İHA kullanımı.
5. Bölgeler sırayla açılacak. Önce görece kolay olan Seviye 1 haritası yapılacak; sonraki haritalar zorlaşacak. Gerekirse haritalar daha da büyütülecek.

İkinci karar turu (14 Aralık 2026):

6. **Her seviye ayrı bir haritadır.** Haritanın içinde bölgeler sırayla açılır.
7. **Uçaklar seviyeyle açılır.** Başlangıçta dört uçak açıktır; seviye atlandıkça diğerleri açılır.
8. **Süre sınırı yoktur.** Harekâtı uçak, mühimmat ve kredi sınırlar.
9. **Harekât tek günde bitmek zorunda değildir.** Sortiler arasında üs günü ilerleyebilir: onarım yapılır, sipariş edilen mühimmat ve uçak gelir.
10. **Bölge durumu kalıcıdır.** Keşifte açılan sis, tespit edilen ve vurulan hedefler aynı bölgenin sonraki harekâtına taşınır. Oyuncu kaldığı yerden devam eder.

Üçüncü karar turu (15 Aralık 2026):

11. **Başlangıç filosu:** TB2, ANKA, AKSUNGUR ve Akıncı.
12. **Seviye ödülü:** seviye atlanınca o seviyenin uçaklarından biri filoya hediye edilir; diğerleri satın alınabilir hale gelir.
13. **Düşman onarımı:** saldırıdan sonra düşman sistemleri onarıma başlar. Onarım süresi hasarla birlikte, yavaş yavaş artar. Tamamen imha edilen hedef onarılamaz.
14. **Ödül** harekât bitince verilir.
15. **Filo ve kredi tükenirse** oyuncuya ücretsiz bir TB2 ve bir ANKA verilir; en ucuz mühimmatın deposu üst sınırına kadar ücretsiz doldurulur.

## 2. Tasarım ilkeleri

- **Harekât, görev değil.** Kariyerin birimi "harekât"tır: bir bölgede birkaç hedef, birden fazla sorti, üste uçak ve mühimmat değiştirme. Süre sınırı yoktur; harekât birkaç üs gününe yayılabilir.
- **Kalıcı bölge.** Haritanın durumu (açılan sis, tespit edilen, hasar alan ve devre dışı kalan hedefler ve savunmalar) kayda yazılır ve oyuncu her dönüşünde aynı durumu bulur. Keşif ve taarruz aynı kalıcı bölgenin iki aşamasıdır.
- **Önce keşif, sonra vuruş.** Her bölge bir keşif harekâtıyla açılır; keşfedilen alan kalıcı olarak açık kalır. Keşif uçağıyla haritalayıp taarruz uçağıyla uzaktan vurmak (KURALLAR §54, §76) oyunun ana döngüsü olur.
- **Savunma katmanı zorluğu belirler.** Zorluk hedef sayısıyla değil, bölgedeki en üst savunma katmanıyla ve katmanların birbirini örtmesiyle artar.
- **Her bölge bir şey öğretir.** Yeni savunma tipi, yeni hedef tipi ve yeni uçak ihtiyacı mümkün olduğunca ayrı bölgelerde tanıtılır.
- **Sayılar veride.** Harita, bölgeler, harekâtlar ve kilitler `data/` altında tanımlanır; eğitim için eklenen `category` ve `requires` alanları (KURALLAR §78) burada da kullanılır.

## 3. Seviyeler

Altı savunma tipi üç seviyeye dağıtılır. Menzil ve tavanlar `data/air_defense.json` içindeki bugünkü değerlerdir.

| Seviye | Harita | Savunmalar | Yeni hedef ve kurallar | Açılan uçaklar |
|---|---|---|---|---|
| 1 | Sınır Bölgesi | KORKUT (260 / 3.000 m), SUNGUR (360 / 4.000 m), HİSAR A+ (500 / 10.000 m) | Depo, radar, komuta, köprü, konvoy; devriye gezen savunma | TB2, ANKA, AKSUNGUR, Akıncı (başlangıç) |
| 2 | Kıyı ve Liman | Yukarıdakiler + HİSAR O+ (820 / 15.000 m), SİPER (1.300 / 20.000 m) | Deniz üssü, gemi (gemide savunma), havaalanı; gizli savunma | + ANKA-3, AĞRI, ALADAĞ |
| 3 | Stratejik Derinlik | Hepsi + SAMP/T (1.410 / 20.000 m), THAAD (hedef) | Üst üste binen katmanlar, SOM-J ile çok uzaktan vuruş | + Kızılelma, HASANDAĞ, HONAZ |

**Uçak erişimi.** Kariyer dört uçakla başlar: TB2, ANKA, AKSUNGUR, Akıncı. Bir seviyenin son harekâtı tamamlanınca sonraki seviyenin uçaklarından biri filoya hediye edilir, diğerleri satın alınabilir hale gelir. Hangi uçağın hediye edileceği seviye tasarımında belirlenir (Seviye 2 için öneri: ANKA-3). Bu karar, yeni oyunun on uçakla başlaması kuralının (KURALLAR §77) yerine geçer; o kural ilgili iş paketinde değiştirilecek.

## 4. Seviye 1 haritası: Sınır Bölgesi

### Boyut

Öneri: **12.000 × 12.000 birim** (Kıyı Cephesi'nin iki katı kenar, dört katı alan). Uçak hızları ve uçuş süreleri bugünkü verilerden:

| Uçak | Hız (birim/sn) | Havada kalma (sn, 1x) | 8.000 birimlik yol |
|---|---|---|---|
| TB2 | 40 | 1.200 | 200 sn |
| ANKA | 42 | 1.549 | 190 sn |
| Akıncı | 53 | 1.386 | 151 sn |
| AKSUNGUR | 46 | 2.000 | 174 sn |
| Kızılelma | 79 | 490 | 101 sn |

Haritanın en uzak köşesine gidiş 1x hızda yaklaşık üç dakikadır; 5x hızla 40 saniyeye iner. Bütün uçakların menzili gidiş-dönüş için yeter (en kısa menzilli Kızılelma: 490 sn × 79 ≈ 38.700 birim). Bu yüzden Seviye 1 için ileri üs gerekmez. 16.000 birim ve üstü için ileri üs ya da ikinci pist ayrıca düşünülür.

### Coğrafya ve bölgeler

Üs güneybatı köşesindedir; düşman derinliği kuzeydoğuya doğru artar. Bölgeler dağ sıraları ve bir nehirle birbirinden ayrılır; böylece her bölgeye arazi arkasından yaklaşma yolu vardır.

| Bölge | Üsse uzaklık | Arazi | Savunma düzeni | Öğrettiği |
|---|---|---|---|---|
| A. Sınır karakolları | 1.500–3.000 | Açık ova, alçak tepeler | 2 KORKUT, 1 SUNGUR; birbirini örtmez | Yüksekten uçmak yeter; lazer güdümle yakın vuruş |
| B. Nehir hattı | 3.500–5.500 | Nehir vadisi, iki köprü | 2 KORKUT, 2 SUNGUR; köprülerde çift örtü; 1 devriye KORKUT | Arazi arkasından yaklaşma; hareketli hedef (konvoy) |
| C. Dağ geçidi | 6.000–8.000 | Dağ sırası ve geçit | 1 HİSAR A+, altında KORKUT ve SUNGUR | Menzil dışından atış; önce savunmayı sustur |
| D. Bölge komutanlığı | 8.500–11.000 | Plato, şehir kenarı | 2 HİSAR A+ (biri gizli), 3 KORKUT, 2 SUNGUR; örtüşen katmanlar | Keşif uçağı + GPS ile uzaktan vuruş; çok sortili plan |

### Harekâtlar

Her bölgede bir keşif ve bir ya da iki taarruz harekâtı vardır; toplam sekiz harekât.

| Sıra | Harekât | Bölge | Tür | Hedef | Beklenen sorti |
|---|---|---|---|---|---|
| 1 | Sınır Gözetleme | A | keşif | 5 tespit noktası | 1 |
| 2 | Karakol Baskını | A | taarruz | 4 hedef | 1–2 |
| 3 | Nehir Keşfi | B | keşif | 6 tespit noktası | 1–2 |
| 4 | Köprüleri Kes | B | taarruz | 2 köprü, 1 konvoy, 2 depo | 2–3 |
| 5 | Geçit Keşfi | C | keşif | 5 tespit noktası | 1–2 |
| 6 | Geçidi Aç | C | taarruz | 1 radar, 1 komuta, 3 depo | 3 |
| 7 | Plato Keşfi | D | keşif | 7 tespit noktası | 2 |
| 8 | Komutanlığı Sustur | D | taarruz | 2 radar, 1 komuta, 1 havaalanı, 3 depo | 4+ |

Süre sınırı yoktur. Hedef sayıları taslaktır; otomatik oyuncu ölçümüyle ve oyun testiyle ayarlanır. Taarruz harekâtı, aynı bölgenin keşif harekâtında tespit edilen hedefler görünür halde başlar; yarım kalan harekâtta vurulmuş hedefler vurulmuş kalır.

### Düşman onarımı

Saldırıya uğrayan hedef ve savunmalar üs günü ilerledikçe onarılır. Onarım hasarla birlikte yavaşlar: az hasarlı sistem çabuk, ağır hasarlı sistem geç toparlanır. Tamamen imha edilen (devre dışı kalan) hedef ve savunma onarılmaz. Böylece gün geçirmenin bir bedeli olur: oyuncu onarım ve sipariş için beklerken yarım bıraktığı hedefler güçlenir, ama bitirdiği iş kalıcıdır. Onarım hızının sayıları (gün başına can, hasara göre yavaşlama) veri dosyasında tutulur ve otomatik oyuncu ölçümüyle ayarlanır.

### Ödül ve acil durum

Ödül harekât tamamlanınca verilir; harekât sürerken kredi kazanılmaz. Uzun harekâtta oyuncu elindeki filo, depo ve krediyle idare eder. Uçuşa hazır ya da onarımdaki hiçbir uçak kalmaz ve kredi yeni uçak almaya yetmezse acil durum kuralı işler: bir TB2 ve bir ANKA ücretsiz verilir, en ucuz mühimmatın deposu üst sınırına kadar ücretsiz doldurulur. Bugünkü ücretsiz mühimmat paketi kuralının (KURALLAR §72) yerine geçer. Acil durumun kaç kez kullanılabileceği açık sorudur (8. bölüm).

### Kilit kuralı

Harekâtlar sırayla açılır (`requires`). Harekât yarıda bırakılabilir; oyuncu Komuta Merkezi'ne döner, gün geçirir, onarım ve sipariş yapar ve aynı harekâta kaldığı yerden devam eder. Bir bölgenin son harekâtı tamamlanınca sonraki bölge açılır. Seviye 1'in son harekâtı tamamlanınca Seviye 2 haritası açılır.

## 5. Gereken kural ve sistem değişiklikleri

| Konu | Bugün | Gereken | Risk |
|---|---|---|---|
| Arazi üretimi | Haritalar `data/maps.json` içindeki tariften üretiliyor; en büyüğü 6.000 birim | 12.000 birimlik harita; üretim süresi, bellek ve kare hızı ölçülmeli | **Yüksek** |
| Sis ve savunma örtüsü | Kare ızgara; harita büyüdükçe kare sayısı dört katına çıkar | Kare boyu ya da güncelleme sıklığı ayarı | Orta |
| Süre sınırı | 15–20 dk; süre dolunca görev başarısız | Kariyer harekâtında süre sınırı yok; başarısızlık yalnız oyuncu bırakırsa ya da filo ve kredi tükenirse | Düşük |
| Kalıcı bölge durumu | Her görev sıfırdan, sisli başlar; yalnız askıya alınan tek görev kaydedilir (KURALLAR §61) | Bölge başına kalıcı kayıt: sis, hedef ve savunma durumu, konumlar. Kayıt sürümü ve eski kayıt geçişi gerekir | **Yüksek** |
| Gün geçişi | Askıda görev varken "Sonraki Gün" ve sipariş kapalı | Harekât sürerken gün geçer; onarım ve teslimat işler | Orta |
| Düşman onarımı | Yok | Gün geçince hasarlı hedef ve savunmalar onarılır; hız hasara göre yavaşlar; imha edilen onarılmaz | Orta |
| Acil durum | Depo ve kredi tükenince ücretsiz mühimmat paketi (§72) | Filo ve kredi tükenince ücretsiz TB2 ve ANKA, en ucuz mühimmat dolu depo | Düşük |
| Uçak kilidi | Bütün uçaklar satın alınabilir; yeni oyun on uçakla başlar (§77) | Uçak başına açılma seviyesi; başlangıç filosu dört uçak | Düşük |
| Çok sortili akış | Üste ikmal, Hangar'dan uçak değiştirme, görev kaydı var | Büyük ölçüde hazır; uçak başına hasar ve kayıp harekât boyunca birikir | Düşük |
| Depo sınırları | Üst sınırlar tek sortilik görevlere göre | 4+ sortilik harekâtta mühimmat tüketimi ölçülüp sınırlar ayarlanmalı | Orta |
| Puan ve ödül | Hedef başına 100, başarıya 50, kalan enerjiye 1 puan; ödül görev bitince | Ödül harekât bitince verilir (karar 14); uzun harekât için ödül ölçeği kayıp uçak ve mühimmat maliyetine göre ayarlanmalı | Orta |
| Görev Merkezi | Düz kart listesi | Bölgelere göre gruplanmış liste ya da harita üstünde bölge seçimi | Orta |
| Eğitimden geçiş | Altıncı eğitimden sonra bir şey açılmıyor | Mezuniyet sonrası Seviye 1'in ilk harekâtı açılır | Düşük |
| Eski içerik | 14 eski görev ve üç eski harita kaldırıldı | Etkin katalogda altı eğitim ve sekiz harekât var | Tamamlandı |

## 6. İş paketleri

Her paket ayrı onayla başlar; her birinin sonunda oyun oynanabilir durumda kalır.

1. **KARİYER-0, tasarım onayı.** Bu belge. Kabul: 8. bölümdeki sorular cevaplanır.
2. **KARİYER-1, büyük harita denemesi.** 12.000 birimlik boş bir kurgusal harita (arazi, üs, deniz, dağlar), görev yok. Kabul: harita açılır, üsten en uzak köşeye uçulur, kare hızı ve yükleme süresi ölçülüp raporlanır. Sonuç kötüyse boyut ya da yöntem bu aşamada değişir.
3. **KARİYER-2, kalıcı bölge ve A bölgesi.** Kalıcı bölge kaydı, süre sınırsız harekât, harekât sürerken gün geçişi; ilk iki harekât; eğitimden geçiş; dört uçakla başlangıç. Kabul: otomatik oyuncu ölçümü, kullanıcının oyun testi. **Durum (15 Aralık 2026):** ilk yarısı (2a) yazıldı: kalıcı bölge, düşman onarımı, süre sınırsız harekât, dört uçaklı başlangıç, ilk iki harekât, eğitimden geçiş (KURALLAR §82–§85). İkinci yarısı (2b) da yazıldı: seviye, uçak kilidi, seviye hediyesi, acil durum (KURALLAR §86–§87). Uçuş ortasında askıya alınan görev varken gün geçmez; gün geçirmek için harekâta ara verilir.
4. **KARİYER-3, B ve C bölgeleri.** Dört harekât, köprü ve konvoy, HİSAR A+. Kabul: aynı.
5. **KARİYER-4, D bölgesi ve Seviye 1 kapanışı.** Son iki harekât, depo ve ödül ayarı.
6. **KARİYER-5, Görev Merkezi.** Bölgelere göre gruplanmış görünüm.
7. **KARİYER-6, temizlik (tamamlandı).** Eski 14 görev ve üç harita kaldırıldı. Güncel katalog ve kayıt geçişi [KURALLAR §97](KURALLAR.md) bölümünde açıklanıyor.
8. [Seviye 2 · Kıyı ve Liman](SEVIYE_2_KIYI_VE_LIMAN.md) dört kesimde sekiz harekât içeriyor. Körfezin Sonu tamamlanınca Seviye 3 uçakları açılır ve oyuncu bir kez Kızılelma kazanır.
9. [Seviye 3 · Stratejik Derinlik](SEVIYE_3_STRATEJIK_DERINLIK.md) Turna Havzası’nda sekiz harekât içeriyor. Dört Ufuk ile kariyer tamamlanıyor. [Kontrol raporu](seviye3-kontrol/README.md)

Temizlik sırasında haritaya özgü eski senaryoların yerini etkin görev sırasını sınayan testler aldı. Küçük sahne testleri için gereken örnekler yalnızca test sırasında belleğe yüklenir.

## 7. Bu belgenin sınırları

- Tablolardaki konumlar, hedef sayıları ve süreler ölçülmemiş ilk tahminlerdir.
- 12.000 birimlik haritanın teknik olarak sorunsuz çalışacağı doğrulanmadı; ikinci paket bunu sınamak içindir.
- Uçak hızları ve havada kalma süreleri `data/aircraft.json` içindeki bugünkü değerlerden hesaplandı; yerelde commit'lenmemiş mühimmat yuvası değişikliği bu hesabı etkilemez.

## 8. Açık sorular

İlk iki turun soruları cevaplandı (1. bölüm, 6–15). Kalanlar ilgili iş paketine kadar bekleyebilir:

1. **Acil durum sınırı:** ücretsiz TB2 ve ANKA her tükenişte mi verilsin, yoksa kariyer başına sınırlı sayıda mı?
2. **Onarım sırasında savunma:** onarımdaki (hasarlı) savunma ateş etmeye devam eder mi? Bugünkü kuralda hasar menzili ve atış aralığını bozuyor (KURALLAR §55); öneri aynen kalması.
3. **Yarım harekâtı bırakma:** oyuncu bir harekâtı tamamen iptal edebilsin mi (bölge sıfırlanır), yoksa yalnız ara mı verebilsin?
