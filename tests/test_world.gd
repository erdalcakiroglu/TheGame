extends SceneTree
## Kalıcı bölge (KURALLAR §82–§85): bölge harekâtları ortak hedefleri paylaşır, durum kariyer kaydında taşınır,
## düşman gün geçtikçe onarır, harekâtta süre sınırı yoktur, yeni oyun dört uçakla başlar. Gerçek kayda dokunmaz.
## Çalıştırma: godot --headless --path . --script tests/test_world.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const WorldState := preload("res://scripts/systems/world_state.gd")
const FogSystem := preload("res://scripts/systems/fog_system.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const MissionSaveService := preload("res://scripts/core/mission_save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")

const SAVE := "user://test_world_save.json"
const MISSION_SAVE := "user://test_world_mission.json"
const OPTIONS := "user://test_world_options.json"
const WORLD := "border_level_1"
const TRAINING := ["training_flight", "training_recon", "training_strike", "training_standoff", "training_defense", "training_graduation"]

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	MissionSaveService.path = MISSION_SAVE
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale(_catalog.language)
	_catalog_rules()
	_repair_rules()
	_defense_return()
	_save_rules()
	_fog_upgrade_rules()
	if OS.get_cmdline_user_args().has("navy-only"):
		await _harbor()
	elif not OS.get_cmdline_user_args().has("rules-only"):
		await _harbor()
		await _carry_over()
		await _finished_region()
		await _old_fog_region()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for base in [SAVE, MISSION_SAVE, OPTIONS]:
		for suffix in ["", ".old", ".bak", ".tmp"]:
			DirAccess.remove_absolute(base + suffix)


func _catalog_rules() -> void:
	var watch: Dictionary = _catalog.get_mission("border_watch")
	var raid: Dictionary = _catalog.get_mission("border_raid")
	var world: Dictionary = _catalog.get_world(WORLD)
	_check("bölge tanımı okunur: 26 hedef, 10 savunma (A, B, C, D kesimleri)", (world.get("object_spawns", []) as Array).size() == 26
		and (world.get("air_defense_spawns", []) as Array).size() == 10, world.keys())
	_check("harekât bölgenin haritasını ve bütün nesnelerini alır", str(watch.get("map_id", "")) == "border_01"
		and (watch["object_spawns"] as Array).size() == 26 and (raid["air_defense_spawns"] as Array).size() == 10, watch.get("map_id"))
	_check("hedef sayısı harekâta özgüdür: keşif 5, taarruz 4", CatalogLoader.objective_count(watch) == 5
		and CatalogLoader.objective_count(raid) == 4, [CatalogLoader.objective_count(watch), CatalogLoader.objective_count(raid)])
	_check("eğitimde hedef sayısı bütün hedeflerdir", CatalogLoader.objective_count(_catalog.get_mission("training_recon")) == 3, null)
	_check("harekâtta süre sınırı yok (0)", float(watch["time_limit_seconds"]) == 0.0 and float(raid["time_limit_seconds"]) == 0.0, null)
	var available: Array = _catalog.get_available_missions().map(func(m): return str(m["id"]))
	_check("sunulan görevler: altı eğitim, ardından Girit serbest uçuşu ve harekâtı, yirmi dört harekât", available == TRAINING + ["girit_recon", "girit_strike", "malta_recon", "malta_strike", "border_watch", "border_raid", "border_river_watch", "border_bridges", "border_pass_watch", "border_pass_open", "border_plateau_watch", "border_final", "harbor_beacon", "harbor_shore", "harbor_islets", "harbor_channel", "harbor_ridge", "harbor_airfield", "harbor_docks", "harbor_final", "basin_lake", "basin_post", "basin_pass", "basin_valleys", "basin_supply", "basin_observatory", "basin_city", "basin_final"], available)
	_check("Sınır harekâtları eğitim sonrası sırayla açılır", not _catalog.is_mission_open("border_watch", {})
		and _catalog.is_mission_open("border_watch", {"training_graduation": 100})
		and not _catalog.is_mission_open("border_raid", {"training_graduation": 100})
		and _catalog.is_mission_open("border_raid", {"border_watch": 100}), null)
	var types: Array = FleetState.new_game(_catalog).aircraft.map(func(a): return str(a["type_id"]))
	_check("yeni oyun dört uçakla başlar: TB2, ANKA, AKSUNGUR, Akıncı", types == ["uav_tb2", "uav_anka", "uav_aksungur", "uav_akinci"], types)
	var bad := CatalogLoader.new()
	var path := "user://test_world_bad_missions.json"
	var text := FileAccess.get_file_as_string("res://data/missions.json").replace("\"a_depot_03\"],\n      \"objective\": \"strike\"",
		"\"a_korkut_01\"],\n      \"objective\": \"strike\"")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var paths: Dictionary = CatalogLoader.DEFAULT_PATHS.duplicate()
	paths["missions"] = path
	_check("hedef listesinde savunma ya da bilinmeyen kimlik reddedilir", not bad.load_all(paths)
		and "\n".join(bad.errors).contains("objective_ids"), bad.errors)
	DirAccess.remove_absolute(path)


func _defense_return() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	var targets := {}
	for spawn in _catalog.get_world(WORLD).air_defense_spawns:
		targets[spawn.id] = {"hp": 0, "visible": true, "sensor_damage": 40, "launcher_damage": 20}
	state.worlds[WORLD] = {"targets": targets}
	for day in 2:
		FleetRules.advance_day(state, _catalog)
		_check("imha edilen savunmalar bekliyor", targets.values().all(func(t): return t.hp == 0), day)
	var unit := preload("res://scenes/entities/air_defense.tscn").instantiate()
	var data: Dictionary = _catalog.get_air_defense("korkut")
	var start := Vector2(3400, 8300)
	unit.setup("a_korkut_01", data, start)
	unit.configure(data.game_stats)
	unit.place_deployment(targets.a_korkut_01)
	unit.from_world(targets.a_korkut_01)
	var saved := WorldState.from_mission_save({"targets": {"a_korkut_01": unit.to_save()}})
	targets.a_korkut_01 = saved.targets.a_korkut_01
	unit.free()
	FleetRules.advance_day(state, _catalog)
	_check("üçüncü gün tüm bataryalar yeni mevzide", targets.values().all(func(t):
		return t.hp > 0 and t.deployment.has("offset") and not t.visible and t.sensor_damage == 0 and t.launcher_damage == 0), targets)
	unit = preload("res://scenes/entities/air_defense.tscn").instantiate()
	unit.setup("a_korkut_01", data, start)
	unit.configure(data.game_stats)
	unit.set_dormant(500)
	unit.place_deployment(targets.a_korkut_01)
	unit.from_world(targets.a_korkut_01)
	var distance: float = unit.position.distance_to(start)
	_check("yeni batarya yakında, tam canlı ve etkin", distance >= 119 and distance <= 241
		and not unit.is_disabled and not unit.is_dormant and unit.hp == unit.max_hp and unit.cooldown == 0, distance)
	var aircraft := preload("res://scenes/entities/aircraft.tscn").instantiate()
	aircraft.setup(_catalog.get_aircraft("uav_tb2"), unit.position + Vector2.RIGHT * 100, Vector2(12000, 12000))
	var random := preload("res://scripts/systems/random_service.gd").new(42)
	var system := preload("res://scripts/systems/air_defense_system.gd").new([unit], aircraft, random)
	var shots := []
	system.defense_fired.connect(func(event): shots.append(event.defense_id))
	system.tick(unit.lock_seconds + 0.1)
	_check("yeni batarya menzildeki uçağa ateş eder", shots == ["a_korkut_01"], shots)
	aircraft.free()
	unit.apply_damage(unit.max_hp)
	targets.a_korkut_01 = unit.to_world()
	unit.free()
	FleetRules.advance_day(state, _catalog)
	_check("ikinci imhada sayaç baştan başlar", targets.a_korkut_01.hp == 0 and targets.a_korkut_01.deployment.days == 1, targets.a_korkut_01)
	var patrol: Dictionary = targets.b_korkut_02
	unit = preload("res://scenes/entities/air_defense.tscn").instantiate()
	unit.setup("b_korkut_02", data, start)
	unit.configure(data.game_stats)
	unit.set_patrol(start + Vector2(250, -300), 8)
	unit.from_world(patrol)
	var new_start: Vector2 = unit.position
	unit.patrol_step(1.0)
	var checkpoint: Dictionary = unit.to_save()
	unit.patrol_step(2.0)
	unit.from_save(checkpoint)
	unit.patrol_step(1.0)
	_check("kayıttan devam eden devriye yeni hatta ilerler", new_start != start
		and absf(unit.position.distance_to(new_start) - 16.0) < 0.01, unit.position)
	unit.free()


func _repair_rules() -> void:
	var rules: Dictionary = _catalog.settings["enemy_repair"]
	_check("tam canlı ve imha edilmiş hedef onarılmaz", WorldState.daily_repair(100, 100, rules) == 0
		and WorldState.daily_repair(0, 100, rules) == 0, null)
	var light := WorldState.daily_repair(90, 100, rules)
	var heavy := WorldState.daily_repair(20, 100, rules)
	_check("ağır hasarlı hedef daha yavaş onarılır", light > heavy and heavy >= 1, [light, heavy])
	_check("onarım tam canı aşmaz", WorldState.daily_repair(98, 100, rules) == 2, WorldState.daily_repair(98, 100, rules))
	var limits: Dictionary = WorldState.max_hps(_catalog, WORLD)
	_check("bölgedeki tam canlar katalogdan gelir", int(limits.get("a_depot_01", 0)) == 100 and int(limits.get("a_korkut_01", 0)) == 60
		and limits.size() == 36, limits)
	var state: RefCounted = FleetState.new_game(_catalog)
	state.worlds[WORLD] = {"targets": {
		"a_depot_01": {"hp": 60, "visible": true}, "a_radar_01": {"hp": 0, "visible": true},
		"a_korkut_01": {"hp": 30, "visible": true, "sensor_damage": 20, "launcher_damage": 3}}, "fog": {}}
	FleetRules.advance_day(state, _catalog)
	var targets: Dictionary = state.worlds[WORLD]["targets"]
	var depot_gain := WorldState.daily_repair(60, 100, rules)
	var korkut_gain := WorldState.daily_repair(30, 60, rules)
	_check("gün geçince hasarlı hedef onarılır, imha edilen kalır", int(targets["a_depot_01"]["hp"]) == 60 + depot_gain and depot_gain > 0
		and int(targets["a_radar_01"]["hp"]) == 0, targets)
	_check("savunmanın parça hasarı da aynı miktarda azalır", int(targets["a_korkut_01"]["hp"]) == 30 + korkut_gain
		and int(targets["a_korkut_01"]["sensor_damage"]) == 20 - korkut_gain and int(targets["a_korkut_01"]["launcher_damage"]) == 0, targets)
	_check("tespit bilgisi onarımla değişmez", bool(targets["a_depot_01"]["visible"]), null)
	var days := 0
	while int(targets["a_depot_01"]["hp"]) < 100 and days < 100:
		FleetRules.advance_day(state, _catalog)
		days += 1
	print("      bilgi: 60/100 canlı depo %d günde tam onarılır" % (days + 1))
	_check("hasarlı hedef sonunda tam onarılır", int(targets["a_depot_01"]["hp"]) == 100 and int(targets["a_radar_01"]["hp"]) == 0, days)


func _save_rules() -> void:
	var fog := FogSystem.new(Vector2(12000, 12000), [{"position": [3650, 8500], "radius": 1200}], 24.0)
	var packed: Dictionary = WorldState.pack_fog(fog.to_save())
	var unpacked: Dictionary = WorldState.unpack_fog(packed)
	_check("sis sıkıştırılıp aynen açılır", unpacked == fog.to_save(), null)
	_check("sıkıştırılmış sis küçüktür", str(packed["cells"]).length() < str(fog.to_save()["cells"]).length() / 10,
		[str(packed["cells"]).length(), str(fog.to_save()["cells"]).length()])
	var state: RefCounted = FleetState.new_game(_catalog)
	state.worlds[WORLD] = {"targets": {"a_depot_01": {"hp": 40, "visible": true}}, "fog": packed}
	var errors := PackedStringArray()
	var loaded: RefCounted = FleetState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())), _catalog, errors)
	_check("bölge durumu kariyer kaydıyla yazılır ve okunur", loaded != null and int(loaded.worlds[WORLD]["targets"]["a_depot_01"]["hp"]) == 40
		and WorldState.unpack_fog(loaded.worlds[WORLD]["fog"])["cells"] == fog.to_save()["cells"], errors)
	var old: Dictionary = state.to_dict()
	old["save_version"] = 3
	old.erase("worlds")
	errors.clear()
	var from_old: RefCounted = FleetState.from_dict(JSON.parse_string(JSON.stringify(old)), _catalog, errors)
	_check("sürüm 3 kaydı açılır: bölgeler baştan başlar", from_old != null and from_old.worlds.is_empty(), errors)
	var corrupt: Dictionary = state.to_dict()
	corrupt["worlds"] = {WORLD: {"targets": {"a_depot_01": {"hp": "çok"}}}}
	errors.clear()
	_check("bozuk bölge kaydı reddedilir", FleetState.from_dict(JSON.parse_string(JSON.stringify(corrupt)), _catalog, errors) == null, errors)
	corrupt.worlds[WORLD].targets = {"a_korkut_01": {"hp": 60, "deployment": {"offset": [5]}}}
	errors.clear()
	_check("eksik mevzi koordinatı reddedilir", FleetState.from_dict(corrupt, _catalog, errors) == null, errors)
	var from_save: Dictionary = WorldState.from_mission_save({"targets": {
		"a_depot_01": {"hp": 55, "visible": true, "position": [1, 2], "patrol_travelled": 0.0},
		"a_korkut_01": {"hp": 30, "visible": false, "cooldown": 1.0, "sensor_damage": 4, "launcher_damage": 0}}, "fog": fog.to_save()})
	_check("askıdaki görev kaydından bölge durumu çıkar", from_save["targets"]["a_depot_01"] == {"hp": 55, "visible": true}
		and int(from_save["targets"]["a_korkut_01"]["sensor_damage"]) == 4 and WorldState.unpack_fog(from_save["fog"]) == fog.to_save(), from_save["targets"])


