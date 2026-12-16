# Vadi ve kıyı görünümü

Godot 4.7.2 ile aynı görevde, açık havada ve öğle ışığında alınan görüntüler.

| Bölge | Önce | Sonra |
| --- | --- | --- |
| Nehir vadisi | ![Eski vadi](valley_before_river.png) | ![Yeni vadi](valley_after_river.png) |
| Nehir ağzı | ![Eski kıyı](valley_before_coast.png) | ![Yeni kıyı](valley_after_coast.png) |

Nehir genişliği ve eğim, kıyıda kum ile kayanın nasıl karışacağını belirler. Düz vadi tabanında bitki örtüsü daha yeşildir. Deniz çizgisine doğru kum koyulaşır. Alçak ormanlarda geniş yapraklı ağaçlar, yüksek kesimlerde çamlar ağırlıktadır.

## Dağ sırtları ve geçitler

| Kamera | Önceki geometri | Yeni geometri |
| --- | --- | --- |
| Vadi | ![Eski sırtlar](valley_after_river.png) | ![Yeni sırtlar](ridge_river.png) |
| Denizden bakış | ![Eski kıyı dağları](valley_after_coast.png) | ![Yeni kıyı dağları](ridge_coast.png) |

Doğal sırtların genişliği komşu kesitlerle birlikte hesaplanır. Etekler %18 genişler. Aşınma etkisi yamaç ortasında belirgindir, zirveye yaklaştıkça azalır. Uçları arasında 480 metreden fazla mesafe olan sırtlarda bir geçit oluşur. Geçit merkezinde sırtın yüksekliğe katkısı %38 azalır.

Elle tanımlanan kaya duvarlarının taban sınırı ve merkezdeki yükseklik katsayısı korunur. Omuzlar daha yuvarlaktır. Bu değişiklikler uçuşta kullanılan gerçek arazi yüksekliğini de etkiler.

Güncel görüntüleri yeniden üretmek ve araziyi sınamak için proje kökünde aşağıdaki komutları çalıştırın.

~~~sh
godot --headless --path . --script tests/test_valley.gd
godot --headless --path . --script tests/test_ridges.gd
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/arazi/ridge_
~~~
