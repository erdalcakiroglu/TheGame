# Air Force Commander — Oyun değerlendirmesi ve kariyer tasarımı

14 Aralık 2026 · İncelenen sürüm: 2.0 çalışması (`3d-deneme` dalı; `project.godot` içindeki sürüm etiketi hâlâ 0.8.0) · Tasarım önerisi

## Tasarım yönü

Yeni oyuncu önce kısa bir eğitimden geçer. Uçağı, hedefleri, ekipman simgelerini ve görev akışını oyun içinde tanır. Eğitimi tamamladığında kalıcı filosuyla ana kariyere başlar. İlk aşamada küçük ve kolay okunan bir haritada oynar. İlerledikçe haritalar büyür, görevler çeşitlenir ve oyundaki savunma düzenleri karmaşıklaşır.

Bu belge eğitim için altı alan, ana kariyer için beş aşama öneriyor. Aşağıdaki sıralama, geçiş koşulları ve eğitim ekonomisi henüz uygulanmış özellikler değildir.

## Mevcut durum değerlendirmesi (2.0 çalışması)

Oyunun en güçlü yanı, komutanın görev sırasında verdiği kararların hangara döndüğünde de sonuç doğurması. Hazırlık, görev, üsse dönüş, sonuç ve lojistik birbirini tamamlıyor. Oyuncu filosunu tanıdıkça bakım giderleri ve araç kayıpları anlam kazanıyor. İlk oturumda ise bütün bu sistemleri aynı anda göstermek öğrenmeyi zorlaştırabilir.

[Görev kataloğunda](../data/missions.json) dört harita ve 14 görev var. Bunların 11'i taarruz, üçü keşif. Üç görev kolay, beş görev orta, altı görev zor olarak sınıflandırılmış. Görev süreleri 15 veya 20 oyun dakikası. Mevcut içerik bir kariyer oluşturmak için yeterli bir başlangıç sunuyor. Özellikle son bölümde art arda benzer görevler gelmesi tekrar riski yaratıyor.

## Eğitim — Altı alan

**Kararlar (kullanıcı, 14 Aralık 2026):** oyunu ilk kez açan oyuncu eğitim adımlarını açık bir liste olarak görür. Eğitim geldiğinde mevcut 14 görev kapatılır; görevlerin eğitimden sonra nasıl verileceği eğitim aşaması bitince ele alınır. Altı alan 2.0 EĞİTİM-1 ile görev olarak eklendi ve mevcut 14 görev kapatıldı (KURALLAR §78). Görev içi adım listesi 2.0 EĞİTİM-2 ile eklendi (KURALLAR §79). Ödünç filo ve mezuniyet ekranı henüz yok.

Her alan bir beceri grubunu öğretir. Oyuncu önce kısa bir yönlendirme görür, işlemi kendisi yapar ve sonucunu ekranda görür. Önceki alanda öğrendiği işlemler için yardım isteğe bağlı hale gelir. Alanların hepsi küçük ve kolay okunan ilk haritada (`island_01`) geçer.

| Alan | Oyuncunun öğreneceği konu | Tamamlama ölçütü |
|---|---|---|
| 1. İlk uçuş | Kamera, kalkış, hareket komutu, yükseklik kademeleri, enerji, üsse dönüş ve iniş | Uçağı işaretli iki noktaya gönderir, bir kez yükseklik değiştirir ve üsse iner. |
| 2. Keşif | Sis, sensör halkası ve kamera konisi, arazi gölgesi, hedef bilgisi, radar görünümü | Savunmasız bölgede iki hedefi bulur, bilgi panellerini açar ve üsse döner. |
| 3. İlk atış | Mühimmat seçimi, menzil halkası, asgari menzil, atak dairesi; lazer güdümün kamera menzili ve görüş hattı istemesi (KURALLAR §76) | Lazer güdümlü mühimmatla bir hedefi devre dışı bırakır ve üsse döner. |
| 4. Uzaktan atış | Keşif uçağıyla haritalama, üste Hangar'dan uçak değiştirme, GPS güdümlü mühimmatla keşfedilmiş hedefe uzaktan atış; hareketli hedef kuralı | Bir uçakla hedefi haritalar, ikinci uçakla kamera menzilinin dışından vurur. |
| 5. Hava savunması | Savunma menzili ve tavanı, kilit uyarısı, yükseklikle ve arazi arkasından yaklaşma, radar izi | Tek bir savunmanın koruduğu hedefi uçak kaybetmeden devre dışı bırakır. |
| 6. Hazırlık, lojistik ve mezuniyet | Hangar, yükleme ve kapasite, depo ve sipariş, onarım, sonuç raporu | Yüklemeyi kendisi seçer, kısa bir görevi zorunlu ipucu olmadan tamamlar ve raporda puan ile giderleri inceler. |

