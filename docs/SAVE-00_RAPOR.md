# SAVE-00 — Görev kaydı envanteri

**Tarih:** 8 Aralık 2026 | **Durum:** analiz; kod değişmedi | **Karar:** JSON ile, tek yuvalı "askıya al ve devam et" (SQLite iptal)

Bu rapor, görev sırasında kaydedip sonra aynı yerden devam edebilmek için neyin saklanması gerektiğini mevcut koddan çıkarır. `SAVE_GAME_SYSTEM.md` ve `DATABASE_DESIGN.md` içindeki SQLite, çoklu yuva, hızlı kayıt/yükleme ve defter (ledger) bölümleri bu kararla kapsam dışıdır.

## 1. Bugünkü durum

| Konu | Bugün |
|---|---|
| Kariyer kaydı | `user://save.json` (`SaveService` + `FleetState`): gün, kredi, uçaklar, teslimatlar, geçmiş, en iyi puanlar. Geçici dosyaya yazıp yeniden adlandırır; bozuk kayıt `.bak` olur |
| Kariyere yazma anı | Yalnız görev **bitince** (`_on_mission_finished` → `_apply_to_fleet`): ödül, kullanılan mühimmatın bedeli, tamir, kayıp |
| Görev sırasında | Hiçbir şey diske yazılmaz. Oyun kapanırsa görev hiç uçulmamış sayılır; kredi ve filo değişmez |
| Görev süresi | 15 veya 20 dakika sınır; 1×/2×/5× hız |

Sonuç: görev kaydı kariyerden bağımsız tutulabilir. Görev kaydını atmak veya reddetmek ekonomiyi etkilemez.

## 2. Saklanacak durum

Görev başlatma girdileri (bunlarla sahne baştan kurulur, sonra aşağıdaki durum üstüne yazılır):

| Girdi | Kaynak |
|---|---|
| `mission_id`, `weather_id`, `difficulty_id`, gün saati | `mission_scene.gd`, `OptionsService` |
| Görev seed'i | `mission_seed` (ayar 0 ise saatten üretilir; bu yüzden saklanmalı) |
| Başlangıç kredisi (`_credits`) ve görev başındaki hangar listesi | `mission_scene.gd`, `SortieRoster` |

Görev sırasında değişen durum:

| Grup | Alanlar | Dosya |
|---|---|---|
| Saat | `elapsed`, `multiplier`, son çalışma hızı | `game_clock.gd`, `return_speed.gd` |
| Rastgelelik | Üç ayrı akışın durumu: atış, parça hasarı, savunma | `random_service.gd` (×3) |
| Uçak — kimlik ve kaynak | uid, tip, ad, can, enerji, `landing_energy`, kalan mühimmat, kullanılan mühimmat, yükleme, seçili mühimmat, `needs_sortie` | `aircraft.gd` |
| Uçak — uçuş | konum, yön, `state`, `phase`, hedef nokta, iniş bayrağı ve yaklaşma aşaması (`_landing`, `_approach_stage`, `_side`, `_turn_sign`), atak dairesi (merkez, yarıçap), elle dönüş, sabit adım biriktiricisi (`_flight_time`), `runway_height` | `aircraft.gd` |
| Uçak — sayaçlar | ikmal (`_service_left`), hangar ziyareti (`_hangar_total`, `_hangar_from`, `_change_pending`) | `aircraft.gd` |
| Yükseklik | kademe, elle hedef yükseklik, irtifa, dikey hız, kalkış zemin seviyesi, arazi uyarısı | `altitude_system.gd` |
| Yer hedefleri | her `instance_id` için can (durum ve devre dışı bundan türer) | `ground_object.gd` |
| Hava savunmaları | can, konum ve devriye ilerlemesi, `cooldown`, `lock_left`, `is_tracking`, `is_dormant`, sensör ve rampa hasarı | `air_defense.gd` |
| Keşif | sis ızgarası (`_fogged`), son tarama noktası; hedeflerin "görüldü" bilgisi (`visible`) | `fog_system.gd`, `mission_scene.gd` |
| Yoldaki mühimmat | her biri için kalan süre, hedef kimliği, hasar ve sonuç sözlüğü | `combat_system.gd` (`_in_flight`) |
| Bekleyen atak | hedef, "uygun olunca at" bayrağı, bekleme sayacı | `mission_scene_3d.gd` |
| Görev içi hangar | uçak listesi, şimdiki uid, uçulup bırakılanlar, bekleyen değişim (`_pending_swap`) | `sortie_roster.gd`, `mission_scene.gd` |
| Kayıt defteri | olay günlüğü girdileri, `_shot_count` | `event_log.gd`, `mission_scene.gd` |
| Görünüm | kamera kipi | `mission_scene_3d.gd` |

Görev ilerlemesi ayrıca saklanmaz: "tamamlanan hedef" sayısı hedeflerin canından ve görünürlüğünden hesaplanır (`MissionController.get_objective_progress`).

## 3. Saklanmayacaklar (yeniden kurulur)

