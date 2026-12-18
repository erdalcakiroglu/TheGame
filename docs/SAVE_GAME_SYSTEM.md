# Air Force Commander — Save Game System

**Dosya:** `SAVE_GAME_SYSTEM.md`  
**Sürüm:** 1.0  
**Tarih:** 2026-12-08  
**Durum:** Tasarım önerisi / uygulama öncesi  
**Platform:** Godot 4.x / GDScript / Windows PC; gelecekte Android, iOS ve tablet  
**İlgili belgeler:** `GDD.md`, `TDD.md`, `ROADMAP.md`, `UI_UX_DESIGN.md`, planlanan `DATABASE_DESIGN.md` ve `DATABASE_MIGRATION_PLAN.md`

## 1. Amaç ve kapsam

Oyuncu uzun veya zor bir görevi tek oturumda bitirmek zorunda kalmamalıdır. Görev sırasında kaydedebilmeli, oyunu kapatabilmeli ve daha sonra aynı görev oturumuna kaldığı yerden dönebilmelidir.

Temel gereksinimler:

- Daha önce keşfedilmiş sabit hedefler yeniden keşfedilmek zorunda kalmamalıdır.
- Yok edilmiş hedefler tekrar oluşturulmamalı, hasarlı hedefler eski hasarlarını korumalıdır.
- Kullanılmış mühimmatlar geri gelmemeli, kalan ekipman miktarı doğru yüklenmelidir.
- Hava aracı durumu, görev ilerlemesi, enerji, süre, hava şartları ve kurgusal oyun dünyası korunmalıdır.
- Oyun kapalıyken görev zamanı ilerlememelidir.
- Kayıt yükleme işlemi kredi, ödül, bakım veya filo durumunda tutarsızlık oluşturmamalıdır.
- Kayıt ve geri yükleme PC ile sınırlı tasarlanmamalıdır.

Bu belge mevcut oyun mekaniklerinin yeniden tasarlanmasını gerektirmez. Kurgusal oyun durumunu olduğu gibi saklama ve geri yükleme altyapısını tanımlar. Gerçek silah performansı veya operasyonel simülasyon modeli eklemez.

## 2. Tasarım kararları

| Karar | Önerilen yaklaşım |
|---|---|
| Veri tabanı | SQLite |
| Statik oyun verileri | `game_catalog.db` — salt okunur bağlantı |
| Oyuncu ve görev kayıtları | `player_save.db` |
| Kariyer verisi | İlişkisel tablolar |
| Anlık görev durumu | Sürümlü JSON snapshot, SQLite içinde |
| Aktif görev | İlk sürümde kariyer başına en fazla bir aktif veya askıda görev |
| Görev zamanı | Oyun kapalıyken donar |
| Geri yükleme | Aynı mission_run_id üzerinden |
| Otomatik kayıt | Döngüsel slotlar |
| Kayıt bütünlüğü | Atomik transaction, doğrulama, checksum ve yedekleme |
| Mobil | Aynı veri formatı; yaşam döngüsü olayları desteklenecek |

SQLite entegrasyonu mevcut JSON dönüşümüyle aynı geliştirme fazında ele alınmalıdır. Mevcut JSON dosyaları analiz edilmeden kesin kolon eşleştirmeleri yapılmamalıdır.

## 3. Career Save ve Mission Save

| Veri | Career Save | Mission Save |
|---|---|---|
| Oyuncu profili, üs günü, kredi | Evet | Referans |
| Filo, sipariş, bakım | Evet | İlgili araç referansı |
| Görev geçmişi ve rekorlar | Evet | Hayır |
| Görev oturumu kimliği | Evet | Evet |
| Keşif ve görev ilerlemesi | Hayır | Evet |
| Hedeflerin hasarı ve yok edilme durumu | Hayır | Evet |
| Kalan ekipman ve enerji | Hayır | Evet |
| Araç durumu ve oyun konumu | Hayır | Evet |
| Görev saati ve hava şartları | Hayır | Evet |
| Rastgele sayı üreteci durumu | Hayır | Evet |
| Kamera ve HUD tercihleri | Genel tercih | Gerekli görev görünümü |

Kariyer kaydı kalıcı ekonomi ve filo durumunun otoritesidir. Görev snapshot'ı ise belirli bir görev oturumunun geçici dünya durumunun otoritesidir. Snapshot yüklemek kariyer bakiyesini eski bir değere döndürmemelidir.

## 4. Örnek kullanıcı senaryosu

