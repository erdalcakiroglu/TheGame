# UI-00 — Teknik analiz raporu (UI/UX Modernizasyon v2.0)

| Alan | Değer |
|---|---|
| Tarih | 8 Aralık 2026 |
| Kaynak | `docs/NewDesign/UI_UX_DESIGN_v2.0.md` |
| Geri dönüş noktası | Commit `a0bd209` (1.9 işleri; dal `3d-deneme`) |
| Durum | UI-01…UI-06 ve UI-07 HUD-02–04 commit edildi; HUD-05 ve HUD-06 commit edildi; HUD-07 uygulandı (UI-07_HUD-07_RAPOR.md), kullanıcı testi bekliyor |

## Kullanıcı kararları (8 Aralık 2026)

- 1.9 değişiklikleri commit'lendi (`a0bd209`). 50000 başlangıç kredisi ve `project.godot` simge sırası yerel test ayarıdır, commit dışıdır.
- **Oyun dili İngilizce olacak.** Bütün oyun metinleri (menüler, HUD, mesajlar, görev açıklamaları, katalog adları) İngilizceye çevrilir. Dokümanlar ve kullanıcıyla konuşma CLAUDE.md gereği Türkçe kalır (aksi istenmedikçe).
- **Uçaklar değişmez** (modeller, adlar, değerler).
- **Görev ve uçak görselleri oyunun kendi 3D render'larından üretilir.** Mockup'lardaki fotoğraflar kullanılmaz.
- **Font: Consolas.** Consolas Microsoft lisanslıdır, oyunla birlikte dağıtılamaz. Bu yüzden dosya olarak eklenmez; Godot `SystemFont` ile kurulu sistemden okunur. Yoksa sırayla Cascadia Mono, Courier New ve Godot'nun varsayılan fontu kullanılır.
- Varsayılan kabul edilen öneriler (kullanıcı aksini söylemedikçe):
  - ROADMAP'te **2.0 Arayüz modernizasyonu** aşaması; UI-00…UI-11 bu aşamanın iş paketleri. Commit örneği: `2.0 UI-01: …`.
  - İkonlar kodla çizilir. Yeni ikon paketi ve lisans bağımlılığı olmaz.
  - Dosyalar TDD §3'e uygun olarak `scripts/ui/kit/` altında, kodla kurulan bileşenler olarak durur. Testler ekranı açmadan çalışabilir.
  - Pencere tabanı 1280×720 kalır. Tasarım ölçüleri 1080 referansından 2/3 oranında ölçeklenir.
  - Eski/yeni arayüz seçimi UI-02'den itibaren `options.json` üzerinden yapılır. Kayıt formatı değişmez.

## 1. Mevcut UI mimarisi

**Genel yapı**

- **Godot sürümü:** 4.7.2. Pencere tabanı 1280×720; ölçekleme `canvas_items`, oran `expand`. Global autoload yok.
- **Sahneler:** her ekran ayrı bir sahnedir ve sahne dosyaları neredeyse boştur. Arayüz GDScript ile kodda kurulur.
- **Ekran geçişi:** `scripts/core/scene_flow.gd` (menü → üs → hazırlık → görev → sonuç). Ekranlar arası veri sahne özellikleriyle taşınır.
- **Tema:** `scripts/ui/ui_theme.gd` Godot'nun varsayılan temasına global olarak işlenir. Görev içi paneller için `compact()` teması vardır. Özel font ve ikon yoktur.
- **Metinler:** `data/locales/tr.json` dosyasında, `Texts.t()` ile okunur. Katalog adları ve görev açıklamaları `data/*.json` içinde Türkçedir. Bazı hata metinleri kodun içindedir.
- **Ayarlar:** `user://options.json` (ses, kalite, gün saati).
- **Kayıt:** `user://save.json`, sürüm 2. Kayıt yoksa oluşturulur; bozuksa `.bak` yedeği alınıp yeni kayıt açılır (`status`: loaded / new / corrupt).

**Ekranlar ve etkileri**

| Ekran | Eylemler | Veri ve kural kaynağı | Kayda etkisi |
|---|---|---|---|
| Ana menü (`main_menu.gd`) | Üsse Git, Yeni Oyun (onaylı), Çıkış, ses, kalite | `SaveService`, `OptionsService` | Yeni Oyun eski kaydı `.old` yedeğine alıp sıfırlar |
| Üs (`base_screen.gd`) | Sonraki Gün, Uçak Sipariş Et, Göreve Hazırla, Bilgi, geçmiş, en iyi puanlar | `FleetRules.advance_day`, `order_block_reason`, `order_aircraft` | Gün ve sipariş kaydedilir |
| Hazırlık (`preparation_screen.gd`) | Görev, hava, gün saati, zorluk; mühimmat −/+/Doldur/Bilgi; Başlat, Geri | `LoadoutRules` | Kayda yazmaz; yalnızca gün saati seçimi ayar dosyasına yazılır |
| Görev (`mission_hud`, `instrument_panel`, `flight_hud`, `radar_scope`, `hangar_panel`, `target_info_panel`) | Zaman hızı, irtifa, hangar, H yardım, görevi bırak, Esc | Sinyaller: `abandon_requested`, `hangar_requested` | Ödül ve hasar görev biterken `mission_scene._apply_to_fleet` ile bir kez işlenir |
| Sonuç (`results_screen.gd`) | Üsse Dön, Tekrar Dene, Hazırlığa Dön, Ana Menü | Görevden gelen sonuç sözlüğü | Kayda yazmaz; ekranı tekrar açmak ödülü çoğaltmaz |

