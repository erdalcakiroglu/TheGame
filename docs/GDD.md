# Air Force Commander — Game Design Document

**Sürüm:** 0.1 | **Tarih:** 2 Aralık 2026 | **Durum:** Başlangıç tasarım referansı

> **4 Aralık 2026 karar değişikliği:** oyun 3D'ye taşınacak. Güncel yön §11'dedir; §1–§10 içindeki 2D ifadeleri mevcut 2D sürümü anlatır.

## 1. Vizyon
PC öncelikli, çevrimdışı, tek oyunculu, 2D kuş bakışı gerçek zamanlı taktik strateji oyunu. Oyuncu pilot değil komutandır; araçları seçer ve görev verir. Uzun vadede Android, iOS ve tablet desteği hedeflenir. Model C: kalıcı üs ve filo ile bağımsız görev haritalarının birleşimi. Sürekli çevrimiçi olma, bekleme veya gerçek para harcama zorunluluğu yoktur.

## 2. Prototip kapsamı
| Bileşen | v0.1.0 |
|---|---|
| Harita | Island-01, kurgusal ada, önerilen 2048×2048 oyun birimi |
| Dost üs | 1 |
| Hava aracı | 1 adet TB2 görsel referanslı oyun aracı |
| Mühimmat | 3 kurgusal sınıf |
| Yer hedefi | 4 kurgusal nesne (depo, komuta tesisi, radar; 1.9 ile deniz üssü) |
| Hava savunması | 1 kurgusal rakip nesne |
| Hava durumu | Görev başında seçilen sabit koşul |
| Zaman | Duraklatma, 1x, 2x, 5x |
| Platform | Windows PC |

Gerçek araç isimleri ve görselleri geçici referanstır; ticari kullanım hakları doğrulanmalıdır. **2.0 AD-GERÇEK (kullanıcı kararı, 11 Aralık 2026):** aynı gün yapılan kurgusal ad maskelemesi kaldırıldı; uçak, hava savunma ve mühimmatlar gerçek ürün adları ve üretici satırıyla yer alır, 2.0'da eklenen yabancı İHA'lar dahil (KURALLAR §69). Oyun şimdilik yalnız PC içindir. 0.6'da beş hava aracı ve beş mühimmat gerçek adlarıyla yer alır; teknik bilgileri oyun içi bilgi kartında gösterilir. Gerçek teknik bilgiler ansiklopedik katalogda ayrı tutulabilir; oyun sonuçları gerçek silah performansı veya operasyonel hesaplamalara dayanmaz. İstisna (kullanıcı kararı): mühimmat menzilleri yayımlanan katalog değerlerinden sıkıştırılarak türetilir ve güdüm tipi (lazer/GPS) atış kuralını etkiler (KURALLAR §52–§54).

## 3. Oyun döngüsü
Ana menü → görev hazırlığı → görev haritası → sonuç ekranı → ana üs. Prototipte üs dönüşü basit bir ekran geçişidir; kalıcı ekonomi ve filo daha sonra eklenir.

### Görev hazırlığı
Oyuncu aracı, ekipman seçeneklerini, görev amacını ve hava durumunu görür. Ekipman yüklemesi görev öncesinde yapılır. Görev sırasında uçak üsteyken uçak ve yükleme hangardan değiştirilebilir (kullanıcı isteği, KURALLAR §51). Araç havadayken enerji zamanla azalır; üsse dönünce enerji ve seçilen yükleme yenilenir.

### Görev ekranı
Harita ana alanı kaplar. Alt panel araç kartı, sağ panel seçili nesne bilgisi ve komutlar, üst panel zaman ve görev durumu içerir. Fareyle seçim, harita kaydırma, yakınlaştırma ve konum seçimi desteklenir. İleride dokunmatik giriş aynı komutları kullanır.

### Görev sonucu
Başarı/başarısızlık, süre, kalan can, kullanılan oyun ekipmanı ve puan gösterilir. Başarı koşulu senaryoda tanımlanır; araç kaybı veya görevi terk etme başarısızlık olarak işlenebilir. Yeniden deneme mümkündür.

### Görev çeşitliliği ve keşif (0.2)
Aynı adada veri dosyasından tanımlanan üç görev vardır; oyuncu hazırlık ekranında seçer. Hedef bölge sisle kaplıdır; aracın kamera ve sensörleri sisi açtıkça hedef ve savunmalar görünür. İkinci harita 0.6 hedefindedir.

