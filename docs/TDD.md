# Air Force Commander — Technical Design Document

**Sürüm:** 0.1 | **Tarih:** 2 Aralık 2026 | **Durum:** Önerilen teknik mimari; henüz uygulanmadı

## 1. Teknoloji
Godot 4.x, GDScript, Windows PC, Git, JSON. Godot editörü temel araçtır; VS Code isteğe bağlıdır. Kesin Godot alt sürümü kurulumda seçilip sabitlenir. Harici sunucu veya veri tabanı yoktur. Mobil dışa aktarma daha sonra doğrulanacaktır. İlk prototipte üçüncü taraf eklenti zorunlu değildir. Geliştirme aracı (9 Aralık 2026, kullanıcı onaylı): **Blender 5.3** yalnızca uçak modellerini betikle üretmek için kullanılır; oyun çalışırken gerekmez.

## 2. Mimari ilkeler
- Sahne, arayüz, oyun kuralları ve veri kataloglarını ayır.
- Gerçek teknik referans verilerini oyun parametrelerinden ayrı tut; gerçek sistem performansını simüle etme.
- Küçük modüller, açık sorumluluklar, az sayıda global singleton.
- UI doğrudan oyun durumunu değiştirmesin; komutlar ve sinyaller kullanılsın.
- Tekrarlanabilir testler için seed ve olay kaydı; grafik animasyonu sonuç üretmesin.

## 3. Önerilen dizin yapısı
```
project.godot
scenes/
  main/  preparation/  mission/  results/  base/
  entities/  ui/
scripts/
  core/  entities/  systems/  ui/  data/
data/
  aircraft.json  munitions.json  ground_targets.json
  air_defense.json  weather.json  maps.json  missions.json
  game_settings.json
assets/
  maps/  sprites/  effects/  audio/  fonts/
  models/aircraft/     # Blender betiğinin ürettiği .glb dosyaları
tools/
  blender/             # model üreten Blender betikleri (kaynak bunlardır)
tests/
docs/
```
Godot tarafından üretilen `.godot/` önbelleği Git dışında tutulur. Kaynak varlıklar ve lisans kayıtları sürümlenir. Belgeler proje kökünde veya docs altında tek kanonik kopya olarak tutulur.

## 4. Sahne ve bileşenler
| Bileşen | Sorumluluk |
|---|---|
| MainMenu / Preparation / Results | Ekran akışı ve kullanıcı girişleri |
| MissionScene (Node2D) | Görev nesneleri ve yaşam döngüsü |
| MapView / Camera2D | Harita, pan, zoom ve sınırlar |
| Aircraft (Node2D) | Sprite, seçim, hareket ve durum |
| GroundObject (Node2D) | Can ve görsel durum |
| HUD (CanvasLayer / Control) | Zaman, seçili araç, görev bilgisi |
| MissionController | Görev durumu, başlangıç ve bitiş |
| CatalogLoader | JSON okuma, doğrulama, kimlik çözümleme |
| GameClock | Duraklatma ve oyun zamanı |
| RandomService | Seed ve oyun rastgeleliği |
| Equipment / Weather / Defense systems | Soyut oyun kuralları; ihtiyaç oldukça eklenir |
| SaveService | Sonraki aşamada kalıcı kayıt |

Manager sınıflarının tümünü ilk gün oluşturmak gerekmez. Godot sinyalleri ile seçim, durum değişimi, görev bitişi ve UI güncellemesi ayrıştırılır.

## 5. Veri modeli
Katalog tanımı (değişmez şablon) ile görev örneği (değişebilir durum) ayrıdır. Tüm kimlikler benzersiz string; dosyalarda schema_version bulunur.

| Katalog | Önerilen alanlar |
|---|---|
| aircraft | id, display_name, sprite_id, game_stats, equipment_ids |
| munitions | id, display_name, class, game_stats, effect_id |
| ground_targets | id, display_name, sprite_id, max_hp, visual_states |
| air_defense | id, display_name, sprite_id, game_difficulty, status |
| weather | id, display_name, visual_effect, difficulty_level |
| maps | id, asset_path, world_size, spawn_points |
| missions | id, map_id, aircraft_id, object_ids, objective_id, weather_id |
| game_settings | schema_version, locale (varsayılan dil), languages (seçilebilir diller), time_modes, input_settings |

Oyun değerleri boyutsuz veya kurgusal birimlerle tutulur. Gerçek koordinat, balistik ve gerçek angajman verileri yoktur. Zorunlu alan, tip, aralık, referans bütünlüğü ve varlık yolu doğrulanır. Geçersiz veri anlaşılır hata verir; sessiz varsayım yapılmaz.