func _open_mission(mission_id: String) -> Node:
	SceneFlow.start_mission(self, _catalog, {}, "clear", mission_id, "ac_1")
	var scene: Node = null
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline and scene == null:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene") \
				and current_scene.mission_id == mission_id and current_scene._controller != null:
			scene = current_scene
	for i in 3:
		await process_frame
	if scene != null:
		scene.set_process(false)
	return scene


func _harbor() -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	var existing := FogSystem.new(Vector2(12000, 12000), _catalog.get_world(WORLD)["fog_zones"], 24.0)
	state.worlds[WORLD] = {"targets": {}, "fog": WorldState.pack_fog(existing.to_save())}
	state.best_scores["border_final"] = 500
	SaveService.save(state)
	var before: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var old_fog: Dictionary = before.worlds[WORLD]["fog"].duplicate(true)
	_check("sınır sisi kayıttan geri okunur", WorldState.unpack_fog(old_fog)["cells"] == existing.to_save()["cells"], null)
	var scene := await _open_mission("harbor_beacon")
	_check("Fener Burnu açılır", scene != null, null)
	if scene == null:
		return
	var audit := preload("res://tests/layout_audit.gd")
	var issues: Array = audit.audit(scene, scene._get_map_data("harbor_02"))
	_check("kıyı yerleşimi", issues.is_empty(), issues)
	var tower: Node3D = scene.world.get_node_or_null("Lighthouse")
	_check("fener karada", tower != null and tower.position.y > 0.0, tower)
	_check("dört keşif noktası başta kapalı", scene._controller.get_objective_progress() == Vector2i(0, 4), scene._controller.get_objective_progress())
	_check("kuzey tesisleri servis yollarıyla bağlanır", scene.roads != null and scene.roads.total_length() > 0
		and scene.roads.nodes.all(func(p): return p.x > 6500 and p.y < 3200), null)
	_check("İç Liman üç iskele içerir", scene.world.has_node("Piers") and scene.world.get_node("Piers").get_child_count() == 3, null)
	var boats: Node3D = scene.naval_traffic
	_check("bir fırkateyn ve bir korvet var", boats != null and boats.get_child_count() == 2, null)
	var first: Node3D = boats.get_child(0)
	_check("fırkateyn ve korvet ayrı modellerdir", first.name == "Frigate" and boats.get_child(1).name == "Corvette"
		and first.scale.z > boats.get_child(1).scale.z, null)
	# Hareket kuraldadır (NavalPatrol): görünüm güncellenmeden de gemi konumu görev saatine göre değişir.
	var dock: Vector2 = first.target.position
	scene.naval_patrol.update(scene.naval_patrol.period * 0.25)
	_check("devriye kuralı görünümden bağımsız gemiyi yürütür", first.target.position.distance_to(dock) > 100
		and first.target.is_moving(), first.target.position)
	_sail(scene, 0.0)
	var initial := first.transform
	var afloat := true
	for step in 360:
		_sail(scene, scene.naval_patrol.period * step / 360.0)
		for ship in boats.get_children():
			for offset in [Vector3.ZERO, Vector3.FORWARD * 62, Vector3.BACK * 54, Vector3.LEFT * 10, Vector3.RIGHT * 10]:
				var point: Vector3 = ship.to_global(offset)
				if scene.terrain.get_height(Vector2(point.x, point.z)) >= 0.0:
					afloat = false
	_check("tüm sefer boyunca gövdeler denizde", afloat, null)
	_sail(scene, 30)
	var moved := first.transform
	_sail(scene, 30)
	_check("geçen süreyle hareket eder, duraklatmada sabit kalır", moved != initial and first.transform == moved, null)
	_sail(scene, 90)
	_sail(scene, 30)
	_check("aynı saate dönünce konum ve yön korunur", first.transform == moved, null)
	var battery: Node2D = first.target.onboard_defense
	var onboard: Node3D = scene.onboard_views[battery.instance_id]
	_check("radar direği ve güvertedeki füze hücreleri ayrıdır", onboard.get_mast_point().y > onboard.get_launch_point().y + 20
		and first.to_local(onboard.get_launch_point()).distance_to(Vector3(0, 7.1, -36)) < 0.01, onboard.get_launch_point())
	var radar: Node3D = first.find_child("Radar", true, false)
	var angle := radar.rotation.y
	_sail(scene, 31)
	_check("radar döner, batarya gemiyi izler", radar.rotation.y != angle and battery.sensor == "radar"
		and battery.position == first.target.position and battery.position == Vector2(first.position.x, first.position.z), battery.position)
	_sail(scene, scene.naval_patrol.period - scene.naval_patrol.dock_seconds * 0.8)
	var berth: Vector2 = first.target.position
	_sail(scene, scene.naval_patrol.period - scene.naval_patrol.dock_seconds * 0.2)
	_check("gemi rıhtımda beklerken korvet devriyede", berth.distance_to(Vector2(9310, 5580)) < 0.1
		and first.target.position == berth and not first.target.is_moving() and boats.get_child(1).target.is_moving(), berth)
	_sail(scene, scene.naval_patrol.period + 30)
	_check("üs molası bitince devriye tekrarlanır", first.target.is_moving()
		and first.position.distance_to(moved.origin) < 0.5, first.position)
	if OS.get_cmdline_user_args().has("navy-only"):
		var shots := []
		scene._defense_system.defense_fired.connect(func(event): shots.append(event.defense_id))
		scene._aircraft.position = battery.position + Vector2.RIGHT * 80
		first.target.visible = true
		scene._defense_system.tick(maxf(battery.fire_interval, battery.lock_seconds) + 1)
		_check("fırkateyn İHA'ya füze atar", shots.has(battery.instance_id), shots)
		first.target.apply_damage(ceili(first.target.max_hp * 0.6))
		_sail(scene, 50)
		_check("ağır hasarda radar ve füze sistemi susar", battery.is_disabled and first.target.is_moving(), battery.is_disabled)
		first.target.apply_damage(first.target.max_hp)
		var wreck: Vector2 = first.target.position
		var snapshot: Dictionary = WorldState.from_mission_save({"targets": {first.target.instance_id: first.target.to_save()}})
		first.target.position = Vector2.ZERO
		first.target.from_world(snapshot.targets[first.target.instance_id])
		_sail(scene, 600)
		_check("batık yeni sefere çıkmaz", first.target.position == wreck and not first.target.is_moving(), first.target.position)
		scene.queue_free()
		await process_frame
		return
	_sail(scene, scene._clock.elapsed)
	for obj in scene._ground_objects:
		if obj.instance_id.begins_with("cape_"):
			obj.visible = true
	scene._aircraft._park()
	scene._aircraft.landing_energy = 50
	scene._controller.check()
	for i in 5:
		await process_frame
	var after: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("ilk başarı 750 kredi", after.credits == state.credits + 750, after.credits - state.credits)
	_check("iki dünya ayrı ve sınır sisi korunur", after.worlds.has("harbor_level_2") and after.worlds[WORLD]["fog"] == old_fog, after.worlds.keys())
	scene = await _open_mission("harbor_shore")
	_check("ikinci harekât keşfi devralır", scene != null and scene._ground_objects.size() == 24
		and scene._ground_objects.all(func(o): return o.ship_class != "" or o.visible == o.instance_id.begins_with("cape_")), null)
	if scene != null:
		scene._controller.abandon()
		for i in 5:
			await process_frame


	var level_two: RefCounted = SaveService.load_or_create(_catalog)["state"]
	level_two.best_scores["harbor_shore"] = 500
	SaveService.save(level_two)
	scene = await _open_mission("harbor_islets")
	_check("Üç Ada beş yeni noktayla başlar", scene != null and scene._controller.get_objective_progress() == Vector2i(0, 5), null)
	if scene == null:
		return
	for obj in scene._ground_objects:
		if obj.instance_id.begins_with("islet_"):
			obj.visible = true
	scene._aircraft._park()
	scene._aircraft.landing_energy = 50
	scene._controller.check()
	for i in 5:
		await process_frame
	var surveyed: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("Üç Ada ilk başarı 900 kredi", surveyed.credits == level_two.credits + 900, surveyed.credits)
	scene = await _open_mission("harbor_channel")
	_check("Açık Deniz keşfi devralır, gemiler sayaca dahil olmaz", scene != null and scene._controller.get_objective_progress() == Vector2i(0, 5)
		and scene._ground_objects.all(func(o): return o.ship_class != "" or o.visible == (o.instance_id.begins_with("cape_") or o.instance_id.begins_with("islet_"))), null)
	if scene != null:
		scene._controller.abandon()
		for i in 5:
			await process_frame
	surveyed.best_scores["harbor_channel"] = 500
	SaveService.save(surveyed)
	scene = await _open_mission("harbor_ridge")
	_check("Sırtın Ardında beş yeni noktayla başlar", scene != null and scene._controller.get_objective_progress() == Vector2i(0, 5), null)
	if scene == null:
		return
	for obj in scene._ground_objects:
		if obj.instance_id.begins_with("north_") and obj.instance_id != "north_6":
			obj.visible = true
	scene._aircraft._park()
	scene._aircraft.landing_energy = 50
	scene._controller.check()
	for i in 5:
		await process_frame
	var northern: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("Sırtın Ardında ilk başarı 1200 kredi", northern.credits == surveyed.credits + 1200, northern.credits)
	scene = await _open_mission("harbor_airfield")
	_check("Kuzey Pisti beş keşfi devralır ve altıncı noktayı ekler", scene != null and scene._controller.get_objective_progress() == Vector2i(0, 6)
		and scene._ground_objects.all(func(o): return o.ship_class != "" or o.visible != (o.instance_id == "north_6" or o.instance_id.begins_with("dock_"))), null)
	if scene != null:
		scene._controller.abandon()
		for i in 5:
			await process_frame
	northern.best_scores["harbor_airfield"] = 500
	SaveService.save(northern)
	scene = await _open_mission("harbor_docks")
	_check("Liman Işıkları altı yeni noktayla başlar", scene != null and scene._controller.get_objective_progress() == Vector2i(0, 6), null)
	if scene == null:
		return
	for obj in scene._ground_objects:
		if obj.instance_id.begins_with("dock_") and obj.instance_id != "dock_7":
			obj.visible = true
	scene._aircraft._park()
	scene._aircraft.landing_energy = 50
	scene._controller.check()
	for i in 5:
		await process_frame
	var port: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("Liman Işıkları ilk başarı 1400 kredi", port.credits == northern.credits + 1400, port.credits)
	scene = await _open_mission("harbor_final")
	_check("Final altı keşfi devralır ve yedinci noktayı ekler", scene != null and scene._controller.get_objective_progress() == Vector2i(0, 7)
		and scene._ground_objects.all(func(o): return o.ship_class != "" or o.visible != (o.instance_id == "dock_7" or o.instance_id == "north_6")), null)
	if scene != null:
		scene._controller.abandon()
		for i in 5:
			await process_frame