## 4. Harita ve görseller
Kurgusal ada; deniz, orman, dağ, ova, nehir ve yollar. İlk sürümde arazi dekoratiftir. Gerçek koordinatlar, gerçek tesisler ve gerçek mesafe ölçeği kullanılmaz. Katmanlar: zemin, dekor, nesneler, efektler, arayüz. Görsel durumlar okunaklı ve renk dışında simgelerle de ayırt edilebilir olmalıdır.

## 5. Hava aracı
TB2 görselinden esinlenen tek 2D sprite. Kimlik, görsel, oyun canı, enerji, hareket hızı ve ekipman kapasitesi ayrı tanımlanır. Durumlar: hangarda, hazır, hareket halinde, görevde, dönüşte, bakımda, devre dışı. Prototipte kalkış/iniş ve bakım basit ekran veya durum geçişleri olabilir; ayrıntılı uçuş fiziği yoktur. Hareket yine de uçak gibi görünür: pist doğrultusunda kalkış ve iniş, sınırlı dönüş hızı ve havada durmadan daire çizerek bekleme.

## 6. Ekipman ve rastgelelik
Üç kurgusal ekipman sınıfı: hafif, standart, ağır. Her biri oyun içi hasar, erişim seviyesi, isabet puanı, kapasite maliyeti ve görsel efekt kimliği gibi bağımsız katalog alanlarına sahip olabilir. Sayısal denge değerleri oyun testlerinde belirlenir; gerçek mühimmat özelliklerinden türetilmez. Rastgelelik sonuçlara çeşitlilik katar, oyuncuya sonuç açıkça bildirilir. Sabit seed ile test tekrarlanabilir. Prototipte karmaşık balistik veya gerçek hedefe özgü etkinlik modeli bulunmaz.

## 7. Yer nesneleri ve rakip
Üç kurgusal askeri oyun nesnesi: depo, komuta tesisi, radar. Can ve görsel hasar durumları: sağlam, hafif, orta, ağır hasarlı, devre dışı. Tek kurgusal savunma nesnesi genel görev zorluğu ve oyun içi tehdit oluşturur. Hawk görsel referansı kullanılabilir; gerçek angajman zarfı, irtifa veya sistem performansı uygulanmaz. İlk sürümde rakip davranışı basit ve okunabilir oyun kurallarıyla sınırlıdır.

**İstisna (kullanıcı kararı, 6 Aralık 2026, 1.8):** tek savunma nesnesi yerine beş katmanlı düşman hava savunması vardır (KORKUT, SUNGUR, HİSAR A+, HİSAR O+, SİPER). Menzil ve irtifaları yayımlanan değerlerin sıralamasını izler ve oyun için sıkıştırılır; uçakların düşük radar izi radarlı savunmalara karşı etkilidir. Atış, hasar ve kilit değerleri oyun dengesidir; gerçek sistem performansı simüle edilmez (KURALLAR §55). **2.0 (kullanıcı kararı, 11 Aralık 2026):** bazı gemiler de ateş eder: deniz üssündeki hava savunmalı gemi HİSAR A+, karakol gemisi SUNGUR değerleriyle; savunma geminin parçasıdır, ayrıca vurulamaz ve gemi yeterince hasar görünce susar (KURALLAR §67). **2.0 YENİ-SAVUNMA (kullanıcı kararı, 12 Aralık 2026):** altıncı savunma türü SAMP/T (uzun menzil, radar) eklendi; THAAD gerçekte yalnız balistik füzeye karşı çalıştığı için ateş etmeyen, vurulacak yüksek değerli kara hedefidir. THAAD Kalkanı Del'e üçüncü hedef olarak kondu; SAMP/T Kalkanı Del ve Cephe Harekâtı'nda SİPER'in yerini aldı (ek savunma olarak görevleri neredeyse kazanılamaz yapıyordu; KURALLAR §71).

**2.0 ARAZİ (kullanıcı isteği, 15 Aralık 2026):** yeni hedef türü dağ deposu: yamaca gizlidir, yalnız kapısının önünden görülür ve vurulur, zırhı hasarı azaltır (KURALLAR §92). Hedefler yollarla bağlanır, yollarda taşıt ve asker dolaşır (§91); tank ve topçu bataryaları şimdilik yalnız görüntüdür (§93).

## 8. Hava şartları
Açık, bulutlu, yağmurlu, sisli ve rüzgârlı koşullar için görsel atmosfer seçenekleri. İlk sürümde açık hava ve bir alternatif koşul yeterlidir. Genel görünürlük ve zorluk etkileri soyut oyun parametreleridir; gerçek meteorolojik silah/ uçuş hesaplamaları yoktur. Dinamik hava sonraki sürümdedir.

