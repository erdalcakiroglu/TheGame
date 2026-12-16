extends RefCounted
## Kariyer seviyesi ve uçak kilidi (KURALLAR §86). Veri: `data/game_settings.json › career_levels`:
## [{level, aircraft_ids, final_mission_id?, gift_aircraft_id?}]. Bir seviyenin `final_mission_id` görevi
## tamamlanınca sonraki seviyeye geçilir. Ayar yoksa seviye 1'dir ve bütün uçaklar açıktır.


static func _levels(catalog: RefCounted) -> Array:
	return catalog.settings.get("career_levels", [])


## Oyuncunun seviyesi: sırayla, son harekâtı tamamlanmış her seviye için bir artar.
static func level(state: RefCounted, catalog: RefCounted) -> int:
	var current := 1
	for entry in _levels(catalog):
		var final_id := str(entry.get("final_mission_id", ""))
		var retained: bool = int(entry["level"]) == 1 and state.legacy_level_two
		if not retained and (final_id == "" or not state.best_scores.has(final_id)):
			break
		current = int(entry["level"]) + 1
	return current


## Uçak tipinin açıldığı seviye; hiçbir seviyede geçmeyen tip baştan açıktır.
static func aircraft_level(catalog: RefCounted, type_id: String) -> int:
	for entry in _levels(catalog):
		if (entry.get("aircraft_ids", []) as Array).has(type_id):
			return int(entry["level"])
	return 1


static func is_unlocked(state: RefCounted, catalog: RefCounted, type_id: String) -> bool:
	return aircraft_level(catalog, type_id) <= level(state, catalog)


## `from_level` üstünden `to_level` seviyesine kadar (dahil) kazanılan hediye uçak tipleri.
static func gifts(catalog: RefCounted, from_level: int, to_level: int) -> Array:
	var result := []
	for entry in _levels(catalog):
		var gift := str(entry.get("gift_aircraft_id", ""))
		if gift != "" and int(entry["level"]) > from_level and int(entry["level"]) <= to_level:
			result.append(gift)
	return result
