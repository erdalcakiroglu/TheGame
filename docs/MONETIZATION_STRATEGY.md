# İHA Simülasyonu — Reklam ve Gelir Stratejisi

| Doküman bilgisi | Değer |
|---|---|
| Dosya | `MONETIZATION_STRATEGY.md` |
| Versiyon | 1.0 |
| Tarih | 9 Aralık 2026 |
| Oyun motoru | Godot Engine (mevcut proje) |
| İş modeli | Free-to-Play (F2P), reklam destekli |
| Durum | Tasarım kararı ve uygulama önerileri |

## 1. Amaç ve temel kararlar

Oyun ücretsiz yayımlanacak ve ana gelir kaynağı reklamlar olacaktır. Temel öncelik oyuncu deneyimini, simülasyon atmosferini ve uzun vadeli oyuncu sadakatini korumaktır. Geliri artırmak için oyuncuların reklamlarla bunaltılması hedeflenmez.

| Konu | Karar / öneri |
|---|---|
| Oyun erişimi | Ücretsiz |
| Reklam hedefi | Oyuncu başına günlük 2–3 reklam |
| Günlük üst sınır | 3 reklam (önerilen kesin sınır, tüm formatlar toplamı) |
| Birincil reklam formatı | İsteğe bağlı ödüllü video (Rewarded Ads) |
| İkincil reklam formatı | Sınırlı geçiş reklamı (Interstitial Ads) |
| Aktif görev / uçuş | Reklam gösterilmez |
| Banner ve açılış reklamları | Kullanılmaz |
| Reklamsız devam | Mümkün |
| Çevrimdışı oyun | Reklam bağlantısı olmadan oynanabilir |
| Pay-to-Win | Uygulanmaz |
| İlk ticari hedef | Android ve Android tablet |
| Sonraki hedef | iOS ve iPad |
| Reklam sağlayıcısı | Google AdMob (öneri) |
| PC sürümü | Reklamsız; mevcut Godot geliştirme süreci korunur |
| Hedef pazar | Global; İngilizce ve Türkçe başlangıç dil desteği önerilir |

Günlük 2–3 reklam bir **azami gösterim hedefidir**, oyuncunun her gün reklam izlemesi zorunlu değildir. Oyuncu hiç reklam görmeden de temel oyun içeriğine erişebilmeli ve görevlerini tamamlayabilmelidir.

## 2. Reklam gösterim stratejisi

### 2.1. Reklam yerleşimleri

| Oyun ekranı / olay | Reklam türü | Önerilen davranış |
|---|---|---|
| Görev tamamlandı | Ödüllü video | İsteğe bağlı ek XP veya kozmetik kredi |
| Hangar / ana menü | Ödüllü video | İsteğe bağlı küçük günlük bonus |
| Görev sonuç ekranı | Geçiş reklamı | Doğal geçişte, seyrek ve limit dahilinde |
| Görev başarısız oldu | — | Reklamsız yeniden deneme mümkün olmalı |
| Görev seçimi | — | Seçim akışı kesilmez |
| Uçuş / keşif / aktif görev | — | Kesinlikle reklam gösterilmez |
| Kaydetme / kayıt yükleme | — | Kesinlikle reklam gösterilmez |
| Oyun açılışı | — | Reklam gösterilmez |
| Ayarlar / duraklatma | — | Reklam gösterilmez |

### 2.2. Önerilen frekans politikası