- Arazi, bitki örtüsü, üs yapıları: harita verisinden ve harita seed'inden her seferinde aynı üretilir.
- Görüntü ve ses: duman, alev, patlama, hava efektleri, motor sesi, HUD. Durumdan yeniden çizilir; görsel rastgelelik oyun zarlarından ayrıdır.
- `DelayQueue` içindeki gecikmeli ses/patlama çağrıları: oyun durumunu değiştirmez; yüklemede atlanır.
- Katalog değerleri (hız, menzil, fiyat…): kayıttan değil `data/` dosyalarından okunur.

## 4. Riskler ve çözüm önerisi

| Risk | Öneri |
|---|---|
| **Katalog değişirse** (oyun güncellemesi) kayıt eski hedef/uçak kimliklerine veya değerlere dayanır | Kayda `data/` dosyalarının özeti (hash) yazılır; uyuşmazsa kayıt açık bir iletiyle reddedilir ve silinir. Kredi etkilenmez |
| **Uçuş durum makinesi** (kalkış, yaklaşma, pistte yavaşlama) yarım kurulursa uçak saçmalar | Uçuş sabit adımla ilerliyor; bütün alanlar saklanır. Kabul testi: "kaydet → yükle → N adım" ile kesintisiz oynatma aynı sonucu vermeli |
| **Yedek uçak seçme anı** (uçak düştü, oyun durdu, pencere açık) ve görev bitiş beklemesi gerçek süreli `await` ile işliyor | Bu iki anda kayıt yapılmaz (düğme kapalı, otomatik kayıt atlar) |
| **Askıdayken kariyer değişirse** (gün ilerler, uçak sipariş edilir, kredi harcanır) görev içi kredi ve hangar bilgisi bayatlar | Askıda görev varken yeni görev, "Sonraki Gün" ve sipariş kapalı; ekranda neden yazılır. "Yeni Kariyer" onayla görev kaydını da siler |
| **Yüklemede tek seferlik olaylar** (seed iletisi, "tespit edildi" iletileri, ses) yeniden tetiklenebilir | Yükleme sırasında sinyaller susturulur; iletiler ve olay günlüğü kayıttaki haliyle gelir |
| **Kayıt dosyasını geri alma** (oyunu zorla kapatıp son kayda dönme) | Tek yuvada en çok son otomatik kayda (≈2 dk) dönülür. Bugün de zorla kapatınca görev cezasız siliniyor; durum kötüleşmiyor. Kabul edilir |
| Bozuk veya yarım dosya | Mevcut yöntem: geçici dosya + yeniden adlandırma; okunamayan kayıt `.bak` yapılır ve oyuncuya söylenir |

## 5. Kayıt dosyası

`user://mission_save.json` — tek dosya, tek yuva:

```
{ "save_version": 1, "game_version": "...", "catalog_hash": "...",
  "summary": { görev, uçak adı, geçen süre, hedef ilerlemesi, can, enerji },   ← "Göreve Devam Et" kartı bunu okur
  "setup":   { mission_id, weather_id, difficulty_id, daytime_id, seed, credits, hangar },
  "state":   { clock, random, aircraft, altitude, targets, defenses, fog, in_flight, attack, roster, log, view } }
```

- Yazma anları: "Kaydet ve Çık" ve otomatik kayıt. Görev bittiğinde (başarı, başarısızlık, terk) dosya silinir.
- 64 bitlik rastgelelik durumu metin olarak yazılır (JSON sayıları büyük tam sayıyı bozar).
- Sis ızgarası base64 olarak yazılır.

## 6. Uygulama adımları

| Adım | İş | Kabul |
|---|---|---|
| SAVE-01 | Çekirdek: her sınıfa `to_save()` / `from_save()`, `MissionSaveService`, katalog özeti | Eşdeğerlik testi (kaydet → yükle → oynat = kesintisiz oynatma); bozuk dosya ve katalog uyuşmazlığı testleri |
| SAVE-02 | Arayüz: Esc menüsünde "Kaydet ve Çık"; ana menüde ve Komuta Merkezi'nde "Göreve Devam Et"; askıdayken kapalı işlemler | Oyunu kapatıp açınca görev aynı yerden sürer; iki dilde metinler |
| SAVE-03 | Otomatik kayıt (aynı yuvaya; aralık `data/game_settings.json` içinde) | Zorla kapatmadan sonra son otomatik kayıttan devam |

Yeni oyun değeri yalnız otomatik kayıt aralığıdır (öneri: 120 oyun saniyesi); eklendiğinde `KURALLAR.md` güncellenir. Mekanik, ekonomi ve kariyer kaydının biçimi değişmez.

## 7. Onay bekleyen kararlar

1. Askıda görev varken kapatılacak işlemler: yeni görev, "Sonraki Gün", uçak siparişi (öneri: üçü de kapalı).
2. Otomatik kayıt aralığı: 120 oyun saniyesi (öneri).
3. Askıdaki görevi bırakma: Komuta Merkezi'nden "Görevi Bırak" bugünkü terk kurallarıyla işler (görev başarısız, uçak aldığı hasarla döner) (öneri).
