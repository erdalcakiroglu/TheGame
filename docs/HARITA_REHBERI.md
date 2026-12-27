# Harita Rehberi

Gerçek bir yerden yeni harita paketi üretmenin adımları ve dosya alanları. Girit bu yolla üretildi ve referans örnektir; ikinci örnek, farklı ölçekteki deneme haritası Meis'tir (yalnız testlerde kullanılır). Paket biçiminin kurulum ve sürüm kuralları [icerik-paketleri.md](icerik-paketleri.md) içindedir; ölçek kuralları KURALLAR §117–§118'dedir.

Kurallar:

- Haritalar gerçek yerlerdir. Arazi ölçülmüş veridir (Copernicus GLO-30); askeri yapılar uydu görüntüsünden ölçülür ve gerçek ölçekte kurulur. Sivil bina ve yerleşim kurulmaz (AGENTS.md).
- Uydu görüntüsü yalnız ölçüm içindir; pakete ve depoya girmez (`build/` altında kalır).
- Oyun kodunda haritaya özel satır yazılmaz. Haritaya özel her şey pakette (`map.json`, `locales`) veya harita ayar dosyasındadır.

## Kısa yol

Gerekenler: Python 3.10+, `numpy`, `rasterio`, `Pillow` (depoda `build/girit-deps` kullanılıyorsa `PYTHONPATH=build/girit-deps`). `<id>` haritanın kimliğidir (küçük harf, rakam, alt çizgi).

| # | Adım | Komut / dosya | Çıktı |
| --- | --- | --- | --- |
| 1 | Bölgeyi ve ölçeği seç | `tools/maps/<id>.json` yaz | harita ayar dosyası |
| 2 | Yüksekliği üret | `python tools/map/dem.py tools/maps/<id>.json` | `<docs>/<id>-height.png`, `<id>-relief.png` |
| 3 | Paket iskeletini kur | `content/<id>_v1/` altında `manifest.json`, `map.json`, `vegetation.json`, `credits.txt`, `locales/`, `preview.png` | paket klasörü |
| 4 | Araziyi pişir | `python tools/map/terrain.py tools/maps/<id>.json` | `<paket>/terrain.bin` |
| 5 | Üsleri ölç | `python tools/base/imagery.py fetch / locate / rectify` | `build/base-imagery/<ad>_frame.jpg` |
| 6 | Üs yerleşimini yaz | `tools/base/layouts/<id>/<üs>.json`, sonra `imagery.py overlay` ile denetle | yerleşim dosyası |
| 7 | Yerleşimi pakete işle | `python tools/base/layout.py apply tools/maps/<id>.json` | `map.json › air_bases` |
| 8 | Mühürle | `python tools/content_pack.py seal content/<id>_v1` | manifest özetleri |
| 9 | Görev paketi yaz | `content/<id>_recon_v1/` (serbest uçuş), isteğe bağlı taarruz paketi | görev paketleri |
| 10 | Sına | `tests/test_content_packages.gd`, haritaya özel test | geçen testler |

`map.json`, arazi veya çeviri değişince harita paketi **ve ona bağlı görev paketleri** yeniden mühürlenir.

## 1. Harita ayar dosyası (`tools/maps/<id>.json`)

Bütün araçlar ölçüleri buradan okur. Örnekler: [girit.json](../tools/maps/girit.json), [meis.json](../tools/maps/meis.json).

| Alan | Anlamı | Girit | Meis |
| --- | --- | --- | --- |
| `id` | Harita kimliği | `girit` | `meis` |
| `package` | Paket klasörü | `content/girit_v2` | `tests/fixtures/content/meis_v1` |
| `unit_m` | Bir oyun biriminin metre karşılığı (1–100) | 10 | 5 |
| `projection` | Yerel metrik izdüşüm (`tmerc`); `lat_0`, `lon_0` haritanın ortasına yakın seçilir | 35,26 / 24,90 | 36,14 / 29,58 |
| `origin_m` | Haritanın **kuzeybatı** köşesi, izdüşüm merkezine göre metre: [doğu, kuzey] | [-153600, 61440] | [-7680, 7680] |
| `size_units` | Harita boyu, oyun birimi: [en, boy] | [30720, 12288] | [3072, 3072] |
| `docs` | Yükseklik ve kabartma resimlerinin klasörü | `docs/girit` | `build/maps/meis` |
| `peak_m` | En yüksek noktanın beklenen aralığı (yanlış bölge seçimini yakalar; isteğe bağlı) | [2440, 2460] | [600, 1400] |
| `surface` | Zemin görünümü: `sand_below_m` (kum kuşağı), `rock_slope` [eşik, çarpan], `rock_height_m` [başlangıç, geçiş], `ramp_m` ve aynı uzunlukta `tone` (yüksekliğe göre renk); varsa `paint` rengi ve kayayı `tools/map/paint.py` ile yeniden boyar (yeşil/kuru lekeler, KURALLAR §139; kurak ada için `paint.bare` ve `paint.stone`, §213); isteğe bağlı `peaks` zirveleri yükseltir (`peaks.py`), kök düzeydeki `forests` orman kümelerini tanımlar (`forests.py`; sıra: peaks → forests → paint → mühür, §140) | yaz tonu (KURALLAR §107) | aynı ton |
| `base_layouts` | Hava üssü yerleşim dosyaları, `map.json › air_bases` sırasıyla | 3 üs | 1 pist |

