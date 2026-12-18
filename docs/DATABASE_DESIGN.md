# Air Force Commander — Database Design

**Dosya:** `DATABASE_DESIGN.md`  
**Sürüm:** 1.0  
**Tarih:** 2026-12-08  
**Durum:** Önerilen mimari — uygulama öncesi  
**Teknoloji:** Godot 4.x / GDScript / SQLite  
**Platform:** Windows PC; ileride Android, iOS ve tablet  
**İlgili belgeler:** `GDD.md`, `TDD.md`, `ROADMAP.md`, `UI_UX_DESIGN.md` (v2.0), `SAVE_GAME_SYSTEM.md` (v1.0), planlanan `DATABASE_MIGRATION_PLAN.md`

## 1. Amaç ve kapsam

Mevcut JSON dosyalarından ilişkisel, güvenilir, genişletilebilir ve platformdan bağımsız bir veri yönetimi mimarisine geçmek. Mevcut oyun kuralları, katalog değerleri, 3D varlıklar, uçuş sistemi, kullanıcı kayıtları ve ekonomi davranışı dönüşüm sırasında korunmalıdır.

- Statik katalog verilerini oyuncunun kalıcı kayıtlarından ayırmak.
- Filo, bakım, sipariş, görev geçmişi ve kredi işlemlerinde atomiklik ve referans bütünlüğü sağlamak.
- Uzun görevleri kaydedip daha sonra aynı noktadan devam ettirebilmek.
- Keşfedilmiş nesneleri, tamamlanmış hedefleri, hasarı ve tüketilmiş oyun ekipmanını korumak.
- Her karede veri tabanı sorgusu yapmadan oyunun akıcılığını korumak.
- Oyun güncellemesi sırasında oyuncu kayıtlarının ezilmesini engellemek.
- İleride merkezi oyuncu hesapları, cloud save ve sunucu doğrulamalı ödüllere geçişi kolaylaştırmak.

Bu belge kaynak kod incelemesi yerine geçmez. Alanlar, tablo adları ve fiziksel tasarım öneridir; mevcut JSON envanteri çıkarılmadan nihai DDL oluşturulmamalıdır. Eski TDD'deki JSON-only ve veri tabanı kullanılmaması kararı, SQLite dönüşümü onaylanıp doğrulandıktan sonra güncellenmelidir. Bu belge gerçek dünya silah performansı veya operasyonel modelleme içermez; yalnızca mevcut kurgusal oyun durumunun saklanmasını tanımlar.

## 2. Mimari kararlar

| Karar | Tercih | Gerekçe |
|---|---|---|
| Yerel veri tabanı | SQLite | Gömülü, sunucusuz, offline, transaction desteği |
| Katalog | `game_catalog.db` | Oyundan bağımsız sürümlenebilir içerik |
| Oyuncu kayıtları | `player_save.db` | Kariyer, ekonomi, filo ve görev kayıtlarının tek transaction alanında tutulması |
| Aktif görev | RAM + sürümlü snapshot | Akıcı oyun döngüsü ve güvenli geri yükleme |
| Kaynak içerik | Git'te JSON veya doğrulanmış seed dosyaları | Geliştirici tarafından düzenlenebilir ve karşılaştırılabilir veri |
| Veri erişimi | Repository + Service Layer | UI ve oyun mantığını SQL'den ayırmak |
| Godot entegrasyonu | Godot SQLite GDExtension adayı | GDScript ile yerel veri erişimi; uyumluluk testi şart |
| Geliştirici araçları | Python `sqlite3`, DBeaver veya DB Browser for SQLite | JSON aktarımı, doğrulama ve inceleme |
| Gelecek backend | HTTPS API + PostgreSQL (opsiyonel) | Online doğrulama ve cihaz senkronizasyonu |

### 2.1. Neden SQLite?

Tek oyunculu ve offline öncelikli PC oyunu için PostgreSQL gibi ayrı bir sunucu çalıştırmak gereksiz işletim yükü getirir. SQLite, kurulum paketiyle dağıtılabilen yerel bir veri tabanıdır. JSON içerik yazarlığı için uygun kalırken çok dosyalı oyuncu kayıtlarında atomik güncellemeler ve ilişkisel kurallar doğrudan yönetilemez.

SQLite dosyasının kolay taşınabilmesi aynı zamanda değiştirilebilmesi anlamına gelir. Veri bütünlüğü ile hile koruması ayrı gereksinimlerdir.

### 2.2. Fiziksel ayrım

```mermaid
flowchart TD
    UI[Godot UI / HUD] --> S[Application Services]
    G[Gameplay / Game State] --> S
    S --> R[Repositories / DatabaseManager]
    R --> C[(game_catalog.db - read only)]
    R --> P[(player_save.db - read write)]
    C --> CACHE[Immutable Catalog Cache]
    CACHE --> G
    G --> SS[SaveGameManager / Serializer]
    SS --> R
    P --> REST[GameStateRestorer]
    REST --> G
    P --> B[Verified Backups]
```

| Katman | Veri otoritesi | Yaşam döngüsü |
|---|---|---|
| `game_catalog.db` | Sürümlü geliştirici içeriği | Oyun sürümüyle yayınlanır, çalışma sırasında değişmez |
| `player_save.db` | Kalıcı oyuncu verileri | Oyuncuya ait, migration ile güncellenir |
| Runtime RAM | Aktif görev state'i | Görev boyunca yönetilir; snapshot ile kalıcılaştırılır |
| Snapshot | Kaydedilmiş görev state'i | Slot seçilerek aynı görev oturumuna geri dönülür |

İki ayrı dosya arasında SQLite native foreign key desteklemez. Katalog referansları repository/service katmanında doğrulanır. `ATTACH` kullanmak bu kısıtı ortadan kaldırmaz. İki dosyayı kapsayan yazma transaction'larına ihtiyaç duymamak için katalog salt okunur tutulur; ekonomi ve görev kayıtları aynı oyuncu DB'sinde saklanır.

## 3. Veri sahipliği ve modelleme standartları

### 3.1. Genel kurallar

