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
	catalog.get_air_defense("sam_01")["game_stats"]["range"] = 300.0


static func apply(catalog: RefCounted) -> void:
	for id in VALUES:
		var stats: Dictionary = catalog.get_munition(id)["game_stats"]
		stats["damage"] = VALUES[id][0]
		stats["base_hit_chance"] = VALUES[id][1]
