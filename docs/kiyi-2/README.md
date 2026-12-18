# KIYI-2 — Dış Adalar kontrol raporu

## Silahlı devriye

| Ada çevresinde seyir | İç Liman’a dönüş | Güverteden füze çıkışı |
| --- | --- | --- |
| ![Fırkateyn](deniz_island.jpg) | ![Rıhtım](deniz_pier.jpg) | ![Füze](deniz_missile.jpg) |

Görüntüleri yeniden almak için aşağıdaki komutu çalıştırın. Füze karesi güverte çıkışını göstermek için önizlemede tetiklenir. Gerçek radar kilidi ve ateş kararı ayrı bir görev testinde sınanır.

~~~sh
godot --path . --windowed --resolution 1280x720 --script tests/preview_valley.gd -- res://docs/kiyi-2/deniz_ navy
godot --headless --path . --script tests/test_world.gd -- navy-only
~~~

## İlk model kontrolleri

![Dış Adalar'da fırkateyn](kiyi2_frigate.png)

![Dış Adalar’da korvet](kiyi2_corvette.png)

Godot 4.7.2 üzerinde ayrı bir test profiliyle sekiz grupta 441 kontrol geçti. Testler yerel çalışma kopyasında çalıştırıldı.

| Grup | Geçen kontrol |
|---|---:|
| Katalog | 95 |
| Görev sırası | 75 |
| Kalıcı dünya ve 3D sahne | 60 |
| Görev Merkezi | 55 |
| Hazırlık | 52 |
| Dil | 40 |
| Kariyer | 34 |
| Eğitim | 30 |

Üç Ada başlarken keşif sayacı 0/5 gösterdi. Test beş noktayı keşfedilmiş olarak işaretleyip inişi simüle etti. 50 enerjiyle ilk başarı 900 kredi kazandırdı. Açık Deniz bu keşfi devraldı. 600 puanlık örnek sonuç 1.200 kredi getirdi ve Seviye 3 kilitli kaldı.

Bir tur boyunca 360 örnekte her iki geminin merkezi, başı, kıçı ve iki yanı deniz üzerinde kaldı. Aynı oyun zamanı tekrar uygulandığında konum ve yön değişmedi. Bu kontrol gerçek bir askı kaydını yüklemeyi kapsamıyor.

[Üç adanın genel görünümü](kiyi2_islands.png) · [Türkçe görev kartları](kiyi2_tr.png) · [İngilizce görev kartları](kiyi2_en.png)

Görseller 1280 × 720 çözünürlükte alındı. Deniz ve ada görüntülerinde sahne kontrol kamerası kullanıldı. İki harekât baştan sona elle oynanmadı.