func _carry_over() -> void:
	SaveService.save(FleetState.new_game(_catalog))
	var scene: Node = await _open_mission("border_watch")
	_check("keşif harekâtı açılır", scene != null, null)
	if scene == null:
		return
	_check("keşif harekâtının beş hedefi var, başta hiçbiri tespit edilmemiş", scene._controller.get_objective_progress() == Vector2i(0, 5),
		scene._controller.get_objective_progress())
	scene._clock.elapsed = 100000.0
	scene._controller.check()
	_check("süre sınırı yok: saatler geçse de harekât sürer", scene._controller.status == scene._controller.Status.RUNNING
		and scene._controller.get_time_limit() == 0.0, scene._controller.status)
	var depot: Node = scene._find_ground_object("a_depot_01")
	var radar: Node = scene._find_ground_object("a_radar_01")
	var command: Node = scene._find_ground_object("a_command_01")
	var korkut: Node = scene._find_ground_object("a_korkut_01")
	depot.visible = true
	depot.apply_damage(40)
	radar.visible = true
	radar.apply_damage(radar.max_hp)
	command.visible = true
	korkut.visible = true
	korkut.damage_part("sensor", 10)
	var korkut_hp: int = korkut.hp
	var korkut_sensor: int = korkut.sensor_damage
	var day_before: int = SaveService.load_or_create(_catalog)["state"].day
	scene._controller.abandon()
	for i in 5:
		await process_frame
	_check("bırakılan harekâtın sonuç ekranı 'ara verildi' der", current_scene != null and current_scene.get("title_label") != null
		and current_scene.title_label.text == Texts.t("result.paused"), current_scene)
	var state: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var rules: Dictionary = _catalog.settings["enemy_repair"]
	var saved: Dictionary = state.worlds.get(WORLD, {}).get("targets", {})
	var depot_hp := 60 + WorldState.daily_repair(60, 100, rules)
	_check("bırakılan harekâtın bölge durumu kayda yazılır (36 nesne)", saved.size() == 36 and state.day == day_before + 1, saved.keys())
	_check("görevin günü hasarlı hedefi bir günlük onarır, imha edilen kalır", int(saved.get("a_depot_01", {}).get("hp", -1)) == depot_hp
		and int(saved.get("a_radar_01", {}).get("hp", -1)) == 0, [saved.get("a_depot_01"), saved.get("a_radar_01")])
	_check("yarım harekât ödül vermez", not state.best_scores.has("border_watch")
		and state.credits <= int(_catalog.settings["economy_settings"]["starting_credits"]), state.credits)
	scene = await _open_mission("border_raid")
	_check("taarruz harekâtı açılır", scene != null, null)
	if scene == null:
		return
	depot = scene._find_ground_object("a_depot_01")
	radar = scene._find_ground_object("a_radar_01")
	command = scene._find_ground_object("a_command_01")
	korkut = scene._find_ground_object("a_korkut_01")
	var untouched: Node = scene._find_ground_object("a_depot_03")
	_check("tespit edilen hedefler taarruz harekâtında görünür başlar", depot.visible and radar.visible and command.visible and korkut.visible
		and not untouched.visible, [depot.visible, radar.visible, command.visible, korkut.visible, untouched.visible])
	_check("vurulan hedef vurulmuş, hasarlı hedef hasarlı başlar", radar.is_disabled and depot.hp == depot_hp and command.hp == command.max_hp,
		[radar.hp, depot.hp, command.hp])
	var korkut_gain := WorldState.daily_repair(korkut_hp, korkut.max_hp, rules)
	_check("savunmanın canı ve parça hasarı taşınır", korkut.hp == korkut_hp + korkut_gain
		and korkut.sensor_damage == maxi(0, korkut_sensor - korkut_gain), [korkut.hp, korkut.sensor_damage, korkut_hp, korkut_sensor])
	_check("taarruzun dört hedefinden biri (radar) önceden tamam", scene._controller.get_objective_progress() == Vector2i(1, 4),
		scene._controller.get_objective_progress())
	if scene.get("target_views") != null and scene.target_views.has(radar):
		_check("3D görüntü taşınan hasarı gösterir", scene.target_views[radar].target.is_disabled, null)
	scene._controller.abandon()
	for i in 5:
		await process_frame