**Tuş eşlemeleri (InputMap)**

- **Kamera:** pan (WASD ve oklar), zoom (`=`/`−` ve fare tekerleği), V görünüm, F kamerayı sıfırla.
- **Fare:** select (sol tık), move_command (sağ tık).
- **Zaman:** pause (Boşluk), speed_1/2/3 (1/2/3).
- **Uçuş:** Q/E irtifa.
- **Diğer:** H yardım, M ses, F11 tam ekran, C savunma kapsaması, ui_cancel (Esc).

## 2. Değiştirilmesi gereken dosyalar (tüm program)

| Dosya | Neden | Faz |
|---|---|---|
| `scripts/core/scene_flow.gd` | Eski/yeni ekran seçim anahtarı | UI-02 |
| `scripts/core/options_service.gd` | Arayüz stili, HUD modu, renk, ölçek, azaltılmış hareket | UI-02, UI-10 |
| `scripts/core/input_setup.gd` | HUD mod, görünürlük, mini harita tuşları (çakışma kontrolüyle) | UI-07 |
| `scripts/core/mission_scene*.gd` | Yeni HUD ve duraklatma menüsü bağlantısı; oyun mantığı değişmez | UI-07 |
| `data/locales/*.json`, `data/game_settings.json` (`locale`) | İngilizce metinler | Dil geçişi |
| `data/*.json` görünen adlar ve açıklamalar | İngilizce | Dil geçişi |
| `docs/TDD.md`, `docs/ROADMAP.md` | Arayüz mimarisi bölümü ve 2.0 aşaması | UI-01 |
| `tests/test_ui.gd`, `test_flow.gd`, `test_save.gd` ve metin denetleyen diğer testler | Eski ekran iç düğümleri ve Türkçe metin beklentileri | Yeni ekran geldikçe ve dil geçişinde |

Eski ekran dosyaları değişmeden kalır. Yeni arayüz kabul edildikten sonra ayrı bir değişiklikle kaldırılır.

## 3. Oluşturulacak yeni dosyalar

