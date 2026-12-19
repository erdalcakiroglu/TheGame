# Yerel harita ve görev paketleri

Oyun, başlangıçta kurulu klasörleri tarar. İnternet gerekmez. **Girit haritası ve serbest uçuşu oyunun varsayılan içeriğidir** (kullanıcı kararı, 18 Aralık 2026): her Windows dağıtımı `content/` altındaki bütün paketleri içerir. Paket yapısı, ileride oyuncunun yeni harita ve görevleri indirip kurabilmesi için kuruldu. Gerçek harita ve coğrafi özellikler yalnız gerçekçi görünüm içindir. ZIP dosyaları dağıtım içindir. Oyun doğrudan ZIP açmaz.

| İçerik kaynağı | Konum |
| --- | --- |
| Godot projesi | `res://content/` |
| Windows dağıtımı | `AirForceCommander.exe` yanındaki `content/` |
| Oyuncuya özel kurulum | `user://content/` yani Windows üzerinde `%APPDATA%\Godot\app_userdata\Air Force Commander\content` |

Godot editöründe `content/.gdignore` ham dosyaları içe aktarımdan uzak tutar. Git için `content/.gitattributes` satır sonlarını korur. Windows dışa aktarımı `content/` dizinini EXE’ye gömmez; paketler EXE’nin yanındaki `content/` klasörüne kurulur. Her dağıtımda dışa aktarımdan sonra aşağıdaki adımı çalıştırın.

## Varsayılan içeriği dağıtıma kurma

Proje kökünden Python 3.10 veya üstüyle çalıştırın. Kurulu paketi oynamak için Python gerekmez.

~~~powershell
godot --headless --export-release "Windows Desktop" build/windows/AirForceCommander.exe
python -B tools/content_pack.py bundle content build/windows/content
~~~

`bundle`, `content/` altındaki her paketin özetlerini denetler, ZIP’ini hazırlar ve hedefe kurar. Şu an Girit haritası (`girit_v2`) ve Girit serbest uçuşu (`girit_recon_v2`) kurulur. Tek bir paketi elle hazırlamak için `build` ve `install` komutları da kullanılabilir:

~~~powershell
python -B tools/content_pack.py build content/girit_v2 build/packages
python -B tools/content_pack.py install build/packages/girit_v2.zip build/windows/content
~~~

Oyunu yeniden açın. Ana menüde Girit kısayolu harita paketine bağlıdır. Görev Merkezi’nde uçak seçilebilen serbest uçuş için iki paket ve altı eğitimin tamamlanması gerekir. Bu uçuş puansızdır. Paketler yoksa eğitim ve ana kariyer oynanabilir.

## Yeni içerik hazırlama

Her paketin kendi dizini ve `manifest.json` dosyası vardır. Başlangıç manifesti aşağıdaki gibi olabilir.

~~~json
{"schema": 1, "kind": "mission", "id": "example_flight", "version": 1}
~~~

Kimlik küçük İngilizce harfle başlar. Küçük harf, rakam ve alt çizgi kullanılabilir. En fazla 56 karakterdir. Mevcut bir kimliği farklı bir içerik için kullanmayın. Çekirdek kimlikleri değiştirilemez. Her iki tür için de `locales/tr.json` ve `locales/en.json` gereklidir. Harita metninde `name`, görev metninde `name` ve `description` vardır.

**Harita paketi** için `kind` değeri `map` olur. Örnek dosyalar [Girit haritasında](../content/girit_v2/manifest.json) bulunur.

| Dosya | İçerik |
| --- | --- |
| `map.json` | Başlangıç noktası `entry`, pozitif tamsayı `seed` isteğe bağlı `base` (üs noktası `position`, pist yönü `runway_heading_deg` 0–360; `island` yalnız arazi üreticisi içindir) isteğe bağlı `naval_bases` (en çok 8 yer; `piers`, `ships`, `buildings`; ayrıntı KURALLAR §110) isteğe bağlı `air_bases` (en çok 4 yer; `runways`, `taxiways`, `aprons`, `shelters`, `buildings`, `clear`; konumlar 0,1 birim hassasiyette; ayrıntı KURALLAR §112) ve isteğe bağlı `endurance_scale` (0,5–10, büyük haritada yakıt menzili; KURALLAR §111) |
| `terrain.bin` | GRT2 yükseklik, kontrol, renk ve kıyı verileri |
| `vegetation.json` | Pozitif tamsayı `seed` ve 0,1–1,5 aralığında `density` |
| `preview.png` | En fazla 4096 × 4096 ve 8 MiB önizleme |
| `credits.txt` | Kaynak ve kullanım koşulları |