Tamamen örnek kayıt kartı:

| Bilgi | Değer |
|---|---|
| Görev | Operasyon 04 — Takımada Baskını |
| Araç | İHA-42 |
| Geçen süre | 11:13 |
| Kalan süre | 03:47 |
| Keşfedilen hedef | 5/7 |
| Tamamlanan görev hedefi | 2/3 |
| Gövde | %64 |
| Enerji | %42 |
| Kalan ekipman | 3/8 |
| Hava | Bulutlu |

Oyuncu **Kaydet ve Çık** seçeneğini kullanır. Daha sonra ana menüden **Göreve Devam Et** dediğinde aynı görev oturumu yüklenir. Üs günü, süre ve kaynaklar kendiliğinden ilerlemez. Önceki hedeflerin ve ekipmanların durumu korunur.

## 5. Keşif hafızası (Discovery Persistence)

Keşfedilmiş olma ile şu anda görünür olma farklı kavramlardır.

| Durum | Açıklama |
|---|---|
| Undiscovered | Oyuncu henüz nesneyi keşfetmemiştir. |
| Discovered / Visible | Nesne keşfedilmiş ve mevcut oyun görünürlüğünde bulunmaktadır. |
| Discovered / Not Visible | Nesne daha önce keşfedilmiştir; şu an görünür değildir. |
| Destroyed | Yok edilmiş nesne; keşif bilgisi ve sonuç korunur. |

- Sabit kurgusal hedeflerde `is_discovered` görev boyunca korunmalıdır.
- Hareketli oyun nesneleri için son bilinen konum ve son görülme oyun zamanı saklanabilir; bunlar canlı konum olarak gösterilmemelidir.
- Güncel görünürlük yükleme sonrasında mevcut oyun görünürlük kurallarıyla yeniden hesaplanabilir.
- Keşfedilmemiş nesneler yükleme sırasında kullanıcıya yanlışlıkla gösterilmemelidir.
- Yok edilmiş, keşfedilmiş ve tamamlanmış görev hedefi kavramları birbirinden bağımsız tutulmalıdır.
- Keşfedilen harita bölgeleri mevcut oyun destekliyorsa snapshot içinde saklanmalıdır.

## 6. Snapshot kapsamı

Kaydedilecek alanlar mevcut oyun veri modeline göre kesinleştirilecektir. Aşağıdaki liste veri kategorilerini ve örnek sözleşmeyi tanımlar.

| Grup | Saklanacak veri |
|---|---|
| Kimlik | mission_run_id, mission_id, map_id, campaign_id, kalıcı nesne ID'leri |
| Araç durumu | Mevcut oyun konumu, yönelim, hız, irtifa, can, enerji, geçen uçuş süresi, mevcut state |
| Ekipman | Başlangıç yüklemesi referansı, kalan adetler, kullanılan adetler |
| Hedefler | Nesne ID, mevcut can/hasar, yok edilme durumu, oyun içi aktiflik |
| Keşif | Keşfedilmiş nesne ID'leri, ilk keşif zamanı, son bilinen oyun konumu, keşfedilmiş bölgeler |
| Görev hedefleri | Her objective için ilerleme ve tamamlanma durumu |
| Diğer nesneler | Mevcut kurgusal savunma, radar ve hareketli nesnelerin oyun state'i |
| Dünya | Geçen süre, süre limiti, hava durumu, gün saati, mevcut zaman ölçeği |
| Rastgelelik | RNG seed ve mevcut RNG state; birden çok RNG varsa her birinin kimliği ve state'i |
| Devam eden olaylar | Mevcut oyun motorunun kaydedilmesi gereken bekleyen olayları ve geçici nesneleri |
| İstatistik | Skor, görev sayaçları, ekipman tüketimi, diğer mevcut oyun istatistikleri |
| Görünüm | Kamera modu ve gerekli kullanıcı görünüm tercihleri |

Node referansları, RID, sinyal bağlantıları ve GPU/animasyon nesneleri doğrudan serileştirilmemelidir. Geri yüklenebilir ilkel veri tipleri ve kalıcı kimlikler kullanılmalıdır. Godot Vector3 ve yönelim gibi tipler açık veri sözleşmeleriyle sayısal bileşenlerine dönüştürülmelidir. Görsel efektler, kayıtlı oyun durumundan yeniden oluşturulabilir.

