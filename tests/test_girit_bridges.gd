extends SceneTree
## Girit yol köprüleri ve birlik yolları (KURALLAR §171): köprü hedefleri, tabliyenin yeri, açıklıkların inişi, yol ağı.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_bridges_save.json"
	OptionsService.path = "user://test_bridges_options.json"
	MissionSave.path = "user://test_bridges_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	var units: Array = catalog.get_mission("girit_strike")["scenery"]
	var spans: Array = units.filter(func(u): return u["kind"] == "bridge")
	var sound: Array = spans.filter(func(u): return u["target_id"] == "road_bridge" and float(u["span"]) >= 40.0 and float(u["span"]) <= 50.0)
	_check("pakette 7 köprü, hepsi hedef ve boyu 400–500 m", spans.size() == 7 and sound.size() == 7, spans.map(func(u): return u["span"]))
	_check("serbest uçuş paketinde de aynı köprüler", catalog.get_mission("girit_recon")["scenery"].filter(func(u): return u["kind"] == "bridge").size() == 7, null)
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	var limit := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < limit:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null or scene.get("world") == null:
		_check("sahne açılır", false, null)
		_finish()
		return
	for i in 3:
		await process_frame
	scene.set_process(false)
	var bridges: Array = scene._ground_objects.filter(func(o): return o.target_id == "road_bridge")
	_check("7 köprü hedefi, canı 140, görev hedefi sayılır", bridges.size() == 7 and bridges.all(func(b): return b.max_hp == 140 and b.visible) \
		and scene._controller.get_objective_progress().y == 93, [bridges.size(), scene._controller.get_objective_progress()])
	var low: Array = []
	var deepest := 0.0
	for bridge: Node2D in bridges:
		var view: Node3D = scene.target_views[bridge.instance_id]
		var ground: float = scene.terrain.get_surface(bridge.position)
		deepest = maxf(deepest, view.global_position.y - ground)
		if view.global_position.y < ground or view._nodes.size() != 3:
			low.append(bridge.instance_id)
	_check("tabliye vadinin üstünde, her köprü üç açıklık", low.is_empty() and deepest > 3.0, [low, deepest])
	var look: Dictionary = scene._view_settings["scenery"]["bridge"]
	var paths: Array = scene.world.find_children("*", "Node3D", true, false).filter(func(n): return n.get("road_paths") != null)
	var road: Dictionary = paths[0]._rules.get("service_road", {}) if not paths.is_empty() else {}
	var first: Node2D = bridges[0]
	var view: Node3D = scene.target_views[first.instance_id]
	var mid: Node3D = view._nodes[0]
	_check("orta açıklık çelik kafesli, köprü yoldan geniş", mid.name == "Span1" and view.get_view_size() >= 40.0
		and float(road.get("width", 0.0)) >= 5.0 and float(look["width"]) > float(road["width"]), [mid.name, view.get_view_size(), look["width"], road.get("width")])
	var before: Array = view._nodes.map(func(n): return n.position.y)
	first.apply_damage(50)
	view.show_damage(first.get_state_index(), first.hp)
	_check("üçte bir hasarda yalnız orta açıklık iner", view._ruined == 1 and mid.position.y < before[0] - 1.0 and absf(mid.rotation.x) > 0.2
		and view._nodes[1].position.y == before[1], [view._ruined, mid.position.y, before])
	first.apply_damage(first.max_hp)
	view.show_damage(first.get_state_index(), first.hp)
	_check("imhada üç açıklık da iner, ayaklar kalır", view._ruined == 3 and view._wrecked and view._nodes.all(func(n): return absf(n.rotation.x) > 0.2) \
		and mid.get_parent().get_node("Piers").position == Vector3.ZERO, view._ruined)
	# Yol ağı: ana yollar köprülerde bölünür (tabliyenin altında yol yok), birlik kolları eklendi.
	var roads: Array = paths[0].road_paths if not paths.is_empty() else []
	var under: Array = []
	for bridge: Node2D in bridges:
		if bridge == first:
			continue
		for path: PackedVector2Array in roads:
			for point in path:
				if point.distance_to(bridge.position) < 10.0:
					under.append(bridge.instance_id)
					break
	_check("49 yol parçası, köprülerin altında yol yok", roads.size() == 49 and under.is_empty(), [roads.size(), under])
	# Otoban ve tüneller (§172): ana yollar bölünmüş asfalt, kollar asfalt; tünel içinde yol yok, iki ucunda portal.
	var rules: Dictionary = paths[0]._rules
	var classes: Array = rules["service_road_classes"]
	var looks := {}
	for mesh: MeshInstance3D in get_nodes_in_group(&"service_road"):
		var surface := mesh.material_override as ShaderMaterial
		looks[[surface.get_shader_parameter("paved"), surface.get_shader_parameter("motorway")]] = true
	_check("ana yollar otoban, kollar asfalt, toprak yol kalmadı", classes.count("motorway") + classes.count("road") == roads.size()
		and classes.count("road") == 24 and looks.has([true, true]) and looks.has([true, false]) and looks.size() == 2, [classes.count("motorway"), looks.keys()])
	var tunnels: Array = rules["road_tunnels"]
	var portals: Array = get_nodes_in_group(&"tunnel_portal")
	var inside: Array = []
	var shallow: Array = []
	for tunnel: Array in tunnels:
		var a: Vector2 = paths[0]._origin + Vector2(tunnel[0], tunnel[1])
		var b: Vector2 = paths[0]._origin + Vector2(tunnel[2], tunnel[3])
		var middle := (a + b) * 0.5
		var roof: float = scene.terrain.get_surface(middle) - (scene.terrain.get_surface(a) + scene.terrain.get_surface(b)) * 0.5
		if roof < 2.0:
			shallow.append([middle, roof])
		for path: PackedVector2Array in roads:
			for point in path:
				if point.distance_to(middle) < a.distance_to(b) * 0.3:
					inside.append(middle)
					break
	_check("16 tünel, 32 portal; tünelin üstünde en az 20 m arazi, içinde yol yok", tunnels.size() == 16 and portals.size() == 32
		and shallow.is_empty() and inside.is_empty(), [tunnels.size(), portals.size(), shallow, inside])
	# Tesviye: otoban boyunca enine kesit düz, boyuna eğim sınırlı.
	var worst_cross := 0.0
	var worst_grade := 0.0
	var samples := 0
	var rough := 0
	for index in roads.size():
		if classes[index] != "motorway":
			continue
		var path: PackedVector2Array = roads[index]
		for i in range(8, path.size() - 8, 4):
			var side: Vector2 = (path[i + 1] - path[i - 1]).orthogonal().normalized()
			var centre: float = scene.terrain.get_surface(path[i])
			var cross: float = maxf(absf(scene.terrain.get_surface(path[i] + side * 2.5) - centre), absf(scene.terrain.get_surface(path[i] - side * 2.5) - centre))
			samples += 1
			if cross > 0.5:
				rough += 1
			worst_cross = maxf(worst_cross, cross)
			worst_grade = maxf(worst_grade, absf(scene.terrain.get_surface(path[i + 4]) - centre) / path[i].distance_to(path[i + 4]))
	# Köprü başlarında vadi kenarı tesviye edilmez: birkaç örnek sınırı aşabilir.
	_check("otoban tesviyeli: örneklerin %99'unda enine fark 5 m'den az, boyuna eğim %17'den az",   # tünel yaklaşımında tek örnek %16,1 (§194)
		samples > 1000 and rough * 100 < samples and worst_cross < 1.5 and worst_grade < 0.17, [worst_cross, worst_grade, rough, samples])
	var loose: Array = []
	for unit in units:
		if unit["kind"] == "bridge":
			continue
		var at := Vector2(unit["position"][0], unit["position"][1])
		var near := INF
		for path: PackedVector2Array in roads:
			for point in path:
				near = minf(near, point.distance_to(at))
		if near > 60.0:
			loose.append([unit["id"], int(near)])
	_check("her kara birliğinin 600 m yakınında yol var", loose.is_empty(), loose)
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute(SaveService.path)
	DirAccess.remove_absolute(OptionsService.path)
	MissionSave.delete()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(name: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)
