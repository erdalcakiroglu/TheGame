extends RefCounted
## Zorluk kuralları (KURALLAR §30). Zorluk hava savunmasını ve ödülü değiştirir; veri
## `data/game_settings.json` (`difficulty_levels`) içindedir. Savunmasız görevde zorluk etkisizdir.


static func mission_has_defense(mission: Dictionary) -> bool:
	return not (mission.get("air_defense_spawns", []) as Array).is_empty()


## Savunma değerlerinin zorluğa göre kopyası (veri değiştirilmez).
static func defense_stats(game_stats: Dictionary, difficulty: Dictionary) -> Dictionary:
	var stats := game_stats.duplicate()
	stats["hit_chance"] = clampf(float(game_stats["hit_chance"]) + float(difficulty["hit_chance_modifier"]), 0.0, 100.0)
	stats["fire_interval"] = float(game_stats["fire_interval"]) * float(difficulty["fire_interval_multiplier"])
	return stats


## Görevin ödül katsayısı: savunmasız görevde ve bilinmeyen zorlukta 1.
static func reward_multiplier(catalog: RefCounted, mission_id: String, difficulty_id: String) -> float:
	var difficulty: Dictionary = catalog.get_difficulty(difficulty_id)
	if difficulty.is_empty() or not mission_has_defense(catalog.get_mission(mission_id)):
		return 1.0
	return float(difficulty["reward_multiplier"])
