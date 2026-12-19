# Girit arazi verileri

## Görev Merkezi’nden serbest uçuş

Altı eğitimi tamamlayınca **Komuta Merkezi → Görev Merkezi → Girit · Serbest uçuş → Göreve Hazırla** yolunu izleyin. Hangardan uçağınızı seçip hava koşullarını ayarlayın. Samarya kıyısında havada başlarsınız. Zorunlu rota, keşif noktası ve puan yoktur. Sınır Gözetleme eğitimden sonra doğrudan açılır.

**Esc** menüsünden kaydedip daha sonra devam edebilir veya **Uçuşu bitir** ile Görev Merkezi’ne dönebilirsiniz. Uçuş kariyerin gününü, puanını veya kredisini değiştirmez.

![Girit uçuş ekranı](mission.jpg)

## Ana menüden serbest uçuş

Ana menüdeki **Girit · Serbest Uçuş** eğitim gerektirmez. Bayraktar TB2 ile yapılan bu uçuş kariyeri etkilemez. Aşağıdaki kontroller serbest uçuşa aittir.

![Girit üzerinde Bayraktar TB2 ile keşif](flight.jpg)

| Tuş | Uçuşta işlevi |
| --- | --- |
| A / D | Sola veya sağa dön |
| W / S | Tırman veya alçal |
| Shift | Hızlan |
| Boşluk | Duraklat veya devam et |
| V | Haritayı aç veya aynı konumdan uçuşa dön |
| 2–7 | Seçilen bölgeye geç |
| Esc | Keşiften çık |

## Harita görünümü

Godot editöründe [Girit sahnesini](../../scenes/mission/map_explorer.tscn) **F6** ile çalıştırınca harita açılır. Uçuşa geçmek için **V** tuşuna basın. Bu kullanımda kariyer bağlantısı kapalıdır.

![Girit genel görünüm](terrain-0.jpg)

| Lefka Ori | İda Dağı |
| --- | --- |
| ![Lefka Ori](terrain-1.jpg) | ![İda](terrain-2.jpg) |
| Dikti | Samarya çevresi |
| ![Dikti](terrain-3.jpg) | ![Samarya](terrain-4.jpg) |

| Zeytinlik | Kıyı kayalıkları | Dağ sisi |
| --- | --- | --- |
| ![Zeytinlik](terrain-5.jpg) | ![Sahil](terrain-6.jpg) | ![Sis](terrain-7.jpg) |

**1–7** hazır bakışları seçer. **WASD** odak noktasını taşır. Sol fare tuşuyla sürükleyerek yönü ve eğimi değiştirin. Tekerlek yakınlaştırır ve uzaklaştırır. **C** parçalı bulutlu, sisli ve açık hava arasında geçiş yapar. **H** arayüzü gizler veya gösterir. Rakım, ekranın merkezindeki arazinin deniz seviyesine göre yüksekliğidir.

![Girit yamaçlarında bitki örtüsü](grove.jpg)

Zeytinlikler, frigana, maki, funda, dikenli yastık çalı, servi, çam, meşe, keçiboynuzu, Girit akçaağacı, kum zambağı, Vai ve Preveli hurmalıkları, kireçtaşı çıkıntıları ve kıyı kayalıkları yükseklik kuşağına, eğime ve neme göre aynı başlangıç değerleriyle üretilir: alçakta zeytin ve çam, 300–800 m'de meşe, 800–1.800 m'de selvi; 1.800 m üstünde ağaç yoktur, batı doğudan nemlidir ([KURALLAR §106](../KURALLAR.md)). Zemin yaz görünümündedir: kurumuş saman rengi çayır ve açık gri kireçtaşı ([KURALLAR §107](../KURALLAR.md)). Gerçek bitki ve parsel konumları ölçülmemiştir.

