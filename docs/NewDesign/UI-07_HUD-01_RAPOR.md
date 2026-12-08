# UI-07 / HUD-01 — Mevcut görev HUD'u envanteri

| Alan | Değer |
|---|---|
| Kaynak | `docs/NewDesign/UI_UX_DESIGN_v2.0.md` §1–13, §27 |
| Tarih | 8 Aralık 2026 |
| Durum | HUD-01 tamamlandı; plan onaylandı (ayrı ModernHud, Tab/B/N tuşları, yapay ufuk yok). HUD-02–04 commit edildi (765cd18); HUD-05 commit edildi (22896ed); HUD-06 commit edildi (518d7aa); HUD-07 uygulandı, sonuçlar UI-07_HUD-07_RAPOR.md |
| Geri dönüş noktası | `cbbcdeb` (2.0 UI-06). Eski HUD silinmez; klasik arayüzde aynen kalır |
| Önce görüntüleri | 1080p ve 720p, "4. Takımada Baskını" pistte başlangıç (oturum çalışma klasöründe) |

## 1. Sahne ağacı

Tek görev sahnesi `scenes/mission/mission_scene.tscn` → `mission_scene_3d.gd` (`mission_scene.gd`'den türer). HUD, `MissionHud` (`scripts/ui/mission_hud.gd`, `CanvasLayer`, katman 10) olarak sahneye eklenir.

| Öğe | Yer | Not |
|---|---|---|
| Mesaj paneli | Üst orta | Boş metinde gizli; 4 sn sonra kaybolur |
| Alt şerit | Tam genişlik, altta | Uçak kartı, mühimmat düğmeleri, Hangar düğmesi |
| Zaman paneli | Sağ üst | Görev adı, süre, hava, hedefler, hız düğmeleri, yükseklik, Görevi Bırak, Kontroller, ses, görüntü kalitesi |
| `InstrumentPanel` | Sol üst | Pusula, yapay ufuk, durum, hız, yükseklik, yön, üs mesafesi, uçuş süresi, rüzgâr, enerji/can çubukları, uyarı lambaları |
| `TargetInfoPanel` | Sağ alt | Sol tıkla seçilen hedefin bilgisi |
| `ControlsHelp` | Orta | H ile açılır |
| `HangarPanel` | Orta | Görev içi uçak/yük değişimi (zorunlu modda Görevi Bırak) |
| Yalnız 3D | | `FlightHud` ve `RadarScope` yalnız iç kamerada; `TargetReticle` ve `SteeringIndicator` her modda |

## 2. Veri kaynakları (yeni HUD aynılarını okuyacak)

| Veri | Kaynak | Biçim |
|---|---|---|
| Hız | `aircraft.get_current_speed() × display.speed_scale` | `%d km/sa` |
| Yükseklik | `altitude_system.get_meters()` (havadayken), kademe `level_name()` | `13.700 m · Alçak` |
| Yön | `aircraft.rotation` (0 = kuzey, saat yönü) | `090° D` |
| Rüzgâr, hava | Görev başında bir kez | `8 km/sa B (270°)` |
| Görev adı, hedefler | `controller.get_objective_progress()`; keşifte "Tespit" | `0/3` |
| Süre | `clock.elapsed`, `controller.get_time_limit()` | `00:10 / 15:00` |
| Zaman hızı | `clock.multiplier` (0 / 1 / 2 / 5) | Düğme durumu |
| Can, enerji | `aircraft.hp / max_hp`, `energy / max_energy` | Çubuk ve sayı |
| Mühimmat | `aircraft.get_ammo_ids()`, adet, menzil, isabet | `MAM-L ×2 (500, %80)` |
| Uyarılar | Enerji düşük, tehdit, kilitlenme (`InstrumentPanel`) | Yanıp sönen lamba |
| Radar | Görünür nesneler, sensör halkaları, üs | Yalnız iç kamerada |

**Yunuslama/yatış (pitch/roll) oyun verisi yok.** Eski göstergedeki yapay ufuk yükseklik değişiminden ve dönüş hızından türetilen bir süslemedir. Tasarım belgesi (§5.3) sahte telemetri istemediği için yeni HUD'da yapay ufuk gösterilmez.

## 3. Komutlar ve kısayollar

| Komut | Bağlantı | Tuş |
|---|---|---|
| Mühimmat seçimi | `aircraft.select_munition` | — |
| Duraklat / 1× / 2× / 5× | `clock.set_speed` | Boşluk, 1, 2, 3 |
| Yükseklik kademesi | `altitude.set_level` | Q / E |
| Görevi Bırak (onaylı) | `abandon_requested` → `controller.abandon` | — |
| Hangar (görev içi) | `hangar_requested(uid, yük)` | — |
| Kontroller yardımı | `ControlsHelp.toggle` | H |
| Ses, görüntü kalitesi | `SfxPlayer`, `Quality.apply` | M (sessiz) |
| Kamera | Görünüm değiştir / sıfırla / kapsama | V / F / C |

Boş tuşlar: Tab, F1–F10, F12, N, T, Z, X, B, R, G, P, O, I, U, Y, J, K, L, 4–0.

Görev içinde Esc yalnızca açık paneli kapatır (yardım → hangar → hedef bilgisi); duraklatma menüsü yoktur. Duraklatma oyun saatinin hızını 0 yapmaktır (`get_tree().paused` kullanılmaz).

## 4. Testlerin bağlı olduğu iç adlar

Eski HUD'un iç düğümlerine 7 test dosyası bağlı (`test_ui` en çok: `instrument_panel.get_value_text` 21, `target_info` 25 kullanım; `test_mission3d`, `test_hangar`, `test_visuals`, `test_save`, `test_audio`). Bu yüzden eski HUD değiştirilmez; yeni HUD ayrı sınıf olur ve klasik arayüzde eski HUD açılır.

## 5. Bulunan küçük kusurlar (yeni HUD'da düzelecek, eskisine dokunulmaz)

- Sonradan eklenen düğmeler (ses, yükseklik, kalite, yeniden kurulan mühimmat düğmeleri) tıklama sesi almıyor.
- `threat_started` sinyali yalnız testte bağlı.
