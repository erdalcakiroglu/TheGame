# Teknik Bilgiler ve Kaynaklar

Oyundaki bilgi kartlarında (`data/aircraft.json`, `data/munitions.json` › `info_card`) yazan teknik bilgilerin kaynak kaydı.

- **Erişim tarihi:** 4 Aralık 2026.
- **Kapsam:** Gösterim amaçlıdır. Oyun değerleri bunlardan türetilmez (GDD §2); **istisna (kullanıcı kararı):** tavan, seyir hızı ve havada kalış (§4) ile mühimmat menzilleri (KURALLAR §52).
- **Uyarı:** Üretici değerleri sürüm ve yapılandırmaya göre değişir, haber verilmeden güncellenebilir. Dağıtımdan önce yeniden kontrol edilmelidir.

Güven düzeyi:
- **A** — üreticinin kendi web sayfası
- **B** — üreticinin broşürü (veri sayfası)
- **C** — ikincil kaynak (haber, ansiklopedi); kartta `*` ile işaretlenir

## 1. Hava araçları

### Bayraktar TB2 (A)
Kaynak: https://baykartech.com/en/uav/bayraktar-tb2/

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 700 kg |
| Faydalı yük | 150 kg |
| Havada kalış | 18+ saat |
| Servis tavanı / operasyonel irtifa | 20.000 ft / 16.000 ft |
| Seyir – azami hız | 90–110 KTAS |
| Motor | 100 bg içten yanmalı |
| Kanat açıklığı / uzunluk / yükseklik | 12 m / 6,4 m / 2,2 m |
| Sürümler | TB2-A, B, C, D |
| Mühimmat (sayfada sınıf olarak) | Lazer, INS/GPS ve IR güdümlü mühimmatlar, mini seyir füzeleri |

- Önceki kartla fark: yok.
- Diğer kaynaklarda havada kalış 24–27 saat, tavan 22.000–27.000 ft olarak geçer; üretici sayfası esas alındı.

### TUSAŞ ANKA (A)
Kaynak: https://tusas.com/en/products/uav/operative-strategic-uav-systems/anka

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 1.700 kg |
| Faydalı yük | 350+ kg |
| Havada kalış | 30 saate kadar |
| Servis tavanı | 30.000 ft |
| Veri bağlantısı / SATCOM menzili | 250+ km / 2.500+ km |
| Kanat açıklığı / uzunluk / yükseklik | 17,5 m / 8,6 m / 3,25 m |
| Mühimmat (sayfada sınıf olarak) | Hassas güdümlü bombalar, lazer güdümlü roketler, tanksavar füzeleri |

- Önceki kartla fark: yok (boyutlar eklendi).

### Bayraktar Akıncı (A)
Kaynak: https://www.baykartech.com/en/uav/bayraktar-akinci

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 6.000 kg |
| Faydalı yük | 1.500 kg |
| Havada kalış | 20+ saat |
| Servis tavanı / operasyonel irtifa | 40.000 ft / 30.000 ft |
| Operasyon menzili | 6.000 km |
| Seyir – azami hız | 150–240 KTAS |
| Motor | 2 × 450 / 750 / 850 bg turboprop |
| Kanat açıklığı / uzunluk / yükseklik | 20 m / 12,2 m / 4,1 m |
| Sürümler | AKINCI-A, B, C |

- **Düzeltildi:** havada kalış 24 → 20+ saat; hız 150–195 → 150–240 KTAS.
- Janes ve Wikipedia gibi kaynaklar 5.500 kg kalkış ağırlığı, 1.350 kg yük ve 24–25 saat verir.
- "HALE" sınıflandırması sayfadan alınan değerler arasında yoktur (C).

