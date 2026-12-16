# KIYI-1 — Fener Burnu kontrol raporu

16 Aralık 2026 · Godot 4.7.2 · 1280 × 720 · Vulkan Forward+ · Intel Iris Xe

![Fener Burnu ve Dış Adalar, sahne kontrol kamerasından](kiyi_cape.png)

## Oyun akışı

Sekiz test grubunda 418 kontrol geçti. Katalog, dil, eğitim, görev sırası, kariyer, Görev Merkezi, hazırlık ve kalıcı dünya testleri çalıştırıldı. Testler ayrı profilde yerel çalışma kopyasını kullandı.

- Yeni kayıtta Sınır Bölgesi finali ilk kıyı harekâtını açtı. Eski kayıtta korunmuş Seviye 2 hakkı aynı erişimi sağladı. Kıyı Hattı iki durumda da keşif tamamlanıncaya kadar kilitli kaldı.
- 3D sahne testinde dört nokta başlangıçta kapalıydı. Test, keşfi ve inişi simüle etti. 50 enerjiyle ilk başarı 750 kredi kazandırdı. Sonraki harekâtta dört keşif de korundu ve Sınır Bölgesi’nin kayıtlı sis verisi değişmedi.
- Kıyı Hattı için 500 puanlık örnek sonuç 1.000 kredi verdi. Seviye 3 açılmadı.
- [Türkçe](kiyi_tr.png) ve [İngilizce](kiyi_en.png) ekranlarında başlık, sayaç, seçili kart ve hazırlık düğmesi görünür. Harita açıklaması üs simgesinin karşı tarafında. Ekran görüntülerindeki puanlar test verisidir.

## Performans

| Harita | Açılış | Medyan kare süresi | 95. yüzdelik |
|---|---:|---:|---:|
| Kıyı ve Liman | 21,78 sn | 16,58 ms | 17,24 ms |
| Sınır Bölgesi | 33,87 sn | 16,64 ms | 18,08 ms |

Her harita ayrı oturumda açık havada, öğle saatinde ve uçak pistteyken ölçüldü. Açılış süresi görevi başlatma çağrısından sahneye erişilene kadar geçen süredir. İlk 60 kareden sonra 120 kare örneklendi. Aynı sırada başka testler de çalıştığından tek ölçümden kesin hız farkı çıkarılamaz. İlk denemede sahne adını bekleyen kontrol betiği ikinci ölçümü üretemedi. Sınır Bölgesi için ayrı oturumun sonucu kullanıldı.

İlk açılışın uzunluğu izlenmeli. Uçuş boyunca kare süreleri ve iki harekâtın baştan sona elle oynanması bu kontrolün dışında kaldı.