- Katalog tanımı ile oyuncuya ait nesne örneği farklı kavramlardır: `aircraft_id` bir model kimliği, `aircraft_instance_id` oyuncunun sahip olduğu tekil aracın kimliğidir.
- Katalog ID'leri kalıcı TEXT kodları veya UUID olabilir. Mevcut JSON kimlikleri uygunsa aynen korunur. Katalog sürümü değiştiğinde eski ID yeniden kullanılmaz.
- Yerel instance ve işlem ID'lerinde UUID TEXT tercih edilebilir; SQLite INTEGER PK de mümkündür. Cloud save planı nedeniyle global benzersiz dış kimlik ihtiyacı önceden değerlendirilir.
- Tablolar `snake_case`, açık kolon adları, PK/FK/UNIQUE/CHECK ve gereken `NOT NULL` ile tasarlanır. Boolean için INTEGER 0/1 + CHECK; kapalı durum kümeleri için CHECK veya referans tablosu kullanılır.
- Kredi ve miktarlar INTEGER kullanır; kredi için REAL kullanılmaz. Ondalık ekonomi gerekirse en küçük para birimi INTEGER olarak saklanır.
- Gerçek zaman damgaları UTC ISO 8601 TEXT (tek kanonik biçim); oyun günü INTEGER; oyun süresi INTEGER milisaniye. Gerçek zaman ile simülasyon zamanı karıştırılmaz.
- Birim ve anlam belirsizliği önlenir. Oyun puanı, katalog referans değeri ve UI'da biçimlendirilmiş metin ayrı tutulur.
- Normalizasyon hedefi 3NF ağırlıklıdır; snapshot ve ölçülmüş performans gereksinimleri kontrollü istisnadır.
- Silme davranışı açık seçilir. Tarihsel görev ve ledger kayıtları için varsayılan RESTRICT; gerçekten bağımlı geçici kayıtlar için kontrollü CASCADE. Kullanılmış katalog kayıtları kaldırılmak yerine emekliye ayrılır.
- 3D modeller, haritalar, resimler, sesler ve fontlar dosya varlığı olarak kalır. Veri tabanı sadece mantıksal asset ID/path referansı taşır. Kullanıcı girdisinden rastgele dosya yolu veya kod çalıştırılmaz.

## 4. Master Data — game_catalog.db

### 4.1. Tablo envanteri (16 aday tablo)

Aşağıdaki kolonlar asgari kavramsal sözleşmedir. Mevcut katalog değerleri taşınırken yeni oyun değerleri uydurulmamalıdır.

| Tablo | Ana alanlar | İlişki / kural |
|---|---|---|
| `catalog_metadata` | `catalog_version`, `schema_version`, `published_at`, `build_id` | Yayınlanan katalog kimliği |
| `catalog_aircraft_types` | `aircraft_type_id` PK, `code`, `name` | `code` UNIQUE |
| `catalog_aircraft` | `aircraft_id` PK, `aircraft_type_id`, `code`, `name`, `asset_id`, `purchase_cost`, `delivery_days`, `is_active` | Tip ve asset FK; maliyet/süre >=0 |
| `catalog_munitions` | `munition_id` PK, `code`, `name`, `capacity_units`, `credit_cost`, `asset_id`, `is_active` | Kurgusal oyun değerleri; kapasite >0 |
| `catalog_aircraft_munitions` | `aircraft_id`, `munition_id` | Composite PK; her iki tabloya FK |
| `catalog_defense_systems` | `defense_id` PK, `code`, `name`, `asset_id`, `is_active` | Mevcut kurgusal oyun nesnesi tanımı |
| `catalog_ground_targets` | `target_type_id` PK, `code`, `name`, `asset_id`, `is_active` | Hedef türü; görev instance'ı değil |
| `catalog_maps` | `map_id` PK, `code`, `name`, `map_version`, `asset_id`, `is_active` | Harita ve sürüm bilgisi |
| `catalog_missions` | `mission_id` PK, `map_id`, `code`, `name`, `description`, `is_active` | Harita FK |
| `catalog_mission_objectives` | `objective_id` PK, `mission_id`, `objective_type`, `sort_order`, `display_name` | Görev FK; kalıcı objective ID |
| `catalog_weather_types` | `weather_id` PK, `code`, `name`, `is_active` | Mevcut seçeneklerin kataloğu |
| `catalog_time_of_day` | `time_of_day_id` PK, `code`, `name` | Mevcut seçenekler |
| `catalog_difficulty_levels` | `difficulty_id` PK, `code`, `name`, `sort_order` | Mevcut zorluk seçenekleri |
| `catalog_game_settings` | `setting_key` PK, `value_type`, `value_json`, `description` | Tür ve değer doğrulaması; yalnızca genel katalog parametreleri |
| `catalog_assets` | `asset_id` PK, `asset_type`, `resource_path`, `content_version` | Godot kaynak yoluna güvenli eşleme |
| `catalog_achievements` | `achievement_id` PK, `code`, `name`, `description`, `is_active` | Başarı sistemi varsa kullanılır |

Sınıfa özel oyun parametreleri kaynak envanterinden sonra typed kolonlara veya sürümlü doğrulanmış parametre setlerine eşlenebilir. Gerçek teknik referans metni mevcutsa oyun mekaniklerinden ayrı bilgi alanı olarak saklanır. Her parametreyi EAV tablosuna dönüştürmek önerilmez.

### 4.2. İçerik sürümü ve dağıtım

1. Kaynak katalog JSON/seed dosyaları Git'te tutulur.
2. Build aracı dosyaları şemaya göre doğrular ve geçici SQLite dosyası oluşturur.
3. FK, benzersizlik, eksik asset, kayıt sayısı ve içerik sürümü test edilir.
4. Doğrulanmış katalog kapatılır, yayın manifest'i (versiyon, dosya hash'i, gerekirse dijital imza) üretilir.
5. Oyunda read-only açılır. Export paketindeki `res://` yolu plugin tarafından doğrudan açılamıyorsa doğrulanmış dosya `user://catalog/` altına kopyalanıp oradan salt okunur açılır.
6. Yeni katalog kurulurken eski aktif görevlerin referans verdiği sürüm korunur veya doğrulanmış dönüşüm uygulanır. Bilinmeyen ID sessizce başka nesneyle değiştirilmez.

Katalogda WAL yan dosyaları bırakılmamalıdır; yayın dosyasının eksiksiz, kendi başına okunabilir olması doğrulanır. Katalog yüklenirken kullanıcı kayıt DB'si asla yeniden oluşturulmaz.

## 5. Transactional Data — player_save.db

### 5.1. Tablo envanteri