- Tüm reklam formatları için toplam üst sınır: **3 gösterim / oyuncu / gün**.
- Başlangıç dağılımı: en fazla 2 isteğe bağlı ödüllü reklam ve en fazla 1 geçiş reklamı; geçiş reklamları ilk pilot sürümde kapalı tutulabilir.
- Reklamlar arasında önerilen asgari süre: 10 dakika. Bu değer test sonrasında değiştirilebilir; bir reklamı göstermek için zamanın dolması tek başına yeterli değildir.
- Bir görev sonuç ekranında art arda reklam gösterilmez.
- İlk eğitim görevi ve ilk oyun oturumunda zorunlu reklam gösterilmez.
- Günlük limit dolduğunda oyuncu normal şekilde devam eder; reklam yokluğu hiçbir görevi kilitlemez.
- İnternet yoksa, reklam yüklenmezse veya izin durumu reklam sunumuna elverişli değilse oyun reklamsız devam eder.
- Oyuncu bir reklam teklifini reddettiğinde tekrar tekrar aynı teklif gösterilmez.
- Reklam gösterim kotası, reklam isteği sayısından değil, SDK tarafından bildirilen gerçekleşmiş gösterimlerden düşülür. Eşzamanlı istekler engellenir ve yinelenen bildirimler tekilleştirilir.

### 2.3. Örnek günlük oyun akışı

| Geçen süre | Oyun akışı | Reklam |
|---|---|---|
| 0–5 dakika | Hazırlık ve görev seçimi | Yok |
| 5–15 dakika | Birinci görev | Yok |
| 15. dakika | Görev sonucu | İsteğe bağlı ödüllü reklam |
| 15–30 dakika | İkinci görev ve hangar | Yok |
| 30. dakika | Görev sonucu | İsteğe bağlı ödüllü reklam |
| 30–45 dakika | Üçüncü görev | Yok |
| 45. dakika | Doğal görev geçişi | Opsiyonel geçiş reklamı (etkinse) |
| Günün geri kalanı | Normal oyun | Günlük limit dolduysa yok |

Bu akış örnektir. Görev süreleri oyunun mevcut görev tasarımına göre farklı olabilir. Oyun süresi reklam geliri için doğrudan bir ödeme kriteri değildir ve oyuncunun 30–45 dakika oynaması zorunlu tutulmaz.

### 2.4. Ödüllü reklam kuralları

- Ödül, reklam gösterilmeden önce açıkça belirtilir.
- Oyuncu kendi isteğiyle reklamı başlatır ve reklamsız devam seçeneğini görür.
- Ödül yalnızca reklam SDK'sının ödül kazanıldı bildirimi ile verilir; reklamın kapanması tek başına yeterli değildir.
- Ödül, aynı reklam işlemi için yalnızca bir kere verilir.
- Ödüller sanal XP, kozmetik kredi veya görsel özelleştirme gibi oyun içi avantajlarla sınırlı tutulur; gerçek para karşılığına dönüştürülmez.
- Reklam izlemeyen oyuncu temel görevlerden, kayıt sisteminden veya yeniden deneme hakkından mahrum bırakılmaz.

## 3. Reklam geliri hesaplama modeli

### 3.1. Temel değişkenler

| Metrik | Açıklama |
|---|---|
| DAU (Daily Active Users) | Bir gün içinde oyunu oynayan benzersiz aktif oyuncular |
| Reklam fırsatı / DAU | Oyuncu başına ortalama sunulan reklam fırsatı |
| Gerçekleşme oranı | Fırsatların fiilen geçerli gösterime dönüşen oranı; kabul, reklam bulunabilirliği ve gösterim başarısını birlikte yansıtır |
| Impressions | Gerçekleşmiş reklam gösterimi |
| eCPM | 1.000 reklam gösterimi başına elde edilen tahmini gelir (USD) |
| ARPDAU | Günlük aktif oyuncu başına ortalama reklam geliri |

```text
Günlük gösterim = DAU × Oyuncu başına gerçekleşen ortalama gösterim
Aylık gösterim = Günlük gösterim × 30
Aylık brüt reklam geliri (USD) = Aylık gösterim × eCPM / 1000

Gerçekleşen ortalama gösterim = Reklam fırsatı / DAU × Gerçekleşme oranı
ARPDAU = Oyuncu başına gerçekleşen ortalama gösterim × eCPM / 1000
```

DAU, toplam indirme veya kayıtlı hesap sayısı değildir. Örneğin 100.000 indirme, 10.000 DAU olacağını garanti etmez. Aylık hesaplarda günlük ortalamaların 30 gün boyunca sabit kaldığı varsayılmıştır. Gerçek hesaplama günlük gelirlerin toplamıdır.

