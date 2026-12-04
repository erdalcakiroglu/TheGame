extends SceneTree
## 3D görev iskeleti (1.1): yönlendirme, uçuş, yükseklik, zaman, enerji, ikmal, görevi bırakma, sonuç, tekrar.
## Terrain3D eklentisi (addons/terrain_3d) gerekir.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"
	OptionsService.path = "user://test_options.json"
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	_check("1. görev 3D açılır, diğerleri 2D", SceneFlow.mission_scene_path("first_sortie").ends_with("_3d.tscn")
		and not SceneFlow.mission_scene_path("three_targets").ends_with("_3d.tscn"), [])
	# Oyuncunun yolu: hazırlık ekranı → seçili gelen görev → Başla düğmesi
	Texts.load_locale(str(catalog.settings["locale"]))
	SaveService.load_or_create(catalog)
	SceneFlow.go_to_preparation(self, catalog, "", "ac_1")
	var prep: Node = await _wait_scene("PreparationScreen")
	var picker: OptionButton = prep._mission_picker
	_check("hazırlıkta 3D görev seçili ve işaretli gelir", prep._selected_mission_id() == "first_sortie"
		and picker.get_item_text(picker.selected).ends_with("3D")
		and not picker.get_item_text(picker.selected + 1).ends_with("3D"), picker.get_item_text(picker.selected))
	if prep._start_button.disabled:
		prep._loadout = {"light": 2}
	else:
		prep._loadout["light"] = 2
	prep._on_start_pressed()
	var scene: Node = await _wait_scene("MissionScene")
	_check("3D sahne kurulur", scene != null and scene.get("world") != null and scene.aircraft_view != null
		and scene.camera_rig.camera.current, [])
	scene.set_process(false)
	var aircraft: Node2D = scene._aircraft
	_check("2D çizim gizli", not scene._map_view.visible and not aircraft.visible and not scene._camera.enabled, [])
	_check("görev kuralları aynı: araç, yükleme, süre", aircraft.get_ammo("light") == 2
		and scene._controller.get_time_limit() == 900.0, [])
	_check("yerde başlar", not aircraft.is_airborne() and scene.altitude.altitude < 20.0, scene.altitude.altitude)

	# Sağ tık: ekranın ortasındaki yere uçma komutu
	scene.camera_rig.set_chase(false)
	scene.camera_rig._apply()
	var screen: Vector2 = root.get_visible_rect().size / 2.0
	var picked: Vector2 = scene.camera_rig.pick_ground(screen)
	_check("ekran noktası zemine çevrilir", picked.distance_to(aircraft.position) < 60.0, [picked, aircraft.position])
	_press_mouse(scene, MOUSE_BUTTON_RIGHT, screen + Vector2(0, -150))
	_check("sağ tık hareket komutu verir", aircraft.state == aircraft.State.MOVING, aircraft.state)
	scene.camera_rig.set_chase(true)

	var start := aircraft.position
	_run(scene, 25.0)
	_check("kalkar ve seçili kademeye tırmanır", aircraft.is_airborne() and absf(scene.altitude.altitude - 140.0) < 15.0
		and aircraft.position.distance_to(start) > 50.0, [scene.altitude.altitude, aircraft.position])
	_check("enerji harcanır", aircraft.energy < aircraft.max_energy - 15.0, aircraft.energy)
	_press_action(scene, &"altitude_up")
	_run(scene, 8.0)
	_check("E ile yükselir", scene.altitude.level == 2 and scene.altitude.altitude > 280.0, scene.altitude.altitude)
	scene._hud.instrument_panel.refresh()
	_check("panel gerçek yüksekliği ve kademeyi yazar", scene._hud.instrument_panel.get_value_text("altitude").contains("Yüksek"),
		scene._hud.instrument_panel.get_value_text("altitude"))
	for i in 3:
		_press_action(scene, &"altitude_down")
	_check("Q ile en alçak kademede durur", scene.altitude.level == 0, scene.altitude.level)

	_press_action(scene, &"pause_toggle")
	var held := aircraft.position
	var held_altitude: float = scene.altitude.altitude
	_run(scene, 3.0)
	_check("duraklatmada uçak ve yükseklik donar", aircraft.position == held and scene.altitude.altitude == held_altitude, [])
	_press_action(scene, &"pause_toggle")
	_press_action(scene, &"speed_3")
	var before: float = scene._clock.elapsed
	scene._process(0.1)
	_check("3 tuşu 5x hız", is_equal_approx(scene._clock.elapsed - before, 0.5), scene._clock.elapsed - before)
	_press_action(scene, &"speed_1")

	# Dağın üstünden: arazi uyarısı ve yere girmeme
	aircraft.command_move(Vector2(700, 480))
	var lowest := 1e9
	var warned := false
	for i in 600:
		scene._advance(0.1)
		if aircraft.is_airborne() and aircraft.get_visual_lift() >= 1.0:
			lowest = minf(lowest, scene.altitude.altitude - scene.terrain.get_surface(aircraft.position))
			warned = warned or scene.altitude.terrain_warning
		if not aircraft.is_airborne():
			break
	_check("dağa gelince uyarır ve üstünden aşar", warned and lowest > 2.9, [warned, lowest])

	# Üsse dönüş ve ikmal
	aircraft.command_move(aircraft.get_base_position())
	for i in 2500:
		scene._advance(0.1)
		scene.refresh_view()
		if aircraft.is_docked() and aircraft.state == aircraft.State.READY and aircraft.energy == aircraft.max_energy:
			break
	_run(scene, 3.0)
	_check("üsse iner, ikmal alır, yerde durur", aircraft.is_docked() and aircraft.energy == aircraft.max_energy
		and scene.altitude.altitude < 20.0 and scene.aircraft_view._gear.visible,
		[aircraft.phase, aircraft.energy, scene.altitude.altitude])
	_check("hedefler vurulmadan görev bitmez", scene._controller.status == scene._controller.Status.RUNNING, [])

	# Görevi bırak → sonuç → tekrar dene yine 3D
	scene.set_process(true)
	scene._hud.abandon_button.pressed.emit()
	scene._hud.abandon_dialog.confirmed.emit()
	var results: Node = await _wait_scene("ResultsScreen")
	_check("görevi bırakınca sonuç ekranı", results != null and results.result["reason"] == "abandoned"
		and results.result["mission_id"] == "first_sortie", current_scene)
	SceneFlow.start_mission(self, catalog, {"light": 1}, "cloudy", "first_sortie", "ac_2")
	scene = await _wait_scene("MissionScene")
	_check("yeni 3D görev temiz başlar", scene != null and scene.get("world") != null and scene._clock.elapsed < 2.0
		and scene.altitude.level == 1, [])
	scene.queue_free()
	await process_frame
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _wait_scene(scene_name: String) -> Node:
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with(scene_name):
			for j in 3:
				await process_frame
			return current_scene
	return null


## Oyun adımlarını saatten geçirir (duraklatma uygulanır).
func _run(scene: Node, seconds: float) -> void:
	for i in int(seconds * 10.0):
		for step in scene._clock.steps(0.1 / maxf(1.0, scene._clock.multiplier)):
			scene._advance(step)
		scene.refresh_view()


func _press_action(scene: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	scene._unhandled_input(event)


func _press_mouse(scene: Node, button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	scene._unhandled_input(event)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