## 6. Durum ve zaman
Araç durumları: READY, MOVING, ON_MISSION, RETURNING, MAINTENANCE, DISABLED. Görev durumları: PREPARING, RUNNING, PAUSED, COMPLETED, FAILED. Geçişler tek sorumlu bileşen tarafından doğrulanır. Oyun zamanı ile UI zamanı ayrıdır; duraklatmada UI kullanılabilir. Hareket kare hızından bağımsız olmalı; zaman çarpanı iki kez uygulanmamalıdır. Hızlandırılmış zaman ve düşük FPS ayrıca test edilir.

## 7. Giriş ve grafik
InputMap üzerinden select, move, pan, zoom, pause eylemleri tanımlanır. Ekran koordinatları dünya koordinatlarına dönüştürülür. UI üstündeki tıklamalar harita komutu üretmez. Önerilen 1280×720 tasarım çözünürlüğü, esnek Control yerleşimi ve 2048×2048 oyun alanı; bunlar testle değişebilir. Sprite yönü ve animasyonlar oyun durumundan beslenir. Mobil için fareye özel mantık yerine giriş adaptörü kullanılır.

## 8. Rastgelelik ve test edilebilirlik
Godot RandomNumberGenerator ile görev seed'i saklanır. Görsel rastgelelik ayrı akış kullanır. Aynı sürüm, aynı başlangıç durumu ve aynı komut dizisinde sonuçların tekrar üretilebilirliği test edilir. Olay kaydı: oyun zamanı, nesne kimliği, olay türü ve sonuç. Gerçek askeri doğruluk hedeflenmez.

## 9. Kayıt ve hata yönetimi
Prototipte ayarlar ve son görev özeti isteğe bağlı yerel JSON olarak user:// altında tutulur. Kalıcı filo sürümünde save_version, kredi, filo örnekleri ve görev geçmişi eklenir. Geçici dosya ve güvenli değiştirme yaklaşımıyla kayıt bozulması azaltılır; bozuk kayıt için anlaşılır hata ve yeni oyun seçeneği sağlanır. Kataloglar kayıt dosyasından ayrıdır.