Daha önce önerilen 18 oyuncu tablosu, `SAVE_GAME_SYSTEM.md` ile uyumlu hale getirilmiştir. Önceki geçici `game_save_snapshots` adı yerine `mission_snapshots` kullanılır; `mission_save_slots` ayrıca eklenir. Rekor ve istatistik için başlangıçta view kullanılması tercih edilmiştir. Sonuç: 16 temel fiziksel tablo + 1 opsiyonel log tablosu + 2 aday view; kesin sayı envanter sonrası belirlenir.

| Tablo | Ana alanlar | İlişki / kural |
|---|---|---|
| `player_profiles` | `player_id` PK, `display_name`, `created_at` | Yerel profil; gereksiz kişisel veri saklanmaz |
| `player_campaigns` | `campaign_id` PK, `player_id`, `name`, `status`, `created_at`, `updated_at` | Profil FK |
| `player_base` | `campaign_id` PK/FK, `base_day`, `hangar_capacity` | Gün ve kapasite >=0; kariyer başına tek üs (ilk sürüm) |
| `player_wallet` | `campaign_id` PK/FK, `balance`, `updated_at` | Negatif bakiyeye izin verilmez (öneri) |
| `player_credit_transactions` | `credit_transaction_id` PK, `campaign_id`, `idempotency_key`, `transaction_type`, `amount`, `balance_after`, `base_day`, `mission_run_id` nullable, `created_at` | UNIQUE(campaign_id,idempotency_key); tutar sıfır değil; ledger değişmez |
| `player_aircraft` | `aircraft_instance_id` PK, `campaign_id`, `aircraft_id`, `display_name`, `status`, `current_health`, `updated_at` | Katalog referansı uygulama doğrulaması; kariyer FK |
| `player_aircraft_orders` | `order_id` PK, `campaign_id`, `aircraft_id`, `order_day`, `due_day`, `purchase_cost`, `status`, `delivered_aircraft_instance_id` nullable | Teslim edilen instance UNIQUE; sipariş anındaki fiyat saklanır |
| `player_aircraft_maintenance` | `maintenance_id` PK, `aircraft_instance_id`, `start_day`, `due_day`, `cost`, `status`, `completed_at` nullable | Instance FK; çakışan aktif bakım engellenir |
| `player_mission_runs` | `mission_run_id` PK, `campaign_id`, `mission_id`, `map_id`, `aircraft_instance_id`, `status`, `catalog_version`, `map_version`, `started_at`, `updated_at`, `finished_at` nullable | Aynı kariyer başına tek açık görev; filo FK |
| `player_mission_loadouts` | `mission_run_id`, `munition_id`, `initial_quantity`, `initial_cost` (uygunsa) | Composite PK; başlangıç yükü, kalan miktarın otoritesi değil |
| `player_mission_results` | `mission_run_id` PK/FK, `result_status`, `score`, `reward_credits`, `duration_ms`, `finalized_at` | Görev başına tek kesin sonuç |
| `player_achievements` | `campaign_id`, `achievement_id`, `unlocked_at` | Composite PK; mevcut oyun kapsamına göre |
| `player_settings` | `player_id`, `setting_key`, `value_type`, `value_json`, `updated_at` | Composite PK; kullanıcı tercihleri |
| `mission_save_slots` | `save_slot_id` PK, `mission_run_id`, `slot_type`, `slot_index`, `display_name`, `current_snapshot_id`, `updated_at` | UNIQUE(run,type,index); aynı oturum snapshot FK |
| `mission_snapshots` | `snapshot_id` PK, `mission_run_id`, `created_at`, `simulation_time_ms`, sürüm kolonları, `progress_summary`, `payload_format`, `payload`, `checksum` | Immutable snapshot; görev FK |
| `schema_migrations` | `version` PK, `name`, `checksum`, `applied_at` | Uygulanan SQL migration geçmişi |
| `system_event_logs` (opsiyonel) | `event_id` PK, `severity`, `event_code`, `message`, `created_at` | Sınırlı saklama; gizli bilgi ve tam snapshot loglanmaz |
| `player_mission_scores` (view adayı) | `campaign_id`, `mission_id`, `best_score`, `run_count` | Kesin görev sonuçlarından türetilir |
| `player_statistics` (view adayı) | `campaign_id`, özet sayaçlar | Türetilmiş veri; ayrı otorite oluşturulmaz |

Not: Kariyerler, başarılar veya loglar mevcut oyunda yoksa bunlar gelecekteki fazlara bırakılabilir. 16 temel aday tablo sayısı tüm tabloların ilk migration'da zorunlu olduğunu ifade etmez. Birden fazla hava aracı görevde desteklenirse `player_mission_aircraft` gibi ilişki tablosu eklenebilir; ilk sürümde tek araç sözleşmesi korunur.

### 5.2. ER diyagramı — oyuncu verileri

```mermaid
erDiagram
    player_profiles ||--o{ player_campaigns : owns
    player_profiles ||--o{ player_settings : configures
    player_campaigns ||--|| player_base : has
    player_campaigns ||--|| player_wallet : has
    player_campaigns ||--o{ player_credit_transactions : records
    player_campaigns ||--o{ player_aircraft : owns
    player_campaigns ||--o{ player_aircraft_orders : places
    player_aircraft ||--o{ player_aircraft_maintenance : receives
    player_aircraft o|--o| player_aircraft_orders : delivered_from
    player_campaigns ||--o{ player_mission_runs : starts
    player_aircraft ||--o{ player_mission_runs : participates
    player_mission_runs ||--o{ player_mission_loadouts : starts_with
    player_mission_runs ||--o| player_mission_results : finalizes
    player_mission_runs o|--o{ player_credit_transactions : references
    player_mission_runs ||--o{ mission_snapshots : captures
    player_mission_runs ||--o{ mission_save_slots : owns
    mission_snapshots ||--o{ mission_save_slots : referenced_by
    player_campaigns ||--o{ player_achievements : earns
```

Katalog bağlantıları ayrı dosya nedeniyle şemada native FK olarak çizilmemiştir. Örnekler: `player_aircraft.aircraft_id -> catalog_aircraft.aircraft_id`, `player_mission_runs.mission_id -> catalog_missions.mission_id`, `player_mission_loadouts.munition_id -> catalog_munitions.munition_id`. Görevdeki hava aracının aynı kariyere ait olması composite FK veya eşdeğer doğrulama ile güvenceye alınmalıdır.