RNG state gibi 64 bit tamsayıların JSON sayı dönüşümlerinde hassasiyet kaybına uğramaması için metin olarak saklanması ve yüklemede doğrulanması önerilir. Aynı RNG state'i tek başına farklı motor sürümlerinde birebir deterministik sonuç garantilemez.

## 7. Veri tabanı mimarisi

```mermaid
flowchart TD
    A[Godot Game State - RAM] --> B[SaveGameManager]
    B --> C[GameStateSerializer]
    C --> D[SaveValidator]
    D --> E[SaveGameRepository]
    E --> F[(player_save.db)]
    G[(game_catalog.db - read only)] --> H[GameStateRestorer]
    F --> H
    H --> A
```

Görev sırasında her frame SQLite sorgusu yapılmamalıdır. Oyun state'i bellekte yönetilir. Yalnızca kayıt olaylarında tutarlı snapshot alınır.

### 7.1. İlişkisel veri ve snapshot ayrımı

Kariyer, kredi hareketleri, filo ve görev geçmişi normal ilişkisel tablolarda kalır. Anlık dünya durumu sürümlü bir JSON snapshot olarak SQLite'a yazılır. İlk sürümde her nesne grubu için ayrı snapshot tablosu oluşturmak zorunlu değildir. Böylece yeni oyun nesneleri eklendiğinde gereksiz schema değişiklikleri önlenir.

### 7.2. Önerilen tablolar

| Tablo | İşlev |
|---|---|
| `player_campaigns` | Kariyer kimliği ve durumu; mevcut tasarımdan |
| `player_aircraft` | Oyuncu filosu; mevcut tasarımdan |
| `player_mission_runs` | Görev oturumu, kariyer, görev ve durum bilgileri |
| `player_mission_loadouts` | Başlangıç ekipman seçimi |
| `player_mission_results` | Kesinleşmiş görev sonucu |
| `player_credit_transactions` | Ekonomik işlem ledger'ı |
| `mission_save_slots` | Kayıt türü, slot numarası, güncel snapshot referansı |
| `mission_snapshots` | Değişmez snapshot payload ve metadata |
| `schema_migrations` | SQLite şema geçmişi |

İleride sorgulama veya performans ihtiyacı kanıtlanırsa `mission_snapshot_aircraft`, `mission_snapshot_targets`, `mission_snapshot_equipment`, `mission_snapshot_defense`, `mission_snapshot_objectives`, `mission_snapshot_discovery`, `mission_snapshot_world`, `mission_snapshot_entities` gibi detay tabloları değerlendirilebilir. Aynı verinin JSON ve ilişkisel tablolarda iki bağımsız otorite olarak tutulmasından kaçınılmalıdır.

### 7.3. Kavramsal tablo alanları

**player_mission_runs**

- `mission_run_id` — PK, kalıcı görev oturumu ID
- `campaign_id` — FK
- `mission_id`, `map_id`, `aircraft_instance_id` — ilgili katalog/filo referansları
- `status` — görev yaşam döngüsü
- `started_at`, `updated_at`, `finished_at`
- `catalog_version`, `map_version`

**mission_save_slots**

- `save_slot_id` — PK
- `mission_run_id` — FK
- `slot_type` — manual / quick / auto / exit
- `slot_index` — slot numarası
- `display_name` — kullanıcıya gösterilecek isim
- `current_snapshot_id` — geçerli snapshot referansı
- `updated_at`
- UNIQUE: (`mission_run_id`, `slot_type`, `slot_index`)

**mission_snapshots**

- `snapshot_id` — PK
- `mission_run_id` — FK
- `created_at` — UTC kayıt zamanı
- `simulation_time_ms` — oyun zamanı
- `save_format_version`, `database_schema_version`, `game_version`, `catalog_version`, `map_version`
- `progress_summary` — kullanıcıya gösterilecek özet; snapshot ile aynı işlemde üretilir
- `payload_format` — JSON veya gelecekte sıkıştırılmış format
- `payload` — JSON TEXT; gerekirse BLOB
- `checksum` — saklanan payload baytlarının bütünlük özeti

Slot referansı mutlaka aynı görev oturumuna ait snapshot'ı göstermelidir. Bu kural composite FK veya uygulama doğrulamasıyla korunmalıdır. SQLite fiziksel veri tabanları arasında native FK desteklemediğinden katalog ID referansları uygulama katmanında ayrıca doğrulanmalıdır.

Bu bölüm nihai DDL değildir. Mevcut JSON alanları ve veri tabanı şeması görülmeden veri tipleri, indexler ve migration scriptleri kesinleştirilmemelidir.

