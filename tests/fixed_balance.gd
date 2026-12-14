extends RefCounted
## Kural testleri için sabit mühimmat değerleri: denge ayarı (data/munitions.json) değişse de
## isabet zarı ve hasar kuralı testleri aynı sayılarla çalışır. Gerçek değerler ayrıca doğrulanır.

const VALUES := {"light": [20, 80], "standard": [40, 70], "heavy": [70, 55]}   # [hasar, isabet]
const RANGES := {"light": 180, "standard": 250, "heavy": 320}


## Enerji kuralı testleri saniyede 1 enerjiyle çalışır (uçuş süresi ayarından bağımsız).
static func pin_energy(catalog: RefCounted) -> void:
	for id in ["uav_01", "uav_scout", "uav_heavy", "uav_anka3", "uav_kizilelma"]:
		catalog.get_aircraft(id)["game_stats"]["energy_per_second"] = 1.0


## Menzil kuralı testleri sabit mesafelerle çalışır (181 dışarıda, 300 savunma sınırı gibi).
static func pin_ranges(catalog: RefCounted) -> void:
	for id in RANGES:
		catalog.get_munition(id)["game_stats"]["range"] = RANGES[id]
		catalog.get_munition(id)["game_stats"]["min_range"] = 0
	pin_defenses(catalog, 300.0)


const DEFENSE_IDS := ["korkut", "sungur", "hisar_a", "hisar_o", "siper", "samp_t"]


## Savunma kuralı testleri katman ayarından bağımsız tek tip savunmayla çalışır (tavan sınırsız, radarlı).
static func pin_defenses(catalog: RefCounted, reach: float) -> void:
	for id in DEFENSE_IDS:
		var data: Dictionary = catalog.get_air_defense(id)
		data["max_hp"] = 80
		data["game_stats"].merge({"range": reach, "ceiling_m": 100000, "sensor": "radar", "fire_interval": 10.0,
			"hit_chance": 65, "damage_to_aircraft": 30, "lock_seconds": 3.0}, true)


static func apply(catalog: RefCounted) -> void:
	for id in VALUES:
		var stats: Dictionary = catalog.get_munition(id)["game_stats"]
		stats["damage"] = VALUES[id][0]
		stats["base_hit_chance"] = VALUES[id][1]


## Filo, kredi, depo ve görev listesi testleri eski başlangıçla çalışır (3 TB2, 1500 kredi, kısmi depo, 14 kariyer görevi): başlangıç ayarı
## (KURALLAR §77) değişse de kimlikler (ac_1..ac_3) ve hesaplar aynı kalır. Gerçek başlangıç test_save'de doğrulanır.
const START_STOCK := {"light": 16, "standard": 8, "heavy": 4, "teber": 4, "tolun": 4, "cirit": 8, "lumtas": 4, "hellfire": 4,
	"brimstone": 2, "paveway4": 2, "gbu39": 4, "ba7": 4, "ft9": 4, "ft7": 2, "somj": 0}


static func pin_start(catalog: RefCounted) -> void:
	catalog.settings["mission_settings"] = {"available_categories": ["career"]}   # eski görev listesi (§78)
	catalog.settings["fleet_settings"].erase("starting_aircraft_ids")
	catalog.settings["fleet_settings"].erase("emergency_aircraft_ids")   # eski tıkanma önlemi (§28); yenisi test_career'da
	catalog.settings.erase("career_levels")                               # bütün uçaklar açık (§86 öncesi)
	catalog.settings["economy_settings"]["starting_credits"] = 1500
	for id in START_STOCK:
		catalog.get_munition(id)["supply"]["starting_stock"] = START_STOCK[id]
