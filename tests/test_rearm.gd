extends SceneTree
## Üsse dönüşte yeni mühimmat seçimi (KURALLAR §135): inişten sonra yükleme penceresi açılır, seçim uçağa yüklenir.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
var _total := 0
var _failed := 0
var _scene: Node


func _init() -> void:
	SaveService.path = "user://test_rearm_save.json"
	OptionsService.path = "user://test_rearm_options.json"
	MissionSave.path = "user://test_rearm_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "girit_strike", "ac_1")
	var limit := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < limit:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			_scene = current_scene
			break
	if _scene == null:
		_check("sahne açılır", false, null)
		_finish()
		return
	for i in 3:
		await process_frame
	_scene.set_process(false)
	var aircraft: Node2D = _scene._aircraft
	var hud: Node = _scene._hud
	await process_frame
	_check("görev başında pencere kapalı, düğme görünür", not hud.hangar_panel.visible and hud.hangar_button.visible, hud.hangar_button.visible)
	aircraft.command_move(aircraft.get_base_position() + Vector2(-900, 0))
	await _fly(func(): return aircraft.position.distance_to(aircraft.get_base_position()) > 600.0)
	_check("uçak havada, düğme gizli", aircraft.is_airborne() and not hud.hangar_button.visible, aircraft.phase)
	aircraft.command_move(aircraft.get_base_position())
	await _fly(func(): return not aircraft.is_airborne())
	for i in 3:
		await process_frame
	_check("inişten sonra pencere açılır", not aircraft.is_airborne() and hud.hangar_panel.visible, [aircraft.phase, hud.hangar_panel.visible])
	hud.hangar_panel.change_count("light", -2)
	_check("seçim değişir", int(hud.hangar_panel.get_loadout().get("light", 0)) == 2, hud.hangar_panel.get_loadout())
	hud.hangar_panel.apply_button.pressed.emit()
	await _fly(func(): return aircraft.state != aircraft.State.SERVICING)
	for i in 3:
		await process_frame
	_check("seçilen mühimmat yüklenir", aircraft.get_ammo("light") == 2, aircraft.get_ammo("light"))
	_check("pencere kapalı kalır, düğme yine görünür", not hud.hangar_panel.visible and hud.hangar_button.visible, hud.hangar_panel.visible)
	_finish()


## Oyun adımlarını koşul sağlanana kadar ilerletir (en çok 10 oyun dakikası).
func _fly(done: Callable) -> void:
	for i in 6000:
		_scene._advance(0.1)
		if i % 50 == 0:
			await process_frame
		if done.call():
			return


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok else "  " + str(detail)))


func _finish() -> void:
	DirAccess.remove_absolute("user://test_rearm_save.json")
	DirAccess.remove_absolute("user://test_rearm_options.json")
	MissionSave.delete()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)