**Kritik öğrenme anı** üçüncü alanda yaşanır. Hedef devre dışı kaldığında görev listesinde “Üsse dön” adımı görünür. Oyuncu böylece hedef sayacının dolmasıyla görevin başarıyla bitmesi arasındaki farkı öğrenir. Bu ayrım mevcut [görev başarı koşuluyla](../scripts/systems/mission_controller.gd) uyumludur.

### Eğitimden kariyere geçiş

- Eğitimde ödünç filo ve ayrı envanter kullanılır. Başarısızlık kariyer bakiyesini etkilemez. Tekrar oynanan eğitim görevleri kredi kazandırmaz.
- Tamamlanan her ders kaydedilir. Oyuncu geri geldiğinde sıradaki dersten devam eder. Başarısız olursa yalnızca o dersi tekrarlar.
- Mezuniyet ekranında **Kariyere başla** düğmesi ilk aşamayı açar. Komuta merkezinde ilk görev, başlangıç filosu ve mevcut kredi gösterilir.
- Eğitim daha sonra menüden tekrar açılabilir. Mevcut kayıt sahiplerinin açık görevleri ve filoları korunur.

## Ana kariyer — Aşama aşama ilerleme

Aşağıdaki taslak mevcut 14 görevi birer kez kullanır. Eğitim görevleri ayrı tutulur. Sıralama katalogdaki zorluk etiketlerine dayanır. Haritaların algılanan zorluğu ve savunma düzenlerinin sırası oyuncu testleriyle doğrulanmalıdır.

| Aşama | Görev sırası | Tasarım amacı |
|---|---|---|
| 1. İlk komuta | `first_sortie` | Tek bir kolay görevle kalıcı filoyu ve ilk görev raporunu tanıtmak. |
| 2. Yeni bölgeler | `crete_recon` → `coast_recon` | Kolay keşif görevleriyle iki yeni haritayı tanıtmak. |
| 3. Artan sorumluluk | `three_targets` → `guarded_command` → `crete_port` → `coast_port` | Tanıdık haritalarda orta zorluğa geçmek ve basit savunma düzenlerini tanıtmak. |
| 4. İlk zor görevler | `crete_west` → `archipelago_recon` → `archipelago_strike` | Orta zorluktan zor görevlere geçmek. Yeni ada grubunu önce keşif göreviyle tanıtmak. |
| 5. İleri komuta | `crete_plain` → `coast_valley` → `crete_shield` → `coast_front` | Daha karmaşık görevlerde filo ve kaynak kararlarının sonuçlarını bir araya getirmek. |

**Geçiş kuralı.** İlk sürümde her başarı sıradaki görevi açar. Aşamanın son görevi tamamlandığında sonraki aşama açılır. Ek puan veya kredi eşiği aranmaz. Başarısızlıkta açık görevler korunur. Oyuncu önceki görevleri tekrar oynayabilir.

**Zorluk eğrisi.** Yeni harita, daha karmaşık savunma düzeni ve daha sıkı süre sınırı mümkün olduğunca farklı görevlerde tanıtılmalı. Dördüncü aşama özellikle izlenmeli. Burada yeni harita ve zor görev etiketi aynı anda geliyor. Başarısızlık belirgin biçimde artarsa ada grubuna kısa bir orta seviye keşif görevi eklenebilir.

