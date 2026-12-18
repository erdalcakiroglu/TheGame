# Eğitimden Dört Ufuk’a kariyer kontrolü

17 Aralık 2026 · Godot 4.7.2 · Yerel çalışma kopyası

**Üç zorlukta da 30 görev sırasıyla açıldı.** Her başarıdan sonra kayıt diske yazılıp yeniden yüklendi. Tekrar oynama ayrı bir kopyada denendi. İlk başarı ödülü ve filo hediyesi tekrarlanmadı. Kariyer sonunda filo altı uçakla Seviye 3’te kaldı.

## Bakiye ve ilerleme

| Kontrol noktası | Kolay | Normal | Zor | Filo |
|---|---:|---:|---:|---:|
| Başlangıç | 10.000 | 10.000 | 10.000 | 4 |
| Eğitim mezuniyeti | 11.475 | 11.600 | 11.850 | 4 |
| Sınır Bölgesi sonu | 17.625 | 19.800 | 24.150 | 5 |
| Kıyı ve Liman sonu | 28.575 | 30.550 | 34.750 | 6 |
| Turna Havzası sonu | 42.975 | 44.950 | 49.150 | 6 |

[Kariyer testi](../tests/test_career_path.gd) her görev için 12 dakika oyun süresi, 50 enerji ve tam başarı varsayımıyla sonuç üretir. Hasar, alışveriş ve stok gideri yoktur. [Kıyı ek hedefleri](seviye2-kontrol/README.md#ek-hedefler) bu koşullarda kolayda 350, normalde 150, zorda 0 kredi ekler. [Turna Havzası ölçümünde](seviye3-kontrol/README.md) ise oyun içi uçuş modeli kullanıldı.

**Denge açısından en önemli bulgu** son seviyede üç zorluğun da aynı 14.400 krediyi kazandırması. Zor seçimindeki bakiye avantajı önceki seviyelerden taşınıyor. Son seviyenin zorluğunu rota sırası, bağımsız sayaçlar ve birden çok kalkış belirliyor. Oyuncu testinde özellikle Yayla Hattı’nda ikinci kalkışın anlaşılır olup olmadığını ve Sırt Kapıları’nın finale hazırlık için yeterli olup olmadığını değerlendirin.

## Görev Merkezi

Turna Havzası kartlarında sarı noktalar ilk aşamadaki durakları, çizgiler sıralı geçişleri gösteriyor. Sonraki aşamanın kapıları erken görünmüyor. Üs işareti turkuaz kalıyor.

![Yel Geçidi’nde sıralı kapılar](seviye3-kontrol/basin_pass_card.png)

![Dört Ufuk’ta dört kesimin ilk aşama seçenekleri](seviye3-kontrol/basin_final_card.png)

Tek bir harita çizim grubunda aynı alanı gösteren kartlar görüntüyü ve dokuyu paylaşır. Rota kartları kendi duraklarını içerdiğinden ayrı çizilir. Godot’ta 1280×720 pencerede 30 kart için **26 ayrı doku** oluştu. 720×405 boyutunda dört RGBA8 dokunun ham piksel karşılığı yaklaşık 4,45 MiB. Bu hesap toplam GPU bellek tüketimini veya kare hızını ölçmez.

## Tekrarlanabilir kontroller

Proje kökünde aşağıdaki testler kariyer geçişlerini, kayıtları, tekil ve toplu önizlemelerin piksel eşitliğini, işaretleri ve Görev Merkezi’nin davranışını denetler.

~~~sh
godot --headless --path . --script tests/test_career_path.gd
godot --headless --path . --script tests/test_mission_center.gd
~~~

Kariyer ve önizleme grubunda 574, Görev Merkezi grubunda 63 kontrol geçti. Bu sayılar gerçek oyuncu denemelerini veya tam performans testini kapsamaz.