## Bölgeye sonradan eklenen sis alanı eski kayıtta da kapalı başlar; açılmış alan açık kalır (KURALLAR §94).
func _fog_upgrade_rules() -> void:
	var size := Vector2(1200, 1200)
	var first := {"position": [300, 300], "radius": 200}
	var second := {"position": [900, 900], "radius": 200}
	var old := FogSystem.new(size, [first], 24.0)
	old.reveal(Vector2(300, 300), Vector2.RIGHT, {"scan_radius": 400, "camera_range": 400, "camera_angle_deg": 60})
	var saved: Dictionary = JSON.parse_string(JSON.stringify(old.to_save()))
	var newer := FogSystem.new(size, [first, second], 24.0)
	_check("sonradan eklenen sis alanı kapalı, açılmış alan açık kalır", newer.from_save(saved)
		and newer.is_revealed(Vector2(300, 300)) and not newer.is_revealed(Vector2(900, 900)), null)
	newer.reveal(Vector2(900, 900), Vector2.RIGHT, {"scan_radius": 400, "camera_range": 400, "camera_angle_deg": 60})
	var again := FogSystem.new(size, [first, second], 24.0)
	again.from_save(JSON.parse_string(JSON.stringify(newer.to_save())))
	_check("yeni alan bir kez açılınca sonraki açılışta da açıktır", again.is_revealed(Vector2(900, 900)), null)