## 9. Uzun vadeli Model C
Kalıcı üs, hangar, araç satın alma, bakım, görev ödülleri, kredi, deneyim ve görev geçmişi. Görev sonucu kalıcı filoya yansır. Ana menüden onayla yeni oyun başlatılabilir. Zorluk seçimi savunma gücünü ve ödülü değiştirir. Eğitim, keşif, taarruz, savunma, eskort ve karma görevler sonraki içerik seçenekleridir. Ekonomi gerçek para yerine kurgusal kredi kullanır. Yeni araçlar veri kataloglarıyla eklenir.

## 10. Başarı ölçütleri ve açık kararlar
İlk prototipte oyuncu yardım almadan görev başlatabilmeli, aracı seçip hareket ettirebilmeli, oyun etkileşimlerini anlayabilmeli ve sonuç ekranına ulaşabilmelidir. Önerilen hedef oturum 5–15 dakikadır; test edilmemiştir. Nihai isim, görsel stil, puan dengesi, lisanslar, mobil arayüz ve kesin görev koşulları açık kararlardır. Çok oyunculu, gerçek coğrafya, diplomasi ve ileri simülasyon kapsam dışıdır. (3D başlangıçta kapsam dışıydı; §11 ile kapsama alındı. Gerçek coğrafyadan esinlenen kurgusal harita: §11.)

## 11. 3D sürümü (kullanıcı kararı, 4 Aralık 2026)
- Oyun 3D olarak sunulur; görünüm **gerçekçi** hedeflenir (stilize değil).
- Oyuncu öncelikle komutandır: sağ tıkla yer gösterir, yükseklik kademesi seçer. Ayrıca (kullanıcı kararı) sol tuşla sürükleyerek uçağı elle yönlendirebilir ve yüksekliği serbestçe ayarlayabilir. Bu bir uçuş simülasyonu değildir: yatış, tutunma kaybı ve çarpma yoktur; kalkış ve iniş otomatiktir.
- Varsayılan kamera uçağın arkasından ve biraz yukarısından izler; kuş bakışına geçilebilir.
- Üçüncü görünüm **içeriden** (burun kamerası) bakıştır: uçuş göstergesi ve radar ekranı vardır (kullanıcı kararı, KURALLAR §49).
- **Yükseklik oyun kurallarını etkiler:** arazi görüşü keser, dağın arkasına saklanılabilir (KURALLAR §42).
- Harita, görevler, ekonomi, filo, zorluk ve soyut savaş kuralları 2D sürümden aynen taşınır; yenisi ayrıca onaylanır.
- Hava araçları gerçek adlarını taşır ve adları gövdede yazar. Modeller kodla üretilir; arazi dokuları `docs/KAYNAKLAR.md` içinde kayıtlıdır.
- Gerçek silah veya sensör performansı yine modellenmez (§6, §7). İstisna (kullanıcı kararı): her uçağın tavanı, seyir hızı ve havada kalışı gerçek değerlerin sıralamasını izler; farklar oyun için sıkıştırılır (KURALLAR §34, §42).
- Hazırlık ekranında gün saati (sabah, öğle, akşam) seçilebilir; yalnızca görünümü değiştirir (KURALLAR §47).
- **İstisna (kullanıcı kararı, 6 Aralık 2026):** gerçeğe yakın his için gerçek coğrafyadan esinlenen kurgusal haritalar yapılabilir. İlki Girit'ten esinlenen "Kurgusal Girit"tir (KURALLAR §56). Kıyı ve yeryüzü şekilleri gerçeğe benzer; askeri tesisler, hedefler ve savunma yerleşimi tamamen kurgusaldır. Bu haritada düşman adayı katmanlı bir hava savunma kalkanıyla korunur ve kuzey kıyısında kurgusal bir deniz üssü bulunur (kullanıcı isteği). **2.0 (kullanıcı kararı, 18 Aralık 2026):** Girit tekrar oyunda ve oyunla varsayılan olarak gelir. Arazi gerçek yükseklik verisinden (Copernicus GLO-30) üretilir; gerçek harita ve coğrafi özellikler yalnız oyunun gerçekliği içindir. Şimdilik puansız serbest uçuş vardır (KURALLAR §104). Harita ve görevler içerik paketi olarak tutulur; bu yapı ileride oyuncunun yeni harita ve görev indirebilmesi için kuruldu.
- 2D görünüm 1.5 aşamasında kaldırıldı (kullanıcı kararı); eski 2D sürüm Git geçmişindedir.
- Mobil hedefi (§1) 3D kararından sonra yeniden değerlendirilecektir.