### TUSAŞ ANKA-3 (A)
Kaynak: https://tusas.com/en/products/uav/operative-strategic-uav-systems/anka-III

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 7.250 kg |
| Azami faydalı yük | 1.700 kg |
| Servis tavanı | 40.000 ft |
| Azami hız | 0,7 Mach (30.000 ft'te) |
| Havada kalış | 10 saat |
| Muharebe yarıçapı | 1.075 km (hava-hava), 750 km (hava-yer, 8 × TOLUN) |
| Kanat açıklığı / uzunluk / yükseklik | 13,1 m / 8,9 m / 2,5 m |
| İstasyonlar | 2 dahili + 2 harici |

- **Güncellendi:** "yaklaşık 10 saat (öngörülen)" → 10 saat; "İrtifa" → "Servis tavanı".
- Daha eski TUSAŞ veri sayfaları ve basın 6.500 kg / 1.200 kg / 44.000 ft gibi farklı değerler verir.

### Bayraktar Kızılelma (A)
Kaynak: https://baykartech.com/en/uav/bayraktar-kizilelma

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 8.500 kg |
| Faydalı yük | 1.500 kg |
| Seyir / azami hız | 0,6 / 0,9 Mach |
| Havada kalış | 3+ saat |
| Operasyonel irtifa / servis tavanı | 25.000 ft / 40.000 ft |
| Motor | Turbofan |
| Kanat açıklığı / uzunluk / yükseklik | 10 m / 14,5 m / 3,5 m |
| Sürümler | KIZILELMA-A, B, C1, C2, D |

- **Düzeltildi:** servis tavanı 45.000 → 40.000 ft. (Bazı kaynaklar ve Baykar'ın başka bir sayfası 45.000 ft verir.)

### TUSAŞ AKSUNGUR (A, B)
Kaynak: https://tusas.com/en/products/uav/high-payload-capacity-uas/aksungur (A) ve broşür https://tusas.com/content/files/uploads/2269/TUSAS_2020_Genel_Flyer_Aksungur_EN.pdf (B). Erişim: 10 Aralık 2026.

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 3.300 kg |
| Faydalı yük | 750+ kg (sayfa metni "1 ton" da der) |
| Havada kalış | 50 saat (B); 750 kg yükle 25.000 ft'te 12 saat (B); sayfada "50 saate kadar" |
| Servis tavanı | 40.000 ft |
| Motor | 2 × PD-170 çift turbo dizel, 2 × 170 bg (B) |
| Veri bağlantısı / SATCOM | 250+ km / 5.000+ km |
| Kanat açıklığı / uzunluk / yükseklik | 24,2 m / 12,5 m / 3,1 m (B); sayfa 24 m / 12,5 m / 3,84 m |
| İstasyonlar | kanat başına 3 (500, 300, 150 kg) (B) |
| Mühimmat (B) | TEBER-81/82, L-UMTAS, MAM-L, Cirit, MAM-C, HGK-3, KGK(82), küçük çaplı bomba |

- Seyir hızı TUSAŞ'ta yayımlanmaz. İkincil kaynaklar: 250 km/sa ≈ 130 knot (Wikipedia, C); 180 km/sa (Air Recognition, Paris 2023, TUSAŞ'a atfen, C).

### AĞRI — gerçek örneği General Atomics MQ-9B SkyGuardian (A, B)
Oyunda bu gerçek ad ve üretici satırıyla görünür (KURALLAR §69, 2.0 AD-GERÇEK). Kaynak: https://www.ga-asi.com/remotely-piloted-aircraft/mq-9b (A) ve veri sayfaları https://ga-asi.com/remotely-piloted-aircraft/pdf/mq9b-skyguardian-datasheet-032026.pdf, https://www.ga-asi.com/images/products/aircraft_systems/pdf/mq9b-skyguardian-datasheet-02012023.pdf (B; arama özetinden okundu). Erişim: 11 Aralık 2026.

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 5.670 kg (12.500 lb) |
| Dış yük | 2.155 kg, 9 istasyon |
| Havada kalış | 40+ saat (yapılandırmaya göre değişir) |
| Azami hız | 210 knot (KTAS) |
| Servis tavanı | 40.000 ft |
| Motor | Turboprop, 671 kW (C) |
| Veri bağlantısı | Uydu (görüş hattı ötesi) |
| Kanat açıklığı / uzunluk / yükseklik | 24 m / 11,6 m (2026 sayfası; 2023 sayfası 11,7 m) / 3,8 m (C) |

- Seyir hızı üreticide yayımlanmaz; oyunda azami hız kullanılır (§4).
- Görünüm: uydu anteni kamburlu burun, düz uzun kanat ve uçta yukarı kıvrık kanatçık, yukarı V kuyruk ve karın yüzgeci, dört palli itici pervane. Dört pal: pervane üreticisinin sertifika haberi (C), https://txtav.com/en/journey/articles/mccauley/mccauley-uav-propeller-receives-faa-certification. Kanat ucu kıvrımı, kamburun biçimi ve takımın yeri fotoğrafla doğrulanmadı.

### ALADAĞ — gerçek örneği CAIG Wing Loong II (C)
Oyunda bu gerçek ad ve üretici satırıyla görünür (KURALLAR §69, 2.0 AD-GERÇEK). Üreticinin İngilizce ürün sayfası bulunamadı; değerler ikincil kaynaklardan (C): https://en.wikipedia.org/wiki/CAIG_Wing_Loong_II, https://www.armyrecognition.com/w94y, https://migflug.com/aircraft/wing-loong-ii/, https://www.globalsecurity.org/military//world//china//wing-loong-2.htm. Erişim: 11 Aralık 2026.

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 4.200 kg |
| Dış yük | 480 kg, 6 istasyon (kanat başına 3) |
| Havada kalış | 20 saat (bazı kaynaklar 32 saat; biri "azami hızda 20, en çok 32" der) |
| Seyir / azami hız | 280 km/sa (tek kaynak) / 370 km/sa |
| Servis tavanı | 9.900 m (bir kaynak 9.000 m) |
| Motor | Turboprop |
| Kanat açıklığı / uzunluk / yükseklik | 20,5 m / 11 m / 4,1 m |

- Görünüm: uydu anteni kamburlu burun, uçta belirgin yukarı kıvrık kanatçık, yukarı V kuyruk ve karın yüzgeci, itici pervane. Pal sayısı (oyunda 3), kamburun ve takımın biçimi fotoğrafla doğrulanmadı.

### HASANDAĞ — gerçek örneği Northrop Grumman RQ-4B Global Hawk (A, C)
Oyunda bu gerçek ad ve üretici satırıyla görünür (KURALLAR §69, 2.0 AD-GERÇEK). Kaynaklar: ABD Hava Kuvvetleri bilgi sayfası (A; arama özetinden okundu: tavan ve havada kalış) https://www.af.mil/About-Us/Fact-Sheets/Display/Article/104516/rq-4-global-hawk/, https://www.airandspaceforces.com/weapons/rq-4 (C: ölçüler, ağırlık, yük), https://migflug.com/aircraft/rq-4-global-hawk/ (C: seyir hızı). Erişim: 11 Aralık 2026.

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 14.628 kg (32.250 lb) |
| Faydalı yük | 1.360 kg (3.000 lb), yalnız algılayıcı; silah taşımaz |
| Havada kalış | 30+ saat (rekor 34,3 saat) |
| Hız | 570 km/sa (310 knot) seyir (C; resmi sayfada arama özetinde yok) |
| Servis tavanı | 18.300 m (60.000 ft) |
| Motor | Tek turbofan |
| Kanat açıklığı / uzunluk / yükseklik | 39,9 m / 14,5 m / 4,7 m |

- Görünüm: alçaktan bağlı, çeyrek veterde ~5–6° ok açılı, ~2° yukarı açılı kanat; yatayla ~50° açılı V kuyruk; motor sırtta. Kaporta, takım, radar kaportası ve boya dağılımı fotoğrafla doğrulanmadı.

### HONAZ — gerçek örneği Kratos XQ-58A Valkyrie (A, C)
Oyunda bu gerçek ad ve üretici satırıyla görünür (KURALLAR §69, 2.0 AD-GERÇEK). Kaynaklar: ABD Hava Kuvvetleri Ulusal Müzesi bilgi sayfası (A) https://www.nationalmuseum.af.mil/Visit/Museum-Exhibits/Fact-Sheets/Display/Article/3209939/kratos-xq-58a-valkyrie/, üretici bilgi föyü (A; arama özetinden okundu) https://www.kratosdefense.com/-/media/k/pdf/usd/xq-58a-valkyrie.pdf, https://www.airforce-technology.com/projects/xq-58a-valkyrie-unmanned-aerial-vehicle/ (C: paraşütle toplama), https://designation-systems.net/dusrm/app2/q-58.html (C: kaynakların değerleri biraz ayrışır). Erişim: 11 Aralık 2026.

| Bilgi | Değer |
|---|---|
| Azami kalkış ağırlığı | 2.722 kg (6.000 lb); boş ~1.130 kg (2.500 lb) |
| Menzil | ~5.500 km (3.000 deniz mili; bazı kaynaklarda 4.700) |
| Hız | Seyir 0,72 Mach, azami 0,85 Mach (kaynağa göre) |
| Servis tavanı | 13.700 m (45.000 ft) |
| Motor | Tek turbofan |
| Kanat açıklığı / uzunluk | 8,2 m / 9,1 m (bazı kaynaklarda 6,7 m / 8,8 m) |
| Kalkış / iniş | Rampadan roket destekli kalkış; paraşütle toplama |
| Yük | İç yuva ve kanat altı istasyon |

- Oyun hesabı: seyir 0,72 Mach deniz seviyesinde ~473 knot (oyun hızı 87); havada kalış menzil ÷ seyir ≈ 6,4 sa (uçuş 715 sn).
- Roketli kalkış bir test uçuşunun fotoğrafında görülür; paraşütle toplama ikincil kaynakta yazar. İnişte hava yastığı kullanıldığı bilgisi kaynaklarda **doğrulanmadı**; oyunda inişte hasar yoktur (KURALLAR §70).
- Görünüm (HONAZ-1 Blender modeli): yanları keskin kenarlı düz yüzlü gövde, sırtta tek hava girişi, ok açılı kanat (hücum kenarı ~30°), dışa ~40° yatık V kuyruk, lüle altında raf; boy ve açıklık kaynaktaki gibi, kesit ve kuyruk ölçüleri fotoğraftan tahmindir (doğrulanmadı). Yükseklik kaynaklarda yok (model ~1,7 m).
- Kalkış ve iniş donanımı (HONAZ-2..3): kaynaklara göre roket destekli kalkış römork üstündeki bir fırlatıcıdan yapılır; iniş paraşütle, karından açılan hava yastıklarının üstüne olur (2019'daki üçüncü uçuşta yastık sistemi arızalanıp uçak hasar gördü, dördüncü uçuşta düzeltildi). Oyundaki rampa eğimi (12°), römork, güçlendiricinin yeri ve boyu ile gölgelik çapı (16 m) fotoğraflardan tahmindir (doğrulanmadı). Kaynak: flightglobal.com › kratos-xq-58a-valkyrie-damaged-during-landing; nationalmuseum.af.mil › Kratos XQ-58A Valkyrie.

### Platform mühimmat listeleri (C, doğrulanmadı)
Kartlardaki "Mühimmat" satırları `yapilacaklar.txt` notlarından gelir. Üretici sayfaları çoğunlukla yalnızca mühimmat sınıflarını yazar; ad ad eşleştirme **doğrulanmamıştır**. Oyunda hangi uçağın neyi taşıdığı ayrı bir oyun kararıdır (KURALLAR §34).

## 2. Mühimmatlar

### MAM-C, MAM-L, MAM-T (B)
Kaynak: Roketsan MAM ailesi broşürü (bir fuar sitesinde barındırılan kopya):
https://www.targikielce.pl/storage/file/core_files/2023/8/10/905753adb0027ed0d8b4fb4c34f3cd77/MAM-FAMILY.pdf

| Bilgi | MAM-C | MAM-L | MAM-T |
|---|---|---|---|
| Çap | 70 mm | 160 mm | 230 mm |
| Uzunluk | 970 mm | 1 m | 1,4 m |
| Ağırlık | 6,5 kg | 22 kg | 95 kg |
| Menzil | 8 km | 15 km | İHA'dan 30+ km |
| Güdüm | Lazer arayıcı | Lazer arayıcı | Lazer arayıcı |
| Harp başlığı | Çok amaçlı (parça etkili, zırh delici, yakıcı) veya yüksek patlayıcılı parça etkili | Zırh delici, yüksek patlayıcılı parça etkili, termobarik | Parça etkili |
| Tapa | — | Çarpma / yaklaşma | — |

- **Düzeltildi:** MAM-L menzili "8 km; GPS/INS ile 14 km" → 15 km; güdümden doğrulanamayan GPS/INS çıkarıldı; "tandem" yerine broşürdeki "zırh delici". MAM-T ağırlığı 94 → 95 kg; menzil "30–80 km" → "30+ km (İHA'dan)"; güdümden GPS/INS çıkarıldı.
- Wikipedia (C): MAM-T 94 kg; hafif taarruz uçağından 60+ km, savaş uçağından 80+ km; GPS/INS + yarı aktif lazer. Lazer arayıcının "yarı aktif" olduğu da burada yazar.
- Broşür 2023 dolaylarındadır; Roketsan'ın güncel ürün sayfaları erişim sırasında açılamadı (404). Yeni varyantlar (ör. IIR, daha uzun menzil) kartlarda yoktur.
- İkincil kaynak: https://en.wikipedia.org/wiki/Mini_Ak%C4%B1ll%C4%B1_M%C3%BChimmat

### Teber-82 (C)
Kaynak: https://en.defenceturk.net/teber-laser-guidance-kit/ (2020 tarihli haber)

| Bilgi | Değer |
|---|---|
| Ağırlık | yaklaşık 270 kg |
| Menzil | 2–28 km |
| Güdüm | INS; INS+GPS; yarı aktif lazer ekli modlar |
| Gövde | MK-81 / MK-82 genel maksat bombası (TEBER-82: MK-82) |
| Uzunluk | 2,6 m |
| İsabet (CEP) | 3 m'den az |

- **Düzeltildi:** "28 km (uçak), 25–30 km (İHA)" → "2–28 km" (İHA için ayrı değer doğrulanamadı).
- Roketsan'ın ürün sayfası ve kataloğu erişim sırasında açılamadı; arama özetleri aynı değerleri üreticiye atfeder, ancak doğrudan okunamadığı için C sayıldı.

### TOLUN (B)
Kaynak: ASELSAN veri sayfası (MGEO-TOLUN/E001/04-2023): https://wwwcdn.aselsan.com/api/file/TOLUN_EN.pdf

| Bilgi | Değer |
|---|---|
| Menzil | 55 deniz mili (yaklaşık 102 km) |
| Azami irtifa | 40.000 ft |
| İsabet (CEP) | 10 m'den az |
| Güdüm | GPS/INS |
| Delme | 30 deniz mili menzilden 1 m betonarme |
| Ağırlık / çap / uzunluk | 139 kg / 17 cm / 180 cm |
| Platform (veri sayfasında) | F-16 Blok 40, Akıncı |
| Taşıyıcı | SADAK-4T (dörtlü) |

- Toleranslar veri sayfasında ±%10 olarak belirtilir.
- Önceki karttaki "250 lb sınıfı" ifadesi ikincil kaynaklıdır, karttan çıkarıldı.
- Yeni TOLUN varyantları (P, F, I, IIR, L, S) için farklı ağırlık ve menzil değerleri haberlerde geçer (C).

## 4. Oyun değerlerinde kullanılanlar (kullanıcı kararı, 4 Aralık 2026)
- **ANKA-3 seyir hızı:** en verimli 250 knot (0,42 Mach), azami seyir 425 knot (0,7 Mach), 30.000 ft. TUSAŞ teknik föyü (arama özetinden okundu, föy doğrudan açılmadı; C): https://tusas.com/content/files/uploads/3863/TechnicSpec_EN_ANKAIII.pdf — Janes farklı olarak 280 knot verir.
- **ANKA seyir hızı:** yaklaşık 110 knot (204 km/sa), azami 217 km/sa. Yalnızca üçüncü taraf kaynak (C), resmi föy bulunamadı: https://migflug.com/aircraft/tai-anka/
- **Kızılelma tavanı:** oyunda ve kartta **45.000 ft** (kullanıcı kararı). Baykar'ın ürün sayfası 40.000 ft yazar (§1).
- **Kızılelma seyir hızı:** 0,6 Mach, hesapta 390 knot (deniz seviyesi karşılığı).
- **AKSUNGUR seyir hızı:** hesapta 130 knot (Wikipedia 250 km/sa, C; https://en.wikipedia.org/wiki/TAI_Aksungur). Air Recognition 180 km/sa (C) verir; bununla oyun hızı TB2'nin altına düşerdi. Havada kalış 50 saat (B). Kullanıcı kararı, 10 Aralık 2026.
- **AĞRI hızı:** hesapta 210 knot (üreticinin azami hızı; seyir yayımlanmaz), havada kalış 40 saat (B). Kullanıcı kararı, 11 Aralık 2026.
- **ALADAĞ:** hesapta 150 knot (280 km/sa, tek ikincil kaynak) ve 20 saat (kaynaklar 20–32 saat; düşük değer). Kullanıcı kararı, 11 Aralık 2026.
- **HASANDAĞ:** hesapta 310 knot ve 32 saat (kaynak "30+ saat", rekor 34,3 saat). Kullanıcı kararı, 11 Aralık 2026 (uçuş 1600 sn).
- **Akıncı:** hesapta 175 knot ve 24 saat (`yapilacaklar.txt`). Baykar sayfası 150–240 knot ve 20+ saat yazar (§1); kart üretici değerini gösterir.

## 3. Açık kalanlar
- Platform mühimmat listeleri ve Teber-82 değerleri üreticiden doğrulanmalı.
- Gerçek adların ve üretici adlarının kullanım izni dağıtımdan önce netleştirilmeli (şimdilik oyun yalnızca kişisel kullanımdadır).

## 5. Mühimmat menzilleri, 6 Aralık 2026 kontrolü (KURALLAR §52)
| Mühimmat | Menzil | Kaynak | Düzey |
|---|---|---|---|
| MAM-C | 1–8 km | https://www.roketsan.com.tr/cozumlerimiz/urunler/hava-sistemleri/mam-c/ | A |
| MAM-L | 1–15 km | https://www.roketsan.com.tr/cozumlerimiz/urunler/hava-sistemleri/mam-l/ | A |
| MAM-T | İHA'dan 30+ km | https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595946_mam-t.pdf (arama özeti) | B |
| Teber-82 | 2–28 km | https://roketsan.com.tr/en/products/teber-guidance-kit (arama özeti, sayfa doğrudan açılmadı) | C |
| TOLUN | 102 km | §1'deki ASELSAN veri sayfası | B |

- Roketsan'ın "TEBER KGK" (kanatlı güdüm kiti, İHA'dan 50+ km) ayrı bir üründür; oyunda Teber-82 (kanatsız) esas alındı.

## 6. Hava savunma sistemleri, 6 Aralık 2026 kontrolü (KURALLAR §55)
| Sistem | Menzil | İrtifa | Güdüm | Kaynak | Düzey |
|---|---|---|---|---|---|
| KORKUT 35 mm | ~4 km | yayımlanmamış | programlanabilir parçacıklı mühimmat | https://armyrecognition.com/military-products/army/air-defense-systems/self-propelled-anti-aircraft-guns/korkut-self-propelled-air-defense-35mm-gun-system-vehicle-technical-data-sheet-specifications-pictures-video-11903175 , https://quwa.org/pakistan/air-defence-pk/aselsan-korkut-35-mm-air-defence-and-pakistan/ | C |
| SUNGUR | 8+ km | 4 km | kızılötesi görüntüleyici arayıcı | https://www.roketsan.com.tr/cozumlerimiz/urunler/hava-savunma-sistemleri/sungur/ | A |
| HİSAR A+ | 15+ km | 10+ km | veri bağı + kızılötesi | https://www.roketsan.com.tr/cozumlerimiz/urunler/hava-savunma-sistemleri/hisar-a/ | A |
| HİSAR O+ (RF) | 40+ km | 15+ km | veri bağı + radar | https://www.roketsan.com.tr/cozumlerimiz/urunler/hava-savunma-sistemleri/hisar-o/ | A |
| SİPER Blok-1 | 100+ km | ~20 km (C) | aktif radar | https://www.roketsan.com.tr/cozumlerimiz/urunler/hava-savunma-sistemleri/siper/ , irtifa: https://en.wikipedia.org/wiki/S%C4%B0PER | A / C |

- HİSAR A+ uç safhada kızılötesidir; oyunda arama radarla yapıldığı için "radar" sayılır (oyun kararı).
- **Radar izi:** Baykar, Kızılelma'yı düşük radar izli olarak tanıtır (https://baykartech.com/en/press/new-turkish-fighter-drone-kizilelmas-low-detectability-is-an-advantage); ANKA-3 uçan kanat, düşük görünürlüklü olarak anlatılır (https://www.twz.com/turkeys-flying-wing-unmanned-combat-air-vehicle-breaks-cover). İkisi için de sayısal değer yayımlanmamıştır; oyundaki 0,7 ve 0,5 katsayıları varsayımdır.

## 7. SAMP/T ve THAAD, 12 Aralık 2026 kontrolü (KURALLAR §71)
| Sistem | Menzil | İrtifa | Güdüm / radar | Kaynak | Düzey |
|---|---|---|---|---|---|
| SAMP/T (Aster 30 B1) | ~120 km | ~20 km | aktif radar arayıcı; Arabel çok işlevli radar; fırlatıcıda 8 dikey kanister | https://en.wikipedia.org/wiki/SAMP/T , https://www.army-technology.com/projects/aster-30/ , https://missiledefenseadvocacy.org/defense-systems/sampt-air-defense-system , https://www.armyrecognition.com/military-products/army/air-defense-systems/air-defense-vehicles/sampt-france-uk | B |
| THAAD | ~200 km (önleme) | 40–150 km | çarparak imha; AN/TPY-2 radarı; fırlatıcıda 8 önleyici; yalnız balistik füzeye karşı | https://www.mda.mil/system/thaad.html , https://missilethreat.csis.org/thaad/ , https://en.wikipedia.org/wiki/THAAD | A / B |

- SAMP/T oyun menzili §52 sıkıştırmasıyla 120 km → 1410 birimdir; can, atış aralığı, isabet, hasar ve kilit oyun denge değeridir.
- THAAD'ın uçağa karşı atış görevi yoktur; oyunda ateş etmeyen kara hedefidir (oyun kararı, kullanıcı onayı).

## 8. Platform mühimmatları, 13 Aralık 2026 araması (KURALLAR §73)
Düzey: A = üretici ya da resmi belge, B = güvenilir basın / kurum, C = ikincil ya da tek kaynak. Sayfalar arama özetinden okundu.

| Konu | Bulgu | Kaynak | Düzey |
|---|---|---|---|
| Cirit | 1,5–8 km; üretici föyü 17 kg, ikincil kaynaklar 15 kg | https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595899_cirit.pdf · https://en.wikipedia.org/wiki/Roketsan_Cirit | A |
| L-UMTAS | 37,5 kg, 8 km | https://roketsan.com.tr/products/l-umtas-laser-guided-long-range-anti-tank-missile-system | A |
| ANKA silahları | iki istasyon: MAM-L fırlatıcı ve Cirit podu; sonra en az dört MAM-L/MAM-C. L-UMTAS için kaynak bulunamadı | https://www.airforce-technology.com/projects/anka-s-unmanned-aerial-vehicle/ · https://drones.rusi.org/drone-inventory/page/2 | B |
| TB2 | MAM-C, MAM-L; Cirit ve Bozok birkaç kaynakta | https://www.oryxspioenkop.com/2022/10/lethal-innovation-complete-overview-of.html | B |
| Akıncı | MAM-C/L/T, Cirit, L-UMTAS, Bozok, Teber-81/82, KGK-82, LGK, TOLUN, SOM, hava-hava | https://www.oryxspioenkop.com/2022/01/endless-possibilities-bayraktar-akncs.html | B |
| AKSUNGUR | Teber-81/82, L-UMTAS, MAM-L, Cirit, MAM-C, HGK-3, KGK-82 | TUSAŞ föyü (§1) | A |
| Kızılelma, ANKA-3 | TOLUN ve Teber-82 atışları; ANKA-3 iç istasyondan TOLUN | Baykar ve TUSAŞ duyuruları (§1) | B |
| MQ-9B (Hindistan) | 170 AGM-114R Hellfire, 310 GBU-39B/B lazerli SDB | https://www.govinfo.gov/content/pkg/CREC-2024-02-05/html/CREC-2024-02-05-pt1-PgS357-3.htm | A |
| MQ-9B (Protector) | Brimstone 3 ve Paveway IV | Janes, AIN (arama özeti) | B |
| Brimstone 3 menzili | bu aramada bulunamadı; oyunda 20 km varsayıldı | — | C |
| Paveway IV menzili | yayımlanmamış; oyunda Teber-82 ile aynı | — | C |
| GBU-39 | 129 kg, 40+ deniz mili (74 km) | ABD Hava Kuvvetleri bilgi sayfası (bellekten; bu aramada açılmadı) | C |
| Wing Loong II | altı istasyon, ikili raflarla 12 silah; Blue Arrow 7 (Trablus 2020), FT-9/50 (50 kg), FT-7/130 (130 kg), LS-6, TL-2, AG-300/M | https://www.wikipedia.org/wiki/Chengdu_GJ-2 · https://drones.rusi.org/drone-inventory | B |
| Blue Arrow 7, FT-9, FT-7 menzil ve ağırlık | 47 kg / 2–7 km; ~5 km; 90 km: bu aramada doğrulanmadı | — | C |
| XQ-58A | iç istasyon en az iki, belki dört GBU-39; atış testi yalnız ALTIUS-600 ile | https://www.twz.com/40068/xq-58a-valkyrie-uses-weapons-bay-for-first-time-to-launch-smaller-drone | B |
| RQ-4B | silahsız | — | A |
| SOM-J | 200 km, 3,9 m, 540 kg, 140 kg yüksek patlayıcı harp başlığı; INS + GPS + arazi referanslı seyrüsefer + kızılötesi görüntüleyici arayıcı; iç yuva ya da kanat altı | Roketsan SOM-J föyü (kullanıcının verdiği PDF, 14 Aralık 2026; KURALLAR §75) | A |

## 9. Tor-M1, S-300 PMU1 ve Patriot PAC-3, 19 Aralık 2026 (KURALLAR §120)
Kaynak: kullanıcının derleyip sağladığı teknik notlar ve resimler (sistem başına bir not dosyası; notlar Yunan Hava Kuvvetleri sayfalarına, CSIS'e ve derlemelere dayanır, bağlantı içermez). Düzey bu yüzden C sayılır; notların kendi içinde çelişen değerleri aşağıda belirtilir.

| Sistem | Menzil | İrtifa | Güdüm / radar | Notlardaki diğer veriler |
|---|---|---|---|---|
| Tor-M1 (9K331, SA-15) | 1–12 km (Yunan kaynağı); CSIS 15 km | 6 km | radyo komut; arama radarı 25 km, iki hedef kanalı | araç başına 8 füze, dikey fırlatma; batarya 4 muharebe aracı; hedef hızı 700 m/s'ye kadar |
| S-300 PMU1 (SA-20A), 48N6E | 150 km (uçak), 40 km (balistik); asgari 3–5 km | ~30 km | yarı aktif radar; 64N6E arama (260–300 km), 76N6 alçak irtifa (90–120 km), 30N6E1 angajman (6 hedef) | fırlatıcı başına 4 füze; sistem: 1 komuta, 2 atış birimi, 8 fırlatıcı |
| Patriot PAC-3 | Yunan HvK: azami angajman 150 km, sistem azami 160 km; füze için 20–60 km; notların oyun önerisi uçağa karşı ~100 km | notlarda yok (oyunda 24 km, varsayım) | doğrudan çarpma; AN/MPQ-65 C-bant faz dizili radar (arama 170 km) | fırlatıcı başına 4–16 füze; Yunanistan'da 6 batarya |

- Oyun menzilleri §52 sıkıştırmasıyla: 12 km → 447, 150 km → 1581, 100 km → 1291 birim. Can, atış aralığı, isabet, hasar ve kilit oyun denge değeridir.
- Patriot için notların "oyun için basit değerler" bölümündeki 100 km kullanıldı; 150–160 km sistem azami menzilidir.
- S-300 tavanı notlardaki ~30 km'dir (48N6E için başka kaynaklar 27 km verir).

## Bırakma zarfı kaynakları (KURALLAR §122, 19 Aralık 2026)
Üretici değerleri azami menzildir; süzülme oranı ve uçuş hızı bunlardan **türetilen veya varsayılan** oyun değerleridir.
- MAM-L 15 km, azami bırakma irtifası 25.000 ft; MAM-C 8 km, menzil bırakma irtifasına bağlı: [MAM-L](https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595946_mam-l.pdf), [MAM-C](https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595945_mam-c.pdf)
- Teber-82 2–28 km (İHA'dan daha kısa): [Teber](https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726596010_teber.pdf)
- TOLUN savaş uçağından 102 km, İHA'dan 57 km (30.000 ft'e kadar)
- GBU-39 yüksekten ~110 km süzülür: [GBU-39](https://en.wikipedia.org/wiki/GBU-39_Small_Diameter_Bomb)
- Cirit 1,5–8 km, L-UMTAS 8 km: [Cirit](https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595899_cirit.pdf), [L-UMTAS](https://www.roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595945_l-umtas.pdf)
- SOM-J yüksek ses altı: [SOM-J](https://roketsan.com.tr/uploads/docs/kataloglar/ENG/2024/1726595985_som-j.pdf)
- Motorlu füze hızları için resmî kaynak bulunamadı (Cirit/L-UMTAS değerleri oyun vikisi, Brimstone ansiklopedi, Hellfire forum düzeyinde); Paveway IV ve CASC mühimmatı için yeni kaynak taranmadı. Bu hızlar varsayımdır.

## 10. Gemi hava savunması: ESSM ve RAM, 19 Aralık 2026 (KURALLAR §123)
Bu turda kaynak taraması yapılmadı; değerler genel bilgiye dayanır (düzey C). Menziller yaklaşık gerçek değerlerdir (ESSM ~19 km ve üstü, RAM ~10 km), §52 sıkıştırmasıyla birime çevrildi. Tavan, atış aralığı, isabet, hasar, kilit ve can oyun varsayımıdır. Gemiler belirli bir ülkenin belirli bir gemisinin kopyası değildir.
