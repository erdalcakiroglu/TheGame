# Air Force Commander — Development Roadmap

**Sürüm:** 0.1 | **Tarih:** 2 Aralık 2026 | **Durum:** Planlandı; hiçbir geliştirme tamamlanmadı

## 1. Hedef ve çalışma yöntemi
İlk kilometre taşı: tek kurgusal haritada tek TB2 referanslı aracın seçilmesi ve hareket etmesi. Sonraki hedef: görev hazırlığı, oyun etkileşimleri ve sonuç ekranı içeren v0.1.0. Her aşama önceki çalışan sürüm üzerine eklenir. AI'a tek seferde tüm oyun yazdırılmaz.

## 2. Prototip aşamaları
| Sürüm | İş paketi | Bağımlılık | Kabul kriteri |
|---|---|---|---|
| 0.0.1 | Godot kurulumu, proje, Git, dokümanlar | Yok | Boş proje Windows üzerinde açılır; ilk commit alınır |
| 0.0.2 | Kurgusal harita, kamera, pan ve zoom | 0.0.1 | Harita görünür; kamera sınırları ve zoom çalışır |
| 0.0.3 | Tek araç sprite, seçim, hareket | 0.0.2 | Fareyle seçilir, geçerli konuma hareket eder; UI tıklaması komut oluşturmaz |
| 0.0.4 | JSON katalog yükleme ve doğrulama | 0.0.3 | Araç ve harita katalogdan yüklenir; bozuk veri açık hata verir |
| 0.0.5 | Üç yer nesnesi, can ve görsel durum | 0.0.4 | Nesneler görünür; soyut hasar durumları test edilebilir |
| 0.0.6 | Üç kurgusal ekipman seçeneği ve oyun etkileşimi | 0.0.5 | Hazırlık seçimi ve oyun içi durum güncellemeleri çalışır |
| 0.0.7 | Seed, rastgele oyun sonuçları ve olay kaydı | 0.0.6 | Aynı seed ve komut dizisiyle test tekrarlanabilir |
| 0.0.8 | Tek kurgusal savunma nesnesi | 0.0.7 | Rakip oyun durumu okunabilir; devre dışı durum işlenir |
| 0.0.9 | Sabit hava seçenekleri ve zaman kontrolü | 0.0.8 | İki hava görünümü, pause, 1x, 2x, 5x doğrulanır |
| 0.1.0 | Menü, hazırlık, görev, sonuç, temel ses/efekt | 0.0.9 | Baştan sona oynanabilir görev, tekrar deneme ve çevrimdışı Windows paketi |

## 3. Her aşamanın tamamlanma koşulu
- [ ] İlgili kabul kriterleri karşılandı.
- [ ] Önceki özellikler yeniden test edildi.
- [ ] Bilinen hatalar ve kapsam dışı konular kaydedildi.
- [ ] Dokümanlar değişikliklerle uyumlu.
- [ ] Git commit ve uygun sürüm etiketi oluşturuldu.

Başarısız test varsa yeni aşamaya geçmeden düzeltme yapılır. Görsel kalite iyileştirmeleri temel oynanabilirliği engellememelidir.

## 4. Sonraki sürümler
| Sürüm | Hedef |
|---|---|
| 0.2 | Görev çeşitliliği, UI ve temel oyun dengesi |
| 0.3 | Kalıcı üs, hangar, filo ve kayıt sistemi |
| 0.4 | Kurgusal kredi, satın alma, bakım ve ödüller |
| 0.5 | Gelişmiş kurgusal rakip davranışları ve zorluk |
| 0.6 | Yeni hava araçları, haritalar ve görev katalogları |
| 0.7 | Görsel, ses, erişilebilirlik ve performans iyileştirmeleri |
| 0.8 | Görsel yenileme: arayüz teması, arazi, hareket hissi |
| 1.0 | Test edilmiş PC sürümü, lisans ve dağıtım kontrolü |
| 1.1–1.6 | 3D geçişi (aşağıdaki plan) |
| 2.0 | Android/iOS/tablet uyarlaması ve cihaz testleri |

Model C'nin kalıcı ilerleme döngüsü 0.3–0.4 aşamalarında tamamlanır. Mobil uyumluluk ilk tasarımdan dikkate alınır ancak mobil dağıtım ayrı iş paketidir.

### 0.2 iş paketleri
| Paket | Kabul kriteri | Durum |
|---|---|---|
| Üste ikmal, sürekli enerji, mühimmata göre menzil, menzil halkaları | Havada enerji azalır, üste süreli ikmal; menzil mühimmata göre | Tamamlandı |
| Üç görev ve görev seçimi | Hazırlıkta seçilen görev kendi yerleşimiyle açılır | Tamamlandı |
| Sis ve keşif | Hedef bölge sisli başlar; sensör ve kamera açar; gizli hedefe atış yapılamaz | Tamamlandı |
| Denge ayarı | Oynanış notlarına göre | Mühimmat güçlendirildi (KURALLAR §22) |
| Arayüz | Kokpit paneli, uyarılar, hedef bilgisi, kontrol yardımı, doldur; rüzgar etkisi | Tamamlandı |

### 0.2.1 uçuş davranışı
Pist doğrultusunda kalkış ve iniş, sınırlı dönüş hızı, havada durmadan bekleme dairesi, kalan yola göre otomatik dönüş (KURALLAR §25).

### 0.3 kararları (kullanıcı onaylı)
- Üs ekranı olacak. Hangar ve filo kalıcı (kayıt); başlangıçta aynı tipten 3 uçak.
- Tamir süresi hasar miktarına bağlı, **üs günü** ile ölçülür (her 25 hasar 1 gün; her görev 1 gün, ayrıca "Sonraki Gün"). Tamirdeki uçak seçilemez.
- Düşen uçak tamamen kaybedilir. Her kaybın yerine yeni uçak sipariş edilir ve tedarik süresi (5 gün) sonra gelir; tüm filo kaybedilirse teslimat beklenir.
- İş paketleri: 1) kayıt sistemi, 2) üs ekranı ve hangar, 3) hasar, tamir, kayıp ve tedarik.

### 0.4 kararları (kullanıcı onaylı)
- Başarılı görev puanla orantılı kredi verir; başarısız görev vermez.
- Tamir ve mühimmat kredi tutar; tamir ve tedarik süreleri değişmez.
- Düşen uçağın yerine ücretsiz otomatik tedarik kalkar; uçak krediyle sipariş edilir (teslim 5 gün).
- Hiç uçak kalmamış ve kredi yetmiyorsa 1 uçak ücretsiz gelir.
- Kapsam dışı: yeni uçak tipleri ve yükseltmeler.
- İş paketleri: 1) kredi ve ödül, 2) tamir ve mühimmat gideri, 3) satın alma ve tıkanma önlemi.

### 0.5 kararları (kullanıcı onaylı)
- Zorluk seçimi: Kolay, Normal, Zor (savunma isabeti, atış aralığı, ödül katsayısı).
- Kilitlenme süresi: savunma menzile giren araca hemen ateş etmez; görünür gösterge verir.
- Gizli savunma: bazı savunmalar araç yaklaşana kadar kapalıdır.
- Hareketli savunma: belirlenen noktalar arasında yavaşça yer değiştirir.
- İş paketleri sırası: 1) zorluk, 2) kilitlenme, 3) gizli savunma, 4) hareketli savunma.
- Ayrıca onaylandı: ana menüde "Yeni Oyun" düğmesi.
- Soyut oyun kurallarıdır; gerçek sistem performansı modellenmez (GDD §7).

### 0.6 kararları (kullanıcı onaylı)
- İki yeni kurgusal tip: Keşif İHA'sı ve Ağır İHA (değerler KURALLAR §34); üste tipe göre sipariş.
- İkinci harita: pist yönü farklı, takımada tarzı kurgusal bölge.
- Yeni harita için iki görev: bir keşif görevi (tespit et ve dön) ve bir taarruz görevi.
- Görseller kodla çizilir; dış resim/model eklenmez.
- İş paketleri: 1) uçak tipleri, 1b) beş araç, beş mühimmat ve bilgi kartı, 2) ikinci harita ve taarruz görevi (haritanın denenebilmesi için), 3) keşif görev türü ve keşif görevi.
- 1b (kullanıcı onaylı): TB2, ANKA, Akıncı, ANKA-3, Kızılelma; MAM-C, MAM-L, MAM-T, Teber-82, TOLUN; gerçek adlar; teknik bilgiler oyun içi bilgi kartında. Hava-hava füzeleri, SOM/Çakır, Cirit/UMTAS/Bozok, TB3 ve Aksungur kapsam dışı (Aksungur 2.0'da eklendi, kullanıcı kararı 10 Aralık 2026).

### 0.7 kararları (kullanıcı onaylı)
- İş paketleri: 1) okunabilirlik (harita ve panel yazıları, panelde kilit süresi), 2) ses (ses seviyesi ayarı, basit motor sesi), 3) görsel (uçak tipine göre şekil, vuruş ve patlama efektleri), 4) performans (sis çizimi ölçülür, gerekirse iyileştirilir).
- Görsel ve sesler kodla üretilir; dış dosya eklenmez.
- Performans ölçümü (Intel Iris Xe, 1280×720, bulutlu, 5x hız): ortalama kare 1,7–2,2 ms; oyun adımı 0,5 ms altı; sis resmi yenileme 1,5 ms. 60 FPS sınırı (16,7 ms) çok altında olduğundan sis çizimi değiştirilmedi. Tek iyileştirme: sesler (toplam ~155 ms) ilk çalışta değil ana menüde üretilir.

### 0.8 kararları (kullanıcı onaylı)
- Tarz: renkli harita, "komuta ekranı" arayüzü. Dağ, orman ve nehir hissi istenir.
- Görseller kodla çizilir; dış resim eklenmez; 2D kalınır.
- İş paketleri: A) arayüz teması, B) arazi (dağ, orman, nehir, kıyı, yumuşak sis), C) hareket hissi (uçak gölgesi, iz, uçan mühimmat, duman).
- Yalnızca görünümdür; oyun kuralları ve sayıları değişmez.

### Dağıtım kararları (kullanıcı, Aralık 2026)
- Şimdilik oyunu yalnızca kullanıcı oynayacak; dağıtım yok.
- Gerçek adlar şimdilik kalır, sonra değiştirilecek. Herkese açık dağıtımdan önce yeniden ele alınır.
- Bilgi kartındaki teknik bilgiler açık kaynaklardan kontrol edildi (`docs/TEKNIK_BILGILER.md`).

