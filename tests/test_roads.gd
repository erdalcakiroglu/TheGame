extends SceneTree
## Arazi zenginleştirme testleri (KURALLAR §90–§93): tesviye, yol ağı, trafik, dağ deposu ve bataryalar. Çalıştırma:
##   godot --headless --path . --script tests/test_roads.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const MapVariant := preload("res://scripts/view3d/map_variant.gd")
const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const SitePlan := preload("res://scripts/view3d/site_plan.gd")
const RoadPlanner := preload("res://scripts/view3d/road_planner.gd")
const RoadTraffic := preload("res://scripts/view3d/road_traffic.gd")
const SceneryView := preload("res://scripts/view3d/scenery_view.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")
const UnitMeshes := preload("res://scripts/view3d/unit_meshes.gd")
const CampLayout := preload("res://scripts/view3d/camp_layout.gd")
const SightRules := preload("res://scripts/systems/sight_rules.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const GroundObject := preload("res://scripts/entities/ground_object.gd")
const AirDefense := preload("res://scripts/entities/air_defense.gd")


class FakeAircraft extends Node2D:
	enum State { IDLE, MOVING, SERVICING }
	var state := State.IDLE
	var selected_munition_id := "standard"
	var is_disabled := false
	var sensors := {"camera_range": 600.0, "scan_radius": 200.0, "camera_angle_deg": 40.0}
	var ammo := 100
	func get_ammo(_id: String) -> int:
		return ammo
	func consume_ammo(_id: String) -> void:
		ammo -= 1


class FakeAltitude extends RefCounted:
	var altitude := 380.0


var _total := 0
var _failed := 0
var _catalog: RefCounted
var _settings: Dictionary
var _mission: Dictionary
var _terrain: RefCounted
var _objects: Array = []
var _spots: Array = []


func _init() -> void:
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	_settings = ViewSettings.read()
	_mission = MapVariant.mission_data(_catalog.get_mission("border_watch"), _settings)
	_build_world()
	_test_sites()
	var roads := _test_roads()
	_test_villages(roads)
	_test_mountain_depot()
	_test_models()
	await process_frame
	_test_traffic(roads)
	for object in _objects:
		object.free()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _build_world() -> void:
	var map: Dictionary = MapVariant.map_data(_catalog.get_map("border_01"), _settings)
	_check("bölge haritasında tesviye açık, eski haritada kapalı", SitePlan.is_enabled(_settings, "border_01")
		and not SitePlan.is_enabled(_settings, "island_01"), null)
	map["level_sites"] = SitePlan.level_sites(_mission, _catalog, _settings)
	_terrain = TerrainModel.new()
	_terrain.build(map, _settings)
	for spawn in _mission["object_spawns"]:
		_objects.append(_object(GroundObject.new(), spawn, _catalog.get_ground_target(str(spawn["target_id"]))))
	for spawn in _mission["air_defense_spawns"]:
		_objects.append(_object(AirDefense.new(), spawn, _catalog.get_air_defense(str(spawn["defense_id"]))))
	_spots = CampLayout.plan(_terrain, _objects, _settings["camp"], float(_settings["model_scale"]))


func _object(object: Node2D, spawn: Dictionary, data: Dictionary) -> Node2D:
	object.setup(str(spawn["id"]), data, _at(spawn["position"]))
	object.set_facing(float(spawn.get("facing_deg", 180.0)))
	if spawn.has("patrol"):
		object.set_patrol(_at(spawn["patrol"]["to"]), float(spawn["patrol"]["speed"]))
	return object


func _at(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


func _find(id: String) -> Node2D:
	for object in _objects:
		if object.instance_id == id:
			return object
	return null


## Dikdörtgen sahada yükseklik farkı.
func _relief(center: Vector2, dir: Vector2, half: Vector2) -> float:
	var low := INF
	var high := -INF
	for i in range(-4, 5):
		for j in range(-4, 5):
			var h: float = _terrain.get_surface(center + dir.orthogonal() * half.x * i / 4.0 + dir * half.y * j / 4.0)
			low = minf(low, h)
			high = maxf(high, h)
	return high - low


func _test_sites() -> void:
	var rough: Array = []
	for object in _objects:
		if TargetModels.PADDED.has(object.get_shape()):
			var size: float = object.get_visual_size()
			var fall := _relief(object.position, Vector2.DOWN, Vector2(size, size * 0.85))
			if fall > 4.0:
				rough.append([object.instance_id, fall])
	_check("beton sahaların altı düz (fark en çok 4 birim)", rough.is_empty(), rough)
	var batteries: Array = _mission["scenery"]
	rough = []
	var crowded: Array = []
	for item in batteries:
		var half: Array = _settings["scenery"][str(item["kind"])]["half"]
		var at := _at(item["position"])
		var dir := SitePlan.facing(float(item["facing_deg"]))
		var fall := _relief(at, dir, Vector2(half[0], half[1]) * 0.85)
		if fall > 5.0:
			rough.append([item["id"], fall])
		for object in _objects:
			if at.distance_to(object.position) < Vector2(half[0], half[1]).length() + object.get_visual_size():
				crowded.append([item["id"], object.instance_id])
		for spot in _spots:
			if at.distance_to(spot["position"]) < Vector2(half[0], half[1]).length() + float(spot["radius"]) * 0.5:
				crowded.append([item["id"], spot["target"]])
	_check("üç tank, üç topçu bataryası; sahaları düz", batteries.size() == 6 and rough.is_empty()
		and batteries.filter(func(b): return b["kind"] == "tank_battery").size() == 3, rough)
	_check("bataryalar hedeflerden ve kışlalardan ayrı durur", crowded.is_empty(), crowded)


func _test_roads() -> RefCounted:
	var pad := func(object: Node2D) -> float: return _terrain.get_surface(object.position) + TargetModels.PAD_TOP
	var roads := RoadPlanner.new()
	roads.plan(_terrain, _objects, _spots, _mission["scenery"], pad, _settings)
	var again := RoadPlanner.new()
	again.plan(_terrain, _objects, _spots, _mission["scenery"], pad, _settings)
	var same: bool = roads.edges.size() == again.edges.size()
	for i in mini(roads.edges.size(), again.edges.size()):
		same = same and roads.edges[i]["path"] == again.edges[i]["path"] and roads.edges[i]["heights"] == again.edges[i]["heights"]
	_check("aynı görev aynı yolları üretir", same and roads.edges.size() > 20, roads.edges.size())
	# Bütün tesisler tek ağdadır (köprüler dahil).
	var group := range(roads.nodes.size())
	for edge in roads.edges:
		var from: int = group[edge["a"]]
		var to: int = group[edge["b"]]
		for i in group.size():
			if group[i] == to:
				group[i] = from
	var missing: Array = []
	var main_group := -1
	for object in _objects:
		if RoadPlanner.UNLINKED.has(object.get_shape()) or object.is_moving():
			continue
		var nearest := 0
		for i in roads.nodes.size():
			if roads.nodes[i].distance_to(object.position) < roads.nodes[nearest].distance_to(object.position):
				nearest = i
		if main_group < 0:
			main_group = group[nearest]
		if roads.nodes[nearest].distance_to(object.position) > object.get_visual_size() * 1.7 or group[nearest] != main_group:
			missing.append([object.instance_id, roads.nodes[nearest].distance_to(object.position), group[nearest]])
	_check("bütün tesisler tek yol ağına bağlı", missing.is_empty(), missing)
	_check("üç köprü de yolun parçası", roads.edges.filter(func(e): return e["bridge"] != null).size() == 3, null)
	var wet: Array = []
	var through: Array = []
	var steep := 0.0
	for edge in roads.edges:
		if edge["bridge"] != null:
			continue
		var path: PackedVector2Array = edge["path"]
		for i in path.size():
			if _terrain.get_height(path[i]) < 1.5:
				wet.append(path[i])
			if i > 0 and i < path.size() - 1:
				steep = maxf(steep, absf(edge["heights"][i] - edge["heights"][i - 1]) / maxf(0.1, edge["along"][i] - edge["along"][i - 1]))
			for river in _terrain.rivers:
				for k in (river["path"] as PackedVector2Array).size():
					if k < int(river["mouth"]) and river["path"][k].distance_to(path[i]) < float(river["width"][k]) * 1.2:
						wet.append(path[i])
			for object in _objects:
				if not object.is_moving() and not ["bridge", "tunnel"].has(object.get_shape()) and path[i].distance_to(object.position) < object.get_visual_size() * 0.8:
					through.append([object.instance_id, path[i]])
			for spot in _spots:
				if path[i].distance_to(spot["position"]) < float(spot["radius"]):
					through.append([spot["target"], path[i]])
	_check("yol suya ve nehir yatağına girmez", wet.is_empty(), wet.slice(0, 5))
	_check("yol yapıların ve kışlaların içinden geçmez", through.is_empty(), through.slice(0, 5))
	_check("yol eğimi en çok %30", steep <= 0.3, steep)
	roads.cut_terrain()
	var buried := 0
	for edge in roads.edges:
		if edge["bridge"] != null:
			continue
		for i in (edge["path"] as PackedVector2Array).size():
			if _terrain.get_surface(edge["path"][i]) > float(edge["heights"][i]):
				buried += 1
	_check("arazi yolun üstüne taşmaz", buried == 0, buried)
	return roads


func _test_mountain_depot() -> void:
	var depots: Array = _objects.filter(func(o): return o.get_shape() == "tunnel")
	_check("iki dağ deposu", depots.size() == 2, depots.size())
	var bad: Array = []
	for depot in depots:
		var yard := _relief(depot.position + depot.facing * 22.0, depot.facing, Vector2(22, 18))
		var rise: float = _terrain.get_surface(depot.position - depot.facing * 85.0) - _terrain.get_surface(depot.position + depot.facing * 22.0)
		if yard > 4.0 or rise < 15.0:
			bad.append([depot.instance_id, yard, rise])
	_check("avlu düz, arkası dağ", bad.is_empty(), bad)
	var depot := _find("a_mountain_01")
	var front: Vector2 = depot.position + depot.facing * 300.0
	var behind: Vector2 = depot.position - depot.facing * 300.0
	_check("yalnız kapısının önündeki yaydan vurulur", depot.is_exposed_to(front) and not depot.is_exposed_to(behind)
		and depot.is_exposed_to(depot.position + depot.facing.rotated(deg_to_rad(50)) * 300.0)
		and not depot.is_exposed_to(depot.position + depot.facing.rotated(deg_to_rad(60)) * 300.0), null)
	_check("sıradan hedef her yönden vurulur", _find("a_depot_01").is_exposed_to(behind) and _find("a_depot_01").absorb(60) == 60, null)
	_check("zırh hasarı azaltır, en az 1 geçer", depot.absorb(60) == 35 and depot.absorb(20) == 1 and depot.absorb(0) == 0, depot.absorb(60))

	var aircraft := FakeAircraft.new()
	var altitude := FakeAltitude.new()
	var settings := _settings.duplicate(true)
	settings["altitudes"] = [settings["altitudes"][0]]
	for key in ["detection_range_factor", "sensor_range_factor", "weapon_range_factor"]:
		settings["altitudes"][0][key] = 1.0
	var sight := SightRules.new(aircraft, _terrain, altitude, settings)
	aircraft.position = front
	_check("önden, kamera menzilinde görülür", sight.spots(depot), sight.can_attack(depot))
	aircraft.position = behind
	_check("arkadan görülmez", not sight.spots(depot), null)
	aircraft.position = depot.position + depot.facing * 900.0
	_check("kamera menzilinin dışından görülmez", not sight.spots(depot), null)

	var combat := CombatSystem.new(_catalog, RandomService.new(7))
	combat.sight = sight
	aircraft.position = behind
	var result: Dictionary = combat.request_attack(aircraft, depot)
	_check("arkadan atış reddedilir", not result["ok"] and result["reason"] == "wrong_side", result["reason"])
	aircraft.selected_munition_id = "teber"
	aircraft.position = behind
	_check("GPS güdümlü bomba da kayayı geçemez", combat.range_reason(aircraft, depot) == "wrong_side", combat.range_reason(aircraft, depot))
	aircraft.selected_munition_id = "standard"
	aircraft.position = front
	var base_chance := float(_catalog.get_munition("standard")["game_stats"]["base_hit_chance"])
	var hits := 0
	var shots := 0
	while not depot.is_disabled and shots < 60:
		var before: int = depot.hp
		result = combat.request_attack(aircraft, depot)
		shots += 1
		if result["hit"]:
			hits += 1
			if before - depot.hp != mini(before, 35):
				hits = -100
	_check("önden MAM-L: isabet şansı 10 puan düşük, isabet başına 35 hasar, 6 isabette yıkılır",
		is_equal_approx(float(result["hit_chance"]), base_chance - 10.0) and hits == 6, [result["hit_chance"], hits, shots])
	aircraft.free()


func _test_models() -> void:
	for kind in UnitMeshes.KINDS:
		var mesh: ArrayMesh = UnitMeshes.mesh(kind)
		var box := mesh.get_aabb() if mesh != null else AABB()
		_check("birlik ağı: %s (%d yüzey)" % [kind, mesh.get_surface_count() if mesh != null else 0],
			mesh != null and box.size.length() > 4.0 and box.position.y > -5.0 and absf(box.get_center().x) < 4.0, box)
	var flat: AABB = UnitMeshes.mesh("howitzer").get_aabb()
	var raised: AABB = UnitMeshes.mesh("howitzer", deg_to_rad(38)).get_aabb()
	_check("obüs namlusu yükselir", raised.end.y > flat.end.y + 3.0 and raised.position.z > flat.position.z, [flat, raised])
	var model: Node3D = TargetModels.build("tunnel", 40.0)
	var parts := ["DoorL", "DoorR", "Brow", "Net", "Hut", "Crate"].filter(func(n): return model.get_node_or_null(n) != null)
	_check("dağ deposu modeli: kapılar, saçak, ağ, kulübe, sandıklar", parts.size() == 6, parts)
	var rest: Transform3D = model.get_node("DoorL").transform
	for state in 5:
		TargetModels.apply_state(model, state)
	_check("yıkılınca kapı devrilir", not (model.get_node("DoorL").transform as Transform3D).is_equal_approx(rest), null)
	model.free()


## Savaş haritasında sivil yerleşim kurulmaz (AGENTS.md): bitki örtüsü yol ağıyla birlikte kurulsa da ev ya da köy
## üretmez.
func _test_villages(roads: RefCounted) -> void:
	var vegetation := preload("res://scripts/view3d/vegetation.gd").new()
	var discs := []
	for edge in roads.edges:
		var clearance: float = roads.half_width(edge["kind"]) + float(_settings["roads"]["tree_clearance"])
		for point in edge["path"]:
			discs.append([point, clearance])
	var spots := _objects.map(func(o): return o.position) + _spots.map(func(s): return s["position"])
	vegetation.build(_terrain, _settings["vegetation"], 1, spots, discs)
	_check("yol kenarında sivil yerleşim yok", vegetation.find_children("Village*", "Node3D", true, false).is_empty(), null)
	vegetation.free()


func _test_traffic(roads: RefCounted) -> void:
	var view := SceneryView.new()
	root.add_child(view)
	view.build(_mission["scenery"], _terrain, _settings["scenery"], 2.5)
	_check("her bataryada dört araç", view.batteries.size() == 6 and view.batteries.all(func(b): return b["units"] == 4), null)
	view.update(func(_p: Vector2) -> bool: return false)
	_check("sis altındaki batarya görünmez", view.batteries.all(func(b): return not b["node"].visible), null)
	var traffic := _traffic(roads)
	var twin := _traffic(roads)
	var seen := func(_p: Vector2) -> bool: return true
	var start: Array = traffic.vehicles.map(func(v): return traffic.position_of(v))
	_check("yollarda taşıt ve yürüyen asker var", traffic.vehicles.size() >= 40 and traffic.walkers.size() >= 20, [traffic.vehicles.size(), traffic.walkers.size()])
	var worst := 0.0
	var spent := 0
	for step in 1800:   # 3 dakika
		var began := Time.get_ticks_usec()
		traffic.update(0.1, Vector3.ZERO, seen)
		spent += Time.get_ticks_usec() - began
		twin.update(0.1, Vector3.ZERO, seen)
		for vehicle in traffic.vehicles:
			var off: Vector3 = vehicle["node"].position
			worst = maxf(worst, Vector2(off.x, off.z).distance_to(traffic.position_of(vehicle)))
	print("      trafik adımı: %.2f ms" % (spent / 1800.0 / 1000.0))
	_check("taşıtlar yolda kalır", worst < 13.0, worst)
	var moved := 0
	for i in start.size():
		if traffic.position_of(traffic.vehicles[i]).distance_to(start[i]) > 100.0:
			moved += 1
	_check("taşıtların çoğu yol almış", moved > start.size() * 0.7, [moved, start.size()])
	var same := true
	for i in start.size():
		same = same and traffic.position_of(traffic.vehicles[i]).is_equal_approx(twin.position_of(twin.vehicles[i]))
	_check("aynı seed aynı trafiği verir", same, null)
	var at: Vector2 = traffic.position_of(traffic.walkers[0])
	traffic.update(0.0, Vector3(at.x, 0, at.y), seen)
	_check("yakındaki yayalar çizilir, uzaktakiler çizilmez", traffic.walkers_shown() > 0 and traffic.walkers_shown() < 60, traffic.walkers_shown())
	traffic.alarm(Vector3(at.x, 0, at.y))
	traffic.update(2.0, Vector3(at.x, 0, at.y), seen)
	_check("patlamada askerler yoldan çıkar", traffic.walkers[0]["out"] > 0.5, traffic.walkers[0]["out"])
	traffic.update(0.0, Vector3.ZERO, func(_p: Vector2) -> bool: return false)
	_check("sis altındaki taşıt ve asker görünmez", traffic.vehicles.all(func(v): return not v["node"].visible) and traffic.walkers_shown() == 0, null)
	var bridges: Array = roads.edges.filter(func(e): return e["bridge"] != null)
	for edge in bridges:
		edge["bridge"].apply_damage(1000)
	traffic.update(0.1, Vector3.ZERO, seen)
	var lost: int = traffic.vehicles.filter(func(v): return v["lost"]).size()
	for step in 1200:
		traffic.update(0.1, Vector3.ZERO, seen)
	_check("yıkık köprüye taşıt girmez", traffic.vehicles.filter(func(v): return v["lost"]).size() == lost
		and traffic.vehicles.all(func(v): return v["lost"] or roads.edges[v["edge"]]["bridge"] == null), lost)


func _traffic(roads: RefCounted) -> Node3D:
	var traffic := RoadTraffic.new()
	root.add_child(traffic)
	var rules: Dictionary = _settings["traffic"].duplicate()
	rules["draw_distance"] = 100000.0   # test bütün taşıtların yerini izler
	traffic.build(roads, _terrain, rules, 2.5, 42)
	return traffic


func _check(label: String, condition: bool, detail: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", label)
	else:
		_failed += 1
		print("FAIL  ", label, "  ", detail)
