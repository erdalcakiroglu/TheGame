# Seviye 2 — Oynanış ve ekonomi değerlendirmesi

16 Aralık 2026 · Godot 4.7.2 · [Görev tasarımı](../SEVIYE_2_KIYI_VE_LIMAN.md)

**Temel ödüller korundu.** İlk altı harekâtın payı Seviye 1’de %51,2 iken burada %64,2. Son dört harekâtta oyuncu, seçtiği zorluğa bağlı ek hedefleri karşılayarak daha fazla kredi kazanabilir. Süre ve enerji eşikleri ilk deneme değerleridir. Oyuncu verisi toplandığında yeniden değerlendirilmelidir.

## Oyuncunun karşılaştığı ilerleme

| Kesim | Keşif ve devam görevi | Amaç sayıları | İlk başarı kredileri | Birikmiş kredi ödülü |
|---|---|---:|---:|---:|
| Fener Burnu | Fener Burnu → Kıyı Hattı | 4 → 4 | 750 + 1.000 | 1.750 |
| Dış Adalar | Üç Ada → Açık Deniz | 5 → 5 | 900 + 1.200 | 3.850 |
| Kuzey Havaalanı | Sırtın Ardında → Kuzey Pisti | 5 → 6 | 1.200 + 1.750 | 6.800 |
| İç Liman | Liman Işıkları → Körfezin Sonu | 6 → 7 | 1.400 + 2.400 | 10.600 |

İlk iki kesimde ikinci görev aynı sayıda amaçla başlıyor. Son iki kesimde birer yeni amaç ekleniyor. Bu değişim görev açıklamalarında belirtiliyor. Sekiz görevde de süre sınırı yok. Her kesimin keşifle başlayıp aynı tür devam göreviyle bitmesi, özellikle üçüncü kesimde tekrar hissi yaratabilir. İlk testte oyuncuya hangi kesimde yeni bir şey öğrendiğini sormak yararlı olur.

**Zorlukta önce Açık Deniz’i inceleyin.** Orta etiketi burada zora dönüyor, ancak önceki görevle aynı beş nokta kullanılıyor. Görev etiketi arayüzde gösteriliyor. İlk dört harekâtta zorluk seçimi ödülü değiştirmiyor. Üç Ada ile Açık Deniz’in süre ve deneme sayıları birbirine yakın çıkarsa zor etiketinin yerini yeniden değerlendirin.

## Ek hedefler

Tabloda her hücre önce koşulu, sonra ek krediyi gösterir. Enerji inişteki en düşük değeri, dakika ise en uzun görev süresini belirtir. Tam eşik kabul edilir. Finalde iki koşul birlikte sağlanmalıdır.

| Harekât | Kolay | Normal | Zor |
|---|---|---|---|
| 5 · Sırtın Ardında | 40 enerji · +50 | 55 enerji · +100 | 65 enerji · +150 |
| 6 · Kuzey Pisti | 15 dk · +75 | 12 dk · +150 | 10 dk · +225 |
| 7 · Liman Işıkları | 50 enerji · +100 | 60 enerji · +200 | 70 enerji · +300 |
| 8 · Körfezin Sonu | 40 enerji ve 14 dk · +125 | 55 enerji ve 12 dk · +250 | 65 enerji ve 10 dk · +375 |
| **Tümü** | **+350** | **+700** | **+1.050** |

Ek hedef yalnız ilk başarılı sonuçta değerlendirilir. Yarım bırakma bu hakkı tüketmez. Başarı sırasında koşul kaçırılırsa ana ödül ve ilerleme korunur, sonradan tekrarla ek kredi alınamaz. Bu nedenle hazırlık ekranı koşulları seçim değiştikçe günceller.

Ölçümde her görev 12 dakika sürüp 50 enerjiyle bittiğinde kolayda 350, normalde 150, zorda 0 ek kredi çıktı. Bu örnekte normal toplam 10.750 kredidir. Her görev 10 dakika sürüp 70 enerjiyle bittiğinde tüm zorluklarda ek ödülün tamamı kazanıldı. Bu süreler senaryo girdisidir.

## Ek hedefler hariç gelir ve gider senaryoları

| Seçim | Kıyıya giriş bakiyesi | Kıyı ödülü | Final sonrası bakiye |
|---|---:|---:|---:|
| Kolay | 17.625 | 10.600 | 28.225 |
| Normal | 19.800 | 10.600 | 30.400 |
| Zor | 24.150 | 10.600 | 34.750 |

[Ölçüm betiği](../../tests/bench_career.gd) 10.000 krediyle başlıyor. Altı eğitim ve iki seviyedeki 16 harekâtı katalog sırasıyla işliyor. Her başarıda tüm amaçların tamamlandığı ve 50 enerjiyle dönüldüğü varsayılıyor. Alışveriş, stok tüketimi, günlük gelir, hasar ve uçak kaybı temel hesaba dahil edilmiyor. Bakiye farkları kıyıya gelmeden oluşuyor.

- **Daha az enerjiyle dönüş.** Sekiz harekâtın her birinde 20 enerjiyle dönüldüğünde ödül 10.105 krediye düşüyor. Fark 495 kredi (%4,7).
- **Yarım kalan denemeler.** Her harekât öncesinde 40 hasarla biten bir ek denemeyi ayrı kayıt kopyasında hesapladık. Deneme başına 80 kredi ve iki onarım günü çıktı. Sekiz ek denemenin onarım gideri 640 kredi. İki uçuş arasındaki fiilî bekleme, hazır uçaklara bağlı.
- **Birleşik örnek.** İki fark birlikte düşüldüğünde 9.465 kredi kalıyor. Bu aritmetik örnek diğer giderleri içermiyor. İlk başarıdan sonra aynı görevi tekrarlamak yeni başarı kredisi getirmiyor.

## Gerçek uçuşları ölçme

Yeni sonuçlarda **Görev Kayıtları → Geçmiş** ekranında görev adının üzerinde bekleyin. Bilgi kutusu oyun saatindeki süreyi dakika ve saniye olarak, ayrıca görev işlenirken bakiyede oluşan farkı gösterir. Önceki kayıtlarda bu bilgiler yoksa kutu gösterilmez. Üste yapılan ayrı alışverişler görev satırındaki farka dahil değildir.

İlk başarıya kadar yarım kalanlar dahil tüm denemelerin sürelerini ve kredi farklarını toplayın. Kesim başındaki ve sonundaki bakiyeyi ayrıca kaydedin. Böylece görev sonuçları ile üste yapılan harcamaları ayırabilirsiniz. Gerçek uçuş süreleri ve oyuncu başarı oranları henüz ölçülmedi.

Ölçümü proje kökünden yeniden çalıştırmak için Godot konsolunda aşağıdaki komutu kullanın.

```sh
godot --headless --path . --script tests/bench_career.gd
```
