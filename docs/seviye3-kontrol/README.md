# Turna Havzası · Uçuş ve kariyer kontrolü

17 Aralık 2026 · Godot 4.7.2 · [Seviye 3 görevleri](../SEVIYE_3_STRATEJIK_DERINLIK.md)

**Sekiz görev iki uçakla da tamamlandı.** Yayla Hattı iki kalkış gerektirdi. Diğer yedi görevde tek kalkış yeterli oldu. İki uçakla da en uzun görev Yayla Hattı, en kısa görev Sırt Kapıları oldu.

## Süreler

[Otomatik uçuş testi](../../tests/test_basin_flights.gd) her adımda listedeki ilk uygun noktayı seçer. Uçak hareketi ve teslimatlar oyun koduyla hesaplanır. Süreler oyun saatinde dakika ve saniyedir. Her satır ve toplam ayrı yuvarlandı. Bu denemede oyuncunun karar verme süresi ve tekrarları yoktur.

| Görev | TB2 | Kızılelma | Uçak başına kalkış |
|---|---:|---:|---:|
| Gölün Kıyısı | 6:40 | 3:32 | 1 |
| İlk Posta | 8:40 | 4:33 | 1 |
| Yel Geçidi | 8:49 | 4:37 | 1 |
| İki Vadi | 10:12 | 5:19 | 1 |
| Yayla Hattı | 16:24 | 8:40 | 2 |
| Yayla Gözetimi | 10:52 | 5:42 | 1 |
| Sırt Kapıları | 6:37 | 3:31 | 1 |
| Dört Ufuk | 11:43 | 6:07 | 1 |
| **Toplam** | 79:55 | 42:00 | 9 |

**Oyuncu testinde öncelik Yayla Hattı.** İkinci uçuşun amacı kalan teslimatları tamamlamak. İlk inişten önce oyuncunun hangi sahaya kaç paket kaldığını anlayıp anlamadığını kontrol edin. Dört Ufuk’ta dört kesimden sonra kapanış kapılarına geçildiğinde oyuncunun yeni sırayı fark edip etmediğini gözlemleyin.

## Rota paneli

Sol üstteki haritada bir işarete veya alttaki numarasına tıklayarak uçuş komutu verilir. Her iki kontrol aynı noktayı seçer. Turkuaz işaretler geçerli durakları gösterir. Seçim sarı, kapalı veya tamamlanmış duraklar gri görünür. Geçiş, noktanın 185 birim çevresine girildiğinde sayılır. Kapının açısı ve uçuş yüksekliği ayrıca kontrol edilmez.

![Dört Ufuk görevinde dört kesimin sayaçları ve sekiz rota düğmesi](basin_final.png)

## 3D yerleşim

İnceleme kamerasında arayüz ve sis gizlendi. Turna Gölü kesimler arasında ortak bir yön işareti. Çanlıtepe’nin saat kulesi son kesimdeki duraklardan birini gösteriyor.

![Turna Gölü ve çevresindeki işaretler](basin_overview.png)

![Çanlıtepe saat kulesi ve D2 durağı](basin_city.png)

## Doğrulanan kapsam

- [Rota ve kariyer testleri](../../tests/test_basin.gd) görev kilitlerini, ziyaret sırasını, aşamaların kayıttan geri gelmesini, teslimatları ve ilk başarı ödüllerini kontrol eder. 50 enerjiyle dönüş varsayımında sekiz görevin toplamı 14.400 kredidir. Tekrarda ödül verilmez ve final Seviye 4 açmaz.
- [3D sahne testi](../../tests/test_basin_scene.gd) Yayla Hattı’nda panelden uçuş başlatır. İki paketten sonra görevi askıya alır, tek paketle devam eder, üsse dönüp yeniden yük alır ve Yayla Gözetimi’nin açıldığını doğrular.
- Seviye 3’e özgü üç grupta 50 rota ve kariyer, 16 otomatik uçuş ve 13 sahne kontrolü geçti. Katalog, görev sırası, kariyer, dil, hazırlık, görev merkezi, sonuçlar, eğitim ve kalıcı dünya testleriyle birlikte 12 grupta 718 kontrol geçti. Bu sayı seçilen test gruplarını kapsar.
- Gerçek oyuncuyla baştan sona oynanış henüz ölçülmedi. Özellikle serbest rota seçimlerinin süreleri nasıl değiştirdiği açık bir soru.

### Tekrar çalıştırma

Proje kökünde Godot konsoluyla üç özel test ayrı ayrı çalıştırılabilir.

~~~sh
godot --headless --path . --script tests/test_basin.gd
godot --headless --path . --script tests/test_basin_flights.gd
godot --headless --path . --script tests/test_basin_scene.gd
~~~