## 8. Görev yaşam döngüsü

```mermaid
stateDiagram-v2
    [*] --> PREPARING
    PREPARING --> ACTIVE: Start
    ACTIVE --> ACTIVE: Save / Load checkpoint
    ACTIVE --> SUSPENDED: Save and Exit
    SUSPENDED --> ACTIVE: Resume
    ACTIVE --> COMPLETED: Success
    ACTIVE --> FAILED: Failure
    ACTIVE --> ABANDONED: Abandon
    SUSPENDED --> ABANDONED: Confirm abandon
    COMPLETED --> [*]
    FAILED --> [*]
    ABANDONED --> [*]
```

- İlk sürümde aynı kariyer için yalnızca bir aktif veya askıya alınmış görev bulunur.
- Görevdeki araç ve ilgili kaynaklar görev sona erene kadar başka görevde kullanılamamalıdır.
- Askıdaki görev varken başka görev başlatma ve üs gününü ilerletme, ilk sürümde engellenmelidir. Daha esnek davranış ileride ayrı bir tasarım kararıdır.
- Tamamlanan, başarısız veya terk edilen oturum yeniden ödül üretecek şekilde yüklenemez.
- Yeniden oynama desteklenirse yeni mission_run_id ile başlatılır ve mevcut ödül kurallarına tabi olur.

## 9. Kayıt türleri ve slot politikası

| Tür | Tetikleyici | Başlangıç önerisi |
|---|---|---|
| Manual Save | Duraklatma menüsünden | 5 slot |
| Quick Save | PC: F5 | 1 slot |
| Auto Save | Aktif oyun zamanına göre 120 saniyede bir | 3 döngüsel slot |
| Exit Save | Kaydet ve Çık | 1 slot |
| Career Save | Kalıcı işlemlerin commit edilmesi | SQLite transaction |

PC için F9 hızlı yükleme önerilir; kayıt yükleme mevcut ilerlemeyi kaybettirecekse onay alınmalıdır. F5/F9 tuşları mevcut giriş eşlemeleri incelenerek kesinleştirilecektir.

- Otomatik kayıt, yükleme ekranında veya sonuç kesinleştirme işlemi sürerken çalıştırılmaz.
- Aynı anda birden fazla kayıt isteği geldiğinde tek yazma kuyruğunda birleştirilir veya sıralanır.
- Otomatik kayıt oyun kapalıyken veya duraklatılmışken zaman ilerletmez.
- Yeni snapshot commit edilmeden eski slot referansı ve önceki sağlam kayıt değiştirilmemelidir.
- Kullanılmayan eski snapshot'lar yalnızca hiçbir slot tarafından referans edilmediklerinde ve saklama politikası izin verdiğinde temizlenir.
- Manuel slot üzerine yazılırken kullanıcıya açık onay gösterilir.
- İşletim sistemi zorla kapatma durumunda çıkış kaydının çalışacağı garanti edilemez; otomatik kayıt bu riski azaltır.

## 10. Kaydetme iş akışı

1. Manuel, otomatik, hızlı veya çıkış kaydı talebi alınır.
2. Mevcut görev oturumu ve kayıt yapılabilir durum doğrulanır.
3. Simülasyonun tutarlı bir güncelleme sınırında, ana thread üzerinde gerekli state kopyası alınır.
4. Kopya serileştirilir; ID, enum, veri tipi ve oyun bütünlüğü kontrolleri yapılır.
5. Payload ve checksum oluşturulur.
6. Tek SQLite transaction başlatılır; yeni snapshot eklenir, slot referansı ve gerekli oturum metadata'sı güncellenir.
7. COMMIT başarılıysa kayıt onaylanır. Hata olursa ROLLBACK uygulanır; eski sağlam kayıt korunur.
8. Normal kayıt ise oyun devam eder. Çıkış kaydı ise commit tamamlandıktan sonra menüye dönülür veya oyun kapatılır.

Snapshot kopyası alındıktan sonraki serileştirme ve I/O, mevcut SQLite eklentisinin thread güvenliği izin veriyorsa arka iş parçacığında yürütülebilir. Aktif Godot scene tree'ye arka thread'den erişilmemelidir. İlk sürümde güvenli ve ölçülmüş senkron uygulama da kabul edilebilir.

## 11. Geri yükleme iş akışı

