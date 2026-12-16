extends SceneTree
## Seviye 1 ödüllerini bellekte karşılaştırır. Godot --headless --path . -s tests/bench_career.gd
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Fleet := preload("res://scripts/core/fleet_state.gd")
const Rules := preload("res://scripts/systems/fleet_rules.gd")

func _init() -> void:
	var catalog := Catalog.new()
	if not catalog.load_all():
		printerr(catalog.errors)
		quit(1)
		return
	for mode in catalog.settings["difficulty_levels"]:
		var state: RefCounted = Fleet.new_game(catalog)
		var scoring: Dictionary = catalog.settings["scoring"]
		var opening: int = state.credits
		var subtotal := 0
		for m in catalog.get_available_missions():
			if m.get("world_id", "border_level_1") != "border_level_1":
				continue
			var count := Catalog.objective_count(m)
			var points := count * int(scoring["points_per_target"]) + int(scoring["survival_bonus"]) + 50 * int(scoring["points_per_energy"])
			var hp := int(catalog.get_aircraft(state.aircraft[0]["type_id"])["game_stats"]["hp"])
			var result := {"mission_id": m["id"], "difficulty_id": mode["id"], "aircraft_uid": state.aircraft[0]["uid"],
				"success": true, "reason": "objectives_done", "score": points, "aircraft_hp": hp,
				"munitions_used": {}, "munitions_left": {}, "munitions_lost": {}}
			if m["id"] == "border_watch":
				var attempt: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
				var failed := result.duplicate(true)
				failed.merge({"success": false, "reason": "abandoned", "score": 0, "aircraft_hp": hp - 40}, true)
				var cost := Rules.apply_mission_result(attempt, failed, catalog)
				print(mode["id"], " başarısız deneme, 40 hasar: ", attempt.credits - state.credits, " kredi, ", cost["repair_days"], " gün")
			var earned := int(Rules.apply_mission_result(state, result, catalog)["reward"])
			if m["category"] == "operation":
				subtotal += earned
				print(mode["id"], " ", m["id"], " +", earned)
			var replay: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
			if int(Rules.apply_mission_result(replay, result, catalog)["reward"]) != 0:
				printerr("Tekrarda ödül verildi ", m["id"])
				quit(1)
				return
		print(mode["id"], " eğitim +", state.credits - opening - subtotal, " harekât +", subtotal, " bakiye ", state.credits)
	quit()