### 3.2. eCPM senaryoları

| Senaryo | Ortalama eCPM |
|---|---:|
| Düşük | $1 |
| Planlama / orta | $4 |
| Yüksek | $8 |

Bunlar güncel doğrulanmış reklam tarifeleri veya gelir garantileri değildir; finansal senaryo varsayımlarıdır. Gerçek eCPM ülke, reklam formatı, işletim sistemi, reklam talebi, sezon ve kullanıcı izinlerine göre değişir. Bir reklamın farklı bir markaya ait olması şart değildir; geçerli gösterimler ölçülür. Kendi reklamlarına tıklamak, yapay trafik oluşturmak veya tıklama teşvik etmek yasaktır.

### 3.3. Günlük 2–3 gerçekleşmiş reklam ile aylık brüt gelir

Ortalama eCPM: **$4**; ay: **30 gün**. Tüm DAU üzerinden gerçekleşen ortalama reklam sayısı kullanılmıştır.

| Günlük aktif oyuncu | 2 reklam/gün | 2,5 reklam/gün | 3 reklam/gün |
|---:|---:|---:|---:|
| 100 | $24 | $30 | $36 |
| 500 | $120 | $150 | $180 |
| 1.000 | $240 | $300 | $360 |
| 2.500 | $600 | $750 | $900 |
| 5.000 | $1.200 | $1.500 | $1.800 |
| 10.000 | $2.400 | $3.000 | $3.600 |
| 25.000 | $6.000 | $7.500 | $9.000 |
| 50.000 | $12.000 | $15.000 | $18.000 |
| 100.000 | $24.000 | $30.000 | $36.000 |

### 3.4. Farklı eCPM senaryoları

10.000 günlük aktif oyuncu üzerinden aylık brüt gelir:

| Ortalama eCPM | 2 reklam/gün | 2,5 reklam/gün | 3 reklam/gün |
|---:|---:|---:|---:|
| $1 | $600 | $750 | $900 |
| $2 | $1.200 | $1.500 | $1.800 |
| $4 | $2.400 | $3.000 | $3.600 |
| $8 | $4.800 | $6.000 | $7.200 |

### 3.5. Daha temkinli tahmin: Her oyuncu reklam izlemeyecek

10.000 DAU, günde 2,5 ortalama reklam fırsatı, $4 eCPM:

| Gerçekleşme oranı | Ortalama gösterim / DAU | Aylık gösterim | Aylık brüt gelir |
|---:|---:|---:|---:|
| %25 | 0,625 | 187.500 | $750 |
| %40 | 1,0 | 300.000 | $1.200 |
| %60 | 1,5 | 450.000 | $1.800 |
| %80 | 2,0 | 600.000 | $2.400 |
| %100 | 2,5 | 750.000 | $3.000 |

**Bütçe planlaması için öneri:** Pilot ölçümleri yokken %40–60 gerçekleşme oranını temkinli örnek senaryo olarak kullanmak. Bu oran ölçülmüş bir sektör ortalaması değildir. Günlük 2–3 reklam üst sınırı, tüm oyuncuların bu kadar reklam izleyeceği anlamına gelmez.

### 3.6. Gelir hedefine göre gerekli günlük aktif oyuncu

30 gün ve $4 eCPM; gereken DAU üst tam sayıya yuvarlanmıştır.

| Aylık brüt hedef | 1 gerçekleşmiş reklam/DAU | 2 gerçekleşmiş reklam/DAU | 3 gerçekleşmiş reklam/DAU |
|---:|---:|---:|---:|
| $500 | 4.167 | 2.084 | 1.389 |
| $1.000 | 8.334 | 4.167 | 2.778 |
| $2.500 | 20.834 | 10.417 | 6.945 |
| $5.000 | 41.667 | 20.834 | 13.889 |
| $10.000 | 83.334 | 41.667 | 27.778 |
| $20.000 | 166.667 | 83.334 | 55.556 |

