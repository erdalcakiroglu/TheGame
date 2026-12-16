# KIYI-3 · Kuzey Havaalanı

16 Aralık 2026 · Godot 4.7.2 · Yelken Körfezi

**Açık Deniz** tamamlandığında kuzey kesimi açılır. İlk uçuşta beş nokta keşfedilir. İkinci uçuşta oyuncu keşif bilgisini korur ve havaalanı da görev listesinde görünür.

| Harekât | Tür | Zorluk | Amaç | İlk başarı kredisi |
|---|---|---|---:|---:|
| 5 · Sırtın Ardında | Keşif | Zor | 5 | 1.200 |
| 6 · Kuzey Pisti | Taarruz | Zor | 6 | 1.750 |

Ek hedefler hariç örnek tutarlar normal oyun zorluğunda 50 enerjiyle üsse dönüş içindir. Altıncı harekât Seviye 2’yi bitirmez.

## Yerleşim

Kuzeydeki altı tesisi yaklaşık 3,53 km servis yolu bağlar. Yol planlayıcı bu haritada yalnızca `north_` ile başlayan tesisleri kullanır. Görüntüler oyun sahnesinde inceleme kamerasıyla, sis ve arayüz gizlenerek alındı.

![Pist, apron, hangar ve kontrol kulesi](kiyi3_airport.png)

![Kuzey Havaalanı ve beş çevre tesisinin yolları](kiyi3_roads.png)

## Kontroller

- KIYI-2 sürümüyle (`7743ef1`) karşılaştırıldığında ilk dört harekât, dokuz nesne ve dokuz sis alanı aynı sırada ve aynı değerlerde. Altı yeni nesne ve sis alanı listenin sonuna eklendi.
- Görev merkezi ve kariyer testleri açılma sırasını, örnek ödülleri ve altıncı harekât sonrasında seviyenin değişmediğini denetler.
- Dünya testi yerleşimi, yol ağının kuzeyle sınırlı kalmasını ve keşfin sonraki uçuşa aktarılmasını kontrol eder. Test, keşif durumunu otomatik olarak ayarlar. Gerçek uçuş süresi ve zorluk dengesi oyuncu testi gerektirir.

[Seviye 2 tasarımı](../SEVIYE_2_KIYI_VE_LIMAN.md) · [Oyun kuralları](../KURALLAR.md)