1. Seçili slot ve mission_run_id okunur.
2. Oturumun yüklenebilir durumda olduğu doğrulanır.
3. Checksum, payload boyutu, şema ve içerik sürümleri kontrol edilir.
4. Gerekliyse sürümlü snapshot migration uygulanır; orijinal kayıt korunur.
5. Uyumlu katalog ve harita yüklenir; simülasyon duraklatılmış halde tutulur.
6. Nesneler kalıcı ID'leriyle oluşturulur veya eşleştirilir; ikinci aşamada nesne ilişkileri bağlanır.
7. Kaydedilmiş dünya durumu, keşif, görev ilerlemesi ve RNG state geri yüklenir.
8. Başlangıç ödülleri, görev başlatma maliyetleri ve tek seferlik spawn işlemleri tekrar tetiklenmez.
9. UI ve HUD mevcut state üzerinden yenilenir; görünürlük yeniden hesaplanır.
10. Doğrulamalar başarılıysa görev duraklatılmış olarak oyuncuya sunulur ve oyuncu devam edebilir.

Yükleme başarısız olduğunda canlı kariyer state'i değiştirilmemeli; önceki geçerli kayıt seçeneği gösterilmelidir.

## 12. Ekonomi ve transaction tutarlılığı

| Olay | Kural |
|---|---|
| Görev başlatma | Oturum oluşturma ve varsa başlangıç maliyeti atomik olmalıdır. |
| Görev devam ettirme | Yeniden başlatma sayılmaz; başlangıç maliyeti tekrar alınmaz. |
| Kullanıma bağlı ekipman bedeli | Mevcut oyunun tahsilat zamanı korunur; snapshot'taki kullanım sayaçları ve ledger birlikte tutarlı olmalıdır. |
| Görev sonucu | Sonuç, kredi ödülü, araç hasarı ve oturum durumu tek transaction içinde kesinleşir. |
| Ödül | Bir mission_run_id için aynı ödül türü yalnızca bir kez kaydedilir. |
| Terk etme | Mevcut oyun kuralları uygulanır; aynı oturum ikinci kez finalize edilmez. |
| Eski kayıt | Yalnızca yüklenebilir oturumda kullanılabilir. Terminal oturumlarda ödüllü yükleme engellenir. |

Ekonomik işlemler için benzersiz idempotency key ve uygun UNIQUE constraint kullanılmalıdır. Örneğin bir görev ödülünün kimliği görev oturumu ve ödül türüyle ilişkilendirilir. Görev kayıt işlemi tek başına bakiye değiştirmez.

Eğer oyunda ekipman bedeli görev sırasında hemen tahsil ediliyorsa eski snapshot'a dönüşün kaynaklarla ledger arasında çelişki oluşturmaması ayrıca tasarlanmalıdır. İlk tercih, mevcut oyun kuralları izin veriyorsa görev tüketim bedelinin sonuçta tek seferde kesinleştirilmesidir. Mevcut maliyet davranışı kaynak kod incelenmeden değiştirilmemelidir.

## 13. Sürüm yönetimi

| Alan | Örnek |
|---|---|
| save_format_version | 1 |
| database_schema_version | 3 |
| game_version | 0.8.2 |
| catalog_version | 5 |
| map_version | 2 |
| created_at | UTC ISO 8601 |
| checksum | SHA-256 özeti |

Örnek sürüm numaraları mevcut uygulamanın gerçek sürümünü ifade etmez.

- SQLite şema migration ile snapshot format migration ayrı yönetilmelidir.
- Katalog ve harita kimlikleri kalıcı olmalıdır.
- Devam eden görevler için uyumlu içerik sürümü korunmalı veya doğrulanmış migration uygulanmalıdır.
- Daha yeni/desteklenmeyen kayıtlar silinmemeli; açık hata mesajı gösterilmelidir.
- Migration başarısızlığında önceki dosya veya snapshot korunmalıdır.

## 14. Güvenlik, yedekleme ve kurtarma

SQLite veri bütünlüğü sağlar ancak yerel oyuncunun dosyaya müdahalesini kesin olarak engellemez.