### 5.3. ER diyagramı — katalog

```mermaid
erDiagram
    catalog_aircraft_types ||--o{ catalog_aircraft : classifies
    catalog_aircraft ||--o{ catalog_aircraft_munitions : supports
    catalog_munitions ||--o{ catalog_aircraft_munitions : compatible_with
    catalog_maps ||--o{ catalog_missions : contains
    catalog_missions ||--o{ catalog_mission_objectives : defines
    catalog_assets o|--o{ catalog_aircraft : visualizes
    catalog_assets o|--o{ catalog_munitions : visualizes
    catalog_assets o|--o{ catalog_maps : references
    catalog_assets o|--o{ catalog_ground_targets : visualizes
    catalog_assets o|--o{ catalog_defense_systems : visualizes
```

## 6. Constraint ve indeks stratejisi

| Alan | Öneri |
|---|---|
| Katalog kodları | `UNIQUE(code)`; aktif olmayan eski kimlik yeniden kullanılmaz |
| Wallet | `CHECK(balance >= 0)`; varsa mevcut borçlanma kuralı envanterde değerlendirilir |
| Ledger | `UNIQUE(campaign_id, idempotency_key)` |
| Görev sonucu | `PRIMARY KEY(mission_run_id)` |
| Aynı kariyere ait araç | `UNIQUE(campaign_id, aircraft_instance_id)` + composite FK |
| Aktif görev | Kariyer üzerinde `PREPARING`, `ACTIVE`, `SUSPENDED` durumlarına partial unique index |
| Aktif bakım | Aynı araç için tek açık bakım kaydı (mevcut kurallar doğrulanır) |
| Slot | `UNIQUE(mission_run_id, slot_type, slot_index)` |
| Snapshot ilişkisi | `UNIQUE(mission_run_id, snapshot_id)` + composite slot FK |
| Sipariş teslimatı | `UNIQUE(delivered_aircraft_instance_id)`; NULL kabul edilir |

Aday non-unique indeksler (sorgu planlarıyla doğrulanır):

- `player_aircraft(campaign_id, status)` — hangar ve uygunluk.
- `player_aircraft_orders(campaign_id, status, due_day)` — gün ilerletme.
- `player_aircraft_maintenance(aircraft_instance_id, status)` — bakım merkezi; açık bakım partial index'iyle çakışma kontrolü yapılır.
- `player_mission_runs(campaign_id, started_at DESC)` — görev geçmişi.
- `player_mission_runs(campaign_id, mission_id)` — görev bazlı skorlar.
- `player_credit_transactions(campaign_id, created_at DESC, credit_transaction_id)` — kredi geçmişi.
- `player_credit_transactions(mission_run_id)` — görev ekonomik işlemleri.
- `mission_snapshots(mission_run_id, created_at DESC)` — kayıt geçmişi ve temizleme.
- Foreign key child kolonlarında sorgu ihtiyacına uygun indeksler; PK/UNIQUE tarafından zaten karşılanan indeksler tekrar oluşturulmaz.

SQLite `EXPLAIN QUERY PLAN` ve temsilî veri ile ölçüm yapılmalıdır. Erken optimizasyon için tüm kolonlara indeks eklenmemelidir.

## 7. Ekonomi ve transaction yönetimi

### 7.1. Ledger

Wallet hızlı okuma için güncel bakiye, ledger bütün kredi hareketlerinin denetlenebilir geçmişidir. Her ikisi aynı transaction'da yazılır. Açılış bakiyesi dahil tüm ekonomik hareketler ledger üzerinden geçmelidir. `wallet.balance = SUM(ledger.amount)` kuralı açılış hareketi varsa geçerli olmalıdır. Migration'da eski hareket geçmişi yoksa bir adet açıkça işaretlenmiş `OPENING_BALANCE` kaydı oluşturulur; geçmiş hareketler uydurulmaz.

Ledger append-only kabul edilir. Hatalı işlemler geçmiş satırı değiştirmek yerine doğrulanmış ters kayıtla düzeltilir. İşlem anahtarı retry sırasında yeniden üretilmez; aynı mantıksal işlem aynı anahtarı kullanır. UNIQUE ihlali tek başına başarı sayılmaz: önceki işlemin tutarı, türü ve referansları doğrulanır.

| İşlem | Atomik kapsam |
|---|---|
| Uçak siparişi | Bakiye ve kapasite kontrolü, ledger, wallet, sipariş |
| Üs günü ilerletme | Gün, bakım bitişleri, tedarik teslimatları, ilgili kayıtlar |
| Bakım başlatma | Araç uygunluğu, maliyet varsa ledger/wallet, bakım ve araç durumu |
| Görev başlatma | Uygunluk, açık görev kontrolü, run, başlangıç yükü, mevcut kurala göre maliyet, başlangıç checkpoint'i |
| Görev kaydetme | Snapshot, slot referansı, gerekiyorsa görev oturum durumu |
| Görev tamamlama | Tek sonuç, ödül, maliyet, wallet/ledger, filo hasarı, terminal durum |
| Görevi terk etme | Mevcut oyun kurallarına göre sonuç, maliyet ve filo durumunun tutarlı kesinleşmesi |

### 7.2. Örnek işlem akışı: uçak siparişi

```text
BEGIN IMMEDIATE
  Aynı idempotency_key daha önce uygulanmış mı kontrol et.
  Sipariş için kullanılabilir kapasiteyi (bekleyen rezervasyonlar dahil) kontrol et.
  Kredi yeterliyse koşullu bakiye güncellemesi yap.
  Güncellenen satır sayısını doğrula; ledger ve sipariş kaydını oluştur.
COMMIT
```

Herhangi bir hata halinde ROLLBACK; UI commit olmadan başarı göstermez. Siparişler teslim edildiğinde ikinci kez ücret alınması mevcut oyunun kuralları dışında engellenir. Teslimat işlemi yeniden çalıştırıldığında yeni instance çoğaltmamalıdır.

### 7.3. Görev kayıtlarından kaynaklanan ekonomik riskler

