# Deniz ve kıyı

Godot 4.7.2 ile 1280×720 çözünürlükte iki sabit kamera kullanıldı. Dalga hareketi motor saatini izlediği için kareler aynı dalga evresini göstermeyebilir.

| Kamera | Önce | Sonra | Yağmurlu hava |
| --- | --- | --- | --- |
| Nehir ağzı | ![Önce](once_shore.png) | ![Yeni kıyı köpüğü](sonra_shore.png) | ![Yağmurda kıyı](yagmur_shore.png) |
| Açık deniz | ![Önce](once_sea.png) | ![Yeni yansımalar](sonra_sea.png) | ![Yağmurda dalga tepeleri](yagmur_sea.png) |

Köpük sıraları kıyıya olan uzaklığa göre ilerler. Yakında rüzgâr yönündeki küçük dalgalar gökyüzü yansımasını parçalar. Uzakta bu ayrıntılar azalır. Yakın planda bazı kumluklarda arazi ağının köşeleri hâlâ görülebilir. Arazi geometrisi ve su fiziği bu çalışmada değişmedi.

~~~sh
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/deniz/agiz_ sea
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/deniz/bulut_ sea rain
~~~

## Kıyı geometrisi ve gökyüzü

İkinci aşamada kum ile deniz tabanını aynı eğimle birleştirdik. Nehir yatağı ve su yüzeyi son 32 metrede kıyıya olan uzaklığa göre alçalır. Su şeridinin kenarları ortasından önce denize dalar.

| Kamera | Önce | Güncel |
| --- | --- | --- |
| Nehir ağzı | ![Eski sahil](sonra_shore.png) | ![Yeni sahil](agiz_shore.png) |
| Yağmurlu kıyı | ![Eski kıyı](yagmur_shore.png) | ![Yeni kıyı](bulut_shore.png) |
| Yağmurlu gökyüzü | ![Eski gökyüzü](yagmur_sea.png) | ![Yeni gökyüzü](bulut_sea.png) |

Bulutlar için üst örtü, ince kenarlar ve güneş yönüne göre değişen gölgeleme eklendi. Güncel önizleme hava katmanının ışık ve renk ayarlarını almasını bekliyor. Bu yüzden önceki karelerle aydınlatma farkı da olabilir.

[Açık deniz, gündüz](agiz_sea.png) · Nehir bağlantısı testi için `godot --headless --path . --script tests/test_valley.gd` komutunu çalıştırın.