**Görev kaydı (2.0 SAVE-01, 8 Aralık 2026):** Süren görev tek yuvaya, kariyer kaydının yanındaki ayrı dosyaya yazılır (`user://mission_save.json`; `scripts/core/mission_save_service.gd`). Dosya `save_version`, oyun sürümü, oyun verisinin özeti (`data/` dosyalarının SHA-256'sı), özet kartı, görev kurulumu (`setup`) ve oyun durumu (`state`) taşır. Durumu olan her sınıf kendi `to_save()` / `from_save()` çiftini sağlar (uçak, hedef, hava savunma, saat, zar akışları, sis, yoldaki mühimmat, sorti listesi, yükseklik); görev sahnesi bunları `capture()` / `restore_state()` ile toplar. Yükleme: sahne kayıttaki kurulumla (aynı seed) baştan kurulur, sonra durum üstüne yazılır; görev duraklatılmış açılır ve yükleme sırasında ses çalmaz. Görüntüden türeyen değerler (menzil halkası çarpanı, duman, kamera) kaydedilmez, durumdan yeniden üretilir. Sürüm ya da veri özeti tutmuyorsa kayıt yüklenmez (`read()` durumu: `none`, `ok`, `corrupt`, `version`, `catalog`). Kayıt yalnız görev sürerken ve uçak ayaktayken alınır; görev bitince dosya silinir. Kariyer kaydı yalnız görev sonunda değişir. Ölçüt eşdeğerliktir: kaydet → yükle → oynat, kesintisiz oynatmayla birebir aynı durumu verir (`tests/test_mission_save.gd`). Ondalık sayılar dosyada `"f64:<tam sayı>"` biçiminde (64 bitlik karşılık) durur; servis yazarken ve okurken çevirir. Ekranlar kaydı doğrudan okumaz: `scripts/core/suspended_mission.gd` kaydın durumunu (`check()`), kapalı işlemlerin gerekçesini (`block_reason()`), kart metnini (`describe()`) ve sahneyi açmadan bırakmayı (`abandon()`, `FleetRules.apply_mission_result` ile) sağlar (SAVE-02). Otomatik kayıt (SAVE-03) görev sahnesinin `_process` döngüsünde, oyun adımlarından sonra `autosave_if_due()` ile alınır; oyun adımının (`_advance`) içinde disk işlemi yoktur.

## 10. Test ve kalite
- Katalog: eksik alan, yanlış tip, tekrarlı ID, geçersiz referans.
- Harita: sınırlar, zoom, ekran-dünya dönüşümü, UI tıklama izolasyonu.
- Araç: seçim, hareket, durum geçişleri, devre dışı nesne kontrolü.
- Görev: başarı, başarısızlık, tekrar başlatma, duraklatma.
- Rastgelelik: sabit seed ve sınır değerleri; sonuçlar geçerli aralıkta.
- Performans: referans PC belirlendikten sonra ölçüm; 60 FPS hedefi öneridir, garanti değildir.
- Dağıtım: temiz Windows ortamında başlatma, çevrimdışı çalışma, varlıkların paketlenmesi.
- Paketleme (1.6): `godot --headless --export-release "Windows Desktop" build/windows/AirForceCommander.exe`. Eklentinin yalnızca çalışma dosyaları pakete girer; DLL exe'nin yanında durur ve Terrain3D lisans metni (MIT) pakete elle eklenir (`Terrain3D_LICENSE.txt`). Arazi dokuları içe aktarılmaz (`importer="keep"`), dosya olarak okunur.

## 11. AI geliştirme protokolü
Her görev öncesi GDD, TDD ve ROADMAP okunur. AI yalnızca ilgili modülü değiştirir; yeni bağımlılık veya kapsam değişikliği için onay ister. Değişiklik özeti, etkilenen dosyalar, test adımları ve bilinen eksikler sunulur. Test edilmemiş kod çalışıyor diye raporlanmaz. Küçük Git commit'leri ve sürüm etiketleri kullanılır. Gizli anahtarlar veya kişisel dosyalar depoya eklenmez.

## 12. Açık teknik kararlar
Kesin Godot sürümü, test framework seçimi, hedef donanım, sprite kaynakları, lisanslar, nihai kayıt şeması ve mobil paketleme doğrulanmadı. İlk aşamada yalnızca gerekli bileşenler uygulanır.

## 13. 3D mimarisi (4 Aralık 2026)
**İlke: kurallar görüntüden bağımsızdır.** Uçuş, savaş, savunma, sis, görev, filo ve kayıt kodu aynen kullanılır; 3D sahne yalnızca durumu okuyup gösterir ve oyuncu komutlarını iletir.

- Oyun mantığı harita düzleminde 2D koordinatla çalışır (görünmez Node2D nesneleri). 3D karşılığı: 2D `(x, y)` → 3D `(x, yükseklik, y)`; 2D dönüş `r` → 3D `rotation.y = -r`.
- Yükseklik mantık tarafının yeni durumudur (görüntüde tutulmaz). Arazi yüksekliği ve görüş hattı tek bir arazi modelinden okunur; savunma, sensör ve atış aynı modeli sorar.
- Görev sahnesi `scenes/mission/mission_scene.tscn`: mantık `scripts/core/mission_scene.gd` içindedir (çizim yapmaz), görüntü ve fare komutları ondan türeyen `mission_scene_3d.gd` içindedir. Mühimmatın varışını bekleyen ses ve patlamalar `delay_queue.gd` ile zamanlanır. 2D görünüm 1.5'te kaldırıldı; aşağıdaki §4'teki MapView/Camera2D satırı ve sprite alanları tarih kaydıdır.
- Yükseklik: `scripts/systems/altitude_system.gd`. Görünüm: `scripts/view3d/`. Ayarlar: `data/view3d.json`. Eklenti veya dokular yoksa görev açılmaz, hata gösterilir. Ada, nehir, sırt ve ağaç yerleri `scripts/view3d/map_layout.gd` içinde harita seed'inden üretilir.
- Çizici: Forward+. Arazi: **Terrain3D 1.1.0** eklentisi (GDExtension, MIT), `addons/terrain_3d/`, Git dışında; yeni bir bilgisayarda aynı sürüm elle kurulur.
- Terrain3D araziyi 256 hücrelik bölgelerle kurar. `terrain_builder.gd` › `_maps` yükseklik, doku ve renk resimlerini bu boyun katına tamamlar; artan şerit haritanın en yakın kenar pikselini alır. Tamamlanmazsa şerit yükseklik 0'da (deniz seviyesinde) kalır ve harita sınırında köpük çizgisi görünür.
- Taarruz görünümü: `target_models.gd` ve `ground_target_view.gd` (hedef ve hasar), `effects_3d.gd` (mühimmat, patlama, duman), `ground_ring.gd` (menzil ve sensör alanı). Atış sonucu kurallarda anında belirlenir; görüntü mühimmatın varışını bekler.
- Görev içi hangar: `scripts/systems/sortie_roster.gd` (seçilebilirlik ve bırakılan uçaklar), `scripts/ui/hangar_panel.gd` (yalnız sinyal yayar); komut `mission_scene.gd` › `request_hangar`.
- Görüş kuralları: `scripts/systems/sight_rules.gd`. `AirDefenseSystem.detector`, `CombatSystem.sight` ve gösterge panelindeki `sight` görev sahnesinde buna bağlanır; bağlanmazsa (birim testleri) yalnızca mesafe kuralı uygulanır.
- Keşif (1.4): `FogSystem.sight` görev sahnesinde `SightRules`'a bağlanır. Örtü `fog_view_3d.gd` + `fog_3d.gdshader`: araziyi izleyen sabit ağ, sis karelerini tek kanallı resimden okur; derinlik yazmadığı için halkalar ve görüş örtüsü üstünde kalır.
- Hava görünümü: `weather_3d.gd` (`world_3d.gd`'nin gökyüzü, ortam ve güneşini ayarlar; yağmur sabit seed'li GPU parçacığıdır). Kanat altı: uçak modellerindeki `Station*` düğümleri, `aircraft_view.gd` kalan mühimmata göre gösterir.
- Büyütülmüş harita: `scripts/view3d/map_variant.gd` harita ve görev verisinin kaydırılmış kopyasını üretir (veri dosyaları değişmez). Savunma görünümü `defense_view.gd`, görüş örtüsü `coverage_view.gd`.
- Harita ölçeği: `scripts/data/map_scale.gd`; `CatalogLoader.load_all` haritalar doğrulandıktan sonra `scale` verilen haritayı ve o haritadaki görevleri yerinde ölçekler (görev denetimi ölçeklenmiş değerlerle yapılır). `terrain_model.gd` örnek aralığını aynı ölçekle çarpar. Test: `tests/test_coast_map.gd`.
- Hareketli hedef (2.0 HARİTA-04): devriye `GroundObject`'e taşındı (`set_patrol`, `patrol_step`, `is_moving`, `get_heading`); `AirDefense` bunu miras alır. `mission_scene.gd` hareketli yer nesnelerini `_moving_objects` listesinde tutar ve her adımda savunma sisteminden sonra ilerletir. 3D'de `GroundTargetView.setup_motion` modeli hedefin konumuna ve yönüne bağlar; köprü `span_gap` ile iki yakanın en yüksek noktalarını birleştiren yöne döner. Yeni biçimler (`bridge`, `airfield`, `ship`, `convoy`) `target_models.gd` içinde.
- Hedeflerin net görünmesi (KURALLAR §66): `quality.gd` kalite kademesine göre `msaa_3d` ve `screen_space_aa` (SMAA) ayarlar. `overlay_clearing.gd` + `overlay_clear.gdshader`: görüş örtüsü (`coverage_view.gd`) ve sensör yelpazesi (`sensor_rays.gd`) bu gölgelendiriciyi kullanır; sahne her karede görünen hedeflerin ekran konumlarını (`SCREEN_UV` oranında) verir, örtü orada saydamlaşır. `world_labels.gd` başka hedefin yazısını saldırılan hedefin model kutusunda gizler. Saldırı kamerası `camera_rig.gd` › `_attack_fov` (ayarlar `chase_camera.attack`). Hedef vurgusu `target_highlight.gdshader`: `GroundTargetView.add_highlight` modelin her parçasının `material_overlay`'ine verir (toplamalı, derinlik yazmaz).
- Başarım: ağaçlar 384 birimlik gruplara ayrılır (görünmeyen çizilmez); arazi hesabı yalnızca yakındaki sırt ve nehir parçalarını dener. 4 Aralık 2026 ölçümü (büyük harita, 2. görev): yükleme ~4 sn, 1280×720'de ~78 FPS, 1920×1080'de ~46 FPS.
- Uçak modelleri: `scripts/view3d/aircraft/` (kodla üretilen ağlar). Ağaçlar MultiMesh, su özel gölgelendirici.
- Blender modeli (2.0 TB2, 9 Aralık 2026): TB2 gövdesi `tools/blender/tb2_model.py` ile üretilen `assets/models/aircraft/tb2.glb` dosyasından gelir. Üretme: `blender -b --factory-startup -P tools/blender/tb2_model.py -- assets/models/aircraft/tb2.glb`; ardından Godot editörü açılınca (veya `--headless --import`) dosya içe aktarılır. Betik Godot koordinatıyla yazılır (burun -Z, metre); parçaların dönüşümü birimdir ve UV metredir, bu yüzden `skin.gdshader` panel çizgisi ve isabet izi eski modeldeki gibi çalışır. `.glb` içindeki malzeme adları (`skin`, `skin_light`, `camera`, `dark`, `metal`, `rubber`, `glass`) `tb2.gd` › `_build_model` içinde oyunun malzemeleriyle değiştirilir. `Gear` düğümü gövdenin doğrudan çocuğuna taşınır; pervane, istasyonlar, seyir ışıkları ve gövde yazısı Kit ile koddan eklenir. `.glb` yoksa eski kod çizimi (`_build_code`) kullanılır. Fotoğraflar yalnızca ölçü ve biçim referansıdır; oyuna resim eklenmez. TB2-2: betik Cycles ile ortam kapanmasını (AO) köşe rengine pişirir (`bake_ao`; başka parçanın içinde kalan noktalar orta tona çekilir) ve `.glb`'ye `COLOR_0` olarak yazar; `skin.gdshader` › `ao_strength` (varsayılan 0, yalnız TB2'de 1) boyayı bununla koyulaştırır. Bayrak, kokart ve uyarı şeritleri yüzeye oturtulmuş ince ağlardır (`decal`; malzeme `red`, `white`). Kanat altı pilonları modeldedir; `Kit.munition` askısı gizlenir. TB2-3: model kumanda yüzeylerini (`AileronL/R`, `RuddervatorL/R`) ayrı parça olarak ve menteşe uçlarını boş düğüm (`…HingeA/B`) olarak, teker merkezlerini `Spin<ad>` olarak yazar. `tb2.gd` her yüzeyi menteşe noktasında bir pivot düğümüne taşır (içe aktarılan sahneden taşınan düğümde `owner = null`) ve gövde meta verilerine koyar: `controls` (pivot, menteşe ekseni, yön işareti, tür, taraf), `wheels` (pivot, yarıçap), `lights` (çakar/döner ışık düğümleri) ve `smooth_motion`. `aircraft_view.gd` bu meta verileri okur; `smooth_motion` varsa yatış ve yunuslama `_smooth_pose` ile (hız sınırlı, kalkış/iniş duruşu), yüzeyler `_steer_surfaces`, tekerler `_roll_wheels`, ışıklar `_blink` ile sürülür. Ayarlar `view3d.json` › `aircraft_motion`; `mission_scene_3d.gd` bunları `AircraftView.motion` alanına verir. TB2-4 ölçümü (9 Aralık 2026, 1920×1080, aynı sahnede yalnız uçak modeli değiştirilerek, 300 kare ortalaması): takip kamerasında TB2 14,49 ms, ANKA 14,67 ms, Akıncı 14,52 ms, uçaksız 14,37 ms GPU; model ~13.500 yüz, `.glb` ~0,95 MB. Hangar, kart ve görev hazırlığı görselleri `AircraftStage` ile katalogdaki kurucudan çizildiği için modeli kendiliğinden alır.
- 3D deneme sahnesi 1.3 kabul edilince kaldırıldı.
- Ölçüm donanımı: Intel i7-1255U, Intel Iris Xe. Kaldırılan deneme sahnesi 1280×720'de yaklaşık 60 FPS, 1920×1080'de yaklaşık 44 FPS (4 Aralık 2026). Hedef 1080p'de 60 FPS'tir; garanti değildir.