## Harekâtı baştan sona bitmiş bölge: hepsi tespit edilmiş beş A hedefi.
func _save_finished_region(with_zones: bool) -> void:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.best_scores = {"training_graduation": 100, "border_watch": 500, "border_raid": 500}
	var world: Dictionary = _catalog.get_world(WORLD)
	var fog := FogSystem.new(Vector2(12000, 12000), world["fog_zones"], 24.0)
	var open_fog: Dictionary = fog.to_save()
	var cells := PackedByteArray()
	cells.resize(fog.columns * fog.rows)
	open_fog["cells"] = Marshalls.raw_to_base64(cells)
	if not with_zones:
		open_fog.erase("zones")
	var targets := {}
	for id in WorldState.max_hps(_catalog, WORLD):
		targets[id] = {"hp": int(WorldState.max_hps(_catalog, WORLD)[id]), "visible": not str(id).contains("mountain")}
	for id in ["a_radar_01", "a_command_01", "a_depot_01", "a_depot_03"]:
		targets[id]["hp"] = 0
	targets.a_korkut_02["deployment"] = {"offset": [120, -80]}
	state.worlds[WORLD] = {"targets": targets, "fog": WorldState.pack_fog(open_fog)}
	SaveService.save(state)


## Kullanıcı hatası (15 Aralık 2026): hedefleri önceden tamam olan harekât açılır açılmaz "görev tamamlandı" diyordu.
func _finished_region() -> void:
	_save_finished_region(true)
	var scene: Node = await _open_mission("border_watch")
	_check("hedefleri önceden tamam olan harekât açılınca bitmez", scene != null and scene._controller.all_objectives_done()
		and scene._controller.status == scene._controller.Status.RUNNING, scene)
	if scene == null:
		return
	var defense: Node2D = scene._find_ground_object("a_korkut_02")
	var spawn: Array = scene._get_mission_data().air_defense_spawns.filter(func(s): return s.id == "a_korkut_02")[0].position
	_check("kariyer kaydındaki batarya yeni mevzide aktif", defense.position == Vector2(spawn[0], spawn[1]) + Vector2(120, -80)
		and not defense.is_disabled and not defense.is_dormant, defense.position)
	for i in 120:
		scene._controller.check()
	_check("uçak üste bekledikçe sürer", scene._controller.status == scene._controller.Status.RUNNING, scene._controller.status)
	scene._aircraft._park()   # uçup indi
	scene._controller.check()
	_check("uçak uçup inince biter", scene._controller.status == scene._controller.Status.COMPLETED, scene._controller.status)
	for i in 5:
		await process_frame