- Aynı `mission_run_id` için ödül yalnızca bir kez kesinleşir. Anahtar örneği: `mission:<run_id>:reward:<reward_type>`.
- Görevi devam ettirmek yeni run yaratmaz ve tekrar başlangıç maliyeti almaz.
- Askıdaki görev varken ilgili araç başka görev için kullanılamaz; ilk sürümde başka görev başlatma ve üs günü ilerletme engellenir.
- Tamamlanmış, başarısız veya terk edilmiş görev oturumları ödüllü olarak eski slotlardan yüklenemez.
- Bir görevi yeniden oynamak desteklenirse yeni run oluşturulur; mevcut ödül politikası uygulanır.
- Ekipman tüketimi anında kalıcı ücret tahsil ediliyorsa eski snapshot yüklemek ledger ile çelişebilir. Mevcut davranış incelenmeli; eski kayıt dönüşü ya tutarlı bir rezervasyon/mahsuplaşma politikasıyla çözülmeli ya da güvenli olmadığı durumda engellenmelidir. Oyun ekonomisi izinsiz değiştirilmez.

## 8. Mission Save & Resume entegrasyonu

Bu bölüm `SAVE_GAME_SYSTEM.md` v1.0 ile birlikte uygulanır. Ayrıntılı snapshot sözleşmesi ve UI davranışları için o belge ana referanstır.

### 8.1. Saklama yaklaşımı

Kariyer ilişkisel, anlık oyun dünyası sürümlü JSON snapshot olarak **aynı SQLite veri tabanı** içinde saklanır. İlk aşamada her dinamik nesne için ayrı SQL tablosu oluşturmak gerekli değildir. Snapshot sorgulama ihtiyacı ortaya çıktığında türetilmiş alanlar veya detay tabloları eklenebilir; iki bağımsız otorite yaratılmamalıdır.

Snapshot kapsamı: nesne ID'leri, keşif hafızası ve son bilinen oyun konumu, hedef/nesne hasar ve yok edilme durumu, tamamlanan görev amaçları, hava aracının mevcut durumu, kalan ekipman ve sayaçlar, oyun saati ve hava durumu, bekleyen oyun olayları, RNG state ve gerekli UI/kamera bilgileri. Keşif kalıcılığı ile mevcut görünürlük farklı alanlardır. Keşfedilmiş sabit hedefler tekrar gizli duruma dönmemelidir. Oyun kapalıyken görev zamanı ilerlemez.

| Kayıt tipi | Önerilen politika |
|---|---|
| Manual | 5 slot / görev |
| Quick | 1 slot / görev; F5/F9 tuş önerisi |
| Auto | Aktif oyun zamanında 120 saniye; 3 döngüsel slot |
| Exit | 1 slot / görev |

### 8.2. Snapshot metadata

`mission_snapshots`: `save_format_version`, `database_schema_version`, `game_version`, `catalog_version`, `map_version`, `payload_format`, `payload`, `checksum`, `simulation_time_ms`, `created_at`, `progress_summary`. SHA-256 checksum saklanan payload baytları üzerinden hesaplanır. JSON TEXT ilk tercih; ölçülen ihtiyaç halinde sürümlü sıkıştırılmış BLOB ve sıkıştırma sonrası boyut sınırı. RNG state gibi 64-bit tam değerler JSON sayı hassasiyetine bırakılmamalı; kayıpsız string/typed dönüşüm kullanılmalıdır.

### 8.3. Yazma ve geri yükleme

```mermaid
flowchart TD
    A[Save request] --> B[Consistent state at simulation boundary]
    B --> C[Serialize and validate detached state]
    C --> D[BEGIN IMMEDIATE]
    D --> E[Insert immutable snapshot]
    E --> F[Update slot pointer and run status]
    F --> G{Commit successful?}
    G -->|Yes| H[Confirm save and resume]
    G -->|No| I[Rollback; preserve old slot]
```

Geri yüklemede önce metadata, checksum, boyut, format, katalog/harita sürümü, oturum durumu ve nesne ilişkileri doğrulanır. Sonra temiz bir oyun sahnesi hazırlanıp kayıtlı nesneler ve bekleyen olaylar geri yüklenir. Başarısız restore, geçerli kariyer veya eski kayıt üzerinde değişiklik yapmaz. Snapshot yüklemek wallet ve kesinleşmiş kariyer verilerini geri sarmamalıdır.

Terminal görevler için slotlar arşivlenebilir veya saklama politikasına göre temizlenebilir; ödüllü yükleme yasaktır. Referanssız snapshot'lar commit sonrası ayrı bir bakım transaction'ında temizlenir. Farklı oyun sürümlerinde birebir deterministik davranış garanti edilmez.

## 9. Godot veri erişim mimarisi

```text
res://
  database/
    catalog/game_catalog.db
    migrations/catalog/
    migrations/player/
    seeds/
    DatabaseManager.gd
    MigrationManager.gd
    BackupManager.gd
    repositories/
      CatalogRepository.gd
      PlayerRepository.gd
      AircraftRepository.gd
      EconomyRepository.gd
      MissionRepository.gd
      SaveGameRepository.gd
  services/
    EconomyService.gd
    FleetService.gd
    MissionService.gd
    save_system/
      SaveGameManager.gd
      GameStateSerializer.gd
      GameStateRestorer.gd
      SaveValidator.gd
  tools/
    json_to_sqlite.py
    validate_database.py
  docs/
    DATABASE_DESIGN.md
    SAVE_GAME_SYSTEM.md
    DATABASE_MIGRATION_PLAN.md
user://
  catalog/                    # Gerekirse export paketinden çıkarılmış katalog
  saves/player_save.db
  backups/
```

| Bileşen | Sorumluluk |
|---|---|
| DatabaseManager | Bağlantı açma, yapılandırma, kapatma, yazma kuyruğu, transaction sınırları |
| CatalogRepository | Katalog okuma ve referans çözümleme; çalışma sırasında write yok |
| Player / Aircraft Repository | Profil, kariyer ve filo sorguları |
| EconomyRepository | Wallet, ledger, idempotent kayıtların SQL işlemleri |
| MissionRepository | Görev yaşam döngüsü ve kesin sonuçlar |
| SaveGameRepository | Snapshot ve slotların atomik kayıt/yükleme işlemleri |
| Economy / Fleet / Mission Service | İş kuralları ve transaction koordinasyonu |
| MigrationManager | Şema sürümleri, migration doğrulama |
| BackupManager | Güvenli yedekleme ve kurtarma |
| SaveGameManager | Görev state serileştirme ve restore orkestrasyonu |