**Görev çeşitliliği.** Beşinci aşamadaki dört görevin tamamı taarruz. İlk yeni içerik için bu dizinin ortasına bir arama kurtarma veya tahliye görevi eklenmesi önerilir. Böylece oyuncu aynı haritada farklı bir başarı koşuluyla karşılaşır.

## Ekonomi ve oyuncu deneyimi

[Oyun ayarlarında](../data/game_settings.json) başlangıç bakiyesi 10.000 kredi, günlük gelir 100 kredi. Yeni oyun her uçak tipinden bir adetle (on uçak) ve dolu mühimmat deposuyla başlar (KURALLAR §77, kullanıcı kararı, 14 Aralık 2026). Bu başlangıçta oyuncu uçak ya da mühimmat almak zorunda kalmaz; ekonomi baskısı kayıp uçakları yerine koyarken ve depoyu yenilerken başlar. Başarılı görevde hedef başına 100 puan, başarı için 50 puan ve kalan enerji başına bir puan veriliyor. Keşif ve taarruz aynı temel formülü kullanıyor.

Örneğin enerji ve çarpanlar hesaba katılmadan dört hedefli kolay keşif 450, iki hedefli orta görev 250 puan getiriyor. Oyuncunun ilerlemek yerine kolay görevi tekrarlamayı tercih edip etmeyeceğini anlamak için görev süresi, giderler ve başarısız denemeler birlikte ölçülmeli.

| Oyuncu testinde sorulacak soru | İzlenecek veri |
|---|---|
| Oyuncu hangi derste takılıyor? | Ders başına süre, yeniden deneme ve çıkış sayısı |
| Üsse dönüş koşulu anlaşılıyor mu? | Son hedef tamamlandıktan sonra süresi dolan görevlerin oranı |
| Mezun olan oyuncu kariyere devam ediyor mu? | İlk kariyer görevini başlatma ve tamamlama oranları |
| Hangi geçişte zorluk aniden artıyor? | Ardışık görevlerin ilk denemede başarı oranları |
| Ekonomi ilerlemeyi destekliyor mu? | Dakika başına net kredi ve kaynak yetersizliğinden başlatılamayan görevler |

## Teknik değerlendirme ve uygulama sırası

Görev verilerinin JSON dosyalarında, oyun kurallarının ayrı sistemlerde tutulması bu tasarımı destekliyor. Önerilen ilk uygulama sırası aşağıdaki gibi.

1. Eğitim ve kariyer görevlerini ayır. Görev sırasını ve ön koşulları veride tanımla. Mevcut kayıtları koruyan geçiş testleri ekle.
2. İlk iki eğitim görevini ve mezuniyetten ilk kariyer görevine geçişi prototiple. Yeni oyuncuyla yönlendirmelerin yeterliliğini kontrol et.
3. Altı alanı tamamla. Eğitim tekrarlarının kariyer envanterini, kredileri ve açık görevleri değiştirmediğini doğrula.
4. Kariyer aşamalarını bağla. Özellikle dördüncü aşamaya geçişi ve son bölümdeki tekrar hissini ölç.
5. Ekonomi değerlerini oyuncu testi sonuçlarına göre ayarla. Farklı donanımlarda performansı ve sahne değişimlerinde kaynak kullanımını kontrol et.

### İncelemenin sınırları

Godot 4.7.2 üzerinde görev kuralları, görev kataloğu, lojistik, toparlanma ve 3D görev testlerinde toplam 633 kontrol geçti. Lojistik ve 3D testleri kayıt izni sağlandıktan sonra yeniden çalıştırıldı. Bazı testlerin kapanışında kaynak temizleme uyarıları görüldü. Tüm test paketi çalıştırılmadı. Görsel kalite, arayüz kullanılabilirliği ve gerçek oynanış temposu doğrudan oyuncu testiyle değerlendirilmedi.