- **Çekirdek** (`scripts/ui/kit/`): tasarım değerleri (token), yeni tema, font ve ikon erişimi.
- **Bileşenler:** düğmeler, durum etiketi, seçilebilir kart, değer/kapasite çubuğu, adet kontrolü, bilgi çekmecesi, onay penceresi, boş durum, kısa bildirim.
- **Ekran kabuğu:** üst durum şeridi, sol menü, içerik alanı, alt eylem çubuğu.
- **Ekranlar:** Command Center, Hangar, Marketplace, Maintenance, Mission Center, Briefing, Debriefing, History, Statistics, Settings, Pause.
- **3D önizlemeler:** menü arka planı, uçak önizlemesi.
- **Görseller:** görev ve uçak küçük görselleri (oyunun kendi render'ları).
- **HUD bileşenleri:** UI-07'de.
- **Testler:** `tests/test_ui_kit.gd` ve ekran testleri.

## 4. Yeniden kullanılabilecek mevcut bileşenler

- **Kurallar ve kayıt aynen kalır:** `FleetRules`, `LoadoutRules`, `SaveService`, `FleetState`, `SortieRoster`, `OptionsService`, `Texts`. Yeni arayüz ikinci bir kural motoru kurmaz.
- **3D uçak modeli:** `AircraftCatalog.build(type_id, isim)` önizleme ve küçük görsel için kullanılır.
- **3D üs:** `BaseModel` (pist, hangarlar, kule) arazisiz kurulabilir; ana menü arka planı olur.
- **Bilgi kartı:** `InfoCard` ve `info_card` verisi bilgi çekmecesine taşınır.
- **Görev içi göstergeler:** `RadarScope` mini haritaya, `FlightHud` ve `InstrumentPanel` verileri HUD şeritlerine kaynak olur.
- **Ayar kontrolleri:** `VolumeControl` ve `QualityControl` ayarlar ekranına taşınır.
- **Ekran görüntüsü araçları:** geliştirme sırasında kullanılan ekran gezintisi ve kare ölçüm betikleri önce/sonra karşılaştırmasına temel olur.

## 5. Teknik riskler ve bağımlılıklar

1. **Ölçek:** doküman ölçüleri 1920×1080 referanslı, proje tabanı 1280×720. Tasarım değerleri ×2/3 ölçeklenir.
2. **Testler:** yaklaşık 70 test satırı eski ekranların iç düğümlerine, çok sayıda test de Türkçe metinlere bağlı. Dil geçişinde bu testler İngilizce metne uyarlanır.
3. **Font:** Consolas dağıtılamaz, sistemden okunur. Windows dışında veya Consolas'ın olmadığı sistemde yedek fonta düşer. Eşit genişlikli bir font olduğu için metinler daha geniş yer kaplar; etiket kırılmaları ekran testlerinde kontrol edilir.
4. **Eksik veri:**
   - Görev derecesi yalnızca açıklama metninde geçiyordu; UI-05'te `missions.json` › `grade` alanı eklendi.
   - Görev önizleme görselleri yok.
   - Uçak sınıfı kısa metni yok.
   - Geçmişte ödül ve süre tutulmuyor.
5. **Yapay ufuk:** şu anki ufuk dönüş ve tırmanıştan türetilmiş bir süsleme. Doküman sahte telemetri istemediği için detaylı mod dışında gizli kalmalı.
6. **Performans:** menü ve önizleme ek 3D render getirir. Kapalı ekranda devre dışı bırakılmalı; kalite Düşük iken sabit görsel kullanılmalı.
7. **Esc menüsü:** duraklatma menüsü yok. Yeni Esc önceliği mevcut H ve Boşluk davranışını bozmamalı.

## 6. Mevcut tasarım ile hedef arasındaki farklar

| Alan | Şu an | Hedef |
|---|---|---|
| Kimlik | Varsayılan font, her panelde turkuaz çerçeve | Consolas, bölüm 15 renk ve ölçü değerleri, çerçeve yalnızca seçim ve odakta |
| Dil | Türkçe | İngilizce |
| Ana menü | Ortada panel | Sol navigasyon, 3D hangar arka planı, kayıt özeti, ayrı ayarlar |
| Üs | Tek ekranda üç sütun | Komuta merkezi kabuğu, özet göstergeler, alt ekranlar |
| Filo ve sipariş | Metin satırları, açılır liste | 3D önizleme, kartlar, filtre, tek ana eylem |
| Hazırlık | Açılır listeler | Üç bölgeli brifing, ikonlu seçim grupları, ekipman kartları, sabit alt eylem çubuğu |
| HUD | Büyük paneller | Kenarlarda bağımsız göstergeler, dört mod, ayarlar Esc menüsünde |
| Sonuç | Tek panel | Büyük sonuç başlığı, özet kartları, tek ana eylem |
| Ayarlar | Menüye ve göreve dağılmış | Merkezi, sekmeli ekran |

## 7. UI-01 planı

**Amaç:** tema, font, ikon, düğmeler, ortak kart ve ekran kabuğu. Oyuncuya görünmez; mevcut ekranlara dokunulmaz.

1. `scripts/ui/kit/ui_tokens.gd`: renk, boşluk, köşe yuvarlaklığı ve font boyutları (1080 referans × 2/3).
2. `scripts/ui/kit/ui_theme_v2.gd`: tema. Global temaya işlenmez, yalnızca yeni ekranların köküne verilir.
3. `scripts/ui/kit/ui_fonts.gd`: Consolas (`SystemFont`) ve yedek fontlar.
4. `scripts/ui/kit/ui_icons.gd`: kodla çizilen ikonlar.
5. Bileşenler: `action_button`, `status_chip`, `selectable_card`, `stat_bar`, `empty_state`, `toast`, `confirm_dialog`.
6. `scripts/ui/kit/screen_shell.gd`: üst şerit, sol menü (dar ekranda ikonlu), içerik, alt eylem çubuğu.
7. Yalnız geliştirme için bileşen galerisi sahnesi.
8. `tests/test_ui_kit.gd`:
   - Tema kuruluyor.
   - Kontrast en az 4,5:1.
   - Türkçe ve İngilizce karakterler fontta var.
   - Devre dışı düğmede neden yazısı görünüyor.
   - Kabuk 1280×720 ve 1920×1080'de taşmıyor.
9. `docs/TDD.md` (arayüz mimarisi) ve `docs/ROADMAP.md` (2.0 aşaması).

**Kabul:**
- Galeri ekran görüntüleri 1280×720, 1920×1080 ve 2560×1080'de.
- Bileşenlerin bütün durumları (normal, üzerine gelme, odak, basılı, seçili, devre dışı) görünüyor.
- Mevcut testlerde yeni hata yok.