UI/HUD SQL çalıştırmaz; servislerden typed veri veya kontrollü DTO alır. Repository katmanı kendi başına iç içe transaction açmaz; çok repository gerektiren transaction sınırını servis belirler. Tüm sorgular parameter binding kullanır. Tablo/sütun/sıralama ifadeleri kullanıcı girdisinden doğrudan birleştirilmez; whitelist uygulanır.

Godot SQLite eklentisi aday kaynağı: https://github.com/2shady4u/godot-sqlite . Kullanılacak release, Godot alt sürümü, native SQLite sürümü, binding API, read-only davranışı, lisans bildirimi ve Windows/Android/iOS export testleriyle sabitlenmelidir. Eklenti bu belge kapsamında kurulmamış veya test edilmemiştir.

## 10. SQLite başlangıç yapılandırması

| Parametre | Öneri |
|---|---|
| `PRAGMA foreign_keys = ON` | Her bağlantıda, transaction dışında; etkinliği kontrol edilir |
| `PRAGMA busy_timeout = 5000` | Başlangıç değeri; render thread'i bu süre bloke edilmemeli |
| `PRAGMA journal_mode` | Tek yazarlı yerel oyun için DELETE ile başlamak mümkün; WAL ölçüm/test sonrası |
| `PRAGMA synchronous = FULL` | Oyuncu DB'sinde dayanıklılık öncelikli başlangıç politikası |
| `PRAGMA user_version` | Şema sürümünün hızlı kontrolü; migration geçmişiyle uyumlu |
| `PRAGMA foreign_key_check` | Import/migration ve kurtarma sonrasında |
| `PRAGMA quick_check` | Uygun açılış/bakım kontrolü; DB büyüklüğüne göre |
| `PRAGMA integrity_check` | Yedek doğrulama, kurtarma ve bakım |

SQLite bağlantısı başka thread'e kontrolsüz paylaşılmaz; plugin'in thread garantileri doğrulanır. Oyun state kopyası ana thread'de tutarlı simülasyon sınırında alınır. Eğer worker thread ile yazma destekleniyorsa worker kendi bağlantısına sahip olur. Uygulama içindeki yazmalar tek kuyrukta sıralanır. WAL kullanılıyorsa checkpoint davranışı, disk alanı, `-wal`/`-shm` dosyaları ve mobil yaşam döngüsü test edilir.

## 11. Performans ve cache

- Katalog başlatmada doğrulanır ve ihtiyaç duyulan tanımlar belleğe yüklenir. Katalog cache sürümü katalog dosyasıyla eşleşir.
- Görevde `_process` ve `_physics_process` içinde DB sorgusu veya kayıt yapılmaz. HUD ve animasyonlar RAM state'ini okur.
- Kariyer state'i, başarılı DB commit sonrası cache'e yansır; rollback sonrası eski değer korunur. Katalog salt okunur olduğundan çalışma boyunca değişmez cache kullanılabilir.
- Hangar, geçmiş, bakım ve kayıt listelerinde sayfalama ve uygun indeksler kullanılır. Büyük snapshot payload kayıt listesinde okunmaz; metadata yeterlidir.
- Snapshot serileştirme, DB yazma, restore süresi, dosya büyüklüğü ve frame time ayrı ölçülür. Hedef donanım belli olmadığından kesin performans garantisi verilmez.
- SQLite ANALYZE/PRAGMA optimize, bakım zamanında ve ölçümle değerlendirilir; aktif görevde uzun bakım işlemleri yapılmaz.

## 12. Güvenlik ve veri bütünlüğü

| Tehdit / risk | Kontrol |
|---|---|
| Çökme veya güç kaybı | Transaction, doğru journal/synchronous, doğrulanmış yedek |
| SQL injection | Parameter binding ve whitelist |
| Hatalı kayıt | Constraint, tür ve sınır doğrulaması |
| Katalog bozulması/değişikliği | Hash manifest; yayın sürümünde gerekirse dijital imza ve güvenli kaynak |
| Hatalı snapshot | Checksum, sürüm, boyut, şema ve ID doğrulaması |
| Çift kredi veya ödül | İdempotency key, UNIQUE, tek kesinleştirme transaction'ı |
| Yerel dosyayı elle değiştirme | Tam engelleme mümkün değil; online değer için sunucu otoritesi |
| Gizlilik | Minimum kullanıcı verisi, güvenli OS dizini, gereksiz kişisel bilgi ve token loglamama |

Katalog imzalama uygulanırsa özel anahtar geliştirici yayın ortamında kalır; istemcide yalnızca doğrulama için açık anahtar bulunur. İmzalı manifest dosya hash'i ile katalog sürümünü bağlar. Bu, normal istemcide yetkisiz değişikliği saptar; değiştirilmiş oyun executable'ına karşı mutlak garanti değildir.

Standart SQLite varsayılan olarak şifreleme sağlamaz. SQLCipher veya SEE ancak somut gizlilik ihtiyacı ve platform/lisans uyumluluğu varsa değerlendirilir. Yerel oyunda şifreleme anahtarının istemcide kullanılabilmesi nedeniyle şifreleme kesin anti-cheat sağlamaz. Obfuscation, checksum ve read-only bağlantı da aynı sınırlamaya sahiptir. İstemcide backend sırları veya kalıcı yönetici erişim bilgileri tutulmaz.

## 13. Backup, Recovery ve saklama politikası

- Oyuncu DB'si `user://saves/` altında saklanır. Oyun paketinin güncellenmesi bu dosyayı silmez veya üzerine yazmaz.
- SQLite Backup API veya desteklenen `VACUUM INTO` ile tutarlı yedek alınır. Açık WAL DB'sinin yalnız `.db` dosyasını kopyalamak güvenli değildir. Offline dosya kopyası kullanılacaksa bütün bağlantılar kapatılmalı ve journal/checkpoint durumu doğrulanmalıdır.
- İlk öneri: son 3 döngüsel doğrulanmış DB yedeği, migration öncesi ayrı korunmuş yedek, önemli kalıcı olaylar sonrasında uygun sıklıkta yedek. Kesin aralık disk ve performans testlerine bağlıdır.
- Yedek geçici dosyaya oluşturulur; integrity/FK kontrolü ve sürüm kontrolü sonrasında kullanılabilir olarak işaretlenir. Yeni sağlam yedek oluşmadan son sağlam kopya kaldırılmaz.
- Kurtarma sırasında aktif bağlantılar kapatılır. Bozuk dosya ve ilgili yan dosyalar karantinaya alınır; yedek ayrı yerde doğrulanıp kontrollü olarak devreye alınır. Başarısız kurtarmada yeni boş kariyer sessizce oluşturulmaz.
- Kayıt slotları ile DB yedekleri farklıdır: slot bir görev checkpoint'i, yedek tüm kariyer veri tabanının kurtarma kopyasıdır. Eski DB yedeği yüklemek daha yeni kariyer ilerlemesini kaybettirebilir; kullanıcıya açıkça bildirilir.
- Kayıt silme, export ve import UI akışları kullanıcı onayı ve dosya doğrulaması gerektirir. Zorla uygulama kapatıldığında son kayıt garanti edilemez; otomatik kayıt kayıp penceresini azaltır.