## 14. Arayüz kiti (2.0, 8 Aralık 2026)
Kaynak: `docs/NewDesign/UI_UX_DESIGN_v2.0.md` (§15 tasarım sistemi), analiz `docs/NewDesign/UI-00_RAPOR.md`.
- Konum: `scripts/ui/kit/` (değerler, yazı tipi, ikon, tema, ekran iskeleti) ve `scripts/ui/kit/components/` (bileşenler). Bileşenler yalnız görünüm ve sinyal içerir; oyun durumunu değiştirmez, metinleri çağırandan alır.
- Ölçek: tasarım değerleri 1920×1080 referansıyla `ui_tokens.gd` içinde yazılır; `UiTokens.px(ref)` = ref × 720/1080. Proje tabanı 1280×720, `canvas_items` + `expand` olduğu için 1080p'de belgedeki boyutta görünür. Mantıksal genişlik 1280'in altına inmez; dar düzen (yalnız ikonlu menü, `COMPACT_WIDTH` 1100) yalnızca arayüz ölçeği büyütülürse devreye girer.
- Renkler, yazı boyutları, boşluklar, köşe yarıçapı ve hareket süreleri `ui_tokens.gd` içindedir (görünüm değeridir, oyun değeri değildir; bu yüzden `data/` altında değildir).
- Yazı tipi: `ui_fonts.gd`, sistemdeki Consolas (`SystemFont`; lisans nedeniyle pakete konmaz). Yoksa Cascadia Mono, Courier New, genel monospace.
- İkonlar: `ui_icons.gd` içinde SVG yol metinleri; `Image.load_svg_from_string` ile 2× çizilip önbelleğe alınır. Düğme ikonları beyaz çizilir, temadaki `icon_*_color` ile renklenir. Dış ikon dosyası yoktur.
- Tema: `ui_theme_v2.gd` tek tema nesnesi üretir; eski `ui_theme.gd` küresel kalır, v2 yalnız yeni ekranın köküne (`theme`) atanır. Tür çeşitleri `Kit*` önekiyle adlandırılır (KitPrimary, KitCard, KitTopBar…).
- Bileşenler: `action_button` (çift tıklama kilidi 400 ms, engel gerekçesi ipucu olarak), `status_chip`, `selectable_card` (seçili/üzerinde/engelli, görsel yoksa yer tutucu ikon), `stat_bar` (veri yoksa "—", kapasite dolu uyarı/aşım tehlike rengi), `empty_state`, `toast` (yeni mesaj eskisinin yerini alır), `confirm_dialog` (odak vazgeçte).
- Ekran iskeleti: `screen_shell.gd` = üst şerit (geri, başlık, durum değerleri, eylemler) + sol menü + içerik + alt eylem şeridi. Üst ve alt şerit 72 ref, menü 240 ref (dar düzende 76).
- Geliştirme galerisi: `scenes/ui/dev/ui_gallery.tscn`, oyundan erişilmez; editörde F6 ile açılır. Test: `tests/test_ui_kit.gd` (kontrast ≥ 4.5 / 3, yazı tipi kapsamı, ikonlar, bileşen davranışı, 1280/1680/2240 genişlikte iskelet yerleşimi).
- Ekranlar (2.0): `scripts/ui/screens/`. Ana menü `main_menu.gd` + `scenes/main/main_menu.tscn` (oyunun ana sahnesi); ayarlar katmanı `settings_panel.gd` (mevcut VolumeControl ve QualityControl'ü kullanır, duraklatma menüsünde de kullanılacak). Ortak katman bileşeni `kit/components/overlay_panel.gd` (Esc ve Geri kapatır).
- Eski arayüz (2.0 öncesi menü, üs, hazırlık ve sonuç ekranları, `ui_style` seçeneği) kullanıcı kabulünden sonra kaldırıldı (UI-12). Eski `options.json` içindeki `ui_style` yok sayılır. Görev sahnesi her zaman `ModernHud` kurar; `MissionHud` onun temel sınıfı olarak kalır (tek başına kurulmaz).
- Menü arka planı: `scripts/view3d/menu_hangar.gd`, ayrı dünyalı SubViewport içinde `BaseModel` + filodaki ilk hazır uçak, sahne ışığı ve yavaş salınan kamera. Kalite kademesinin `render_scale`, `glow` ve `shadows` değerlerini kullanır; Düşük kalitede kurulmaz (degrade zemin). Ölçüm (8 Aralık 2026, Iris Xe, Orta): kurulum ~0,3 sn, 1280×720'de ~61 FPS, 1920×1080'de ~58 FPS.
- Test: `tests/test_main_menu.gd` (yeni/geçerli/bozuk kayıt, yeni kariyer onayı, ayarlar, kalite geri dönüşü, yerleşim, ana sahne ve eski `ui_style` ayarı).
- Komuta Merkezi (UI-03): `scripts/ui/screens/command_center.gd` + `scenes/base/command_center.tscn`. `SceneFlow.go_to_base()` Komuta Merkezi'ni açar. "Sonraki Gün" Komuta Merkezi ve Tedarik ve Bakım ekranında `scripts/ui/day_report.gd` › `advance()` (FleetRules.advance_day + kayıt + rapor metni). Ortak sayı biçimi `kit/ui_format.gd`, özet göstergesi `kit/components/kpi_card.gd`. Test: `tests/test_command_center.gd`.
- Hangar (UI-04): `scripts/ui/screens/hangar_screen.gd` + `scenes/base/hangar_screen.tscn`, `SceneFlow.go_to_hangar(uçak, filtre)`. 3D önizleme `scripts/view3d/aircraft_stage.gd` (ayrı dünyalı SubViewport; model katalogdan yeniden kurulur, oyun mantığı çalışmaz; sürükleme/tekerlek olayı önizlemede tüketilir). Kadraj (2.0, 9 Aralık 2026, kullanıcı isteği): kamera uzaklığı modelin köşe noktalarından ve önizlemenin en-boy oranından hesaplanır (`fit_distance`); dönen önizlemede her yükseklik diliminin en uzak yatay yarıçapı çember olarak alınır, bu yüzden kanat uçları her dönüş açısında kadrajda kalır (`FIT_MARGIN` 1,08 pay; `DEFAULT_ZOOM` 1 = tam sığar, tekerlekle 0,5–1,4). Kart görseli dönmediği için yalnız kendi açısında sığdırılır (`fit_any_yaw = false`). Panel boyutu değişince yeniden sığdırılır. Kart görselleri `scripts/view3d/aircraft_thumbnails.gd`: tip başına bir kez saydam zeminde çizilip oyun açık kaldıkça önbellekte tutulur; ekransız çalışmada çizilmez (yer tutucu ikon). Test: `tests/test_hangar_v2.gd`.
- Görev Merkezi (UI-05): `scripts/ui/screens/mission_center.gd` + `scenes/base/mission_center.tscn`, `SceneFlow.go_to_mission_center(görev)`. Kart görselleri `scripts/view3d/mission_maps.gd`: görevin haritası `TerrainModel` yüksekliklerinden gölgeli kabartma olarak çizilir (harita başına bir kez, `WorkerThreadPool` iş parçacığında; sahneye dokunmaz), görev alanı kesilip üs pisti ve görev bölgesi halkası (hedeflerin tam yeri değil) işlenir; oyun açık kaldıkça önbellekte. Süren çizimler statik `_tasks` içinde tutulur: ekrandan çıkış çizimi beklemez, sonraki `MissionMaps` örneği sonucu önbelleğe alır (UI-11). Ekransız çalışmada çizim yapılmaz. Görev derecesi `missions.json` › `grade` (isteğe bağlı, `easy|medium|hard`, katalogda doğrulanır). Test: `tests/test_mission_center.gd`.
- Görev Hazırlığı (UI-06): `scripts/ui/screens/briefing_screen.gd` + `scenes/preparation/briefing_screen.tscn`. `SceneFlow.go_to_preparation(…, origin)` Görev Hazırlığı'nı açar; `origin` geri düğmesinin döneceği ekrandır. Kurallar `LoadoutRules` ve `DifficultyRules`'tan gelir, başlatma `SceneFlow.start_mission` ile eskisiyle aynıdır. 3D önizleme Hangar ile ortak bileşendir: `scripts/ui/kit/components/aircraft_preview.gd`. Test: `tests/test_briefing.gd`. Eski ekran testleri (test_missions, test_save, test_ui) ayrı test ayar dosyası kullanır: kullanıcının arayüz seçimi testleri etkilemez.
- Görev HUD'u (UI-07): `scripts/ui/hud/` — `modern_hud.gd` eski `MissionHud`'dan türer; sinyal bağlantıları, mesajlar, mühimmat seçimi, zaman hızı, görev içi hangar ve görevi bırakma akışı aynen devralınır, yalnız kurulum metotları (`_build_*`, `add_*`) yeni yerleşimi kurar. Eski `InstrumentPanel` gizli veri kaynağı olarak kalır (`speed_kmh`, `altitude`, `heading_deg`, `lock_seconds`, uyarılar). Bileşenler: `hud_style.gd` (renk, ölçü, düğme/panel stili), `value_tape.gd` (hız/irtifa şeridi), `heading_tape.gd` (yön şeridi), `pause_menu.gd` (Esc menüsü; OverlayPanel). HUD-05: modlar `ModernHud.set_mode` (minimal/standard/detailed/cinematic), renk `HudStyle.recolor` (ana renkli yazı, düğme, çerçeve ve şeritler yenilenir), ölçek kökün `scale`/`size`'ı ile (Esc menüsü ölçeklenmez); ayarlar `OptionsService` › `hud_mode`, `hud_color`, `hud_scale`. Tuşlar `InputSetup`: `hud_cycle_mode` (Tab), `hud_toggle_visibility` (B), `hud_toggle_minimap` (N). HUD-06: mini harita sahnenin `RadarScope`'udur (`radius` değişkeni; klasikte 92); yeni HUD görünürlüğünü ve boyunu her karede belirler (`options.json` › `hud_minimap`). Dünya etiketleri `scripts/ui/hud/world_labels.gd`: sahne her karede `_hud.arrange_world_labels(kamera, hedef görünümleri, saldırılan hedef)` çağırır; eski HUD'da boş metot, yeni HUD çakışan Label3D'leri önceliğe göre gizler. HUD-07: `ModernHud.effective_scale()` seçilen ölçeği küçük yazı ekranda `HudStyle.MIN_TEXT_PIXELS` altına inmeyecek şekilde sınırlar; kare süresi ölçümü `tests/bench_hud.gd` (elle, headless olmadan). `mission_scene.gd` `ui_style` yeni ise `ModernHud` kurar; `shows_flight_hud()` yanlışsa 3D sahne içeriden görünümde eski uçuş göstergesini açmaz. Test: `tests/test_modern_hud.gd`.
- Sonuç ve kayıtlar (UI-08): `scripts/ui/screens/debriefing_screen.gd` + `scenes/results/debriefing_screen.tscn` (Görev Sonucu); `SceneFlow.go_to_results` Görev Sonucu'nu açar. Sonuç ekranı `result` sözlüğünü ve kaydı yalnız okur; ödül, hasar, geçmiş ve en iyi puan `mission_scene._apply_to_fleet` → `FleetRules.apply_mission_result` ile bir kez işlenir. `scripts/ui/screens/records_screen.gd` + `scenes/base/records_screen.tscn` (Görev Kayıtları), `SceneFlow.go_to_records(tab_id)`: `history` sekmesi `FleetState.history` (en yeni üstte, filtre, sayfa başına 10 satır; yalnız görünen sayfa çizilir) ve `best_scores`; `stats` sekmesi `RecordsScreen.compute_stats(history, best_scores, catalog)` ile yalnız geçmişten hesaplanır. Test: `tests/test_records.gd`.
- Tedarik ve Bakım (UI-09): `scripts/ui/screens/logistics_screen.gd` + `scenes/base/logistics_screen.tscn`, `SceneFlow.go_to_logistics(tab_id, type_id)`; `tab_id`: `market` | `maintenance`. Sipariş uygunluğu `FleetRules.order_block_reason`, sipariş `FleetRules.order_aircraft` (kural komutu kaydı yeniden doğrular) ve `SaveService.save`; gün ilerletme `DayReport.advance` (Komuta Merkezi ile aynı komut). Kart görselleri `AircraftThumbnails` önbelleğinden (Hangar ile ortak). Bakım ekranı yalnız `repair_days` ve `hp` okur (başlangıç süresi kayıtta yok: ilerleme yüzdesi gösterilmez). Test: `tests/test_logistics.gd`.
- Ayarlar ve hareket (UI-10): `scripts/ui/screens/settings_panel.gd` sekmeli OverlayPanel (`TABS`: audio, display, hud, controls, access); HUD seçenekleri `OptionsService.save_hud_*` ile yazılır, varsayılanlar `HudStyle.DEFAULT_*` (görev HUD'u ile ortak). `OptionsService.load_reduced_motion()` / `save_reduced_motion()` (`options.json` › `reduced_motion`); okuyanlar: `MenuHangar.moving` (ana menü), `AircraftStage.spinning` (AircraftPreview), `Toast` solması, `SceneFlow.uses_transitions()`. Ekran geçişi `scripts/ui/kit/screen_fade.gd`: kökte tek CanvasLayer (`ScreenFade`, katman 120), `SceneFlow.switch_to` yeni arayüzde `ScreenFade.play(tree)` çağırır; koyu örtü `UiTokens.PANEL_SECONDS` içinde solar, `MOUSE_FILTER_IGNORE`, duraklatmada da çalışır. Test: `tests/test_settings.gd`.
- Bütünleşik test (UI-11): `tests/test_ui_matrix.gd` yeni arayüzün 11 ekranını 5 çözünürlükte (720p, 1080p, 1440p, 3440×1440, 4K) görünür alan dışına taşma (ScrollContainer ve `clip_contents` içi hariç), birincil eylemin görünürlüğü ve boyu, açılış klavye odağı ve en küçük yazı boyu için dolaşır; tema renk çiftlerinin WCAG kontrastını, ekran gezintisinin kaydı değiştirmediğini ve ana menüden üsse uçtan uca akışı doğrular. Her yeni arayüz ekranı açılışta bir denetime odak verir (`grab_focus.call_deferred()`). `tests/bench_ui.gd` ekran başına kare süresini ve açılış süresini ölçer (elle, gerçek çizimle). Rapor: `docs/NewDesign/UI-11_RAPOR.md`.
- Dil (L10N-1): oyuncunun gördüğü bütün metinler `data/locales/<dil>.json` içindedir; veri dosyaları yalnız kimlik ve sayı tutar. Görev, uçak, mühimmat, hedef, savunma, hava, harita ve zorluk adları ile görev açıklamaları ve bilgi kartları `data.<tür>.<id>.name|description|summary|rows` anahtarlarıyla (ör. `data.mission.first_sortie.name`; `rows` bir [başlık, değer] listesi), yükseklik kademeleri `data.altitude.<sıra>.name` ile tutulur. `CatalogLoader.load_all()` doğrulamadan sonra `localize()` çağırır: dil `options.json` › `language` (yalnız `game_settings` › `languages` içindeyse), yoksa `game_settings` › `locale`; `Texts` yüklenir ve katalog kayıtlarının `display_name`, `description`, `info_card` alanları doldurulur (ekranlar bu alanları okur). Eksik ad veya görev açıklaması katalog hatasıdır. Ekranlar `Texts.load_locale(catalog.language)` çağırır. `Texts.value(anahtar)` metin olmayan değerleri (bilgi kartı satırları) verir.
- Dil seçimi (L10N-2): diller `en` (varsayılan) ve `tr`. Ayarlar › Görüntü'deki seçim `OptionsService.save_language()` ile saklanır ve `SettingsPanel.language_changed` yayılır; ana menü kendini yeniden açar (katalog yeni dilde yüklenir), Komuta Merkezi `catalog.localize(dil)` çağırıp kendini yeniden açar. `SettingsPanel.reopen_tab` yeni ekranın ayar katmanını aynı sekmede bir kez açık başlatır. Yeni dil eklemek: `data/locales/<dil>.json` + `languages` listesi + her dil dosyasına `language.<dil>` adı; `tests/test_locales.gd` anahtar, biçim argümanı (tür ve sıra) ve satır yapısı eşliğini zorunlu kılar. Hata metinleri: oyuncunun gördüğü başlatma hataları `error.*` anahtarlarında (`ErrorOverlay.data_title()` dil yüklenemediyse İngilizce yedeğe düşer); katalog / kayıt / `view3d.json` doğrulama hataları ve `push_warning` / `push_error` günlükleri kodda İngilizcedir. Pusula kısaltmaları `compass.points` anahtarındadır (kuzeyden saat yönünde sekiz yön; `Texts.compass(açı)`). Testler beklenen metinlerin dilini `OptionsService.forced_language` ile sabitler (oyunda boştur). Uçak adları (L10N-3): `FleetState.from_dict()` uçak ve geçmiş kayıtlarındaki adı `localized_name()` ile seçili dile çevirir; ad, seçilebilir dillerden birinin `fleet.aircraft_name` kalıbına uyuyorsa (`Texts.in_languages()`) numarası korunarak yeniden üretilir, uymuyorsa dokunulmaz. Kayıt biçimi aynıdır; ad bir sonraki kayıtta yeni dilde yazılır.
