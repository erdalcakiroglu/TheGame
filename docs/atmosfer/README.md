# Sabah, akşam ve gece

Görüntüler aynı adada, açık havada ve 1280×720 çözünürlükte alındı. Kamera her saat için ışık kaynağına doğru döner. Her satırda önceki ve yeni görüntünün kamera konumu ile açısı aynıdır.

| Saat | Önce | Sonra |
| --- | --- | --- |
| Sabah | ![Eski sabah](once_morning.jpg) | ![Sabah ufku](yeni_morning.jpg) |
| Akşam | ![Eski akşam](once_evening.jpg) | ![Gün batımı](yeni_evening.jpg) |
| Gece | ![Eski gece](once_night.jpg) | ![Ay ve yıldızlar](yeni_night.jpg) |

Sabah ve akşam renk geçişleri güneşin yönünü izler. Bulut örtüsü arttıkça sıcak tonlar azalır. Alçak güneşin parlak yansımaları sınırlandı. Nehir yüzeyindeki pürüzlülük ayarı günün tüm saatlerinde geçerlidir. Gece yıldızların rengi ve parlaklığı değişir, ayın yakınında yıldızlar soluklaşır.

## Yeniden üretim

~~~sh
godot --headless --path . --script tests/test_atmosphere.gd
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/atmosfer/yeni_ morning
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/atmosfer/yeni_ evening
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/atmosfer/yeni_ night
~~~