## 14. Schema, katalog ve snapshot versioning

| Sürüm | Sorumluluk |
|---|---|
| Database schema version | SQL tablo/kolon/constraint yapısı |
| Catalog version | Yayınlanan statik içerik |
| Game version | Oyun uygulaması |
| Map version | Görev sahnesi ve nesne kimlikleri |
| Save format version | Snapshot payload sözleşmesi |

Migration dosyaları sıralı, tek yönlü ve değişmez olmalıdır (`001_initial_schema.sql`, `002_add_mission_saves.sql`, vb.). Uygulanmış dosya sonradan değiştirilmez; yeni migration eklenir. Migration ID ve checksum geçmişte saklanır. `user_version` yalnız başarılı migration sonrasında güncellenir. SQLite DDL değişikliği gerekiyorsa desteklenen ALTER veya güvenli yeniden tablo oluşturma yöntemi test edilir. Transaction dışında yapılması gereken pragma/işlemler ayrıca planlanır.

Migration öncesi yedek, yeterli disk alanı ve şema sürümü kontrolü zorunludur. Başarısız migration'da önceki geçerli kayıt korunur; daha yeni DB sürümü sessizce downgrade edilmez. Snapshot format dönüşümü SQL migration'dan bağımsız yönetilir. Katalog ve harita değişikliklerinde devam eden görevlerin uyumluluğu ayrıca kontrol edilir.

## 15. JSON'dan SQLite'a dönüşüm planı — özet

Ayrıntılı alan eşlemeleri ve çalıştırılabilir migration planı `DATABASE_MIGRATION_PLAN.md` belgesinde, kaynak envanteri çıktıktan sonra hazırlanacaktır.

| Faz | İş | Kabul ölçütü |
|---|---|---|
| DB-00 | JSON ve Godot kaynak envanteri | Tüm dosyalar, alanlar, ID, default, yazma noktaları ve bağımlılıklar raporlandı |
| DB-01 | Plugin ve temel SQLite PoC | Windows export, parametre binding, FK, rollback, read-only doğrulandı |
| DB-02 | Fiziksel şema ve katalog build | Nihai ERD, DDL, indeksler, şema versiyonu ve katalog doğrulaması tamam |
| DB-03 | JSON import/migration aracı | Staging veri tabanına dönüştürme; kaynak JSON değişmedi |
| DB-04 | Veri eşdeğerliği | Kayıt sayısı, kimlikler, kredi, filo, görev, bakım ve sipariş durumları eşleşti |
| DB-05 | Repository/Service katmanı | Mevcut oyun kuralları korunarak veri erişimi ayrıldı |
| DB-06 | Mission Save entegrasyonu | SAVE_GAME_SYSTEM P0 testleri geçildi |
| DB-07 | Paralel doğrulama ve cutover | JSON ve SQLite okuma sonuçları eşdeğer; tek yazma otoritesi SQLite |
| DB-08 | Backup/Recovery ve hata testleri | Hata, disk dolu, restore ve eski kayıt senaryoları doğrulandı |
| DB-09 | JSON runtime erişimini kaldırma | Geri dönüş planı ve kaynak arşiv hazır; yeni kayıtlar kaybolmuyor |
| DB-10 | Mobil export ve gelecekteki servisler | Ayrı faz; hedef platform doğrulamaları |

Paralel doğrulama iki bağımsız canlı veri yazma otoritesi anlamına gelmez. Önce salt okunur gölge karşılaştırma veya test kopyaları kullanılır. Cutover sonrasında eski JSON'a geri dönmek yeni SQLite değişikliklerini kaybettirebilir; geri dönüş için açık export/migration veya doğrulanmış yedek stratejisi gereklidir. Kaynak dosyalar doğrulanmadan silinmez. Migration tekrar çalıştırılırsa aynı kaynak içeriği ikinci kez çoğaltmamalıdır.

## 16. Gelecekte online mimari

```mermaid
flowchart TD
    PC[PC - SQLite] --> API[HTTPS Backend API]
    MOB[Android / iOS - SQLite] --> API
    API --> AUTH[Authentication / Validation]
    AUTH --> PG[(PostgreSQL)]
```

Şimdilik backend zorunlu değildir. İleride hesap, cihazlar arası cloud save, global skorlar, reklam ödülleri ve satın alma kayıtları için PostgreSQL değerlendirilebilir. İstemci doğrudan PostgreSQL'e bağlanmaz. Sunucu otoritesi olan ekonomik olaylar ve rekabetçi skorlar yalnızca istemcinin beyanıyla doğrulanmış sayılmaz. Ödüllü reklamlar için destekleniyorsa sağlayıcının server-side doğrulaması ve idempotent ödül kaydı kullanılır. Offline kariyer ile online değerlerin birleştirilmesi, sync çatışmaları, tekrar oynatma ve erişim yetkileri için ayrı tasarım gerektirir. Bu fazın veritabanı ve API maliyetleri henüz hesaplanmamıştır.

## 17. Test planı ve kabul kriterleri

