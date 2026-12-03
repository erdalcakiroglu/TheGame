extends RefCounted
## Kural testleri için sabit mühimmat değerleri: denge ayarı (data/munitions.json) değişse de
## isabet zarı ve hasar kuralı testleri aynı sayılarla çalışır. Gerçek değerler ayrıca doğrulanır.

const VALUES := {"light": [20, 80], "standard": [40, 70], "heavy": [70, 55]}   # [hasar, isabet]


static func apply(catalog: RefCounted) -> void:
	for id in VALUES:
		var stats: Dictionary = catalog.get_munition(id)["game_stats"]
		stats["damage"] = VALUES[id][0]
		stats["base_hit_chance"] = VALUES[id][1]
