extends SceneTree
## Gerçek katalogda yeni kariyerin baştan sona açılma sırasını doğrular.
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	# Paket görevleri (Girit serbest uçuşu ve harekâtı) kariyer zincirinin dışındadır.
	_check("puanlı paket görevleri: Girit ve Malta harekâtları", catalog.get_scored_missions().filter(func(m): return m.has("package_version")).map(func(m): return m.id) == ["girit_strike", "malta_strike"], null)
	var missions := catalog.get_scored_missions().filter(func(m): return not m.has("package_version"))
	_check("altı eğitim ve yirmi dört harekât", missions.size() == 30 and catalog.get_all_missions().size() == 34, missions.size())
	_check("başlangıç ilk eğitimdir", catalog.settings["start_mission_id"] == "training_flight", null)
	var scores := {}
	for i in missions.size():
		var mission: Dictionary = missions[i]
		var id := str(mission["id"])
		var training := i < 6
		_check(id + " doğru haritada", mission["map_id"] == ("island_01" if training else ("border_01" if i < 14 else ("harbor_02" if i < 22 else "basin_03"))), mission["map_id"])
		_check(id + " doğru kategoride", mission.get("category") == ("training" if training else "operation"), null)
		_check(id + " sırayla açılır", catalog.is_mission_open(id, scores), scores.keys())
		if i + 1 < missions.size():
			_check(id + " bitmeden sonraki görev kapalı", not catalog.is_mission_open(missions[i + 1]["id"], scores), null)
		scores[id] = 100
	_check("Sınır Bölgesi sekizinci harekâtta kapanır", missions[13]["id"] == catalog.settings["career_levels"][0]["final_mission_id"], null)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
