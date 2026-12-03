extends SceneTree
## Kayıt sistemi testleri (gerçek kayda dokunmaz). Çalıştırma:
##   godot --headless --path . --script tests/test_save.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

const PATH := "user://test_save.json"

var _failed := 0
var _total := 0


func _init() -> void:
	SaveService.path = PATH
	_clean()
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	Texts.load_locale("tr")

	var first := SaveService.load_or_create(catalog)
	var state: RefCounted = first["state"]
	_check("kayıt yoksa yeni oyun oluşur ve yazılır", first["status"] == "new" and FileAccess.file_exists(PATH), first["status"])
	_check("gün 1, 3 uçak", state.day == 1 and state.aircraft.size() == 3, [state.day, state.aircraft.size()])
	_check("uçaklar tam canlı, ad ve kimlik benzersiz", state.aircraft.map(func(a): return [a["uid"], a["name"], a["hp"], a["repair_days"]]) == [["ac_1", "İHA-01", 100, 0], ["ac_2", "İHA-02", 100, 0], ["ac_3", "İHA-03", 100, 0]], state.aircraft)

	state.day = 7
	state.get_aircraft("ac_2")["hp"] = 40
	state.get_aircraft("ac_2")["repair_days"] = 3
	state.aircraft.erase(state.get_aircraft("ac_3"))
	state.deliveries.append({"days_left": 5})
	state.history.append({"day": 6, "mission_id": "three_targets", "success": true, "score": 400, "aircraft_uid": "ac_1"})
	state.best_scores["three_targets"] = 400
	_check("kaydedilir", SaveService.save(state), [])
	var second := SaveService.load_or_create(catalog)
	var loaded: RefCounted = second["state"]
	_check("yüklenir", second["status"] == "loaded", second)
	_check("gün, uçaklar, hasar ve tamir korunur", loaded.day == 7 and loaded.aircraft.size() == 2 and loaded.get_aircraft("ac_2")["hp"] == 40 and loaded.get_aircraft("ac_2")["repair_days"] == 3, loaded.to_dict())
	_check("teslimat, geçmiş ve en iyi puan korunur", loaded.deliveries == [{"days_left": 5}] and loaded.history.size() == 1 and loaded.best_scores == {"three_targets": 400}, loaded.to_dict())
	_check("silinen uçağın kimliği yeniden kullanılmaz", loaded.add_aircraft(catalog, "uav_01")["uid"] == "ac_4", [])
	_check("geçici dosya kalmaz", not FileAccess.file_exists(PATH + ".tmp"), [])

	for bad in [["bozuk JSON", "{ day: "], ["eski/yeni sürüm", '{"save_version": 99}'],
			["bilinmeyen uçak tipi", '{"save_version":1,"day":1,"next_number":2,"deliveries":[],"history":[],"best_scores":{},"aircraft":[{"uid":"ac_1","type_id":"yok","name":"x","hp":10,"repair_days":0}]}'],
			["can sınır dışı", '{"save_version":1,"day":1,"next_number":2,"deliveries":[],"history":[],"best_scores":{},"aircraft":[{"uid":"ac_1","type_id":"uav_01","name":"x","hp":500,"repair_days":0}]}']]:
		_write(bad[1])
		var result := SaveService.load_or_create(catalog)
		_check("%s: bozuk sayılır, yeni oyun" % bad[0], result["status"] == "corrupt" and result["errors"].size() > 0 and result["state"].aircraft.size() == 3, result)
		_check("%s: eski dosya yedeklenir" % bad[0], FileAccess.get_file_as_string(PATH + ".bak") == bad[1], [])

	# Ana menü durumu gösterir
	SaveService.save(loaded)
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
	root.add_child(menu)
	await process_frame
	_check("menüde üs günü ve uçak sayısı", menu._status_label.text == "Üs günü 7 · Hangar: 3 uçak", menu._status_label.text)

	# Üs ekranı: hangar, tamirdeki uçak seçilemez, sonraki gün kaydedilir
	var fleet: RefCounted = FleetState.new_game(catalog)
	fleet.get_aircraft("ac_2")["hp"] = 50
	fleet.get_aircraft("ac_2")["repair_days"] = 2
	fleet.deliveries.append({"days_left": 4})
	fleet.history.append({"day": 1, "mission_id": "first_sortie", "success": true, "score": 270, "aircraft_uid": "ac_1"})
	fleet.best_scores["first_sortie"] = 270
	SaveService.save(fleet)
	var base: Control = load(SceneFlow.BASE_PATH).instantiate()
	root.add_child(base)
	await process_frame
	_check("hangarda üç uçak", base._select_buttons.size() == 3, base._select_buttons.keys())
	_check("hazır uçak seçilebilir, tamirdeki seçilemez", not base._select_buttons["ac_1"].disabled and base._select_buttons["ac_2"].disabled, [])
	var texts := _all_text(base)
	_check("tamir süresi, teslimat, geçmiş ve en iyi puan görünür", texts.contains("Tamirde (2 gün)") and texts.contains("Yeni uçak yolda: 4 gün") and texts.contains("Gün 1 · 1. İlk Sorti · başarılı · 270 puan") and texts.contains("1. İlk Sorti: 270"), texts)
	base._next_day_button.pressed.emit()
	await process_frame
	_check("sonraki gün: ekran ve kayıt güncellenir", base._day_label.text == "Üs günü 2" and SaveService.load_or_create(catalog)["state"].day == 2, base._day_label.text)

	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _all_text(node: Node) -> String:
	var text := ""
	if node is Label:
		text += (node as Label).text + "\n"
	for child in node.get_children():
		text += _all_text(child)
	return text


func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clean() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