Boyut ve ölçek seçimi:

- Oyun araziyi her zaman **3 birim** aralıkla okur. Bir arazi örneği `3 × unit_m` metredir: 10 m/birimde 30 m (kaynak verinin kendi çözünürlüğü), 5 m/birimde 15 m (kaynak 30 m olduğu için ara değerle yumuşar, ayrıntı artmaz).
- `size_units` her eksende **3072'nin katı** olmalıdır (1024 örnek). En çok 16384 örnek/eksen ve toplam 50.331.648 örnek; kara içeren en çok 160 bölge (512 × 512 örnek).
- Gerçek boy = `size_units × unit_m`. Girit 307 × 123 km, Meis 15,4 × 15,4 km.
- `origin_m` = [−en_m / 2, +boy_m / 2] seçilirse izdüşüm merkezi haritanın ortasına düşer.
- Küçük `unit_m` yapıları büyük gösterir ama uçak gerçekte daha yavaş uçmuş olur (hız birim/sn'dir, §117); büyük adalarda 10, tek ada veya tek üs haritalarında 5 uygun başlangıçtır.
- Yükseklik 16 bit saklanır: en çok 3.276 m.

## 2–4. Arazi

`dem.py` bölgenin değdiği Copernicus GLO-30 karolarını hesaplar, eksikleri `build/<id>-dem/` altına indirir (tamamı deniz olan karo yayımlanmaz, deniz sayılır), yerel izdüşüme çevirir ve yükseklik resmini yazar. `terrain.py` bu resimden `terrain.bin` üretir: yükseklik (`metre / unit_m`), eğim ve yüksekliğe göre kum/çimen/kaya dağılımı, renk tonu ve kıyı uzaklığı.

Paketin `map.json` dosyasında `base.island` varsa (Girit) kurgusal üs adası denize eklenir; ölçülmüş karaya dokunmaz (KURALLAR §109). Gerçek bir pistte üs kurulacaksa `island` verilmez.

Denetim: Girit için iki araç da depodaki dosyalarla **bayt bayt aynı** çıktıyı verir (`git status` temiz kalır). Yeni haritada `<id>-relief.png` resmine bakın: kıyılar ve dağlar yerinde mi.

## 3. Paket dosyaları

`manifest.json` başlangıcı: `{"schema": 1, "kind": "map", "id": "<id>", "version": 1, "files": {}}`; özetleri `seal` yazar. `preview.png` için önce kabartma resmi kopyalanabilir; sonra inceleme sahnesinden ekran görüntüsü alınır.

### `map.json`

Koordinatlar oyun birimidir; başlangıç kuzeybatı köşe, x doğuya, y güneye artar. Yön derecedir: 0 kuzey, 90 doğu.

| Alan | Zorunlu | Değer | Not |
| --- | --- | --- | --- |
| `entry` | evet | [x, y] tam sayı | Havada başlayan görevlerin başlangıç noktası |
| `seed` | evet | pozitif tam sayı | Haritanın rastgelelik tohumu |
| `unit_m` | gerçek yer haritasında evet | 1–100 | Ayar dosyasındakiyle aynı olmalı (§117) |
| `visual_scale` | hayır | 0,2–3 | Haritanın görsel büyütme payı: araç, gemi ve üs ayrıntıları bununla çarpılır (KURALLAR §211). Hedeflerin uçağa göre Girit'teki boyda kalması için `unit_m / 10`; üslerin `scale` değeri de aynı oranda yazılır |
| `views` | hayır | en çok 20 bakış | İnceleme sahnesinin hazır bakışları; aşağıda |
| `base` | hayır | `position` [x, y], `runway_heading_deg` 0–360 | İHA ana üssü; `island` yalnız arazi üreticisi içindir |
| `naval_bases` | hayır | en çok 8 yer | `piers`, `ships`, `buildings` (KURALLAR §110) |
| `air_bases` | hayır | en çok 4 yer | `layout.py apply` yazar; elle düzenlenmez (KURALLAR §112) |
| `endurance_scale` | hayır | 0,5–10 | Verilmezse haritanın boyundan türer (§117) |

`views` öğesi: `{"id", "at"?, "distance", "pitch_deg", "yaw_deg"}`. `at` verilirse odak o noktadır; verilmezse kimliği aynı olan yer işaretidir: `base`, hava üssü kimlikleri (ilk pistin ortası) ve bitki korularının adları. `distance` 35–60.000 birim, `pitch_deg` 5–88, `yaw_deg` −360–360. İlk bakış genel görünümdür ve paket önizlemesinde kullanılır. `views` yoksa haritanın tamamını gösteren tek bakış üretilir. Düğme adları `locales/<dil>.json › views › <id>` içindedir.

`naval_bases` öğeleri: iskele `{"at", "heading_deg", "length_m", "width_m", "kind": pier|breakwater}`; gemi `{"at", "heading_deg", "length_m", "class": frigate|destroyer|corvette|patrol|supply}`; bina `{"at", "heading_deg", "kind": warehouse|office|hangar|tank|helipad|tower|crane, "size_m": [en, boy, yükseklik]}`. Konumlar tam sayıdır; bir yerde en çok 96 parça.

### Diğer dosyalar

| Dosya | İçerik |
| --- | --- |
| `vegetation.json` | `seed`, `density` (0,1–1,5); isteğe bağlı kuşak kuralları `terrain_defaults.json › vegetation` üzerine yazılır (KURALLAR §106). Haritaya özel yerler buraya yazılır: `palm_groves` (hurmalık: `id`, harita ortasına göre `at`, `radius`, `count`, `max_m`). ve `landmarks` (bakış hedefi: `shore`, `olive`, `pine`, `oak` → harita ortasına göre nokta; aynı adlı bakış o noktaya en yakın örneğe odaklanır, verilmezse harita ortasına en yakın olana). Kuşak yükseklikleri metredir ve her ölçekte doğru uygulanır |
| `locales/tr.json`, `en.json` | `name` (harita adı; menü ve başlıklarda kullanılır), isteğe bağlı `views` |
| `credits.txt` | Veri kaynağı ve kullanım koşulu (Copernicus metni Girit'teki gibi) |

## 5–7. Üsleri ölçmek

Yöntem: görüntü **pist çerçevesine** çevrilir (u pist boyunca, v sağa, metre). Yerleşim bu çerçevede metreyle yazılır; araç harita koordinatına çevirir. Böylece ölçüler haritanın ölçeğinden bağımsızdır.

1. `imagery.py fetch <ad> <z> <kuzey> <batı> <güney> <doğu>`: bölgenin görüntüsü (z 16–17 yeterlidir).
2. `imagery.py locate <ayar> <enlem> <boylam>`: pistin yaklaşık harita koordinatı.
3. `imagery.py rectify <ayar> <ad> "[x1,y1]" "[x2,y2]" u0 u1 v0 v1 <piksel/metre>`: iki uç noktaya göre çerçeve. İlk denemede uçlar kabaca verilir; ızgaradan pistin gerçek uçları okunur, uçlar düzeltilip yeniden çalıştırılır. Doğru olduğunda pist ekseni v = 0, birinci uç u = 0 çizgisindedir.
4. Yerleşim dosyası yazılır, `imagery.py overlay <ayar> <ad> <yerleşim>` ile görüntünün üstüne çizilir; kaplamalar örtüşene kadar düzeltilir.
5. `layout.py apply <ayar>` yerleşimleri `map.json › air_bases` içine yazar; `layout.py check <ayar>` paketle yerleşimlerin aynı olduğunu doğrular.

### Yerleşim dosyası (`tools/base/layouts/<id>/<üs>.json`)

Örnekler: [souda_ab.json](../tools/base/layouts/girit/souda_ab.json) (sığınak, bina, uçak), [meis_airfield.json](../tools/base/layouts/meis/meis_airfield.json) (yalnız pist).

| Alan | Değer |
| --- | --- |
| `id` | Üs kimliği |
| `thresholds` | Pistin iki ucu, **harita birimi**: [[x1, y1], [x2, y2]]; çerçeveyi tanımlar |
| `runways` | `{"from_m", "to_m", "width_m" 15–80, "overrun_m" [baş, son]}` |
| `taxiways` | `{"width_m" 5–80, "points_m": [[u, v], ...]}` |
| `aprons`, `clear` | Çokgenler: [[u, v], ...]; `clear` yalnız bitki temizliğidir |
| `shelter_size_m`, `shelters_m` | Sığınak boyu [en, boy, yükseklik] ve merkezleri; kapı en yakın halka taksi yoluna bakar |
| `shelter_loops`, `spur` | Sığınakların bağlandığı taksi yolu sıraları; kısa bağlantı yolu `{"width_m", "max_m"}` |
| `buildings` | `{"kind": warehouse|office|hangar|tank|tower, "at_m", "size_m", "turn_deg"}` |
| `aircraft` | Park halindeki uçak: `{"at_m", "facing": [du, dv]}` |

Gerçekte onlarca olan parçalar (sığınak, uçak) birebir kopyalanmaz; oynanışa yetecek sayıya indirilir (Suda: 28 yerine 5 sığınak; KURALLAR §115).

## 9. Görev paketi (`mission.json`)

| Alan | Değer |
| --- | --- |
| `map_id`, `map_version` | Bağlı harita ve sürümü; harita sürümü değişince güncellenir |
| `mode` | `free_flight` (hedefsiz, puansız), `route` (1–8 nokta `points`), `strike` (taarruz) |
| `start` | `"base"`: haritanın üssünden yerden kalkış (`map.json › base` gerekir); verilmezse havada, `entry` noktasında |
| `targets` | Yalnız `strike`: `{"id", "target_id", "part", "along"?}`; en çok 96 |
| `reward_multiplier` | Yalnız `strike`: 0,1–10 |

`part` haritadaki bir üs parçasını gösterir: `<üs kimliği>/<liste>/<sıra>` (liste: `runways`, `shelters`, `buildings`, `aircraft`, `piers`, `ships`; sıra 0'dan başlar). Pistte `along` (0–1) eksen üzerindeki noktadır. `target_id` çekirdek oyundaki bir hedef türüdür (`data/ground_targets.json › base_*`; boyları metredir, her ölçekte aynı gerçek boyda görünür). Taarruz harekâtında hasar paket kimliğiyle saklanır ve süre sınırı yoktur (KURALLAR §115).

Çeviri: `locales/<dil>.json` içinde `name` ve `description`.

Sıra: paket görevleri kimlik sırasıyla dizilir. Eğitim bitince ilk paket görevi önerilir; ana menüdeki serbest uçuş tek haritayı doğrudan, birden çok haritayı seçim penceresiyle açar. Serbest uçuşun önce gelmesi için kimlikler buna göre seçilir (`girit_recon` < `girit_strike`).

## 10. Sınama

- `python tools/base/layout.py check tools/maps/<id>.json`
- `godot --headless --path . --script tests/test_content_packages.gd` (paket kuralları)
- `godot --headless --path . --script tests/test_trial_map.gd` (farklı ölçekte harita: yükleme, inceleme sahnesi, görev sahnesi). Yeni harita için bu test kopyalanıp beklenen değerler (bölge sayısı, zirve, pist boyu) değiştirilir.
- Görsel denetim: ana menü › serbest uçuş veya Görev Merkezi › haritanın serbest uçuş görevi.

## Bilinen sınırlar

- Arazi örnek aralığı 3 birimdir; `unit_m` 10'dan küçükse arazi ayrıntısı artmaz.
- Ağaç, İHA ve ana üs modeli boyları ile uçuş yükseklik kademeleri ölçeğe bağlı değildir (§117). Ağaçlar birimle tanımlıdır ve abartılıdır; küçük `unit_m` haritasında gerçek yapılara göre daha küçük görünür.
- Varsayılan nem eğimi (batı ve kuzey daha nemli) Girit'e göre ayarlıdır; başka iklimde paketin `vegetation.json › moisture` alanıyla değiştirilir.
- Ana menüdeki serbest uçuş, tek harita kuruluysa onu doğrudan açar; birden çok harita varsa önizlemeli seçim penceresi açılır (KURALLAR §119). Eğitim sonrası öneri kimlik sırasıyla **ilk** paket görevidir.
- Deniz üslerinin ölçüm aracı yoktur; `naval_bases` elle yazılır.
