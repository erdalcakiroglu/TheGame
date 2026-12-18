# Hava üssünde gece aydınlatması

## Kuleler ve devriye

Dört kule görev saatine göre farklı yönleri tarar. Devriye aracı, çekici ve itfaiye araçlarının farları gece açılır. Aşağıdaki karelerde kamera sabit kalır. Son karede patlama ışığı çevredeki zemine ve hangara vurur.

| 2,6 saniye | 8 saniye | Patlamadan 0,15 saniye sonra |
| --- | --- | --- |
| ![Devriye yolu](gece_sweep.jpg) | ![Çit hattı](gece_later.jpg) | ![Patlama ışığı](gece_flash.jpg) |

Üs baskını uyarısı ve görünür tesislerin ilk alarmı gündüz de sireni tetikler. Birden fazla tesis aynı anda alarma geçtiğinde beş saniye boyunca yeni tesis sirenleri bastırılır. Üs baskını uyarısı her zaman önceliklidir.

## Pist ve hangarlar

İki sabit kameradan pist eşiğinin, taksi yolu ayrımlarının ve hangar numaralarının okunabilirliği karşılaştırıldı. Görüntüler 1280×720 çözünürlükte alındı.

| Kamera | Önce | Sonra | Yağmurlu gece |
| --- | --- | --- | --- |
| Yaklaşma | ![Eski pist](once_approach.jpg) | ![Yeni pist](yeni_approach.jpg) | ![Islak pist](yagmur_approach.jpg) |
| Apron | ![Eski hangarlar](once_apron.jpg) | ![Yeni hangarlar](yeni_apron.jpg) | ![Yağmurda hangarlar](yagmur_apron.jpg) |

Pist ve taksi yolu ışıklarının zemindeki izleri tek bir MultiMesh ile çizilir. Yağmurda izlerin ortasındaki parlak şerit güçlenir. Bu etki yüzey yansımasını taklit eder. Gece açık hangarlarda soğuk beyaz tavan ışıkları ve sıcak renkli tabelalar kullanılır. Gündüz tabelalar çevreden ışık alır ve zemindeki ışık izleri kapanır.

## Apron bakım alanı

A ve C taksi yolları arasındaki bakım alanında yüksüz bir TB2, tekerlekli yer güç ünitesi, ikaz konileri ve iki teknisyen bulunur. Üçüncü teknisyen tanker parkında görev alır. Park uçağının parçaları 750 birimden sonra gizlenir.

| Kamera | Gündüz | Gece |
| --- | --- | --- |
| Bakım alanı | ![Gündüz bakım](gunduz_service.jpg) | ![Gece bakım](bakim_service.jpg) |
| Apron | ![Gündüz apron](gunduz_apron.jpg) | ![Gece apron](bakim_apron.jpg) |
| Pist yaklaşması | ![Gündüz yaklaşma](gunduz_approach.jpg) | ![Gece yaklaşma](bakim_approach.jpg) |

## Üs hareketleri

Devriye aracı batıdaki ikmal malzemelerinin çevresinde tur atar. Küçük hangarın önündeki çekici uçak bağlı olmadan ileri geri gider ve her iki uçta üçer saniye bekler. Tanker görevlisi iki nokta arasında yürürken TB2'nin yanındaki teknisyenler eğilip tabletlerini kontrol eder.

Hareketler görev saatiyle birlikte durur ve devam eder. Bu animasyonlar oyuncunun filosunu veya görev durumunu değiştirmez.

| Kamera | 2,6 saniye | 9 saniye |
| --- | --- | --- |
| Devriye | ![Devriye aracının ilk konumu](hareket_patrol.jpg) | ![Devriye aracı kule yakınında](sonra_patrol.jpg) |
| Çekici | ![Çekicinin ilk konumu](hareket_tug.jpg) | ![Çekici yolun diğer ucunda](sonra_tug.jpg) |
| Bakım | ![Bakım ekibinin ilk konumu](hareket_service.jpg) | ![Bakım ekibinin ikinci konumu](sonra_service.jpg) |

## Düşman tesislerinde alarm

Depo, komuta merkezi, radar ve havaalanında yakın bir patlama veya isabet alarmı başlatır. Uyarı lambası yanıp söner. Kamyon ve zırhlı araç farklı yönlere hareket eder. Askerler ulaşabildikleri siperlerde ayrı yerlere koşar. Boş ve erişilebilir bir yer bulamayan askerler tesisten uzaklaşıp yere yatar.

Orta veya daha ağır hasarda su tankeri tesise yaklaşır, su püskürtür ve park yerine döner. Araç ve siper sayısı araziye bağlıdır. Uygun güzergâh bulunamayan araç eklenmez. Bu animasyonlar hedefin canını, puanı veya görev koşullarını değiştirmez.