### 1.0 iş paketleri (dağıtım şimdilik yalnızca kullanıcı için)
| Paket | İçerik | Durum |
|---|---|---|
| A | Oynanış testi ve denge | Bekliyor |
| B | Sağlamlık: kayıt dosyası, ekran düzeni, uzun oturum; F11 tam ekran, onay penceresinde duraklatma | Tamamlandı |
| C | Paketleme: simge, sürüm bilgisi, exe içeriği | Tamamlandı |
| D | Lisans ve kaynak kaydı | Ertelendi: en sonda (kullanıcı kararı) |

### 3D geçiş planı (kullanıcı onaylı yön, 4 Aralık 2026)
Dal: `3d-deneme` (1.5 ile `main`'e birleştirildi). Her aşama kendi başına denenir; onaylanmadan sonrakine geçilmez. Commit mesajı aşama numarasıyla başlar.

**3D-0 deneme (tamamlandı):** arazi, yükseklik kademeleri, görüş hattı, takip kamerası, beş uçağın modeli ve adı.

**Durum:** 1.1–1.4 tamamlandı (kullanıcı testi geçti). 1.5 tamamlandı: içerik kullanıcı testinden geçti, 2D görünüm kullanıcı onayıyla kaldırılıp `main`'e birleştirildi (kaldırma sonrası yalnızca otomatik testlerle doğrulandı). **1.6 (sürüyor):** iş paketi 3 (binalar ve üs), uçağa göre tavan/hız/uçuş süresi ve fareyle yönlendirme (KURALLAR §44) kullanıcı testinden geçti. Bitki örtüsü ve nehir suyu (KURALLAR §45) kullanıcı testinden geçti. Hava durumuna göre deniz dalgası (§46) kullanıcı testinden geçti. Gün saati seçimi (§47) kullanıcı testinden geçti. Efektler (§48) kullanıcı testinden geçti. İçeriden görünüm (§49, kullanıcı isteği) kullanıcı testinden geçti. Menzillerin iki katı (§50, kullanıcı kararı) kullanıcı testi başarılı. Görev panelleri küçültüldü (kullanıcı testinden geçti). Üste uçak ve mühimmat değiştirme (§51, kullanıcı isteği) kullanıcı testinden geçti. 1080p akıcılığı 6 Aralık 2026'da yeniden ölçüldü (§43): Orta'da uçuşta 56–73 FPS; kuş bakışı 60 FPS'in biraz altında. İş paketi 2 (görüntü kalitesi ayarı, KURALLAR §43) kullanıcı testinden geçti; en ağır ölçümde (yağmur, 5x) Orta 55 FPS. İş paketi 1 (exe paketi) kullanıcı testinden geçti: `build/windows/` içinde exe ve yanında arazi eklentisinin DLL dosyası (ikisi birlikte taşınır). Paketlenmiş oyunda göreve girildiği 4 Aralık 2026'da denendi; o karede 1080p'de 36 FPS (hedef 60). Temiz bir bilgisayarda denenmedi. 1.3 sırasında kullanıcı kararıyla (4 Aralık 2026) 3D haritası büyütüldü ve yeni yeryüzü şekilleri eklendi (KURALLAR §42). Hangi görevlerin 3D açılacağı `data/view3d.json` › `missions` listesindedir.

**1.7 (kullanıcı kararı, 6 Aralık 2026):** Üç adım (menzil ve yükseklik etkisi, güdüm tipi ve uçuş süresi, ANKA radar haritalama) kullanıcı testinden geçti. 1.6'dan temiz bilgisayarda exe denemesi açık.

**1.8 (kullanıcı kararı, 6 Aralık 2026):** Katmanlı hava savunması ve görünmezlik kullanıcı testinden geçti.

**1.9 (kullanıcı kararı, 6 Aralık 2026):** İş paketi 1 (harita) tamamlandı. İş paketi 2 (kalkan, deniz üssü ve dört yeni görev) uygulandı; kullanıcı testi bekliyor. Ek kullanıcı istekleri: uçuş süreleri gerçek havada kalışa göre (§34), jet art yakıcı görünümü, burun sensöründen ışınlar ve atak dairesi (§57). Sonra: yer hedeflerinin çevresinde askerler, kışla ve yatakhaneler (§58); pist başına 500 m kala hizalanıp süzülerek iniş (trafik dönüşü), uzun pist (360) ve batıya uzatılmış Girit üs adası, pistte yavaşlama ve kalkışta yalnız Alçak kademeye çıkma (§25, §42); hedef işaretleri, atak nişangahı ve dağ arkasını aşan atak kamerası (§57). Ardından (7 Aralık 2026): hasarlı uçakta duman, alev ve gövdede isabet izleri; vurulan uçağın yere düşmesi (§48); havadayken pistin her yerine komutla üsse dönüş (§25); savunma isabetinde menzil, radar izi ve hava payları (§55); vurulan savunmada sensör (menzil) ve rampa (hazırlık) hasarı (§55); üs ekranında kullanımda / bakımda / tedarik hattında bölümleri ve tip başına adet, filo sınırı 12 (§27, §28); görev 2x hızla başlar (§16); ilk mühimmatın varsayılan seçimi (§13). Sonra: 3D hava üssünün görsel olarak geliştirilmesi (pist işaretleri ve ışıkları, yaklaşma ışıkları, taksi yolları, açık hangar, radar, itfaiye, gözetleme kuleleri, bina yazıları; §59). Ardından: baştan sona arayüz incelemesi ve düzeltmeleri (pencere oranı, mesaj bandı, Türkçe onay, Esc, sonuç ve üs ekranı geri bildirimleri; §60). Üsse dönüşte zaman otomatik 5x (§16). Pist 60 birime genişletildi, hangardan çıkışta uçak pistte dönüp kalkış yönünde gelir (§25, §59). Hangara giriş yolu oval ve yumuşak (§59).

| Aşama | İçerik | Kabul kriteri (kullanıcı testi) |
|---|---|---|
| 1.1 Görev iskeleti | Görev mantığı görünümden ayrılır; "1. İlk Sorti" 3D açılır: kalkış, hareket, yükseklik (Q/E), enerji, ikmal, zaman hızı, gösterge paneli, duraklatma, görevi bırakma, sonuç ekranı | Hazırlık ekranından 3D göreve girilir, uçulur, üsse dönülür, sonuç ekranı gelir; 2D testleri geçmeye devam eder |
| 1.2 Taarruz | Yer hedeflerinin 3D modelleri ve hasar durumları, hedef seçme, mühimmat atışı ve uçuşu, patlama, duman, sesler, ikmal | "1. İlk Sorti" 3D'de kazanılabilir |
| 1.3 Savunma ve yükseklik | KURALLAR §42 kesinleşir; savunma görüş hattı ve kademeye göre kilitlenip ateş eder; gizli ve devriye savunma; zorluk; hasar ve kayıp | Dağ arkasına saklanarak savunmadan kaçınılabilir; vurulunca uçak kaybedilir |
| 1.4 Sensör ve keşif | Sis yerine 3D keşif görünümü; sensör ve kamera araziye takılır; keşif görevi | Keşif görevi 3D'de tamamlanır; görülmeyen hedef vurulamaz |
| 1.5 Tüm içerik | Beş görev, iki harita, hava koşulları (bulut, yağmur, sis, rüzgar), kanat altında seçilen yükleme, filo ve ekonomi akışı | Menüden başlayan her görev 3D'de oynanır; 2D görünüm kaldırılır ve `main`'e birleştirilir |
| 1.6 Görsel ve performans | Binalar ve üs, bitki örtüsü, nehir suyu, gün ışığı, efektler, görüntü kalitesi ayarı, exe paketi | Temiz bir exe çalışır; 1080p akıcılığı ölçülüp raporlanır (hedef 60 FPS) |
| 1.7 Mühimmat ve keşif | Mühimmata göre azami ve asgari menzil, yükseklik etkisi (§52); güdüm tipi ve uçuş süresi; ANKA radar haritalama | Her adım kullanıcı testinden geçer |
| 1.8 Katmanlı hava savunması | Beş savunma katmanı, tavan, radarlı/kızılötesi ayrımı, uçakların radar izi, görev yerleşimi (§55) | Yüksekte uçarak veya görünmez uçakla savunma aşılabilir; kullanıcı testi |
| 1.9 Kurgusal Girit | 1: Girit'ten esinlenen harita, uzak üs adası, deneme keşif görevi (§56). 2: adanın katmanlı düşman hava savunma kalkanı, kurgusal deniz üssü ve üç veya daha fazla görev | Her iş paketi kullanıcı testinden geçer |
| 2.0 Arayüz modernizasyonu | `docs/NewDesign/UI_UX_DESIGN_v2.0.md`; iş paketleri UI-00…UI-12 (analiz: `docs/NewDesign/UI-00_RAPOR.md`). Oyun kuralları, 3D modeller, haritalar, ekonomi ve kayıt değişmez; eski ekranlar yeni ekran onaylanana kadar kalır (UI-12'de kaldırıldı) | Her iş paketi kullanıcı testinden geçer |

- Her aşamada akıcılık ölçülür; ciddi düşüş varsa sonraki aşamadan önce ele alınır.
- Görev dengesi (1.0-A) 3D kurallarıyla 1.5'ten sonra yapılır; lisans ve kaynak kaydı (1.0-D) en sonda kalır.
- Kapsam dışı (ayrıca onay gerektirir): yeni görev türleri, yeni uçaklar, mobil. Elle yönlendirme ve serbest yükseklik 4 Aralık 2026'da onaylanıp 1.6'ya eklendi (KURALLAR §44).

**2.0 HARİTA (kullanıcı isteği, 8 Aralık 2026):** dördüncü harita "Kıyı Cephesi" (6000 × 6000, ölçeklenebilir). İş paketleri: HARİTA-01 harita, üs, ölçek ve ilk keşif görevi (yapıldı); HARİTA-02 görev başında rastgele hava ve gün saati, gece dahil (yapıldı; KURALLAR §63); HARİTA-03 kalan üç görev (orta saldırı, iki zor) ve denge ölçümü (yapıldı; KURALLAR §64); HARİTA-04 yeni hedef tipleri: köprü, havaalanı, hareketli karakol gemisi ve konvoy; Kıyı Cephesi görevlerine yerleştirildi (yapıldı; KURALLAR §65). Çok üslü harita sonraki haritaya bırakıldı.

**2.0 (kullanıcı kararı, 8 Aralık 2026):** Oyun metinleri İngilizce olacak; uçaklar değişmez; görev ve uçak görselleri oyunun kendi 3D çiziminden üretilir (belgedeki örnek fotoğraflar kullanılmaz); yazı tipi Consolas. UI-00 analizi tamamlandı. UI-01 (tasarım sistemi ve bileşen kiti) uygulandı; kullanıcı testi bekliyor: `scripts/ui/kit/` altında renk/ölçü değerleri, yazı tipi, kodla çizilen ikonlar, v2 teması, düğme, durum etiketi, seçilebilir kart, değer/kapasite çubuğu, boş durum, bildirim, onay penceresi ve ekran iskeleti; yalnız geliştirme için bileşen galerisi `scenes/ui/dev/ui_gallery.tscn`. Mevcut ekranlar henüz değişmedi. İngilizce dil paketi (dil dosyası, veri adları ve açıklamaları, hata metinleri) ayrı iş paketi olarak sonra yapılır; o zamana kadar yeni ekranlar metinleri mevcut dil dosyasından alır. UI-02 (yeni ana menü) uygulandı; kullanıcı testi bekliyor: solda logo ve çerçevesiz menü, sağda mevcut hava üssü modelinde ana hangarın içinde filodan bir uçak (Düşük kalitede 3D yok), sağ altta gerçek kayıt özeti, onaylı yeni kariyer, Ayarlar (ses, görüntü, arayüz stili) ve Kontroller katmanları. Arayüz stili `options.json` › `ui_style`; varsayılan klasik, eski menüdeki "Yeni Arayüzü Dene" ile açılır, Ayarlar › Arayüz › Klasik ile geri alınır. UI-02 commit edildi. UI-03 (Komuta Merkezi) uygulandı; kullanıcı testi bekliyor: yeni arayüzde üs ekranı Komuta Merkezi (üst şerit: gün, kredi, filo, Sonraki Gün; göstergeler: göreve hazır, bakımda, tedarikte, hangar doluluğu; filo özeti, bakım ve tedarik, son görevler). Gün ilerletme eski ekranla aynı komutu kullanır (`scripts/ui/day_report.gd`). Hangar, Görev Merkezi, Bakım, Tedarik ve Geçmiş yeni ekranları gelene kadar klasik üs ekranında açılır (oradaki geri düğmesi Komuta Merkezi'ne döner); İstatistik devre dışı. UI-03 commit edildi. UI-04 (Hangar): seçili uçağın 3D önizlemesi (sürükle: döndür, tekerlek: yakınlaştır; Düşük kalitede yok), ayrıntılar (gövde, oyun değerleri, Bilgi), tek birincil eylem Göreve Hazırla (bakımdaki uçakta gerekçeyle kapalı), Tümü/Hazır/Bakımda filtreli kartlar; kart görselleri oyunun modelinden tip başına bir kez çizilir. Komuta Merkezi'nde Hangar ve Bakım (ayrı Bakım ekranı UI-09'a kadar) Hangar'ı açar. UI-04 commit edildi. UI-05 (Görev Merkezi): katalogdaki bütün görevler kart olarak (oyunun arazisinden çizilen harita görseli, ad, harita · tür, derece, en iyi puan), seçili görevin ayrıntısı (derece, tür, harita, süre, hedef sayısı, sonuçlar, açıklama) ve tek birincil eylem Göreve Hazırla (hazırlık görev seçili açılır). Görev derecesi `missions.json` › `grade` alanına taşındı (açıklamadaki dereceyle aynı). Komuta Merkezi'nde Görev Merkezi artık yeni ekranı açar. UI-05 commit edildi. UI-06 (Görev Hazırlığı) uygulandı; kullanıcı testi bekliyor: yeni arayüzde hazırlık üç bölgeli tek ekran (solda görev seçimi, harita görseli, derece, açıklama, hava/gün saati/zorluk seçim grupları; ortada 3D uçak önizlemesi, filodan hazır uçak seçimi, gövde; sağda ekipman kartları − adet + / Doldur / Bilgi, kapasite, yükleme bedeli, doğrulama), altta Geri, seçim özeti ve Görevi Başlat. Kurallar eski ekranla aynı (yuva, kredi, keşifte mühimmatsız kalkış); uçak verilmezse ilk hazır uçak seçilir, hazır uçak yoksa başlatma gerekçeyle kapalıdır. Uçak değişince uyumsuz veya sığmayan ekipman çıkarılıp bildirilir. Geri, gelinen ekrana (Görev Merkezi / Hangar / Komuta Merkezi) seçimi koruyarak döner. Klasik arayüz eski hazırlık ekranını kullanmaya devam eder. UI-06 commit edildi. UI-07 (yeni görev HUD'u) HUD-01 envanteri (`docs/NewDesign/UI-07_HUD-01_RAPOR.md`) ve kullanıcı onaylı plana göre başladı; HUD-02–04 uygulandı, kullanıcı testi bekliyor: yeni arayüzde görev sahnesi yeni HUD'u kurar (kenarlara bağlı göstergeler: sol üst görev ve hedefler; üst orta yön şeridi, kritik uyarılar ve mesajlar; sağ üst süre, zaman hızı, hava; sol/sağ orta hız ve irtifa şeritleri ve kademe düğmeleri; sol alt uçak durumu; alt orta uçuş durumu; sağ alt ekipman ve Hangar). Değerler eski gösterge panelinden gelir (aynı sayılar); yapay ufuk yok. Esc oyunu durdurup menü açar (Devam, Kontroller, Görevi Bırak, ses ve görüntü ayarı); kapanınca önceki hıza döner. Klasik arayüz eski HUD'u kullanır. HUD-02–04 commit edildi. HUD-05 uygulandı; kullanıcı testi bekliyor: Tab ile Minimal / Standart / Detaylı (Minimal: pusula yok, kompakt hız/irtifa ve durum; Detaylı: üs mesafesi ve uçuş süresi), B ile sinematik mod (HUD, radar ve uyarılar gizli, Esc çalışır, B ile önceki moda döner); Esc menüsünde HUD modu, renk teması (yeşil, buz mavisi, kehribar, beyaz) ve ölçek (%75–150); mod, renk ve ölçek `options.json`'da saklanır (sinematik saklanmaz). Uyarılara arazi yakınlığı eklendi (kilitlenme > arazi > tehdit > enerji). HUD-05 commit edildi. HUD-06 uygulandı; kullanıcı testi bekliyor: mini harita (mevcut radar ekranı; yalnız keşfedilmiş hedefler, savunma kırmızı kare, hedef sarı daire, üs) yeni HUD'da her kamera görünümünde sol altta, Standart ve Detaylı modda; N ile kapanır/açılır, Esc menüsünde Kapalı / Normal / Büyük, seçim saklanır; hız şeridinin altına sığmazsa küçülür. Dünya etiketleri: hedeflerin üstündeki ad/can yazıları üst üste binerse önemli olan kalır (saldırılan hedef > sağlam ve yakın hedef > enkaz), sinematik modda hepsi gizli; klasik arayüzde etiketler değişmez. HUD-06 commit edildi. HUD-07 (görsel ve performans testleri) uygulandı; kullanıcı testi bekliyor: sonuçlar `docs/NewDesign/UI-07_HUD-07_RAPOR.md`. Standart HUD alanı mini harita hariç %9,9, mini haritayla %14,1 (kullanıcı kararı: mini harita açık kalır); 5 çözünürlük × 4 ölçek × 3 modda taşma ve çakışma yok; ölçek, küçük yazıyı ekranda 9 pikselin altına indirmez; kare süresinde artış görülmedi (ölçüm gürültülü). UI-07 bununla tamamlanır. UI-08 (sonuç, geçmiş, istatistik) uygulandı; kullanıcı testi bekliyor: yeni arayüzde görev bitince Görev Sonucu açılır (büyük başarı/başarısızlık başlığı metin, renk ve ikonla; puan, süre, hedef ve net kredi kartları, veri yoksa kart gösterilmez; ayrıntılar: uçak ve durumu, diğer uçaklar, gövde, ekipman, tedarik, kredi dökümü, seed; birincil eylem Üsse Dön, Tekrar Dene / Hazırlığa Dön / Ana Menü eski kurallarla ve kapalıysa gerekçesiyle). Ekran yalnız sonucu ve kaydı okur: ödül ve geçmiş görev sahnesinde bir kez işlenir, sonuç ekranını yeniden açmak kaydı değiştirmez. Komuta Merkezi'nde Geçmiş ve İstatistik yeni Görev Kayıtları ekranını açar: Geçmiş sekmesi (üs günü, hava aracı, görev, sonuç, puan; en yeni üstte; Tümü/Başarılı/Başarısız ve görev filtresi; 10'luk sayfalar; görev başına en iyi puan) ve İstatistik sekmesi (yalnız geçmişten: toplam, başarı oranı, ortalama ve en yüksek puan, tamamlanan görev; görev ve hava aracı bazında). Geçmiş boşken İstatistik menüde gizlidir. Geçmiş satırı ayrıntı tutmadığı için satır ayrıntısı yok; yeni telemetri eklenmedi. Klasik arayüz eski sonuç panelini kullanır. UI-08 commit edildi. UI-09 (tedarik ve bakım merkezi) uygulandı; kullanıcı testi bekliyor: Komuta Merkezi'nde Tedarik ve Bakım (menü, göstergeler ve bakım panelindeki bağlantı) yeni Tedarik ve Bakım ekranını açar; üst şeritte gün, kredi, hangar doluluğu (yoldakilerle) ve Sonraki Gün. Tedarik sekmesi: katalogdaki her uçak tipi kart olarak (oyunun modelinden çizilen görsel, fiyat, teslim süresi, filoda/yolda sayısı), seçili tipin oyun değerleri, sipariş özeti (fiyat, teslim süresi, sipariş sonrası kredi ve hangar), Bilgi ve tek birincil eylem Sipariş Ver (dolu hangar veya yetersiz kredide gerekçeyle kapalı); yoldaki uçaklar listesi. Bakım sekmesi: bakımdaki uçaklar (görsel, ad, model, gövde, kalan gün; en yakın önce), göstergeler (bakımda, ilk hazır olacak, günlük onarım), bakım yoksa olumlu boş durum, satırdan Hangar'a geçiş. Kurallar `FleetRules`'tan okunur (fiyat, teslim süresi, filo sınırı, kredi); yeni tamir düğmesi veya ücret yok, bakım üs günüyle ilerler. Sipariş düğmesi çift tıklamada tek sipariş verir. Yeni arayüz artık klasik üs ekranını açmaz; klasik arayüz eski üs ekranını kullanır. UI-09 commit edildi. UI-10 (merkezi ayarlar, ses, animasyon ve ekran geçişleri) uygulandı; kullanıcı testi bekliyor: Ayarlar katmanı (ana menü ve Komuta Merkezi) beş sekmeli: Ses (ses seviyesi), Görüntü (kalite, arayüz stili), HUD (mod, renk, ölçek, mini harita; görev HUD'unun okuduğu aynı seçenekler, bir sonraki görevde geçerli), Kontroller (yeni arayüzün tuş listesi, salt okunur; ana menüdeki Kontroller de aynı listeyi gösterir) ve Erişilebilirlik (Hareket: Tam / Azaltılmış). Her seçim hemen saklanır. Azaltılmış harekette ana menü kamerası salınmaz, uçak önizlemeleri kendiliğinden dönmez, bildirim ve ekran geçişi solmaları kapanır. Yeni arayüzde ekran değişince yeni ekran 0,2 sn'de koyu zeminden açılır; geçiş girdiyi engellemez ve sahne değişimini geciktirmez (klasik arayüzde yok). Yeni menü sesi eklenmedi (mevcut tıklama sesleri). UI-10 commit edildi. UI-11 (responsive, erişilebilirlik, performans ve bütünleşik test) uygulandı; kullanıcı testi bekliyor: sonuçlar `docs/NewDesign/UI-11_RAPOR.md`. Yeni arayüzün 11 ekranı 720p, 1080p, 1440p, 3440×1440 ve 4K'da taşmasız, birincil eylem her çözünürlükte erişilebilir; tema renkleri WCAG AA kontrastını geçer; ekranlar açılışta klavye odağını bir denetime verir (önceden 8 ekranda odak yoktu); ana menüden üsse uçtan uca akış ve ekran gezintisinin kaydı değiştirmediği otomatik test edildi. Görev Hazırlığı'ndan çıkışta 1,7–2,4 sn'lik donma giderildi (görev harita çizimi artık çıkışı beklemiyor). Bütün ekranlar 1080p'de 16,7 ms kare bütçesinin altında (en ağırı yüksek kalitede ana menü, medyan 10,2 ms). Ekranlarda ayrı arayüz ölçeği yok (yalnız HUD'da). UI-11 commit edildi. Kullanıcı yeni arayüzü kabul etti ve eski arayüzün kaldırılmasına karar verdi (8 Aralık 2026). UI-12 (eski arayüzün kaldırılması) uygulandı; kullanıcı testi bekliyor: yeni arayüz tek arayüzdür; eski ana menü, üs, hazırlık ve sonuç ekranları ile Ayarlar'daki Arayüz stili seçimi kaldırıldı. Yeni ana menü oyunun ana sahnesidir (`scenes/main/main_menu.tscn`); görevde her zaman yeni HUD açılır. Eski `options.json` içindeki arayüz seçimi yok sayılır; kayıt biçimi ve oyun değerleri değişmedi. Eski ekranlara ait testler yeni ekranlara taşındı. UI-12 commit edildi. İngilizce dil paketi iki adımda (kullanıcı kararı, 8 Aralık 2026: varsayılan İngilizce, Türkçe Ayarlar'dan seçilebilir; veri metinleri dil dosyasına taşınır; oyuncunun görebileceği hata mesajları iki dilde dil dosyasından, veri doğrulama hataları kodda İngilizce). L10N-1 (altyapı) uygulandı ve commit edildi: görev, uçak, mühimmat, hedef, savunma, hava, harita, zorluk ve yükseklik kademesi adları, görev açıklamaları ve bilgi kartları veri dosyalarından `data/locales/tr.json`'a taşındı (72 metin); katalog adları yüklemede seçili dilden doldurulur; dil seçeneği `options.json` › `language` (seçilebilir diller `game_settings.json` › `languages`). L10N-2 (İngilizce) uygulandı ve commit edildi: `data/locales/en.json` (584 anahtarın tamamı; uçak, mühimmat ve savunma özel adları çevrilmez), varsayılan dil İngilizce (`locale: en`, `languages: [en, tr]`), Ayarlar › Görüntü'de dil seçimi (English / Türkçe; hemen uygulanır, `options.json`'da saklanır, ekran yeni dilde yeniden kurulur ve ayarlar aynı sekmede açık kalır). Oyuncunun gördüğü başlatma hataları dil dosyasında (`error.*`); katalog, kayıt ve `view3d.json` doğrulama hataları ile günlük uyarıları kodda İngilizce. `tests/test_locales.gd` iki dil dosyasının eşliğini (anahtarlar, biçim argümanları, bilgi kartı satırları) denetler. L10N-3 (uçak adları) uygulandı; kullanıcı testi bekliyor: kayıttaki otomatik uçak adları (İHA-07 / UAV-07) ve görev geçmişindeki adlar kayıt yüklenirken seçili dile çevrilir (numara korunur, kalıp dışı adlar aynen kalır; kayıt biçimi değişmez); kalan dört Türkçe doğrulama / günlük iletisi İngilizce yapıldı. Dil paketi (L10N) bununla tamamlandı. Görev kaydı (kullanıcı kararı, 8 Aralık 2026: SQLite yok, JSON; tek yuvalı "askıya al ve devam et"; envanter `docs/SAVE-00_RAPOR.md`). SAVE-01 (çekirdek) uygulandı: `MissionSaveService`, sınıfların `to_save()` / `from_save()` çiftleri, görev sahnesinde `capture()` / `restore_state()`, `SceneFlow.resume_mission`; eşdeğerlik, bozuk dosya, sürüm ve veri özeti testleri geçiyor. Oyuncunun göreceği düğme henüz yok (SAVE-02); otomatik kayıt SAVE-03. SAVE-01 commit edildi. SAVE-02 (arayüz) uygulandı; kullanıcı testi bekliyor: Esc menüsünde "Kaydet ve Çık" (görev askıya alınır, ana menü açılır; uçak düşmüşken gerekçeyle kapalı), ana menüde ilk satırda ve Komuta Merkezi'ndeki "Askıdaki Görev" kartında "Göreve Devam Et" (kart: görev, uçak, süre, hedef, gövde, enerji); görev duraklatılmış açılır. Askıda görev varken yeni görev başlatma, Sonraki Gün ve uçak siparişi gerekçesi yazılarak kapalıdır. Komuta Merkezi'ndeki "Görevi Bırak" görev içindeki bırakmayla aynı kuralı işletir (görev başarısız, uçak aldığı hasarla döner, harcanan mühimmat ödenir) ve sonuç ekranını açar. "Yeni Kariyer" askıdaki görevi de siler. Okunamayan, başka sürümle ya da değişmiş oyun verisiyle alınmış kayıt yedeklenip kaldırılır ve oyuncuya söylenir; kredi ve filo etkilenmez. Ondalık sayılar dosyaya 64 bitlik karşılığıyla yazılır (JSON okuyucusu ondalık metni her zaman aynı bitlere çevirmediği için). SAVE-03 (otomatik kayıt) uygulandı; kullanıcı testi bekliyor: görev her 120 oyun saniyesinde aynı yuvaya kendiliğinden kaydedilir (`game_settings.json` › `save_settings.autosave_seconds`, KURALLAR §61); uçak düşmüşken atlanır, kayıttan açılan görev aralığı baştan sayar. Oyun zorla kapanırsa ana menüde "Göreve Devam Et" son otomatik kayıttan sürdürür. Takımadalar görevleri otomatik oyuncuyla gerçek pencerede uçtan uca oynatıldı (hazırlık → görev → kaydet-çık-devam → sonuç → üs); çıkan eksikler giderildi: yedek uçak üste beklerken hedefler tamamsa "üsse dön" yerine kalkıp inme iletisi (yedek bekledikçe ekranda kalır), kamera görünümü ve yakınlığı kayda eklendi, otomatik kayıt ekranda kısa iletiyle bildirilir (süren iletiyi örtmez), görev içi hangar / yedek uçak penceresi yeni arayüz görünümünde, sonuç ekranındaki kredi dökümünde sıfır tutar işaretsiz yazılır.

**2.0 TB2 (kullanıcı isteği ve onayı, 9 Aralık 2026):** yalnızca Bayraktar TB2'nin görünümü ve hareketinin görselliği fotoğraf referanslarıyla iyileştirilir; oyun kuralları ve sayıları değişmez, diğer dört uçak şimdilik aynı kalır. Kararlar: 0.6/0.7'deki "dış model eklenmez" kuralı, projenin kendi Blender betiğiyle üretilen modeller için kaldırıldı; Blender 5.3 geliştirme aracıdır (TDD §1, §13); üretilen `.glb` Git'e eklenir. Fotoğraflar yalnızca referanstır, oyuna resim ya da firma logosu eklenmez. İş paketleri: TB2-1 şekil (gövde, kanat kökü kaportası, kanat açısı, kirişler, kuyruk, iniş takımı, kamera topu; yapıldı); TB2-2 boya ve ayrıntı (açık gri boya, seyrek panel çizgisi, pişmiş gölge, kuyrukta bayrak, motor bölmesinde kokart, kirişlerde kırmızı uyarı şeritleri, modelde pilonlar; kanat ve kuyruk kalınlığı düzeltildi; yapıldı); TB2-3 hareket (kanatçık ve ters V dümenler menteşe çizgisinde döner, yatış hız sınırlı, kalkışta burun kalkar, inişte süzülüp yere yavaş iner, yerde tekerler döner, kanat ucunda çift çakar ve kırmızı döner ışık; yapıldı); TB2-4 kontrol (FPS, hangar ve kart resimleri; yapıldı: 1920×1080 takip kamerasında TB2 modeli kareye ~0,1 ms GPU ekler, ANKA ve Akıncı ile aynı düzeyde; hangar önizlemesi, kart resimleri ve görev hazırlığı önizlemesi yeni modeli kendiliğinden kullanır, ek iş gerekmedi). 2.0 TB2 tamamlandı.

**2.0 ANKA3 (kullanıcı isteği, 9 Aralık 2026):** TB2 ile aynı yöntemle TUSAŞ ANKA-3'ün görünümü ve hareketinin görselliği iyileştirilir; oyun kuralları ve sayıları değişmez. Kaynak: kullanıcının topladığı fotoğraflar ve üretici teknik sayfası (boy 8,9 m, kanat açıklığı 13,1 m, yükseklik 2,5 m); oyuna resim ya da firma logosu eklenmez. İş paketleri: ANKA3-1 şekil (karışık gövde-kanat, 50° ok açılı hücum kenarı, sırtta hava girişiyle başlayan ve lülede biten kambur, burundan girişe ön gövde sırtı, kanat uçlarında dik plakalar, firar kenarında iki parça elevon, yuvarlak lüle, burun pitotu, sensör penceresi, antenler, kapaklı üç tekerlekli iniş takımı; yapıldı); ANKA3-2 boya ve ayrıntı (nötr koyu gri mat boya, seyrek panel çizgisi, sırt kamburunun arka yanlarında Türk bayrağı, kanat üstünde kokart, hücum kenarına paralel açık gri şerit, sırtta koyu kapak paneli, açık gri iniş takımı metali; kullanıcı geri bildirimiyle arka görünüm düzeltildi: kambur lüleye dek geniş ve yüksek, yanları düz eğik, lüle kısa ve koyu, sırt arkasında koyu kaporta ve anten, art yakıcı alevi yerine soluk sıcak gaz izi; yapıldı); ANKA3-3 hareket (elevonlar, yatış, kalkış/iniş duruşu, teker dönüşü, ışıklar; kullanıcı kararı: iniş takımı kalkıştan sonra kapaklarıyla gövdeye katlanır, inişte açılır; kullanıcı geri bildirimiyle sırt kamburu yeniden geniş, yuvarlak kubbe yapıldı; yapıldı); ANKA3-4 kontrol (FPS, hangar ve kart resimleri; ANKA-3 modeli kare süresini ölçülebilir biçimde artırmaz, sırt kaportası mat yapıldı, kart görseli en geniş karta sığacak biçimde çizilir; yapıldı). 2.0 ANKA3 tamamlandı. Ek (kullanıcı kararı, 9 Aralık 2026): aksi söylenene kadar her işte gerçeklik esastır; bu yüzden TB2'nin sabit iniş takımı uçuşta da görünür.

**2.0 AKINCI (kullanıcı isteği, 9 Aralık 2026):** TB2 ve ANKA-3 ile aynı yöntemle Bayraktar Akıncı'nın görünümü ve hareketinin görselliği gerçeğe uygun yapılır (gerçeklik kuralı); oyun kuralları ve sayıları değişmez. Kaynak: kullanıcının topladığı fotoğraflar, çizimler ve üretici teknik sayfası (kanat açıklığı 20 m, boy 12,2 m, yükseklik 4,1 m, iki turboprop); oyuna resim ya da firma logosu eklenmez. İş paketleri: AKINCI-1 şekil (gövde, martı kanat ve yukarı kıvrık uçlar, motor yuvaları, beş palli çekici pervaneler, tek dikey kuyruk ve aşağı eğik yatay kuyruk, kanat başına dört pilon, kamera topu, antenler, iniş takımı; motor yuvaları fotoğraflardaki gibi kanadın üstüne taşar; yapıldı); AKINCI-2 boya ve ayrıntı (dikey kuyrukta bayrak, sol kanat üstünde ve arka gövde yanlarında kokart, kanat kökünde kırmızı kesik basılmaz çizgisi, bronz egzoz, parlak pervane göbeği; yapıldı); AKINCI-3 hareket (kanatçık, irtifa ve istikamet dümeni, yatış, kalkış/iniş duruşu, teker dönüşü, ışıklar; gerçekteki gibi katlanır iniş takımı: burun bacağı öne, ana bacaklar geriye-içe karındaki yuvalara, kapaklarıyla; yapıldı); AKINCI-4 kontrol (FPS, hangar ve kart resimleri; Akıncı modeli kare süresini ölçülebilir biçimde artırmaz, hangar ve kartlara sığar; yapıldı). 2.0 AKINCI tamamlandı.

**2.0 KIZILELMA (kullanıcı isteği, 10 Aralık 2026):** TB2, ANKA-3 ve Akıncı ile aynı yöntemle Bayraktar Kızılelma'nın görünümü ve hareketinin görselliği gerçeğe uygun yapılır (gerçeklik kuralı); oyun kuralları ve sayıları değişmez. Kaynak: kullanıcının topladığı fotoğraflar, çizimler ve üretici teknik sayfası (boy 14,5 m, kanat açıklığı 10 m, yükseklik 3,5 m, tek turbofan); oyuna resim ya da firma logosu eklenmez. İş paketleri: KIZILELMA-1 şekil (kenar çizgili gövde ve uzun burun, pitot, alt yanlarda yamuk hava girişleri, ön kanatçıklar, çekik kanat, dışa eğik çift dikey kuyruk, kuyruk omuzları, tek yuvarlak lüle, iniş takımı; yapıldı); KIZILELMA-2 boya ve ayrıntı (orta koyu gri yarı mat boya, iki dikey kuyrukta bayrak, sol kanat üstünde ve burun yanlarında düşük görünürlüklü kokart, kenar çizgisinde ince beyaz şerit; yapıldı); KIZILELMA-3 hareket (kanatçık ve flaperonlar, ön kanatçık, dümenler, yatış, kalkış/iniş duruşu, teker dönüşü, ışıklar; gerçekteki gibi katlanır iniş takımı: burun bacağı öne, ana bacaklar ileri ve biraz içe alt gövdedeki yuvalara, kapaklarıyla; kullanıcı geri bildirimiyle kumanda yüzeylerine koyu ek yeri çizgisi, açık renk bacak ve jantlar, fotoğraftaki boyda tekerler; yapıldı); KIZILELMA-4 kontrol (FPS, hangar ve kart resimleri; Kızılelma modeli kare süresini ölçülebilir biçimde artırmaz, hangar ve kartlara sığar; yapıldı). 2.0 KIZILELMA tamamlandı.

**2.0 ANKA (10 Aralık 2026; kullanıcının topladığı fotoğraflarla, "devam et" üzerine):** TB2, ANKA-3, Akıncı ve Kızılelma ile aynı yöntemle TUSAŞ ANKA'nın görünümü ve hareketinin görselliği gerçeğe uygun yapılır (gerçeklik kuralı); oyun kuralları ve sayıları değişmez. Operasyonel tür ANKA-S esas alınır. Kaynak: kullanıcının topladığı fotoğraflar ve üretici değerleri (kanat açıklığı 17,5 m, boy 8,6 m, yükseklik 3,25 m, itici pervane); oyuna resim ya da firma logosu eklenmez. İş paketleri: ANKA-1 şekil (uydu anteni kubbeli ön gövde, sırtta hava girişli motor kamburu, uzun ince kanat, geniş açılı V kuyruk, üç palli itici pervane, kamera topu, sarkık radar kaportası, egzozlar, antenler, pitot, iniş takımı; yapıldı); ANKA-2 boya ve ayrıntı (orta-açık gri boya, V kuyruk dış yüzlerinde bayrak, arka gövdede kırmızı-beyaz kokart, kumanda yüzeylerinde ek yerleri, siyah pervane palleri; yapıldı); ANKA-3 hareket (kanatçık, V kuyruk dümenleri, yatış, kalkış/iniş duruşu, teker dönüşü, ışıklar; gerçekteki gibi katlanır iniş takımı: burun geriye kapaklı yuvaya, ana tekerler geriye-içe alt yan yuvaya, yarı açık; yapıldı); ANKA-4 kontrol (FPS, hangar ve kart resimleri; ANKA modeli kare süresini ölçülebilir biçimde artırmaz, hangar ve kartlara sığar; yapıldı). 2.0 ANKA tamamlandı.

**2.0 YER (kullanıcı isteği, 10 Aralık 2026; ön çalışma sonrası "önerin ile ilerleyelim"):** Yer nesneleri (hedefler, hava savunma araçları, kamp binaları, askerler, üs binaları) uçaklardaki yöntemle gerçeğe uygun görünür; oyun kuralları ve sayıları değişmez. Düşman savunmaları şimdilik oyundaki beş sistemdir (KORKUT, SUNGUR, HİSAR A+, HİSAR O+, SİPER); `docs/nato_air_defense_inventory.csv`'deki başka sistemlerin oyuna girmesi ayrı bir aşamada konuşulur (kural ve GDD değişikliği, değerler önce doğrulanır). Kaynak: kullanıcının toplayacağı fotoğraflar (yalnızca ölçü ve biçim; oyuna resim ya da logo eklenmez). İş paketleri: YER-1 ortak kit (yer malzemeleri: beton, sac, boya, branda; kir ve yıpranma, ortam kapanması; zemine oturan beton alan ve araziye geçiş; gerçekçi yıkım: çökme, moloz, krater ve yanık izi); YER-2 hava savunma sistemleri (gerçek araçlar, batarya düzeni, radar ve kule hareketi); YER-3 sabit hedefler (depo, komuta tesisi, radar istasyonu, havaalanı, deniz üssü, köprü); YER-4 hareketli hedefler (devriye gemisi, konvoy); YER-5 çevre (kamp binaları, askerler, üs binaları); YER-6 kontrol (FPS, uzaklığa göre sadeleşme, hasar aşamaları).
- YER-1 (10 Aralık 2026): ortak yer malzemesi (`ground_kit.gdshader`: beton, oluklu sac, boya, branda, cam, lastik, asfalt, moloz; kir, yağmur izi, toz, zemine yakın gölge, yanık), beton zemin kenarının araziye karışması (Decal), düzensiz kenarlı yanık lekeleri (Decal), yıkılış biçimleri (kırılma, kopup düşme, eğilme, yerinde çökme, yan yatma, köprü çökmesi; çatı dayanağıyla iner), moloz yığınları. Kural ve sayı değişmedi (KURALLAR §42). Zeminde krater çukuru yok (yanık lekesi var); YER-3'te sabit hedeflerle birlikte ele alınacak.
- YER-2 KORKUT (10 Aralık 2026; kullanıcı "evet, sonra sırası ile devam et"): kaynak ASELSAN KORKUT 35 broşürü (1 Komuta Kontrol Aracı + 2–3 Silah Sistemi Aracı, etkili menzil 4 km) ve kullanıcının 16 fotoğrafı (yalnızca ölçü ve biçim). KORKUT-1 şekil (Blender: `tools/blender/korkut_model.py` → `assets/models/ground/korkut.glb`; paletli ACV-30 tipi şasi, çok yüzlü kule, kafes silah kolu, iki 35 mm namlu, takip radarı ve elektro-optik; komuta aracında arama radarı ve antenler); KORKUT-2 boya ve ayrıntı (üç tonlu kamuflaj, sis bombası atıcıları, ızgaralar, aynalar, cıvatalı kapaklar); KORKUT-3 hareket (kule ve namlu uçağa, takip radarı uçağa, arama radarı döner; hasarda kule kopar); KORKUT-4 batarya ve kontrol (1 komuta + 2 silah aracı, FPS, oyun testi). Kural ve sayılar değişmez. Durum: KORKUT-1, -2, -3 ve -4 tamam (10 Aralık 2026; teker dönüşü yapılmadı: tekerler düz silindir olduğundan dönüş görünmez). KORKUT-4: batarya (iki silah aracı + dönen arama radarlı komuta aracı); aynı grup ve malzemedeki parçalar tek ağda birleşir (batarya 328 → 36 parça); ölçüm TDD'de. Kalan: kullanıcının oyun testi.
- YER-2 HİSAR A+ (10 Aralık 2026; kullanıcı "Hisar A için çalışmaya başla"): kaynak ASELSAN HİSAR A broşürü (paletli araç, radar, E/O sensör grubu, 4 atışa hazır dik atışlı füze, 7,62 mm uzaktan komutalı silah) ve kullanıcının fotoğrafları. Fotoğrafların çoğu 6x6 kamyon üstündeki fırlatıcıyı gösterdiği için oyundaki HİSAR O+'ya ayrıldı; HİSAR A+ broşürdeki paletli araçtır. HİSAR-1 şekil (Blender: `tools/blender/hisar_a_model.py` → `assets/models/ground/hisar_a.glb`; KORKUT şasisi `korkut_model.py`'den), HİSAR-2 boya ve ayrıntı (zeytin yeşili, koyu yeşil ve kara lekeler; ek yerleri, kuşaklar, kapaklar), HİSAR-3 hareket ve hasar (radar döner, kapalıyken durur; E/O uçağa döner; radar durur, direk ve fırlatıcılar eğilir), HİSAR-4 kontrol (parça sayısı, oyun testi). Durum: HİSAR-1..3 tamam (10 Aralık 2026; model 22 parça, KORKUT bataryası 36). Kalan: kullanıcının oyun testi. Yürüyüş ve kapalı düzen (kullanıcı "Hisar O ile Hisar A yürüme ve kapalı durumu benzer olabilir"): HİSAR O+'daki açılma düzeni kullanıldı; fırlatıcılar öne tavana yatar, direk öne katlanır.
- YER-2 HİSAR O+ (10 Aralık 2026; kullanıcı "devam et"): kaynak kullanıcının HİSAR A klasöründeki kamyon fotoğrafları (6x6 kamyonda dikilen kanister bloğu, teleskopik direk, dengeleme ayakları, taban levhası; yürüyüş ve atış düzeni). HİSAR-O 1 şekil (Blender: `tools/blender/hisar_o_model.py` → `assets/models/ground/hisar_o.glb`), 2 boya ve ayrıntı (HİSAR A+ boyası; cam, ızgara, ek yerleri, kanister kuşakları ve kapakları), 3 hareket ve hasar (açılma: kapalıyken ve yürürken toplu, çalışırken açık; E/O uçağa döner; direk, E/O ve blok yıkılır). Durum: 1–3 tamam (10 Aralık 2026; model 25 parça). Batarya radarı (kullanıcı "a1 ve a2 resimleri radara ait resimler"; Hisar-O klasörü): 4x4 çekici ve tek dingilli römorkta dönen arama radarı fırlatma aracının yanına eklendi; boya Hisar-O fotoğraflarındaki kum kamuflaja (zeytin, kahverengi leke; yeşil kanister bloğu) çevrildi. Kalan: kullanıcının oyun testi.
- YER-2 SİPER (10 Aralık 2026; kullanıcı "Siper ile devam edelim"): kaynak ASELSAN SİPER 1-2 broşürü (batarya: ateş kontrol merkezi, ateş kontrol radarı, 8'e kadar fırlatıcı, 48'e kadar füze; SİPER 1 eğik atış) ve kullanıcının SIPER-1-2 klasöründeki fotoğrafları. SİPER-1 şekil (Blender: `tools/blender/siper_model.py` → `assets/models/ground/siper.glb`; fırlatma aracı ve ateş kontrol radarı), SİPER-2 boya ve ayrıntı (düz kum; cam, ızgara, panjur, ek yerleri, kanister kuşakları ve kapakları), SİPER-3 hareket ve hasar (blok, pistonlar, levha, ayaklar ve radar paneli açılır/toplanır; radar döner, katlıyken durur; radar kopar, blok kasaya yığılır). Durum: 1–3 tamam (10 Aralık 2026; model 306 parça). Kalan: kullanıcının oyun testi; ateş kontrol merkezi aracı (görsel boyut ve parça sayısı için çizilmedi).
- YER-3 DEPO (10 Aralık 2026; kullanıcı "yer sabit hedefleri ile devam edelim"): sabit hedefler YER-2 araçlarındaki gibi Blender modeli olur; boyut, beton zemin ve hasar kuralları değişmez. Sıra: depo, komuta tesisi, radar istasyonu, havaalanı, deniz üssü, köprü. Depo: `tools/blender/depot_model.py` → `assets/models/ground/depot.glb` (ortak yapı yardımcıları `tools/blender/structure_kit.py`); sac depo binası, toprak örtülü cephanelik, set içinde iki yakıt tankı ve pompa binası, konteynerler, palet yığınları, direk; yeni kit yüzeyi toprak (`EARTH`). Durum: depo tamam (10 Aralık 2026; 227 parça → 62 ağ; kare süresi eski kod çizimiyle aynı). Komuta tesisi tamam (11 Aralık 2026; `tools/blender/command_model.py` → `assets/models/ground/command.glb`; toprak setli sığınak, harekât katı, kafes kule, uydu çanağı, haberleşme kabini, jeneratör, HESCO duvar; 347 parça → 57 ağ; kare süresi eski kod çizimiyle aynı). Radar istasyonu tamam (11 Aralık 2026; `tools/blender/radar_model.py` → `assets/models/ground/radar.glb`; kafes kule, dönen arama anteni, radomlu bina, verici kabini, jeneratör, yakıt tankı, kablo kanalı, tel örgü çit; 355 parça → 49 ağ; kare süresi eski kod çizimiyle aynı). Havaalanı tamam (11 Aralık 2026; `tools/blender/airfield_model.py` → `assets/models/ground/airfield.glb`; işaretli pist, apron, üç savaş uçağı, korunaklı uçak sığınağı, kontrol kulesi, rüzgâr tulumu, yakıt tankları; hasarla beliren pist kraterleri, YER-1'de ertelenen krater işi; 285 parça → 76 ağ; kare süresi eski kod çizimiyle aynı). Deniz üssü tamam (11 Aralık 2026; `tools/blender/naval_model.py` → `assets/models/ground/naval.glb`; sac ambar, liman ofisi, portal vinç, konteynerler, kazıklı iskele, iki savaş gemisi; kullanıcı isteği "bazı gemilerde hava savunma sistemi de olsun": bir gemide dikey atış hücreleri, yakın savunma topu, ateş kontrol radarı ve dönen arama radarı; 463 parça → 74 ağ; kare süresi eski kod çizimiyle aynı). Köprü tamam (11 Aralık 2026; `tools/blender/bridge_model.py` → `assets/models/ground/bridge.glb`; beton kirişli iki dış açıklık, çelik Warren kafesli orta açıklık, iki kolonlu ayaklar, kanat duvarlı kenar ayakları; 294 parça → 24 ağ). YER-3 tamam. Kalan: kullanıcının oyun testi. Bilinen eksik (önceden vardı): eğimli arazide hedef zemini en yüksek noktaya oturduğu için beton temel yüksek görünebilir.
- Gemilerde hava savunması (kullanıcı kararı, 11 Aralık 2026: "Görünüm + gerçek ateş"): görünüm YER-3 deniz üssünde yapıldı. Gerçek ateş (gemi İHA'yı görür, kilitlenir, ateş eder) yeni oyun kuralıdır: ayrı bir aşamada önce menzil, isabet, mühimmat ve hangi gemilerin (deniz üssü gemileri, YER-4 devriye gemisi) savunma sayılacağı kullanıcıya sunulur; onaydan sonra GDD, KURALLAR ve `data/` güncellenir. Yapıldı (11 Aralık 2026; kullanıcı "önerin ile devam et", denge seçeneği "b"; KURALLAR §67): deniz üssünün gemisi HİSAR A+ (can %25'in altında susar), karakol gemisi SUNGUR (can %50'nin altında susar) değerleriyle ateş eder; savunma geminin parçasıdır (ayrıca vurulamaz, gemiyle hareket eder); Körfez Limanı'nda karadaki HİSAR A+ kalktı. Kalan: kullanıcının oyun testi.
- YER-4 (11 Aralık 2026; kullanıcı "commit ve devam et"): hareketli hedefler Blender modeli olur; boyut, can, hareket ve hasar kuralları değişmez. Devriye gemisi: `tools/blender/patrol_model.py` → `assets/models/ground/patrol.glb` (32 m hızlı devriye botu; dönen yüzey arama radarı, baş topu, kısa menzilli hava savunma fırlatıcısı (yalnız görünüm), bot; yalnız giderken görünen dümen suyu; devre dışıda yan yatıp oturur, üst yapı su üstünde kalır; 269 parça). Konvoy: `tools/blender/convoy_model.py` → `assets/models/ground/convoy.glb` (zırhlı 4x4 öncü, iki brandalı kamyon, yakıt tankeri; eğimde zemine yatar; 385 parça). Kare süresi eski kod çizimiyle aynı. YER-4 tamam. Kalan: kullanıcının oyun testi; gemilerin gerçek ateşi ayrı aşamada (değerler önce onaya sunulur).
- YER-5 KAMP (11 Aralık 2026; kullanıcı "commit et ve devam et"): sıra kamp binaları, askerler, üs binaları. Kamp binaları tamam: `tools/blender/camp_model.py` → `assets/models/ground/camp.glb` (kışla: saçaklı beşik sac çatılı tek katlı briket bina; yatakhane: iki katlı, düz çatılı, su depolu betonarme bina; taban ölçüleri ve yerleşim aynı; 399 parça → binada en çok 16 ağ; kare süresi eski kod çizimiyle aynı). Askerler tamam (`tools/blender/soldier_model.py` → `assets/models/ground/soldier.glb`; kasklı, yelekli, sırt çantalı, tüfeği alçak hazır tutuşta piyade; boy ve davranış aynı; asker başına çizim çağrısı eskisi gibi 3). Üs binaları tamam (`tools/blender/airbase_model.py` → `assets/models/ground/airbase.glb`; oluklu sac kemer çatılı hangarlar, kule, radar, yakıt sahası, kışla, itfaiye, aydınlatma direkleri, gözetleme kuleleri; yerler, yer izleri, kapı yükseklikleri ve yazılar aynı; hangar yolları ve kapı açıklığı testli). YER-5 tamam.
- YER-6 (11 Aralık 2026; kullanıcı "commit et ve devam et"): kontrol. FPS: beş görevde (`three_targets`, `guarded_command`, `archipelago_strike`, `coast_port`, `coast_front`; 1920×1080 tam ekran, Iris Xe) her hedefe 200 ve 700 birimden bakıldı; GPU 12–19 ms (~50–80 FPS), CPU ~1 ms: oyun GPU'ya bağlıdır ve süreyi arazi, deniz, bitki örtüsü ve ışık belirler. Hedef başına ek yük yakında 0,5–1,3 ms, uzakta 0,1–0,3 ms GPU; askerler ve kamp binaları dahil hedef başına 100–170 çizim çağrısı. Görev yükleme ~7–10 sn (önceki ölçümlerle aynı). Uzaklığa göre sadeleşme: Blender modellerinin birleşik ağları otomatik LOD taşır (uzakta ve gölgede az üçgen; uzaktaki hedefte üçgen ~%25 azalır, kare süresi farkı ölçüm gürültüsü içinde, yükleme süresi değişmez). Hasar aşamaları: on üç hedef türü 0–4 durumunda çizilip incelendi; her türde aşamalar ayrı ve sıralı (konvoyda fark en zayıf: kararma ve hafif yatma). YER-6 tamam; 2.0 YER tamamlandı. Kalan: kullanıcının oyun testi; gemilerin gerçek ateşi ayrı aşamada.

**2.0 AKSUNGUR (kullanıcı kararı, 10 Aralık 2026; "AKSUNGUR'u oyuna ekle", değerler onaylandı):** TUSAŞ AKSUNGUR altıncı oyuncu uçağı olur (`uav_aksungur`). Kaynak: TUSAŞ ürün sayfası ve broşürü (kanat 24,2 m, boy 12,5 m, yükseklik 3,1 m, 2 × PD-170, 3.300 kg, 750+ kg yük, 50 saat, 40.000 ft, kanat başına 3 istasyon) ve kullanıcının `Plane/akSungur` klasöründeki fotoğrafları; oyuna resim ya da firma logosu eklenmez. Seyir hızı TUSAŞ'ta yayımlanmaz; hesapta 130 knot (ikincil kaynak). İş paketleri: AKSUNGUR-0 veri ve bağlantılar (`aircraft.json` kaydı, bilgi kartı, katalog, kod çizimi yedek görünüm, dokümanlar; kanat açıklığı ~61 birim olduğu için üs büyüdü: pist 64 birim, hangar 2 ve 3 68 birim geniş, kuzey çit 88'e; yapıldı); AKSUNGUR-1 Blender modeli (gövde ve SATCOM kamburu, uzun düz kanat, iki motor yuvası ve çekici pervaneler, iki kuyruk kirişi, dik kuyruklar ve aradaki yatay kuyruk, kamera topu, altı istasyon, iniş takımı); AKSUNGUR-2 boya ve ayrıntı; AKSUNGUR-3 hareket (kumanda yüzeyleri, ışıklar, iniş takımı); AKSUNGUR-4 kontrol (FPS, hangar ve kart). Durum: AKSUNGUR-1..4 tamam (10 Aralık 2026; model 112 parça, ~19 bin yüz; kare süresi Akıncı ile aynı). Kalan: kullanıcının oyun testi.

**2.0 HARİTA-YER (kullanıcı onayı, 11 Aralık 2026: "onayliyorum"):** haritalardaki bütün yer nesneleri (hedefler, savunmalar, kışla ve yatakhaneler, devriye rotaları) 3D modellerin gerçek izleriyle denetlendi; üst üste binen, nehre, dik yamaca düşen ve kaidesi açıkta kalan yapılar ile nesnelerin içinden geçen iki devriye rotası `data/missions.json`'da en yakın uygun yere kaydırıldı (KURALLAR §68); kamp binaları nehirden kaçınır (§58). Kabul: `tests/test_map_layout.gd` on dört görevde sorunsuz; tüm test takımı 1976 test, 0 hata; otomatik oyuncu (84 oyun) kazanma 76 → 76, uçak kaybı 56 → 57.

**2.0 AD-MASKE (kullanıcı kararı, 11 Aralık 2026):** oyun şimdilik yalnız PC'de sürer (mobil ve reklam ertelendi). Oyuncunun gördüğü gerçek ürün ve üretici adları kurgusal adlarla değiştirildi (KURALLAR §69); görünüm, değerler, kimlikler ve kayıtlar aynı kalır. Kabul: Türkçe ve İngilizce metinlerde gerçek ürün adı yok; tüm test takımı geçer. Sonraki paket: dünyadan güncel İHA'ların envantere eklenmesi (aday listesi ve değerler önce onaya sunulur; adlar baştan kurgusal).

**2.0 YENİ-İHA (kullanıcı kararı, 11 Aralık 2026; dört uçak ve değerleri onaylandı, sıra kolaydan zora):** envantere dünyadan güncel dört İHA kurgusal adlarla eklenir: AĞRI (uzun kanatlı tek turboproplu MALE), ALADAĞ (orta MALE), HASANDAĞ (silahsız yüksek irtifa keşif; pist ~110 birime genişler), HONAZ (jet sadık kanat; rampadan roket destekli kalkış, paraşütle iniş — yeni kural, önce tasarlanıp belgelenir). Her uçakta sıra: veri ve bilgi kartı, kod çizimi, Blender modeli, hareket, kontrol. AĞRI-0 (yapıldı): `uav_agri` kaydı (KURALLAR §34), bilgi kartı (gerçek ad ve üretici yok), kod çizimi `agri.gd`, katalog ve testler; tüm test takımı 1976 test, 0 hata; otomatik oyuncu 14 görevde 14 kazanma, 4 uçak kaybı (Akıncı ile aynı). AĞRI-1..3 (yapıldı): Blender modeli (uydu kamburlu gövde, kanat ucu kıvrımlı uzun kanat, Y kuyruk, dört palli itici pervane, karın hava girişi, kamera topu, sekiz istasyon), boya ve işaretler, kumanda yüzeyleri, ışıklar ve katlanır takım. AĞRI-4 kontrol (yapıldı): tüm test takımı 1982 test, 0 hata; kare süresi Akıncı ve AKSUNGUR ile aynı; tedarik kartı ve hangar önizlemesi model ile çiziliyor. Kalan: kullanıcının oyun testi. ALADAĞ-0..4 (yapıldı): `uav_aladag` kaydı ve bilgi kartı (KURALLAR §34), Blender modeli (AĞRI ile aynı yapıda; belirgin kanat ucu kıvrımı, dik V kuyruk, üç palli pervane, altı istasyon), boya, hareket; tüm test takımı 1988 test, 0 hata; kare süresi Akıncı ile aynı; otomatik oyuncu 14 görevde 13 kazanma, 14 uçak kaybı (TB2 11 / 18, AKSUNGUR 13 / 9). Kalan: kullanıcının oyun testi. HASANDAĞ-0..4 (yapıldı): pist 110 birime genişledi, hangar 2 ve 3 112 birime çıktı, üs yapıları kaydı (KURALLAR §59); `uav_hasandag` kaydı ve bilgi kartı (silahsız, yalnız keşif), Blender modeli, boya, hareket; tüm test takımı 1997 test, 0 hata; otomatik oyuncu (3 keşif görevi, yüksek irtifa) 3 kazanma, 0 uçak kaybı; görevler 58–83 sn sürdü (Akıncı 130–156 sn, Kızılelma 70–116 sn): keşif görevleri bu uçakla çok kısalıyor. Kalan: kullanıcının oyun testi. Sonra HONAZ.

**Riskler:** tümleşik ekran kartında akıcılık; görev dosyalarındaki yerleşimlerin 3D arazide dağ içine denk gelmesi (1.5'te gözden geçirilir); Terrain3D eklentisine bağımlılık.

## 5. Riskler
| Risk | Önlem |
|---|---|
| İlk oyun projesinde kapsam büyümesi | Tek harita, tek araç sınırı |
| AI'ın tutarsız kod üretmesi | Küçük görev, sabit motor sürümü, doküman ve test |
| Görsel lisans sorunları | Geçici varlıklar, kaynak ve lisans kaydı |
| Mobil performans ve giriş sorunları | Esnek UI, InputMap, erken cihaz denemesi |
| Oyun dengesinin eğlenceli olmaması | Kurgusal değerlerle kısa oynanış testleri |
| Gerçekçi simülasyona kayma | Soyut oyun mekanikleri ve kurgusal harita |

## 6. İlk çalışma oturumu
Godot 4.x kararlı sürümünü seç, Windows ortamında kur, boş 2D proje oluştur, Git deposunu başlat, üç dokümanı ekle ve boş sahnenin çalıştığını doğrula. Bu doküman paketi kod veya kurulum içermez.

## 7. Zaman ve maliyet
Önceki görüşmede günde 1–2 saat varsayımıyla 2–4 haftalık prototip tahmini konuşuldu. Bu bir taahhüt değildir; ilk üç aşama tamamlandığında yeniden tahmin yapılmalıdır. Başlangıçta ücretli varlık, sunucu ve motor lisansı alınması planlanmaz; AI araçlarının ve ileride mobil yayınlamanın maliyeti ayrıca değerlendirilir.

## 8. 0.1.0 sürüm notu
**Tamamlananlar:** ana menü, hazırlık (yükleme + hava), görev (seçim, hareket, saldırı, hava savunması, enerji, zaman kontrolü), sonuç ekranı ve puan, tekrar deneme, basit sesler, tek dosyalık Windows paketi (`build/AirForceCommander.exe`, `export_presets.cfg` yerelde).

**Otomatik testler (headless):** katalog 65, oynanış 68, hava savunma 43, zaman/hava 57, akış 9, görev 70, ses 51 — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Denge ayarı yapılmadı: enerji bütçesi dar (KURALLAR §17 notu).
- Sesler basit sentez; müzik ve ses seviyesi ayarı yok.
- Paket imzasız, simgesiz; temiz makine testi kullanıcı tarafından yapılır.
- Terrain3D eklentisi kurulu ama kullanılmıyor; Git dışında (`addons/terrain_3d/`).
- Kayıt/kalıcı ilerleme yok (0.3 hedefi).

## 9. 0.2.0 sürüm notu
**Tamamlananlar:** sürekli enerji ve süreli üs ikmali, mühimmata göre menzil ve menzil halkaları, hareket halinde atış, üç görev ve görev seçimi, sisli hedef bölgesi (sensör ve kamera), kokpit gösterge paneli (pusula, yapay ufuk), enerji ve tehdit uyarıları, rüzgarın uçuş hızına etkisi, hedef bilgi paneli, kontrol yardımı, "Doldur" düğmesi.

**Otomatik testler (headless):** katalog 65, oynanış 78, hava savunma 43, zaman/hava 57, akış 9, görev 86, ses 51, görevler/sis 36, arayüz 32 (toplam 457) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Denge yalnızca sınırlı oynanışla ayarlandı; ağır mühimmat savunmayı menzil dışından tek isabetle düşürebilir.
- Hazırlık ekranında rüzgar bilgisi yok. Hava durumu sensör menzilini etkilemiyor.
- Yükseklik ve yapay ufuk yalnızca görsel.
- İkinci harita 0.6 hedefinde; keşif ayrı bir görev türü değil.
- Sesler basit sentez; müzik ve ses seviyesi ayarı yok.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.
- Kayıt/kalıcı ilerleme yok (0.3 hedefi).

## 10. 0.3.0 sürüm notu
**Tamamlananlar:** kayıt sistemi (`user://save.json`), üs ekranı ve hangar (3 uçak), görev geçmişi ve en iyi puanlar, hasara bağlı tamir, uçak kaybı ve tedarik. 0.2.1 uçuş davranışı bu sürüme dahildir (pistten kalkış/iniş, açılı dönüş, bekleme dairesi, süzülüş). Hava savunma isabeti %65'e çıkarıldı.

**Otomatik testler (headless):** katalog 65, oynanış 78, hava savunma 43, zaman/hava 57, akış 12, görev 95, ses 51, görevler/sis 36, arayüz 40, kayıt/filo 43 (toplam 520) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Görev sırasında oyun kapatılırsa görev kayda işlenmez (hasar ve kayıp silinir).
- "Yeni oyun" düğmesi yok; sıfırlamak için `save.json` elle silinir.
- Satın alma, kredi ve bakım ücreti yok (0.4 hedefi).
- Ağır mühimmat menzili (320) savunma menzilinden (300) uzun; savunma risksiz vurulabilir.
- Denge yalnızca sınırlı oynanışla ayarlandı.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.

## 11. 0.4.0 sürüm notu
**Tamamlananlar:** kurgusal kredi, başarılı görev ödülü, mühimmat ve tamir gideri, hazırlıkta ve üste ikmalde kredi sınırı, krediyle uçak siparişi (en fazla 6 uçak), tıkanma önlemi (ücretsiz acil uçak). 0.3 kaydı silinmeden kullanılır.

**Otomatik testler (headless):** katalog 68, oynanış 78, hava savunma 43, zaman/hava 57, akış 12, görev 95, ses 51, görevler/sis 36, arayüz 40, kayıt/filo/ekonomi 64 (toplam 544) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Ekonomi dengesi yalnızca sınırlı oynanışla sınandı (ödül, fiyatlar, uçak bedeli).
- Görev sırasında oyun kapatılırsa görev, hasar ve gider kayda işlenmez.
- "Yeni oyun" düğmesi yok; sıfırlamak için `save.json` elle silinir.
- Yeni uçak tipleri ve yükseltmeler yok (yeni tipler 0.6 hedefi). Deneyim puanı yok.
- Ağır mühimmat menzili (320) savunma menzilinden (300) uzun.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.

## 12. 0.5.0 sürüm notu
**Tamamlananlar:** ana menüde onaylı "Yeni Oyun", zorluk seçimi (Kolay/Normal/Zor), savunma kilitlenme süresi ve uyarısı, gizli savunma, devriye gezen savunma.

**Otomatik testler (headless):** katalog 73, oynanış 78, hava savunma 63, zaman/hava 57, akış 12, görev 95, ses 54, görevler/sis 38, arayüz 43, kayıt/filo/ekonomi 75 (toplam 588) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Zorluk ve ekonomi dengesi yalnızca sınırlı oynanışla sınandı.
- Zorluk puanı ve en iyi puan tablosunu ayırmaz.
- Gizli ve devriye savunmaları yalnızca "3. Korunan Komuta" görevindedir.
- Ağır mühimmat menzili (320) savunma menzilinden (300) uzundur.
- Deneyim puanı yok (GDD §9; planlanmadı).
- Görev sırasında oyun kapatılırsa görev kayda işlenmez.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.

## 13. 0.6.0 sürüm notu
**Tamamlananlar:** beş hava aracı (TB2, ANKA, Akıncı, ANKA-3, Kızılelma) ve tipe göre sipariş, beş mühimmat (MAM-C, MAM-L, MAM-T, Teber-82, TOLUN), bilgi kartı, ikinci harita (Takımada-02), "4. Takımada Baskını" ve keşif görev türüyle "5. Takımada Keşfi".

**Otomatik testler (headless):** katalog 77, oynanış 84, hava savunma 63, zaman/hava 57, akış 12, görev 95, ses 54, görevler/sis 68, arayüz 43, kayıt/filo/ekonomi 94 (toplam 647) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Beş araç ve mühimmatın dengesi yalnızca sınırlı oynanışla sınandı.
- Keşif ödülü (450 + enerji) üç hedefli taarruzdan (350 + enerji) yüksektir.
- Bilgi kartındaki teknik bilgiler doğrulanmamıştır.
- Gerçek ürün adlarının kullanım hakkı dağıtımdan önce netleştirilmelidir (1.0 lisans kontrolü).
- Hava-hava füzeleri, SOM/Çakır, Cirit/UMTAS/Bozok, TB3 ve Aksungur kapsam dışı (Aksungur 2.0'da eklendi).
- ANKA-3'ün uçan kanat görünümü yok.
- Deneyim puanı yok (planlanmadı).
- Görev sırasında oyun kapatılırsa görev kayda işlenmez.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.

## 14. 0.7.0 sürüm notu
**Tamamlananlar:** yakınlaştırmadan bağımsız harita yazıları ve büyütülmüş panel yazıları, panelde kilit geri sayımı, kaydedilen ses seviyesi ayarı, pervane ve jet motor sesi, beş uçağa ayrı siluet (ANKA-3 uçan kanat), atış/isabet/ıska/patlama efektleri, seslerin menüde hazırlanması.

**Otomatik testler (headless):** katalog 77, oynanış 84, hava savunma 63, zaman/hava 57, akış 12, görev 95, ses 71, görevler/sis 68, arayüz 44, kayıt/filo/ekonomi 94, görseller 16 (toplam 681) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Erişilebilirlik yalnızca yazı okunurluğu ve ses seviyesiyle sınırlı; yazı boyutu ayarı yok.
- Çok uzak görünümde yakın nesnelerin yazıları üst üste binebilir; siluetler küçülür.
- Motor ve efektler için ayrı seviye yok; müzik yok.
- Mühimmatın hedefe uçuş süresi yok; devre dışı hedeflerde kalıcı duman yok.
- Performans yalnızca geliştirme bilgisayarında ölçüldü.
- Denge ve ekonomi yalnızca sınırlı oynanışla sınandı.
- Bilgi kartındaki teknik bilgiler doğrulanmamıştır; gerçek ürün adlarının kullanım hakkı dağıtımdan önce netleştirilmelidir.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.

## 15. 0.8.0 sürüm notu
**Tamamlananlar:** komuta ekranı arayüz teması; renkli arazi (sıradağ, orman, nehir, kumsal, sığ su ve kıyı köpüğü) ve yumuşak sis; uçak gölgesi ve izi; uçan mühimmat; vurulan nesnelerde, düşen ve ağır hasarlı uçakta duman; isabet ve patlama seslerinin mühimmat varışına bağlanması; fırlatma sesi; inişte sönerek duran motor sesi. Oyun kuralları ve sayıları değişmedi.

**Otomatik testler (headless):** katalog 78, oynanış 84, hava savunma 63, zaman/hava 57, akış 12, görev 95, ses 78, görevler/sis 68, arayüz 44, kayıt/filo/ekonomi 94, görseller 43 (toplam 716) — hepsi geçti.

**Bilinen eksikler / kapsam dışı:**
- Arazi yalnızca görünümdür; uçuşu, tespiti ve atışı etkilemez.
- Görseller kodla çizilen stilize şekillerdir; dış resim yoktur.
- Can çubuğu ve devre dışı görünümü atış anında değişir; mühimmat o sırada havadadır.
- Sisin görünen kenarı gerçek görüş sınırından bir iki kare sapabilir.
- Motor ve efektler için ayrı ses seviyesi yok; müzik yok.
- İlk görev açılışı yaklaşık 0,3–0,5 sn (0.7'de yaklaşık 0,18 sn); sonrakiler yaklaşık 0,03 sn.
- Performans yalnızca geliştirme bilgisayarında ölçüldü.
- Denge ve ekonomi yalnızca sınırlı oynanışla sınandı.
- Bazı teknik bilgiler üretici kaynağından doğrulanamadı (`docs/TEKNIK_BILGILER.md`); gerçek ürün adlarının kullanım hakkı dağıtımdan önce netleştirilmelidir.
- Paket imzasız ve simgesiz; `export_presets.cfg` yerelde.
