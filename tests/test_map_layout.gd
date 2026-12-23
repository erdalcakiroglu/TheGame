extends SceneTree
## Harita yerleşimi (2.0 HARİTA): her görevin 3D sahnesinde hedefler, savunmalar, kışla ve yatakhaneler ile
## devriye rotaları birbirine girmez; nehir yatağına, suya, dik yamaca, üsse, pist koridoruna ve harita dışına
## düşmez; istenen bütün kamp binaları yerleşir. Denetim: tests/layout_audit.gd. Terrain3D eklentisi gerekir.
##   godot --headless --path . --script tests/test_map_layout.gd

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const Audit := preload("res://tests/layout_audit.gd")
const CampLayout := preload("res://scripts/view3d/camp_layout.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_layout_save.json"
	OptionsService.path = "user://test_layout_options.json"
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	catalog.settings["briefing_weather_id"] = "clear"
	var state: RefCounted = FleetState.new()
	state.credits = 100000
	state.add_aircraft(catalog, "uav_tb2")
	SaveService.save(state)
	var first := true
	for mission in catalog.get_all_missions():
		var mission_id := str(mission["id"])
		# Rota görevleri (Turna Havzası, test_basin_scene.gd) ve serbest uçuş (Girit, test_girit.gd) yerleştirilmiş
		# hedef içermez; yerleşim denetimi yalnız hedefli görevlere uygulanır.
		# Paket görevinin hedefleri gerçek ölçekli üs parçalarıdır (KURALLAR §115): yerleşim boşluğu kuralı uygulanmaz.
		if mission.has("route") or mission.get("free_flight", false) or mission.has("package_version"):
			continue
		var scene: Node = await _open(catalog, mission_id)
		if scene == null:
			_check("%s: sahne kurulur" % mission_id, false, [])
			continue
		var map: Dictionary = scene._get_map_data(str(mission["map_id"]))
		if first and scene._ground_objects.size() >= 2:
			first = false
			_self_test(scene, map)
		var issues: Array = Audit.audit(scene, map)
		_check("%s: yerleşim sorunsuz (%d nesne, %d bina)" % [mission_id, scene._ground_objects.size(), scene.camp_spots.size()],
			issues.is_empty(), issues.map(func(i): return "%s %s: %s" % [i["kind"], i["id"], i["text"]]))
		await _close(scene)
	for path in [SaveService.path, OptionsService.path, "user://mission_test_layout_save.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Denetim boş geçmesin: bilerek bozulan yerleşimi yakalamalı.
func _self_test(scene: Node, map: Dictionary) -> void:
	var a: Node2D = scene._ground_objects[0]
	var b: Node2D = scene._ground_objects[1]
	var home: Vector2 = b.position
	_move(scene, b, a.position + Vector2(5, 0))
	var kinds: Array = Audit.audit(scene, map).map(func(i): return i["kind"])
	_check("denetim üst üste konan iki nesneyi yakalar", kinds.has("overlap"), kinds)
	var river: Dictionary = scene.terrain.rivers[0] if not scene.terrain.rivers.is_empty() else {}
	if not river.is_empty():
		_move(scene, b, (river["path"] as PackedVector2Array)[int(river["mouth"]) / 2])
		kinds = Audit.audit(scene, map).map(func(i): return i["kind"])
		_check("denetim nehre konan nesneyi yakalar", kinds.has("river"), kinds)
	_move(scene, b, home)
	_check("yer geri alınınca sorun kalmaz", Audit.audit(scene, map).is_empty(), [])


func _move(scene: Node, object: Node2D, at: Vector2) -> void:
	object.position = at
	var view: Node3D = scene.target_views.get(object.instance_id)
	view.position = Vector3(at.x, view.position.y, at.y)
	scene.camp_spots = CampLayout.plan(scene.terrain, scene._ground_objects, scene._view_settings["camp"],
		float(scene._view_settings["model_scale"]))


func _open(catalog: RefCounted, mission_id: String) -> Node:
	var previous: Node = current_scene
	SceneFlow.start_mission(self, catalog, {"light": 1}, "clear", mission_id, "ac_1", "normal")
	for i in 3000:
		await process_frame
		if current_scene != previous and current_scene != null and current_scene.is_node_ready() \
				and current_scene.get("world") != null and current_scene.target_views.size() > 0:
			current_scene.set_process(false)
			for k in 3:
				await process_frame
			return current_scene
	return null


func _close(scene: Node) -> void:
	scene._controller.abandon()
	for i in 600:
		await process_frame
		if current_scene != scene and current_scene != null and current_scene.is_node_ready():
			return


func _check(name: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)