| Devriye | Alarm |
| --- | --- |
| ![Depo çevresinde devriye](kamp_patrol.jpg) | ![Alarm sonrası dağılma](kamp_alarm.jpg) |
| **Siper** | **Yangına müdahale** |
| ![Toprak siperdeki askerler](kamp_cover.jpg) | ![Askerî su tankeri yangına müdahale ediyor](kamp_water.jpg) |

## Yapı yangını ve soğuma

Orta hasarda alevler yaklaşık 6 saniye, ağır hasarda 12 saniye, yıkımda 18 saniye sürer. Alevler küçülürken turuncu ışık zayıflar ve közler söner. Sonraki 24 saniye boyunca yeni duman giderek seyrelir. Son bulutlar rüzgârla uzaklaşır. Oyun durakladığında efekt de durur.

| Kışlada yangın | Alevler söndükten sonra | Seyrelen duman |
| --- | --- | --- |
| ![2,5 saniye](yangin_flames.jpg) | ![14,5 saniye](yangin_smoke.jpg) | ![29 saniye](yangin_cooling.jpg) |

![Gece askerî depoda yangın](yangin_depot.jpg)

Yangın görsel bir etkidir ve ek hasar vermez. Aynı yapının hasar seviyesi yükselirse yangın yeniden başlar. Godot'un kendi shader ve ışık sistemi kullanılır. Harici eklenti gerekmez.

## Hasar, itfaiye ve onarım

Üs isabet aldığında yapının vurulan bölümünde kurum, çökme, kırık cam ve enkaz oluşur. Yangın söndükten sonra bu izler onarım tamamlanana kadar kalır. Yakıt tesisine isabetten 1,4 saniye sonra bir alev topu yükselir. Düşman mühimmat deposu veya dağ deposu imha edildiğinde üç küçük patlama ana patlamayı izler. İkincil patlamalar ek hasar veya puan üretmez.

| Yakıt tesisi | Hangar 2 |
| --- | --- |
| ![Batı servis yolundan su püskürten itfaiye aracı](mudahale_extinguish.jpg) | ![Doğu servis yolundan hangar çatısına müdahale](mudahale_hangar.jpg) |

İtfaiye araçları iki ayrı servis yolunu kullanır. Müdahale ve onarım süreleri her yapı için isabet anından itibaren görev saatiyle hesaplanır.

| Geçen süre | Olay |
| --- | --- |
| 0–6 sn | Yakıt tesisi veya hangar vurulduğunda ilgili araç çakarlarını açıp yola çıkar. |
| 6–14 sn | Araç su püskürtür. Alevler 10. saniyede söner, duman giderek seyrelir. |
| 14–20 sn | İtfaiye aracı park yerine döner. |
| 21–65 sn | Teknisyen hasarlı bölüme yürür, kontrol yapar ve ayrılır. |
| 65 sn | Onarım tamamlanır ve yapının hasar izleri temizlenir. |

| Onarım sırasında | Onarım tamamlandığında |
| --- | --- |
| ![Kararmış yakıt tankı ve teknisyen](mudahale_repair.jpg) | ![Onarılmış yakıt tesisi](mudahale_restored.jpg) |

Hasarlı hangarda başlayan ikmal ve uçak değişimi %50 daha uzun sürer. Örneğin 10 saniyelik işlem 15 saniye sürer. Onarım sırasında devam eden işlemin süresi sabit kalır. Onarımdan sonra başlayan işlemler normal süreye döner.

Onarım yapı işlevlerini geri getirir. Üs dayanıklılığı ve görev puanındaki kayıp korunur. Müdahale ve hasar durumu aynı görev kaydından devam eder. Yeni göreve aktarılmaz.

## Güneybatı savunma mevzisi

Üssün güneybatısında dört hava savunma füzesi taşıyan bir batarya ve dönen radar bulunur. Radar görev saatine göre sekiz saniyede bir tur atar. Batarya üç bölge finalinde otomatik olarak ateş açar.

| Görev | Dalga başına İHA | İlk dalga sonrası füze | İkmal yapılmazsa iki dalga sonunda |
| --- | ---: | ---: | --- |
| `border_final` | 2 | 2 | Üs sağlam kalır. |
| `harbor_final` | 3 | 1 | Üs dayanıklılığı 50/100 olur. Başarı puanı %10 düşer. |
| `basin_final` | 4 | 0 | Üs imha edilir ve görev başarısız olur. |

İlk alarm 8. saniyede, ikinci alarm 98. saniyede verilir. Batarya her alarmdan altı saniye sonra ateşe başlar. Sonraki füzeler dört saniye arayla rampadan ayrılır. Her önleme ve isabet görev günlüğüne kaydedilir.