Her eksende bir oyun birimi 10 metredir. 512 × 512 örnekli kara içeren 76 bölge yüklenir. Sadece deniz olan bölgeler atlanır. Doku dağılımı eğim ve yükseltiye göre hesaplanır. Kıyı rengi karaya yaklaşık uzaklıktan türetilir. Su altı yüzeyi görsel amaçlıdır. Arazi çarpışmaları bu inceleme sahnesinde kapalıdır.

### Yeniden üretim

Depo kökünde aşağıdaki komutları kullanın. İlk satır mevcut 16 bit PNG'den `content/girit_v2/terrain.bin` dosyasını üretir ve NumPy ile Rasterio gerektirir. Üretici, `content/girit_v2/map.json › base` tanımındaki kurgusal İHA üssü adasını (KURALLAR §109) denize ekler; ölçülmüş karaya dokunmaz. Arazi değişince görev paketi de yeniden mühürlenir (`seal content/girit_recon_v2`). Hazır dosyayla sahneyi açmak için Python gerekmez.

~~~sh
python tools/map/terrain.py tools/maps/girit.json
python tools/content_pack.py seal content/girit_v2
python tools/content_pack.py seal content/girit_recon_v2
godot --path . res://scenes/mission/map_explorer.tscn
godot --headless --path . --script tests/test_girit.gd
godot --path . --windowed --resolution 1440x810 --script tests/test_girit.gd -- preview
~~~

Son komut belge görüntülerini (`docs/girit/terrain-*.jpg`) ve paketin önizleme resmini (`content/girit_v2/preview.png`) yeniden üretir; ardından iki paket yeniden mühürlenir.

~~~sh
python tools/content_pack.py seal content/girit_v2
python tools/content_pack.py seal content/girit_recon_v2
~~~

Paket sürümleme ve dağıtım işlemleri için [içerik paketi rehberine](../icerik-paketleri.md) bakın.

## Kaynak haritalar

[İlk etkileşimli atlas](girit.html) Türkçe SVG'den üretildi. [Yeni rölyef](girit-relief.png) ve [16 bit yükseklik alanı](girit-height.png) ise Copernicus GLO-30 yüzey ölçümlerinden hesaplandı.

![Girit rölyefi](girit-relief.png)

## Ölçek ve yükseklik

- Kuzey yukarıda. Merkez 35,26° K ve 24,90° D. Yerel Transvers Merkator izdüşümü, WGS84. Alan 307,2 × 122,88 km.
- Yükseklik alanı 10.240 × 4.096 piksel. Her piksel 30 × 30 metre. Ham 16 bit değeri 20'ye bölerek metreye çevirin. Normalleştirilmiş doku değerini 3.276,75 ile çarpın. Renk düzeltmesi uygulamayın.
- PNG'de sıfır altındaki değerler sıfıra çekildi. Deniz tabanı derinliği bulunmuyor. Model yüzey yüksekliğini gösterdiğinden bitki ve yapı etkileri görülebilir. Rölyef renkleri arazi örtüsü ölçümü değildir.
- Kaynak karolarda Lefka Ori bölgesi 2.449,55 m, İda 2.452,65 m, Dikti 2.143,22 m. Bunlar üç bölgedeki örnek maksimumlarıdır. Bilineer yeniden örnekleme sonrası ızgaranın en yüksek noktası 2.449,70 m.
- Kaynak karolar ve coğrafi referanslı birleşik `build/girit-dem/girit-30m.tif` yerel üretim çıktılarıdır. Git'e dahil edilmez. Python 3, NumPy ve Rasterio kurulu ortamda `python tools/map/dem.py tools/maps/girit.json` ile yeniden oluşturulabilir. Eksik karolar otomatik indirilir.

## Kaynak ve lisans

[Copernicus DEM GLO-30, AWS 2021 sürümü](https://registry.opendata.aws/copernicus-dem/) · [Copernicus kullanım ve atıf koşulları](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM)

produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved

İlk atlas ve girit.png için Eric Gaba (Sting) / Wikipedia, Girit_Türkçe_haritası.svg, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Renkler ve açıklamalar uyarlandı, etkileşim eklendi.
