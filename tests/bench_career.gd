extends SceneTree
## Seviye 1 ve 2 ödüllerini bellekte karşılaştırır. Godot --headless --path . -s tests/bench_career.gd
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
		var harbor := 0
		var harbor_count := 0
		var low_energy := 0
		var repair_total := 0
		var extras := [0, 0]
		for m in catalog.get_available_missions():
			if m.get("world_id") == "basin_level_3":
				continue
			var coast: bool = m.get("world_id") == "harbor_level_2"
			if coast and not catalog.is_mission_open(m["id"], state.best_scores, state):
				printerr("Kilitli görev ", m["id"])
				quit(1)
				return
			var count := Catalog.objective_count(m)
			var points := count * int(scoring["points_per_target"]) + int(scoring["survival_bonus"]) + 50 * int(scoring["points_per_energy"])
			var hp := int(catalog.get_aircraft(state.aircraft[0]["type_id"])["game_stats"]["hp"])
			var result := {"mission_id": m["id"], "difficulty_id": mode["id"], "aircraft_uid": state.aircraft[0]["uid"],
				"success": true, "reason": "objectives_done", "score": points, "aircraft_hp": hp,
				"munitions_used": {}, "munitions_left": {}, "munitions_lost": {}}
			if coast:
				for scenario in 2:
					var trial: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
					var sample := result.duplicate(true)
					sample["energy_left"] = [50, 70][scenario]
					sample["elapsed"] = [720, 600][scenario]
					sample["score"] += (int(sample["energy_left"]) - 50) * int(scoring["points_per_energy"])
					var outcome := Rules.apply_mission_result(trial, sample, catalog)
					extras[scenario] += int(outcome.get("bonus", 0))
				var alternative: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
				var tired := result.duplicate(true)
				tired["score"] -= 30 * int(scoring["points_per_energy"])
				low_energy += int(Rules.apply_mission_result(alternative, tired, catalog)["reward"])
			if coast or m["id"] == "border_watch":
				var attempt: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
				var failed := result.duplicate(true)
				failed.merge({"elapsed": 125.9, "success": false, "reason": "abandoned", "score": 0, "aircraft_hp": hp - 40}, true)
				var cost := Rules.apply_mission_result(attempt, failed, catalog)
				var last: Dictionary = attempt.history[-1]
				if last["elapsed"] != 125 or last["credit_delta"] != attempt.credits - state.credits or cost["reward"] != 0:
					printerr("Yarım görev geçmişi hatalı ", m["id"])
					quit(1)
					return
				if coast:
					repair_total += int(cost["repair_cost"])
				if m["id"] in ["border_watch", "harbor_beacon"]:
					print(mode["id"], " ", m["id"], " başarısız deneme, 40 hasar: ", last["credit_delta"], " kredi, ", cost["repair_days"], " gün")
			var earned := int(Rules.apply_mission_result(state, result, catalog)["reward"])
			if m["category"] == "operation":
				if coast:
					harbor += earned
					harbor_count += 1
				else:
					subtotal += earned
				print(mode["id"], " ", m["id"], " +", earned)
			var replay: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
			if int(Rules.apply_mission_result(replay, result, catalog)["reward"]) != 0:
				printerr("Tekrarda ödül verildi ", m["id"])
				quit(1)
				return
		if harbor_count != 8:
			printerr("Kıyı harekât sayısı ", harbor_count)
			quit(1)
			return
		print(mode["id"], " ek kredi 50 enerji / 12 dk ve 70 enerji / 10 dk ", extras)
		print(mode["id"], " eğitim +", state.credits - opening - subtotal - harbor, " sınır +", subtotal,
			" kıyı giriş ", state.credits - harbor, " kıyı +", harbor, " bakiye ", state.credits,
			" kıyı 20 enerji +", low_energy, " sekiz ek deneme onarımı ", repair_total)
	quit()
