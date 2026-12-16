# KIYI-4 · İç Liman

16 Aralık 2026 · Godot 4.7.2 · Yelken Körfezi

Kuzey Pisti’nden sonra oyuncu İç Liman’a geçer. Liman Işıkları’nda keşfettiği altı noktayı finalde tekrar araması gerekmez. Körfezin Sonu yedinci bir amaç ekler.

| Harekât | Tür | Amaç | İlk başarı kredisi |
|---|---|---:|---:|
| 7 · Liman Işıkları | Keşif | 6 | 1.400 |
| 8 · Körfezin Sonu | Taarruz | 7 | 2.400 |

Her iki harekât zor sınıfındadır. Örnek ödüller normal oyun zorluğunda ve 50 enerjiyle dönüş için hesaplandı. Sekiz harekâtın aynı koşullardaki toplamı ek hedefler ve giderler hariç 10.600 kredidir.

## Seviye geçişi

İlk final başarısında sonuç ekranı sekiz harekâtın bittiğini, Seviye 3 uçaklarının Lojistik’te açıldığını ve Kızılelma hediyesini ayrı satırlarda gösterir. Körfezin Sonu tamamlandığında Turna Havzası açılır. Yarım bırakılan final seviye atlatmaz. Başarıdan sonra kaydı yeniden yükleyip finali tekrarlamak ikinci hediye veya ek başarı kredisi vermez.

## Yerleşim

Üç iskelenin kara uçları arazinin kıyı çizgisine göre belirlenir. Her iskelede iki vinç ve konteyner sıraları bulunur. Görüntüler inceleme kamerasıyla, sis ve arayüz gizlenerek alındı.

![Körfezin doğu kıyısındaki üç iskele](kiyi4_harbor.png)

![Konteyner sıraları ve vinçler](kiyi4_pier.png)

## Doğrulama

- Godot sahnesinde görev sayaçları, keşif devri ve ilk keşif ödülü sınandı. Kariyer testinde final sonucu, yeniden yükleme ve tekrar oynama kontrol edildi.
- Önceki 9 ve 15 noktalı sürümleri temsil eden iki kayıt oluşturuldu. Sıkıştırılıp yeniden yüklenen kayıtlarda eski noktalar açık, yeni noktalar kapalı kaldı. Güncel harita 22 nokta içeriyor.
- Görev merkezi ve sonuç ekranı testleri kilitleri, açılan seviye bilgisini ve tek seferlik hediye duyurusunu doğruluyor.
- Testler görev durumunu otomatik ayarlıyor. Sekiz harekâtın gerçek uçuş süresi, giderleri ve zorluk dengesi henüz oyuncu testiyle ölçülmedi.

[Seviye 2 tasarımı](../SEVIYE_2_KIYI_VE_LIMAN.md) · [Kuzey Havaalanı](../kiyi-3/README.md)