İlk dalga bittiğinde ekipman panelindeki **Doldur** düğmesiyle bataryayı bir kez ücretsiz olarak dört füzeye tamamlayabilirsin. Geri sayım ikinci alarma kadar kalan görev süresini gösterir. İkmal uçağın mühimmatını tüketmez. Dört füze ikinci dalganın tamamını önlemeye yeter.

Bataryada füze kalmazsa her isabet üssün 100 puanlık dayanıklılığından 25 puan götürür ve başarı puanını %5 azaltır. Sonuç ekranında kalan dayanıklılık ve mühimmat görünür. Kayıttan devam edildiğinde görev saati ve ikmal kararı kullanılarak saldırının durumu geri yüklenir.

| İkmal penceresi | İkmalsiz ikinci dalga |
| --- | --- |
| ![Ekipman panelinde kalan süre ve ikmal düğmesi](ikmal_reload.jpg) | ![Üs isabet aldığında patlama ve duman](ikmal_damage.jpg) |

| Fırlatma | Havada önleme |
| --- | --- |
| ![Füze rampadan ayrılırken](baskin_launch.jpg) | ![İlk İHA'nın önlenmesi](baskin_burst.jpg) |

Güney çitindeki bariyerli kontrol noktasının yanında kamuflaj ağıyla örtülü beton korugan ve kum torbalı mevziler yer alır.

| Hava savunma bataryası | Güney kontrol noktası |
| --- | --- |
| ![Dört füze ve radar](savunma_battery.jpg) | ![Kamuflaj ağı, korugan ve bariyer](savunma_gate.jpg) |

## Hangar içi bakım alanları

2 ve 3 numaralı hangarların yan duvarlarında korkuluklu bakım platformu, aydınlatılmış takım tezgâhı ve yedek tekerlek rafı bulunur. Giriş hangarındaki dolaplar kırmızı, çıkış hangarındakiler askerî yeşildir. Her tezgâhta bir teknisyen tabletini kontrol eder. Bu sahneler onarım süresini ve yedek parça stoklarını etkilemez.

| Hangar 2 | Hangar 3 |
| --- | --- |
| ![Merdivenli platform ve takım tezgâhı](atolye_entry.jpg) | ![Yedek tekerlekler ve bakım teknisyeni](atolye_exit.jpg) |

## Hangar kapıları ve çalışma ışıkları

Uçak değişimi başladığında önce 2 numaralı hangarın kapısı açılır. Çekici C yolundan yaklaşırken 3 numaralı hangarın kapısı da yukarı toplanır. Eski uçak içeri girdikten sonra giriş kapısı, yeni uçak eşiği geçtikten sonra çıkış kapısı kapanır. Küçük hangarın kapısı sabit kalır.

Her hangarın tavan ışıkları kendi kapısı açıldıkça güçlenir. Kapı tamamen açıkken ışık enerjisi gündüz veya gece için ayarlanan değerin %65 üzerine çıkar. Kapı kapanınca ışıklar başlangıç düzeyine döner.

| Kapalı | Yarı açık | Tam açık |
| --- | --- | --- |
| ![Gece iki kapı kapalı](kapi_closed.jpg) | ![3 numaralı hangarın kapısı açılırken](kapi_opening.jpg) | ![Gece iki kapı açık](kapi_open.jpg) |

## Kalkış hazırlığı

Uçak değişiminde eski uçak A yoluna girerken ikinci çekici C yolundan 3 numaralı hangara gider. Çubuk yeni uçağın ön aksına bağlanır. Çekici düz bölümde uçağı hangardan çıkarır, pist dönüşünden önce çubuğu toplar ve batıdaki cebe geçer. Rampalı uçaklar kendi römorklarıyla çıkar. Aynı uçağa mühimmat yüklenirken çekici parkta kalır.

| Hangar çıkışı | Ayrılma |
| --- | --- |
| ![TB2 ön aksına bağlı çekici](cekici_coupled.jpg) | ![Çubuk toplandıktan sonra çekici](cekici_released.jpg) |

Pistin batısındaki yer görevlisi, uçak 3 numaralı hangardan çıkarken ışıklı çubuklarını hareket ettirir. Uçak pistte hazır olduğunda iki kolunu yukarıda tutar. Kalkış komutuyla birlikte kollarını indirir. Bu işaretler kalkış süresini değiştirmez.

![Pist kenarında kalkışa hazır uçağa işaret veren görevli](hazir_signal.jpg)

## Önizleme

~~~sh
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/kamp_ camp
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/mudahale_ response
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/yangin_ fire
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/yangin_ depot_fire night
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/ikmal_ resupply
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/baskin_ raid
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/savunma_ defense_post
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/atolye_ workshop
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/kapi_ doors night
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/cekici_ tow
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/hazir_ signal
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/gece_ night lights
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/hareket_ activity
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/sonra_ activity later
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/gunduz_ base
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/bakim_ night base
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/us-gece/yagmur_ night base rain
~~~