| ID | Senaryo | Beklenen sonuç |
|---|---|---|
| DB-T01 | Tüm bağlantılarda foreign_keys | FK etkin; geçersiz yerel referans reddedilir |
| DB-T02 | Geçersiz katalog ID | Service işlemi reddeder; yanlış nesne yaratılmaz |
| DB-T03 | Katalog update | Oyuncu DB'si değişmez, eski ID'ler çözülür veya açık uyumsuzluk |
| DB-T04 | Geçersiz miktar / bakiye | Constraint veya iş kuralı reddeder |
| DB-T05 | Yetersiz krediyle sipariş | Ledger, wallet ve sipariş değişmez |
| DB-T06 | Dolu hangar ve bekleyen sipariş | Kapasite aşılmaz |
| DB-T07 | Sipariş ortasında hata | Tam rollback |
| DB-T08 | Aynı sipariş isteği tekrar | Tek maliyet ve tek sipariş |
| DB-T09 | Teslimat/gün işlemi tekrar | Çifte teslimat veya çifte maliyet yok |
| DB-T10 | Bakım ve filo durumu | Atomik güncelleme; uygun olmayan araç kullanılamaz |
| DB-T11 | Ledger mutabakatı | Açılış dahil hareket toplamı wallet ile eşleşir |
| DB-T12 | Görev sonucunu iki kez kesinleştir | Tek sonuç ve ödül |
| DB-T13 | Bir kariyerde ikinci açık görev | Engellenir |
| DB-T14 | Başka kariyere ait araç | Engellenir |
| DB-T15 | Başka görevin snapshot'ını slota bağla | Engellenir |
| DB-T16 | Save işlemi ortasında çökme | Son geçerli slot korunur |
| DB-T17 | Keşif, hasar, tüketim, zaman ve RNG restore | SAVE_GAME_SYSTEM sözleşmesine uygun |
| DB-T18 | Terminal görevin eski slotunu yükle | Ödüllü devam engellenir |
| DB-T19 | Kaydet ve çık başarısız | Eski kayıt korunur; hata gösterilir |
| DB-T20 | Eski JSON import | Kayıt sayıları ve anlamlı değerler eşleşir |
| DB-T21 | Import tekrar | Duplicate oluşmaz; orijinal JSON korunur |
| DB-T22 | Migration sırasında hata | Geçerli şema/kayıt korunur, kurtarma mümkün |
| DB-T23 | Daha yeni şema veya snapshot | Açık uyumsuzluk; sessiz silme/downgrade yok |
| DB-T24 | Yedek oluşturma ve restore | Integrity/FK kontrolü başarılı, veri eşdeğer |
| DB-T25 | Disk dolu, izin yok veya kilit | Güvenli hata; yarım işlem ve UI donması kontrol edilir |
| DB-T26 | Bozuk payload / checksum | Restore reddedilir; sağlam alternatif korunur |
| DB-T27 | SQL injection girişimi | Parametre olarak işlenir, sorgu yapısı değişmez |
| DB-T28 | Uzun görev boyunca profil ölçümü | Frame döngüsünde DB sorgusu yok; kayıt süreleri raporlanır |
| DB-T29 | Windows export / temiz kurulum | Katalog okunuyor; user:// kalıcı ve yazılabilir |
| DB-T30 | Android/iOS export (sonraki faz) | Plugin, kayıt ve yaşam döngüsü doğrulanır |

P0 kabulü: veri kaybı, çift ödül, tutarsız bakiye, hatalı referans, snapshot yükleme veya yedek kurtarma hatası bulunmamalıdır. Testler henüz uygulanmamıştır. `SAVE_GAME_SYSTEM.md` içindeki SG-01–SG-26 senaryoları ayrıca kullanılmalıdır.

## 18. Öncelikler ve açık kararlar

| Öncelik | Kapsam |
|---|---|
| P0 | JSON envanteri, SQLite, katalog/oyuncu ayrımı, repository, ilişkiler, transaction, ledger, sürümleme, yedek, görev manuel save/resume |
| P1 | Auto/Quick/Exit Save, gelişmiş kayıt UI, katalog imzası, performans iyileştirmeleri, istatistik view'ları |
| P2 | Mobil doğrulama, cloud save, PostgreSQL/API, online ödüller, gerektiğinde çoklu askıdaki görev |

Açık kararlar: mevcut JSON yapısı ve gerçek kolonlar; oyuncu profili ve çoklu kariyer kapsamı; ekipman maliyeti tahsil zamanı; hangar rezervasyonu ve bakım kuralları; Godot ve eklenti sürümü; ID stratejisi; WAL/DELETE; katalog imzalama dağıtımı; snapshot boyut ve kayıt performans bütçesi. Mevcut Godot kaynak kodu ve JSON dosyaları incelenmemiştir. Nihai CREATE TABLE scriptleri bu analizden sonra yazılır. Bu belge hiçbir oyun dosyasını veya oyuncu verisini değiştirmez.

## 19. AI kodlama aracına uygulama talimatı

> `docs/DATABASE_DESIGN.md`, `docs/SAVE_GAME_SYSTEM.md` ve mevcut GDD/TDD/UI/UX belgelerini incele. Önce DB-00 analiz fazını tamamla. Mevcut JSON dosyalarının adlarını, şemalarını, örnek kayıt tiplerini, ID ilişkilerini, default değerlerini ve okuma/yazma noktalarını envantere al. Ekonomi, bakım, sipariş, görev başlatma/sonuç, keşif ve mevcut kayıt akışlarını incele. Katalog ve oyuncu verilerini ayır; önerilen tablo/kolonlarla kaynak alan eşlemesini, eksik veya çakışan bilgileri raporla. SQLite eklentisi için Godot sürümü ve export uyumluluğu değerlendirmesini yap. Fazlara göre DDL, migration, repository, test ve rollback planı öner. Oyun mekaniğini ve denge değerlerini değiştirme. Analiz onaylanmadan mevcut dosyalara, oyuncu kayıtlarına veya oyun koduna müdahale etme. Bir sonraki fazda küçük PoC ile başlayıp her değişikliği Git üzerinden ayrı doğrulanabilir commit olarak yönet.

## 20. Teknik başvuru kaynakları

- SQLite dokümantasyonu: https://www.sqlite.org/docs.html
- Foreign keys: https://www.sqlite.org/foreignkeys.html
- Transaction: https://www.sqlite.org/lang_transaction.html
- WAL: https://www.sqlite.org/wal.html
- Backup API: https://www.sqlite.org/backup.html
- PRAGMA: https://www.sqlite.org/pragma.html
- Godot SQLite eklentisi: https://github.com/2shady4u/godot-sqlite
- Godot veri yolları: https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html

Bu bağlantılar uygulama aşamasında doğrulanacak teknik başvuru noktalarıdır; eklenti uyumluluğu veya performans testi yapılmış olduğu anlamına gelmez.