### 3.7. Oyun süresinin etkisi

Oyun süresi tek başına reklam geliri oluşturmaz. Örneğin bir oyuncu iki saat boyunca hiç reklam görmezse reklam geliri sıfırdır. $4 eCPM varsayımıyla iki geçerli gösterim $0,008, üç gösterim $0,012 gelir oluşturur. Oyuncunun daha uzun süre oynaması yalnızca doğal reklam fırsatlarını ve tekrar oynama olasılığını artırabilir. Günlük limit süreye bağlı olarak yükseltilmez.

### 3.8. Brüt gelir ve kârlılık

Tablolardaki değerler reklam geliri tahminidir, net kâr değildir. Vergi, pazarlama ve kullanıcı edinme maliyetleri, mağaza geliştirici hesabı ücretleri, test cihazları, grafik varlıkları, altyapı ve bakım giderleri dahil değildir. Reklam ağı raporlarında geçersiz trafik düzeltmeleri nedeniyle nihai ödeme farklılaşabilir.

```text
Tahmini vergi öncesi sonuç = Kesinleşen reklam geliri − İşletme giderleri
```

## 4. Godot teknik entegrasyon tasarımı

Mevcut Godot projesi korunacaktır. Oyun motoru değişikliği veya SQLite'a geçiş bu çalışmanın ön koşulu değildir. Mevcut JSON veri yapısı ve tamamlanmış görev kaydetme/yükleme sistemi bozulmamalıdır.

Reklam altyapısı ana oyun mantığından ayrılmalı, platforma özel sağlayıcılar üzerinden çalışmalıdır. İlk aşamada sahte reklam sağlayıcısı ile geliştirme yapılabilir.

### 4.1. Önerilen klasör yapısı

```text
res://
  monetization/
    monetization_manager.gd
    ad_provider.gd
    admob_provider.gd
    mock_ad_provider.gd
    no_ad_provider.gd
    ad_policy.gd
    ad_config.gd
    consent_manager.gd
    reward_manager.gd
  analytics/
    analytics_manager.gd
    game_events.gd
```

| Bileşen | Sorumluluk |
|---|---|
| MonetizationManager | Reklam taleplerini yönetmek, güvenli ekran ve uygulama durumunu kontrol etmek |
| AdProvider | Reklam sağlayıcısı için ortak arayüz |
| AdMobProvider | Mobil platformlarda gerçek SDK entegrasyonu |
| MockAdProvider | Editör ve otomatik testlerde başarı, başarısızlık ve ödül senaryoları |
| NoAdProvider | PC / Steam ve desteklenmeyen platformlarda reklamsız davranış |
| AdPolicy | Günlük kota, format kotası, bekleme süresi ve ekran kısıtları |
| AdConfig | Sürüme ve platforma göre reklam konfigürasyonu |
| ConsentManager | Kullanıcı gizlilik tercihleri ve reklam izinleri |
| RewardManager | Ödül doğrulama, tekilleştirme ve kalıcı kaydetme |
| AnalyticsManager | Reklam ve oyun deneyimi metriklerinin ölçümü |

### 4.2. Örnek JSON konfigürasyonu

Aşağıdaki JSON önerilen başlangıç değerleridir; mevcut proje dosyaları incelenmediği için doğrudan uygulanmış kod değildir. Gerçek reklamlar ilk sürümde kapalıdır, SDK test modu ile doğrulanmalıdır.

```json
{
  "monetization": {
    "enabled": false,
    "provider": "mock",
    "test_mode": true,
    "max_ads_per_day": 3,
    "max_rewarded_ads_per_day": 2,
    "max_interstitial_ads_per_day": 1,
    "min_seconds_between_ads": 600,
    "rewarded_ads_enabled": true,
    "interstitial_ads_enabled": false,
    "banner_ads_enabled": false,
    "app_open_ads_enabled": false,
    "allow_ads_during_gameplay": false,
    "allow_offline_gameplay": true,
    "block_interstitial_on_first_session": true,
    "day_boundary": "UTC",
    "allowed_placements": [
      "mission_result",
      "hangar_daily_bonus"
    ]
  }
}
```