- `PRAGMA foreign_keys=ON` her bağlantıda uygulanmalıdır.
- Parametreli sorgular, CHECK / UNIQUE constraint'leri ve kısa transaction'lar kullanılmalıdır.
- Kayıtlar `user://` altında saklanmalıdır; uygulama paketindeki katalog güncellemeleri oyuncu kaydını ezmemelidir.
- Checksum veri bozulmasını saptamak içindir; anti-cheat garantisi değildir.
- Payload boyutu, veri tipi, sınır değerleri, enum ve ID ilişkileri doğrulanmalıdır. Güvenilmeyen snapshot verisinden kod veya rastgele kaynak yolları çalıştırılmamalıdır.
- SQLite Backup API veya uyumlu `VACUUM INTO` yöntemi değerlendirilmeli; aktif WAL veri tabanının yalnızca .db dosyası kopyalanmamalıdır.
- Şema migration öncesinde ve belirli aralıklarla döngüsel yedek alınmalıdır. Kurtarma işlemi geçerli dosyayı ezmeden doğrulanmalıdır.
- WAL / DELETE journal mode seçimi, eklenti ve mobil platform testlerinden sonra kesinleştirilmelidir.
- Gelecekte çevrimiçi skorlar ve ekonomik ödüller sunucu tarafında doğrulanmalıdır.

Önerilen yollar:

```text
user://saves/player_save.db
user://backups/
```

## 15. Godot modül yapısı

```text
save_system/
  SaveGameManager.gd
  GameStateSerializer.gd
  GameStateRestorer.gd
  MissionSnapshot.gd
  AutoSaveManager.gd
  SaveSlotManager.gd
  SaveValidator.gd
  SaveMigrationManager.gd
  SaveGameRepository.gd
```

| Modül | Sorumluluk |
|---|---|
| SaveGameManager | Kayıt/yükleme orkestrasyonu ve eş zamanlılık kontrolü |
| GameStateSerializer | Tutarlı state'i taşınabilir snapshot verisine dönüştürme |
| GameStateRestorer | Nesne eşleştirme ve state geri yükleme |
| MissionSnapshot | Sürümlü snapshot veri sözleşmesi |
| AutoSaveManager | Zamanlama ve döngüsel kayıt |
| SaveSlotManager | Slot seçimi, listeleme, üzerine yazma ve temizleme |
| SaveValidator | Şema, bütünlük ve uyumluluk doğrulaması |
| SaveMigrationManager | Eski snapshot formatlarının dönüşümü |
| SaveGameRepository | SQLite sorguları ve transaction işlemleri |

Mevcut DatabaseManager, Repository, GameState ve MissionManager bileşenleri varsa yeniden kullanılmalıdır. Yeni sınıf adları öneridir; mevcut projede aynı sorumluluğa sahip sınıflar çoğaltılmamalıdır. UI doğrudan SQL çalıştırmamalıdır.

## 16. UI/UX entegrasyonu

Modern Military HUD / Next Generation Air Command Interface tasarımına uyumlu olmalıdır.

| Ekran | Eklenecek işlev |
|---|---|
| Ana menü | Göreve Devam Et, Görev Kayıtları |
| Komuta merkezi | Askıdaki görev kartı, devam et veya onayla terk et |
| Duraklatma menüsü | Devam Et, Kaydet, Yükle, Kaydet ve Çık, Görevi Bırak |
| HUD | Kısa kayıt bildirimi, hata uyarısı |
| Kayıt yönetimi | Manuel/otomatik/hızlı/çıkış kayıtlarını listeleme |
| Ayarlar | Otomatik kayıt tercihi ve erişilebilir giriş eşlemeleri |
| Görev sonuçları | Kayıtların artık yüklenemeyeceği terminal durum |

Kayıt kartında görev adı, kayıt tipi, kayıt tarihi, ilerleme, görev süresi, araç adı, kalan enerji ve ekipman özeti gösterilebilir. Özet sadece doğrulanmış snapshot metadata'sından okunmalıdır. Bozuk veya uyumsuz slotlar sessizce gizlenmemeli; sebebi ve varsa alternatif sağlam kayıt gösterilmelidir.

Yeni oyun başlatılırken mevcut kariyer ve askıdaki görev üzerindeki etkisi açıklanmalıdır. Kayıt başarılı olmadan başarılı bildirimi gösterilmemelidir.

## 17. PC ve mobil uyumluluk

- PC'de klavye kısayolları ve menü desteği sağlanmalıdır.
- Mobilde F5/F9 yerine dokunmatik kayıt ve devam kontrolleri kullanılmalıdır.
- Uygulamanın arka plana alınması uygun olduğunda kayıt talebi oluşturabilir; işletim sistemi bu işlemin bitmesine izin vermeyebilir.
- Düşük depolama, ani kapanma, dosya erişim hataları ve uygulamanın askıya alınması test edilmelidir.
- Cloud Save ve cihazlar arası senkronizasyon gelecekte ayrı bir fazdır. Mevcut cihazda aktif SQLite dosyasının doğrudan senkronize edilmesi önerilmez.