## Aynı hatanın ikinci nedeni: yalnız A kesimi varken alınan kayıtta B ve C'nin sisi hiç yoktu.
func _old_fog_region() -> void:
	_save_finished_region(false)
	var scene: Node = await _open_mission("border_river_watch")
	_check("eski kayıtta B keşfi baştan başlar: hiçbir hedef tespit edilmemiş", scene != null
		and scene._controller.get_objective_progress() == Vector2i(0, 6), scene._controller.get_objective_progress() if scene != null else null)
	if scene == null:
		return
	_check("C kesimi de kapalıdır", not scene._find_ground_object("c_command_01").visible and not scene._find_ground_object("c_hisar_01").visible, null)
	_check("tamamlanan A harekâtlarının hedefleri tespit edilmiş ve vurulmuş kalır", scene._find_ground_object("a_depot_02").visible
		and scene._find_ground_object("a_korkut_01").visible and scene._find_ground_object("a_radar_01").is_disabled, null)
	scene._controller.abandon()
	for i in 5:
		await process_frame
	var fog: Dictionary = SaveService.load_or_create(_catalog)["state"].worlds[WORLD]["fog"]
	_check("kayıt bundan sonra sis alanlarını bilir", (fog.get("zones", []) as Array).size() == (_catalog.get_world(WORLD)["fog_zones"] as Array).size(), fog.keys())


## Gemileri önce kurala (konum), sonra görünüme (gövde) göre yerleştirir; görevdeki adım sırası budur.
func _sail(scene: Node, elapsed: float) -> void:
	scene.naval_patrol.update(elapsed)
	scene.naval_traffic.update(elapsed)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