Günlük kotaların tamamı birlikte uygulanmalıdır: toplam sınır 3, ödüllü format sınırı 2, geçiş formatı sınırı 1. Önerilen UTC gün sınırı saat dilimi değişikliklerine bağlı tutarsızlıkları azaltır. Çevrimdışı tek cihazlı saklamada sistem saatinin değiştirilmesi veya uygulamanın yeniden kurulmasıyla kota atlatılabilir; kesin hesaplar arası veya cihazlar arası kota gerekirse sunucu taraflı kayıt gerekir. İlk sürümde bu altyapı zorunlu değildir.

### 4.3. Reklam gösterim yaşam döngüsü

```mermaid
flowchart TD
    A[Oyuncu uygun ekranda] --> B{Reklam politikası izin veriyor mu?}
    B -- Hayır --> Z[Reklamsız devam]
    B -- Evet --> C{İzin ve reklam hazır mı?}
    C -- Hayır --> Z
    C -- Evet --> D{Ödüllü reklam mı?}
    D -- Evet --> E{Oyuncu kabul etti mi?}
    E -- Hayır --> Z
    E -- Evet --> F[Reklamı göster]
    D -- Hayır --> F
    F --> G[SDK gösterim bildirimini işle]
    G --> H[Günlük kotayı tek sefer güncelle]
    F --> I[SDK ödül bildirimi varsa doğrula]
    I --> J[Ödülü tek sefer kaydet]
    F --> K[Reklam kapanışında güvenli ekrana dön]
```

Uygulama notu: SDK gösterim, ödül ve kapanış geri bildirimleri farklı zamanlarda gelebilir; işlem kimliği üzerinden idempotent şekilde ele alınmalı, ödülün kalıcı kaydı güvence altına alınmalıdır. Bir reklam aynı anda yalnızca bir kez başlatılmalı; başarısız gösterimde kota düşülmemelidir. Ödül bildirimi gelmeden reklamın kapanması ödül hakkını otomatik olarak oluşturmaz.

### 4.4. Mevcut kayıt sistemi ile uyumluluk

- Günlük reklam sayacı, son gösterim zamanı ve ödül işlem kimlikleri görev kaydından ayrı, kalıcı oyuncu profili verisi olarak saklanmalıdır (`user://` altında ayrı dosya önerilir).
- Eski bir görev kaydının yüklenmesi günlük reklam kotasını veya alınmış reklam ödüllerini geri almamalı, aynı ödülü tekrar oluşturmamalıdır.
- Görev kaydetme ve yükleme sırasında reklam başlatılmamalıdır.
- Reklamdan dönüldüğünde görev sonucu, keşfedilmiş hedefler, kullanılan oyun envanteri ve mevcut ilerleme korunmalıdır.
- Kalıcı yazma işlemleri mümkün olduğunca atomik ve sürümlü olmalıdır. Yerel dosya bütünlüğü mekanizmaları sunucu taraflı doğrulamanın yerini tutmaz.
- SQLite çalışması ertelenmiş olduğundan reklam altyapısı için veritabanı geçişi zorunlu değildir.

## 5. Platform ve dağıtım yaklaşımı

| Platform | Önerilen model |
|---|---|
| Windows / Steam | Reklamsız ücretsiz temel oyun; Steam'in oyun içi reklam kuralları dikkate alınır |
| Android / tablet | Google Play + AdMob |
| iOS / iPad | App Store + desteklenen AdMob entegrasyonu |
| Web | Ayrı değerlendirme; mobil AdMob SDK'sının doğrudan web'de çalıştığı varsayılmaz |

Godot sürümü, hedef platform ve mobil reklam eklentisinin sürüm uyumluluğu uygulamadan önce doğrulanmalıdır. Reklam eklentisinin lisansı, bakım durumu, gerekli Android/iOS SDK sürümleri, kullanıcı izin desteği ve mağaza gereksinimleri incelenmelidir. Bu dokümanda belirli bir eklenti sürümü onaylanmamıştır.

