extends SceneTree
const Flow := preload("res://scripts/core/scene_flow.gd")
const Save := preload("res://scripts/core/save_service.gd")
const Suspended := preload("res://scripts/core/mission_save_service.gd")
const Fleet := preload("res://scripts/core/fleet_state.gd")
const Catalog := preload("res://scripts/data/catalog_loader.gd")
var catalog := Catalog.new()
var failed := 0
var total := 0


func _check(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", title)


func _wait_scene() -> Node:
	for i in 90:
		await process_frame
		if current_scene != null and current_scene.get("basin_view") != null:
			return current_scene
	return null


func _advance(scene: Node, wanted: int, land := false, stop := "") -> bool:
	for i in 4800:
		scene._clock.elapsed += 0.25
		scene._advance(0.25)
		if land:
			if scene._aircraft.is_docked():
				return true
		elif not stop.is_empty():
			if scene._controller.route.counts.get(stop, 0) == 2:
				return true
		elif scene._controller.get_objective_progress().x >= wanted:
			return true
		if scene._controller.status != 0:
			break
	print("route ", scene._controller.route.snapshot(), " plane ", scene._aircraft.position, " phase ", scene._aircraft.phase, " energy ", scene._aircraft.energy)
	return false


func _init() -> void:
	await process_frame
	Save.path = "user://test_basin_scene.json"
	Suspended.path = "user://test_basin_pause.json"
	_check(catalog.load_all(), "katalog")
	var state: RefCounted = Fleet.new_game(catalog)
	for m in catalog.get_available_missions():
		if m.id == "basin_supply":
			break
		state.best_scores[m.id] = 500
	Save.save(state)
	Flow.start_mission(self, catalog, {}, "clear", "basin_supply", "ac_1")
	var scene: Node = await _wait_scene()
	if scene == null:
		quit(1)
		return
	var board: Node = scene._hud._mission_column.get_node("RouteBoard")
	_check(scene.terrain.get_height(Vector2(5800, 5600)) < 0, "göl")
	# Savaş haritasında sivil yapı yok (AGENTS.md): havza görünümü yalnız rota duraklarını çizer.
	_check(scene.basin_view.get_children().all(func(n): return n.name.begins_with("Stop")), "havzada sivil yapı yok")
	_check(board.buttons.get_child_count() == 3, "üç saha")
	board.buttons.get_child(0).pressed.emit()
	_check(_advance(scene, 2), "panel komutuyla ilk uçuş ve teslimat")
	_check(scene.save_mission(), "askıya al")
	var save: Dictionary = Suspended.read()
	_check(save.data.state.route.cargo == 1, "askıda bir paket")
	Flow.resume_mission(self, catalog, save.data)
	scene = await _wait_scene()
	if scene == null:
		quit(1)
		return
	var route: RefCounted = scene._controller.route
	_check(route.cargo == 1 and route.progress().x == 2, "askıdan yük ve sayaç geri gelir")
	scene._aircraft.command_move(route.stops[1].at)
	_check(_advance(scene, 3) and route.cargo == 0, "kalan yük")
	scene._aircraft.command_move(scene._aircraft.get_base_position())
	_check(_advance(scene, 3, true) and route.cargo == 3, "üs dönüşü yük yenilenir")
	for i in 80:
		scene._advance(0.25)
	scene._aircraft.command_move(route.stops[1].at)
	_check(_advance(scene, 4, false, route.stops[1].id), "eksik teslimat")
	for stop in route.stops:
		if route.available(stop):
			scene._aircraft.command_move(stop.at)
			break
	_check(_advance(scene, 6), "ikinci kalkışta tamam")
	scene._aircraft.command_move(scene._aircraft.get_base_position())
	_check(_advance(scene, 6, true), "üs dönüşü")
	for i in 6:
		await process_frame
	var after: RefCounted = Save.load_or_create(catalog)["state"]
	_check(after.best_scores.has("basin_supply") and catalog.is_mission_open("basin_observatory", after.best_scores, after), "gözlemevi açılır")
	Suspended.delete()
	for suffix in ["", ".old", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Save.path + suffix)
	print("%d test, %d başarısız" % [total, failed])
	quit(int(failed > 0))
