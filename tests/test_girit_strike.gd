extends SceneTree
## Girit Harekâtı (KURALLAR §115): üs parçaları ayrı hedeftir, üs görünümündeki modele bağlanır, vurulunca
## imha görüntüsü alır ve görev ilerlemesine sayılır.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const Packages := preload("res://scripts/data/content_packages.gd")
const BasePartView := preload("res://scripts/view3d/base_part_view.gd")
var failures := 0


func _init() -> void:
	SaveService.path = "user://test_girit_strike_save.json"
	OptionsService.path = "user://test_girit_strike_options.json"
	MissionSave.path = "user://test_girit_strike_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	var map: Dictionary = catalog.get_map("girit")
	var mission: Dictionary = catalog.get_mission("girit_strike")
	_check(not mission.is_empty() and mission.get("objective") == "strike" and not mission.get("free_flight", false)
		and not mission.get("air_start", true) and mission.get("world_id") == "girit_strike"
		and int(mission.get("time_limit_seconds", -1)) == 0, "tek harekât: taarruz, üsten kalkış, süresiz, kalıcı")
	var spawns: Array = mission.get("object_spawns", [])
	_check(spawns.size() == 93, "93 hedef (%d)" % spawns.size())
	var kinds := {}
	for spawn: Dictionary in spawns:
		kinds[spawn.target_id] = int(kinds.get(spawn.target_id, 0)) + 1
		_check(not catalog.get_ground_target(spawn.target_id).is_empty(), "hedef türü katalogda: %s" % spawn.target_id)
	_check(kinds.get("base_runway") == 6 and kinds.get("base_shelter") == 5
		and kinds.get("base_hangar") == 5 and kinds.get("base_tower") == 2 and kinds.get("base_fuel_farm") == 4
		and kinds.get("base_aircraft_park") == 2 and kinds.get("carrier") == 1 and kinds.get("escort_frigate") == 3
		and kinds.get("escort_corvette") == 3 and kinds.get("submarine") == 1 and kinds.get("supply_ship") == 2 and not kinds.has("base_ship"), "hedef dağılımı %s" % kinds)
	_check(Packages.part_point(map, "souda_ab/shelters/9") == null and Packages.part_point(map, "souda_ab/clear/0") == null
		and Packages.part_point(map, "nowhere/ships/0") == null and Packages.part_point(map, "souda/ships/0") != null, "parça yolu denetimi")
	var runway: Dictionary = map.air_bases[2].runways[0]
	var middle: Vector2 = Packages.part_point(map, "tympaki/runways/0", 0.5)
	_check(middle.distance_to((Vector2(runway.from[0], runway.from[1]) + Vector2(runway.to[0], runway.to[1])) * 0.5) < 0.01, "pist kesme noktası eksen üzerinde")
	SceneFlow.start_mission(self, catalog, {"light": 6}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	var limit := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < limit:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	_check(scene != null and scene.get("world") != null, "3B görev sahnesi açıldı")
	if scene == null or scene.get("world") == null:
		_finish()
		return
	for i in 3:
		await process_frame
	scene.set_process(false)
	var objects: Array = scene._ground_objects
	_check(objects.size() == 100 and objects.all(func(o): return o.visible or o.target_id == "mountain_depot"), "93 hedef ve 7 savunma görev başında görünür (bilinen tesisler; dağ depoları gizli, §179)")
	_check(scene._controller.get_objective_progress() == Vector2i(0, 93) and not scene._controller.free_flight, "ilerleme 0/93")
	var bound := 0
	for object: Node2D in objects:
		var view: Node3D = scene.target_views.get(object.instance_id)
		if not view is BasePartView:
			continue
		var part: Node3D = scene._base_part(object.part)
		if not object.parts.is_empty():
			if view._nodes.size() == object.parts.size():
				bound += 1
		elif object.target_id == "base_runway":
			if part == null and scene.world.air_bases.paved(object.position):
				bound += 1
		elif part != null and view._model == part \
				and Vector2(part.global_position.x, part.global_position.z).distance_to(object.position) < 0.2:
			bound += 1
	_check(bound == 33, "her sabit hedef kendi üs parçasına bağlı (%d/33)" % bound)
	# Gerçek atış: uçak hedefin yakınında havada; isabet kesin (zar değiştirici +100), altı MAM-C (30) F-16 park sahasını (180) yok eder.
	var jet: Node2D = scene._find_ground_object("kastelli_f16")
	var jet_view: Node3D = scene.target_views[jet.instance_id]
	var aircraft: Node2D = scene._aircraft
	aircraft.position = jet.position + Vector2(400, 0)   # 4 km: eski sıkıştırılmış menzilde (en çok 360) atılamazdı
	var height: float = scene.terrain.get_surface(jet.position) + 600.0   # 6 km: MAM-C süzülerek 4 km'ye yetişir (§122)
	scene.altitude.altitude = height
	scene.aircraft_view.position = Vector3(aircraft.position.x, height, aircraft.position.y)
	aircraft.select_munition("light")
	# Gerçek menzil (KURALLAR §116): MAM-C 360 → 7,8 km = 778 birim; kamera 700 → 29,4 km = 2.940 birim.
	_check(absf(scene._combat._converted(360.0) - 777.6) < 0.5 and absf(float(aircraft.sensors.camera_range) - 2940.0) < 0.5
		and float(catalog.get_aircraft(aircraft.aircraft_id).sensors.camera_range) == 700.0, "menziller gerçek uzaklığa çevrildi (kamera %s)" % aircraft.sensors.camera_range)
	scene._combat.hit_modifier = 100.0
	var fire_before: int = scene.part_effects.count("fire")
	var big_before: int = scene.effects_3d.count("fire")
	for shot_index in 6:
		var shot: Dictionary = scene._combat.request_attack(aircraft, jet)
		_check(shot.ok and shot.hit, "atış %d yapıldı ve isabet (%s, %s–%s, kamera %s)" % [shot_index + 1, shot.reason, shot.get("min_range"), shot.range, shot.get("camera_range")])
		for i in 400:
			scene._combat.tick(0.05)
			if scene._combat.in_flight() == 0:
				break
	_check(jet.is_disabled and jet_view._wrecked and jet_view.shown_hp == 0, "altı isabetle park sahası devre dışı, görüntü güncel (can %d)" % jet.hp)
	_check(scene.part_effects.count("fire") > fire_before and scene.effects_3d.count("fire") == big_before,
		"patlama küçültülmüş katmanda çizilir")
	_check(scene._controller.get_objective_progress() == Vector2i(1, 93), "ilerleme 1/93")
	# Uçak vurulur: yana yatar; sığınak çöker; gemi batar; pistte krater açılır.
	for id in ["souda_ab_f16", "souda_ab_shelter_1", "souda_nb_supply", "tympaki_runway_1"]:
		var object: Node2D = scene._find_ground_object(id)
		var view: Node3D = scene.target_views[id]
		var before: Transform3D = view._model.transform
		var children: int = view._model.get_child_count()
		object.apply_damage(object.max_hp)
		view.show_damage(object.get_state_index(), object.hp)
		_check(object.is_disabled and view._wrecked and (view._model.transform != before or view._model.get_child_count() > children)
			and view.label.text.begins_with("✕"), "imha görüntüsü: %s" % id)
	_check(scene._controller.get_objective_progress() == Vector2i(5, 93), "ilerleme 5/93")
	# Kayıt: üs parçalarının yangın yaşı da yazılır (sürdürülen görevde alev baştan başlamaz).
	scene.part_effects.advance(3.0)
	var saved_state: Dictionary = scene.capture().state
	_check(scene.part_effects.burn_ages().has("kastelli_f16") and float(scene.part_effects.burn_ages()["kastelli_f16"]) >= 3.0,
		"yangın yaşı ilerler")
	_check(saved_state.get("burn_ages", {}).has("kastelli_f16"), "yangın yaşı kayda yazılır")
	# Hasar harekât boyunca kalır: bölge kaydına yazılır (KURALLAR §82).
	var snapshot: Dictionary = preload("res://scripts/systems/world_state.gd").capture(objects, scene._fog)
	_check(int(snapshot.targets["souda_nb_supply"].hp) == 0 and int(snapshot.targets["kastelli_tower_1"].hp) == 90, "bölge kaydı hedef canlarını tutar")
	# Sabit hedefler onarılır, imha edilen geri gelmez (KURALLAR §83, §123).
	var World := preload("res://scripts/systems/world_state.gd")
	var limits: Dictionary = World.max_hps(catalog, "girit_strike")
	_check(limits.size() == 100 and int(limits["patriot_souda"]) == 120 and int(limits["carrier_1"]) == 1800, "onarım sınırları görevden okunur")
	snapshot.targets["kastelli_tower_1"].hp = 40
	World.repair_day(snapshot, limits, catalog.settings["enemy_repair"])
	_check(int(snapshot.targets["kastelli_tower_1"].hp) > 40 and int(snapshot.targets["souda_nb_supply"].hp) == 0, "hasarlı onarılır, imha edilen kalır")
	_finish()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)


func _finish() -> void:
	DirAccess.remove_absolute(SaveService.path)
	DirAccess.remove_absolute(OptionsService.path)
	MissionSave.delete()
	print("Girit strike ", "FAIL" if failures else "PASS")
	quit(1 if failures else 0)