## 6. Ölçüm ve kalite metrikleri

| Metrik | Amaç |
|---|---|
| DAU / MAU | Aktif oyuncu büyüklüğünü ölçmek |
| D1 / D7 / D30 retention | Yeni oyuncuların 1., 7. ve 30. gün geri dönme oranını ölçmek |
| Ortalama oyun ve oturum süresi | Oyunun tekrar oynanabilirliğini değerlendirmek |
| Reklam fırsatı / DAU | Sunulan fırsatları ölçmek |
| Ödüllü reklam kabul oranı | İsteğe bağlı tekliflerin kabulünü ölçmek |
| Reklam gösterim / DAU | Gerçekleşmiş gösterimleri ölçmek |
| Match rate / show rate | Reklam bulunabilirliği ve gösterim başarısını ayırmak |
| eCPM / ARPDAU | Gelir verimliliğini ölçmek |
| Reklam sonrası oturum terk oranı | Reklamın oyun deneyimine etkisini izlemek |
| Ödül hata / tekrar oranı | Ödül sisteminin güvenilirliğini ölçmek |
| Crash-free sessions | Entegrasyonun stabiliteye etkisini ölçmek |

Önerilen olay isimleri: `session_start`, `mission_completed`, `ad_opportunity`, `ad_offer_accepted`, `ad_offer_declined`, `ad_impression`, `ad_reward_earned`, `ad_failed`, `ad_closed`, `daily_cap_reached`.

Gelir raporlamasında reklam ağının kesinleşmiş verileri esas alınmalı; oyun telemetrisi oyuncu deneyimini ve teknik sorunları anlamak için kullanılmalıdır. Pilot sürümde reklamsız kontrol grubu ile günlük en fazla 2 ödüllü reklam grubu karşılaştırılabilir. Daha sonra toplam sınırı aşmadan üçüncü reklam test edilebilir. Başarı sadece gelir artışıyla değil, oyuncu sadakati ve memnuniyetiyle birlikte değerlendirilmelidir.

## 7. Gizlilik ve mağaza uyumluluğu

- AdMob politikaları, geçersiz trafik kuralları ve ödüllü reklam koşulları uygulanmalıdır.
- Geliştirme ve test sırasında gerçek reklam birimleri yerine test reklamları kullanılmalıdır.
- Yayın öncesi KVKK, GDPR ve ilgili pazarların veri gizliliği gereksinimleri değerlendirilmelidir.
- Google UMP ve gerekli olduğu durumlarda iOS ATT gibi izin süreçleri, uygulanabilir güncel gereksinimlere uygun şekilde entegre edilmelidir.
- Gizlilik politikası, Google Play Data Safety ve App Store gizlilik bildirimleri kullanılan SDK'larla tutarlı olmalıdır.
- Oyunun askeri simülasyon teması, şiddet içeriği ve hedef yaş kitlesi doğru beyan edilmelidir. İçerik derecelendirmesi reklam uygunluğunu ve gelir potansiyelini etkileyebilir.
- Reklam politikaları zamanla değişebileceğinden yayın öncesinde resmi kaynaklar yeniden kontrol edilmelidir.

Başvuru kaynakları (uygulama öncesinde güncel sürümleri kontrol edilecek):

- Google AdMob: https://admob.google.com/
- AdMob Yardım: https://support.google.com/admob/
- Google Mobile Ads SDK: https://developers.google.com/admob
- Godot dokümantasyonu: https://docs.godotengine.org/
- Steam reklam politikası: https://partner.steamgames.com/doc/marketing/advertising
- Google Play politikaları: https://play.google.com/about/developer-content-policy/
- Apple App Store Review Guidelines: https://developer.apple.com/app-store/review/guidelines/

## 8. Uygulama yol haritası ve kabul kriterleri

