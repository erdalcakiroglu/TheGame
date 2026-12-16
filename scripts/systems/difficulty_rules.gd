extends RefCounted
## Zorluk kuralları (KURALLAR §30). Zorluk hava savunmasını ve ödülü değiştirir; veri
## `data/game_settings.json` (`difficulty_levels`) içindedir. Ek hedefler görev bazında zorluğa göre seçilir.


static func mission_has_defense(mission: Dictionary) -> bool:
	return not (mission.get("air_defense_spawns", []) as Array).is_empty()


## Savunma değerlerinin zorluğa göre kopyası (veri değiştirilmez).
static func defense_stats(game_stats: Dictionary, difficulty: Dictionary) -> Dictionary:
	var stats := game_stats.duplicate()
	stats["hit_chance"] = clampf(float(game_stats["hit_chance"]) + float(difficulty["hit_chance_modifier"]), 0.0, 100.0)
	stats["fire_interval"] = float(game_stats["fire_interval"]) * float(difficulty["fire_interval_multiplier"])
	return stats


## Görevin ödül katsayısı: görevin kendi çarpanı (`missions.json` › `reward_multiplier`, yoksa 1) × zorluk çarpanı.
## Zorluk çarpanı savunmasız görevde ve bilinmeyen zorlukta 1'dir.
static func reward_multiplier(catalog: RefCounted, mission_id: String, difficulty_id: String) -> float:
	var mission: Dictionary = catalog.get_mission(mission_id)
	var own := float(mission.get("reward_multiplier", 1.0))
	var difficulty: Dictionary = catalog.get_difficulty(difficulty_id)
	if difficulty.is_empty() or not mission_has_defense(mission):
		return own
	return own * float(difficulty["reward_multiplier"])


static func bonus_goal(mission: Dictionary, difficulty_id: String) -> Dictionary:
	return mission.get("bonus_goals", {}).get(difficulty_id, {})


static func earned_bonus(goal: Dictionary, result: Dictionary) -> int:
	if goal.is_empty() or not result.get("success", false):
		return 0
	if goal.has("energy") and int(result.get("energy_left", -1)) < int(goal["energy"]):
		return 0
	if goal.has("minutes"):
		var elapsed := float(result.get("elapsed", -1))
		if elapsed < 0 or elapsed > int(goal["minutes"]) * 60:
			return 0
	return int(goal["credits"])