## 18. Uygulama planı

| Faz | İş | Kabul ölçütü |
|---|---|---|
| SAVE-00 | Mevcut JSON, Godot state, görev ve ekonomi akışını analiz et | Alan envanteri ve bağımlılıklar raporlandı |
| SAVE-01 | SQLite ve Repository altyapısını doğrula | Test DB oluşturuluyor, FK ve transaction çalışıyor |
| SAVE-02 | Mission run ve snapshot sözleşmesini oluştur | Kalıcı ID'ler, sürümler ve slot ilişkileri tanımlı |
| SAVE-03 | Snapshot serileştirme ve geri yükleme | Save/load sonrası oyun state eşdeğerliği doğrulandı |
| SAVE-04 | Keşif ve görev ilerlemesi | Keşif, hasar ve tüketilen ekipman korunuyor |
| SAVE-05 | Manuel kayıt ve devam etme | Uygulama kapatılıp yeniden açıldığında devam ediliyor |
| SAVE-06 | Ekonomi ve oturum kesinleştirme | Çift ödül veya çift tahsilat oluşmuyor |
| SAVE-07 | Auto / Quick / Exit Save | Slot rotasyonu ve hata halinde kurtarma çalışıyor |
| SAVE-08 | UI/UX entegrasyonu | Kayıt listesi, devam, hata ve onay akışları çalışıyor |
| SAVE-09 | Migration, backup ve test | Eski kayıt, bozulma, çökme ve performans testleri geçiyor |
| SAVE-10 | PC sürüm doğrulaması | Tüm P0 kabul kriterleri tamamlandı |
| SAVE-11 | Mobil ve cloud hazırlığı | Platforma uygun yaşam döngüsü testleri; sonraki faz |

## 19. Test planı ve kabul kriterleri

| ID | Senaryo | Beklenen sonuç |
|---|---|---|
| SG-01 | Sabit hedefi keşfet, kaydet, uygulamayı yeniden aç | Hedef keşfedilmiş kalır |
| SG-02 | Keşfedilmiş nesne görünürlük dışına çıkar | Keşif korunur; güncel görünürlük doğru gösterilir |
| SG-03 | Henüz keşfedilmemiş nesne varken yükle | Nesne yanlışlıkla görünür olmaz |
| SG-04 | Hasarlı veya yok edilmiş hedefle kayıt al | Hasar ve yok edilme durumu korunur |
| SG-05 | Ekipman tüketildikten sonra kaydet/yükle | Kalan miktar artmaz; kullanım sayacı korunur |
| SG-06 | Araç enerjisi, canı ve oyun durumu değişmişken kaydet | Tüm ilgili state geri yüklenir |
| SG-07 | Oyunu kapatıp daha sonra aç | Görev süresi ve üs günü kendiliğinden ilerlemez |
| SG-08 | Değişmiş hava durumunda kayıt al | Kayıtlı hava/gün saati geri yüklenir |
| SG-09 | Tamamlanmış görev hedefi varken kaydet/yükle | Görev ilerlemesi sıfırlanmaz |
| SG-10 | RNG state kaydet ve kontrollü testte yükle | Aynı desteklenen sürümde RNG dizisi korunur |
| SG-11 | Kayıt yazımı sırasında yapay hata oluştur | ROLLBACK; önceki geçerli slot korunur |
| SG-12 | Payload checksum'ını boz | Kayıt reddedilir; sağlam alternatif sunulur |
| SG-13 | Görev sonucunu iki kez kesinleştirmeyi dene | Ödül ve maliyetler yalnızca bir kez uygulanır |
| SG-14 | Terminal görev snapshot'ını yüklemeyi dene | Ödüllü devam engellenir |
| SG-15 | Askıdaki görev varken başka görev başlat | Çelişkili kaynak kullanımı engellenir |
| SG-16 | Üçten fazla otomatik kayıt al | Döngüsel slot politikası uygulanır; manuel kayıtlar etkilenmez |
| SG-17 | Kaydet ve Çık işlemini başarısız kıl | Çıkıştan önce hata ve yeniden deneme seçeneği gösterilir |
| SG-18 | Eski desteklenen snapshot formatını yükle | Migration başarılı; orijinal korunur |
| SG-19 | Desteklenmeyen yeni kayıt formatını yükle | Açık uyumsuzluk mesajı; kayıt silinmez |
| SG-20 | Aktif veri tabanının yedeğini al ve geri yükle | Yedek bütünlük kontrolünü geçer |
| SG-21 | Eş zamanlı otomatik ve manuel kayıt isteği | Çakışma veya yarım snapshot oluşmaz |
| SG-22 | Disk dolu veya dosya yazma izni yok | Kayıt hatası görünür; mevcut kayıt korunur |
| SG-23 | Uzun görevde kayıt ve yükleme performansını ölç | Kabul edilebilir UI akıcılığı; ölçümler raporlanır |
| SG-24 | Görevde bekleyen oyun olaylarıyla kayıt al | Olaylar kaybolmaz veya iki kez çalışmaz |
| SG-25 | Manuel eski slotu yükle | Geri dönülecek ilerleme açıkça belirtilir |
| SG-26 | Katalog veya harita güncellemesinden sonra devam et | Uyumlu sürüm/migration kullanılır veya güvenli biçimde reddedilir |