| Faz | Çalışma | Çıktı |
|---|---|---|
| 1 | Reklam politikası ve konfigürasyon | Günlük 3 üst sınırı, yasak ekranlar, varsayılan kapalı reklam |
| 2 | Godot bağımsız reklam modülü | Mock ve NoAdProvider ile test edilebilir mimari |
| 3 | Ödüller ve mevcut kayıt sistemi | İdempotent ödül, yeniden yüklemede kota korunması |
| 4 | Mobil SDK ve izin yönetimi | Test reklamları ve platform entegrasyonu |
| 5 | Pilot ve ölçüm | Gerçekleşme oranı, eCPM, retention ve hata verileri |
| 6 | Android yayını | En fazla 2–3 reklam/gün politikasıyla kontrollü dağıtım |
| 7 | İyileştirme ve iOS | Veriye bağlı optimizasyon; reklam yoğunluğunu artırmadan büyüme |

### Kabul testleri

- [ ] Aktif görev sırasında hiçbir reklam başlatılmıyor.
- [ ] Günlük üç gerçekleşmiş gösterimden sonra reklam sunulmuyor.
- [ ] Format kotaları ve asgari süre ayrı ayrı uygulanıyor.
- [ ] Aynı anda ikinci reklam başlatılamıyor; tekrar gelen SDK bildirimi çift sayılmıyor.
- [ ] Oyun yeniden açıldığında günlük sayaç korunuyor.
- [ ] Eski görev kaydı yüklenince reklam kotası ve reklam ödülleri geri alınmıyor.
- [ ] Başarısız reklam gösterimi kotayı tüketmiyor.
- [ ] Ödül yalnızca doğrulanmış SDK ödül bildirimi ile bir kez veriliyor.
- [ ] Reklam teklifi reddedildiğinde oyun normal devam ediyor.
- [ ] İnternet kapalıyken veya reklam mevcut değilken oyun sorunsuz çalışıyor.
- [ ] İlk eğitim ve ilk oturumda zorunlu reklam yok.
- [ ] PC / Steam sürümünde mobil reklam SDK'sına bağımlılık veya gerçek reklam gösterimi yok.
- [ ] Geliştirme sürümlerinde yalnızca test reklamları çalışıyor.
- [ ] Gün sınırı değişiminde kotalar öngörülen biçimde sıfırlanıyor.
- [ ] Gizlilik izinleri ve mağaza bildirimleri yayın öncesi kontrol edilmiş.

## 9. Ticari hedef ve sonuç

İlk ticari hedef 1.000 DAU ile reklam modelini doğrulamak, daha sonra 5.000 ve 10.000 DAU seviyelerine büyümektir. 10.000 DAU ve $4 eCPM ile günlük 2–3 gerçekleşmiş gösterim senaryosunda aylık brüt gelir $2.400–$3.600 olabilir. Reklam kabul ve gösterim oranları henüz ölçülmediğinden, ilk bütçede daha düşük senaryolar kullanılmalıdır. Örneğin günde 2,5 fırsat ve %40–60 gerçekleşme varsayımı aynı DAU seviyesinde aylık $1.200–$1.800 üretir.

**Temel ilke:** Daha fazla reklam göstererek değil, kaliteli oyun deneyimiyle daha fazla oyuncu kazanarak ve oyuncuların geri dönmesini sağlayarak geliri büyütmek.

### Tasarım varsayımları ve açık konular

Kullanıcı tarafından belirlenen kararlar: ücretsiz oyun, reklam geliri, Godot Engine kullanımı ve günlük 2–3 reklam ile kullanıcıyı reklama boğmama ilkesi. Günlük 3 kesin üst sınırı, format dağılımı, 10 dakikalık bekleme süresi, UTC gün sınırı, AdMob ve Android önceliği önerilen uygulama kararlarıdır. Pilot ölçümleriyle doğrulanmalıdır. Mevcut Godot kaynak kodu ve eklenti sürümleri bu doküman hazırlanırken incelenmemiştir; hiçbir reklam entegrasyonunun tamamlandığı iddia edilmemektedir. eCPM ve gelir senaryoları tahmindir, canlı reklam fiyatı araştırması değildir.