GRT2 biçiminde örnek aralığı 3 oyun birimidir. Boyutlar 1024’ün katı, en çok 16384 örnek ve toplam 50.331.648 örnektir. 512 × 512 boyutunda en fazla 160 veri bölgesi desteklenir. Koordinat başlangıcı kuzeybatıdır. X doğuya, ikinci bileşen güneye artar. Kaynak Girit verisi ve üretici [arazi rehberinde](girit/README.md) anlatılır. Ana menüdeki serbest uçuş, kimlik sırasına göre ilk kurulu paket haritasını açar; boyut ve hazır bakışlar paketten okunur. Diğer haritalara Görev Merkezi üzerinden erişilir. Gerçek bir yerden yeni harita üretmenin adımları ve bütün alanlar [Harita Rehberi](HARITA_REHBERI.md) içindedir.

**Görev paketi** aynı arazi dosyasını tekrar içermez. [Girit serbest uçuşu](../content/girit_recon_v2/mission.json) bu biçimi kullanır. Aşağıdaki örnek yalnızca biçimi gösterir, oyuna kurulmaz.

~~~json
{"map_id": "example_map", "map_version": 1, "mode": "route", "points": [[300, 600], [900, 800]]}
~~~

Harita paketinde isteğe bağlı `views` inceleme sahnesinin hazır bakışlarıdır (en çok 20; `id`, isteğe bağlı `at`, `distance`, `pitch_deg`, `yaw_deg`; adları `locales › views`). Harita paketinde isteğe bağlı `unit_m` (1–100; bir oyun biriminin metre karşılığı) haritanın ölçeğidir: menziller, üs yapılarının boyu, hedef boyu ve efektler bundan türer (KURALLAR §117). Üssü olan haritada `endurance_scale` verilmezse dayanım çarpanı haritanın boyundan türetilir.

`strike` taarruz harekâtıdır ([Girit Harekâtı](../content/girit_strike_v1/mission.json), KURALLAR §115): `targets` listesindeki her öğe `{"id", "target_id", "part"}` ile haritadaki bir üs parçasına bağlanır (`part` = `<üs>/<liste>/<sıra>`, pistte isteğe bağlı `along` 0–1); `target_id` çekirdek oyundaki bir hedef türü olmalıdır. `part` yerine `parts` (en çok 12 parça) verilirse parçalar tek hedef olur. İsteğe bağlı `ships` listesi devriye gemileridir: `{"id", "target_id", "class" (carrier, frigate, corvette), "speed", "route" (3–16 harita noktası, kapalı döngü)}` (KURALLAR §123). İsteğe bağlı `reward_multiplier` (0,1–10). Hasar, paket kimliğiyle tutulan bölge kaydında kalır.

`free_flight` hedef gerektirmez. İsteğe bağlı `"start": "base"` uçuşu haritanın üssünde, yerde başlatır (haritada `base` olmalıdır); verilmezse uçuş havada başlar. `route` için harita içinde 1–8 ayrı tam sayı koordinatı verilir. Rota görevleri havada başlar ve son noktada biter. Diğer mekanikler için motor desteği gerekir. İlk sürüm mevcut arazi, bitki ve uçuş sistemlerini kullanır. Bir paketten betik veya eklenti yüklenmez.

## Güncelleme ve kayıtlar

1. Yeni sürüm için paket dizinini kopyalayın ve manifestteki pozitif tamsayı `version` değerini artırın.
2. Yalnızca kendi hazırladığınız kaynak klasörde `python tools/content_pack.py seal content/example_flight_v2` çalıştırın. Bu komut dosyaların SHA-256 özetlerini manifeste yazar.
3. `build` ile ZIP hazırlayın, `install` ile kurun. Araç geçici klasörde dosya listesini, boyutları ve özetleri kontrol eder. Aynı sürümün farklı veriyle üzerine yazmaz. Oyun, içerik kurallarını açılışta denetler.
4. Yeni görev mevcut harita sürümünü kullanıyorsa sadece görev ZIP’ini dağıtın. Harita sürümü değişirse o haritaya bağlı görevlerin `map_version` değeri de güncellenmelidir. Eski görevler yeni haritaya kendiliğinden bağlanmaz.
5. Aynı kimlikteki geçerli en yüksek sürüm seçilir. Önceki sürüme dönmek için yeni sürüm dizinini oyun kapalıyken taranan klasörlerin dışına taşıyın.

Uçuş kaydı, çekirdek veri özetinin yanında kullanılan görevin ve haritanın sürüm ve içerik bilgilerini denetler. İlgisiz paketler uçuşu etkilemez. Uyumlu paket bulunamadığında uçuş `.content` uzantısıyla saklanır. Doğru sürüm geri gelince ve etkin kayıt yuvası boşsa otomatik açılır. Birden fazla uyumsuz uçuşta ek dosyalar zaman damgasıyla korunur. Ana kariyer kaydı ayrıdır.

## Test ve kapsam

~~~powershell
godot --headless --path . --script tests/test_content_packages.gd
godot --headless --path . --script tests/test_mission_center.gd
godot --headless --path . --script tests/test_girit.gd
~~~

SHA-256 bozuk veya eksik aktarımı saptar. Paketin yayıncısını doğrulamaz. Bu aşamada yalnızca güvenilen yerel paketleri kullanın. İnternet kataloğu, yayıncı imzası, oyun içinden indirme ve otomatik güncelleme henüz yoktur.