Performans için kesin milisaniye bütçesi mevcut sahne büyüklüğü ve hedef cihazlar üzerinde benchmark sonrası belirlenmelidir. Yukarıdaki testler henüz çalıştırılmamıştır.

## 20. Öncelikler

| Öncelik | Özellikler |
|---|---|
| P0 | SQLite transaction, kariyer kaydı, görev snapshot, manuel kayıt/devam, keşif hafızası, ekipman ve hedef state'i, tek seferlik ödül, bozuk kayıt koruması |
| P1 | Otomatik kayıt, çoklu slot, hızlı kayıt/yükleme, çıkış kaydı, gelişmiş kayıt yönetimi |
| P2 | Cloud Save, cihazlar arası senkronizasyon, çoklu askıdaki görevler |

## 21. AI kodlama aracına uygulama talimatı

> `docs/SAVE_GAME_SYSTEM.md` belgesini ve mevcut GDD, TDD, UI/UX belgelerini incele. Önce SAVE-00 analiz fazını gerçekleştir. Mevcut JSON dosyalarını, Godot sahnelerini, görev state'ini, keşif kayıtlarını, ekipman miktarlarını, ekonomi ve filo işlemlerini incele. Her veri alanının mevcut kaynağını ve kayıt/yükleme için gerekli eşleştirmesini raporla. Mevcut SQLite tasarımını veya henüz SQLite'a geçilmediyse geçiş planını dikkate al. Oyun mekaniklerini ve denge değerlerini değiştirme. Yeni modüller oluşturmadan önce yeniden kullanılabilecek mevcut kodu belirle. Kayıt güvenliği, görev oturumu yaşam döngüsü, çift ödül ve eski kayıt uyumluluğu risklerini raporla. Test ve uygulama sırasını öner. Bu analiz onaylanana kadar kaynak kodu ve oyuncu kayıtlarını değiştirme.

## 22. Açık kararlar ve sınırlamalar

- Mevcut Godot kaynak kodu ve JSON dosyaları bu belge hazırlanırken incelenmemiştir.
- Önerilen tablo ve kolon isimleri nihai DDL değil, kavramsal veri sözleşmesidir.
- Kayıt aralığı (120 saniye), slot sayıları, F5/F9 ve tek aktif görev politikası başlangıç tasarım tercihleridir.
- Mevcut ekipman tahsilat zamanının, görev terk etme kurallarının ve kayıtlı oyun verilerinin migration sırasında nasıl korunacağı analiz edilmelidir.
- SQLite eklentisinin seçilen Godot sürümü, işletim sistemi ve mobil export uyumluluğu doğrulanmalıdır.
- Eski kayıtların farklı oyun sürümlerinde birebir deterministik davranışı garanti edilmez.
- Yerel SQLite, checksum veya şifreleme tek başına kesin anti-cheat çözümü değildir.
- Hiçbir oyun kodu, veritabanı dosyası veya mevcut proje dokümanı bu çalışma kapsamında değiştirilmemiştir.

**Sonuç:** Air Force Commander için SQLite üzerinde ilişkisel kariyer verileri ile sürümlü görev snapshot'larını birleştiren kayıt mimarisi önerilmektedir. Öncelik, oyuncunun kaldığı yerden güvenli biçimde devam etmesi ve mevcut oyun ekonomisinin tutarlılığının korunmasıdır.
