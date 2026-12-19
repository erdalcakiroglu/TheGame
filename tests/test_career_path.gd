extends SceneTree
## Her görevden sonra kariyeri diskten geri yükler. Uçuş yerine sonuç üretir.
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Fleet := preload("res://scripts/core/fleet_state.gd")
const Save := preload("res://scripts/core/save_service.gd")
const Rules := preload("res://scripts/systems/fleet_rules.gd")
const Career := preload("res://scripts/systems/career_rules.gd")
const Maps := preload("res://scripts/view3d/mission_maps.gd")
const SAVE := "user://test_career_path.json"
var catalog := Catalog.new()
var total := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failed += 1
		print("FAIL ", label)


func _init() -> void:
	await process_frame
	Save.path = SAVE
	if not catalog.load_all():
		print(catalog.errors)
		quit(1)
		return
	# Paket görevi (Girit Harekâtı) kariyer zincirinin dışındadır.
	var missions := catalog.get_scored_missions().filter(func(m): return not m.has("package_version"))
	_check(missions.size() == 30, "kariyer uzunluğu")
	for difficulty in ["easy", "normal", "hard"]:
		_play(missions, difficulty)
	_previews()
	for suffix in ["", ".old", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	print("%d test, %d başarısız" % [total, failed])
	quit(int(failed > 0))


func _play(missions: Array, difficulty: String) -> void:
	var state: RefCounted = Fleet.new_game(catalog)
	var credit_total := int(state.credits)
	var scoring: Dictionary = catalog.settings.scoring
	for i in missions.size():
		var m: Dictionary = missions[i]
		var label := difficulty + " " + str(m.id)
		_check(catalog.is_mission_open(m.id, state.best_scores, state), label + " açık")
		if i + 1 < missions.size():
			_check(not catalog.is_mission_open(missions[i + 1].id, state.best_scores, state), label + " sonraki kilitli")
		var score := Catalog.objective_count(m) * int(scoring.points_per_target) + int(scoring.survival_bonus) + 50 * int(scoring.points_per_energy)
		var result := {"mission_id": m.id, "aircraft_uid": state.aircraft[0].uid, "aircraft_hp": state.aircraft[0].hp,
			"difficulty_id": difficulty, "success": true, "score": score, "elapsed": 720, "energy_left": 50,
			"reason": "recon_done" if m.objective == "recon" else "objectives_done"}
		var outcome := Rules.apply_mission_result(state, result, catalog)
		credit_total += int(outcome.reward)
		_check(Save.save(state), label + " yazma")
		var loaded := Save.load_or_create(catalog)
		state = loaded.state
		_check(loaded.status == "loaded" and state.best_scores.get(m.id) == score and state.history.size() == i + 1
			and state.credits == credit_total, label + " kayıt bütünlüğü")
		var level := 1 if i < 13 else (2 if i < 21 else 3)
		_check(Career.level(state, catalog) == level and state.aircraft.size() == level + 3, label + " seviye ve filo")
		var copy: RefCounted = Fleet.from_dict(state.to_dict(), catalog, PackedStringArray())
		var replay := Rules.apply_mission_result(copy, result, catalog)
		_check(replay.reward == 0 and not replay.has("level_up") and copy.credits == credit_total, label + " tekrar")
		if i in [5, 13, 21, 29]:
			print(label, " ", state.credits, " kredi, ", state.aircraft.size(), " uçak")
	_check(state.credits == {"easy": 42975, "normal": 44950, "hard": 49150}[difficulty], difficulty + " son bakiye")


func _previews() -> void:
	var relief := Image.create(750, 750, false, Image.FORMAT_RGBA8)
	relief.fill(Color("283544"))
	for region in [["harbor_02", "harbor_beacon", "harbor_shore", "harbor_islets"],
			["basin_03", "basin_pass", "basin_city", "basin_final"]]:
		var map: Dictionary = catalog.get_map(region[0])
		var items := []
		for id in region.slice(1):
			items.append([id, catalog.get_mission(id)])
		var batch := Maps.render_batch(relief, 16, map, items)
		for item in items:
			var reference := Maps.mission_image(relief, 16, map, item[1])
			_check(batch[item[0]].get_data() == reference.get_data(), item[0] + " tekil çizimle aynı")
			if item[1].has("route"):
				var rect := Maps.view_rect(map, item[1])
				for group in item[1].route:
					for point in group.points:
						var pixel := (Vector2(point[0], point[1]) - rect.position) / rect.size * Vector2(Maps.SIZE)
						var color := reference.get_pixelv(Vector2i(pixel))
						var warning := preload("res://scripts/ui/kit/ui_tokens.gd").WARNING
						_check((color.to_rgba32() == warning.to_rgba32()) == (group.get("stage", 1) == 1),
							item[0] + " yalnız ilk aşama işaretlenir")
		_check((batch[region[1]] == batch[region[2]]) == (region[0] == "harbor_02"), "ortak görsel " + region[0])
		_check(batch[region[1]] != batch[region[3]], "farklı kesim " + region[0])
