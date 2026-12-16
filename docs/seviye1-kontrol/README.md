# Seviye 1 — Ekonomi ve görsel kontrol

16 Aralık 2026 · Godot 4.7.2 · Yerel çalışma kopyası

## İlk başarı ödülleri

Normal zorlukta son iki harekât, sekiz harekâtın toplam ödülünün **%48,8’ini** veriyor. İlk altı harekâtta toplam 4.200 kredi, son ikisinde 4.000 kredi kazanılıyor. Bu dağılım finale güçlü bir ödül bırakıyor. Erken bölümde kaynak sıkıntısı yaşanıp yaşanmadığını anlamak için oyuncuların ilk altı harekâttaki giderlerini ölçmek gerekiyor.

| Zorluk | Eğitim | Harekâtlar | Son bakiye |
|---|---:|---:|---:|
| Kolay | 1.475 | 6.150 | 17.625 |
| Normal | 1.600 | 8.200 | 19.800 |
| Zor | 1.850 | 12.300 | 24.150 |

[Ölçüm betiği](../../tests/bench_career.gd) her zorluk için 10.000 krediyle yeni bir filo oluşturur. Altı eğitimi ve iki seviyenin harekâtlarını katalog sırasıyla işler. Bu tabloda Seviye 1 sonundaki bakiye kullanılır. [Seviye 2 sonuçları](../seviye2-kontrol/README.md) ayrıca raporlanır. Her görev için tüm amaçların tamamlandığı, inişte 50 enerji kaldığı ve hasar alınmadığı varsayılır. Günlük gelir, alışveriş, stok tüketimi ve araç kaybı hesaba katılmaz. Betik sonuçları doğrudan filo kurallarına iletir. Tablo gerçek oyuncuların ortalama kazancını göstermez.

| Normal zorluk | A | B | C | D |
|---|---:|---:|---:|---:|
| İlk görev | 600 | 700 | 600 | 1.600 |
| İkinci görev | 500 | 600 | 1.200 | 2.400 |

Her görevi ayrı bir kayıt kopyasında tekrar tamamlamak ek kredi kazandırmadı. İlk harekâtı 40 hasarla bırakan oyuncunun bakiyesi üç zorlukta da 80 kredi azaldı ve araç iki gün onarıma girdi. Bu tek deneme toplam maliyeti ölçmek için yeterli olmadığından ekonomi değerleri korundu.

Proje kökünden ölçümü çalıştırmak için `godot --headless --path . --script tests/bench_career.gd` komutunu kullanın.

## Görsel kontrol

1280 × 720 çözünürlükte, Intel Iris Xe ve Vulkan Forward+ ile ayrı bir test profilinde kontrol edildi. Görsel kontrol için eğitimler tamamlanmış olarak işaretlendi. Ekrandaki başlangıç bakiyesi yukarıdaki ekonomi ölçümünden bağımsızdır.

Görev Merkezi ilk harekâta kaydığında bölge başlığı ve sayaç görünür kalıyor. Kartlar her kesimin görev alanını ayrı gösteriyor. Sağ alttaki açıklama ilk harekâtın üs simgesini örtmüyor.

![Görev Merkezi ve bölge önizlemeleri](career_center.png)

İlk harekâtta pist ve seyir ekranlarında görev sayacı, hız, irtifa ve filo bilgileri ekrana sığıyor. Kontrol ilk uçuşun başlangıcıyla sınırlı. Sekiz harekâtın tamamı elle oynanmadı.

[Pist görünümü](career_start.png) · [Seyir görünümü](career_flight.png)
