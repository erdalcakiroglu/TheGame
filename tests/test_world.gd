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
	_save_rules()
	await _harbor()
	await _carry_over()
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
	_check("bölge tanımı okunur: 23 hedef, 10 savunma (A, B, C, D kesimleri)", (world.get("object_spawns", []) as Array).size() == 23
		and (world.get("air_defense_spawns", []) as Array).size() == 10, world.keys())
	_check("harekât bölgenin haritasını ve bütün nesnelerini alır", str(watch.get("map_id", "")) == "border_01"
		and (watch["object_spawns"] as Array).size() == 23 and (raid["air_defense_spawns"] as Array).size() == 10, watch.get("map_id"))
	_check("hedef sayısı harekâta özgüdür: keşif 5, taarruz 4", CatalogLoader.objective_count(watch) == 5
		and CatalogLoader.objective_count(raid) == 4, [CatalogLoader.objective_count(watch), CatalogLoader.objective_count(raid)])
	_check("eğitimde hedef sayısı bütün hedeflerdir", CatalogLoader.objective_count(_catalog.get_mission("training_recon")) == 3, null)
	_check("harekâtta süre sınırı yok (0)", float(watch["time_limit_seconds"]) == 0.0 and float(raid["time_limit_seconds"]) == 0.0, null)
	var available: Array = _catalog.get_available_missions().map(func(m): return str(m["id"]))
	_check("sunulan görevler: altı eğitim, ardından yirmi dört harekât", available == TRAINING + ["border_watch", "border_raid", "border_river_watch", "border_bridges", "border_pass_watch", "border_pass_open", "border_plateau_watch", "border_final", "harbor_beacon", "harbor_shore", "harbor_islets", "harbor_channel", "harbor_ridge", "harbor_airfield", "harbor_docks", "harbor_final", "basin_lake", "basin_post", "basin_pass", "basin_valleys", "basin_supply", "basin_observatory", "basin_city", "basin_final"], available)
	_check("ilk harekât mezuniyetle açılır, ikincisi ilkiyle", not _catalog.is_mission_open("border_watch", {})
		and _catalog.is_mission_open("border_watch", {"training_graduation": 100})
		and not _catalog.is_mission_open("border_raid", {"training_graduation": 100})
		and _catalog.is_mission_open("border_raid", {"border_watch": 100}), null)
	var types: Array = FleetState.new_game(_catalog).aircraft.map(func(a): return str(a["type_id"]))
	_check("yeni oyun dört uçakla başlar: TB2, ANKA, AKSUNGUR, Akıncı", types == ["uav_01", "uav_scout", "uav_aksungur", "uav_heavy"], types)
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
		and limits.size() == 33, limits)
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
	var initial := first.transform
	var afloat := true
	for step in 360:
		boats.update(boats.period * step / 360.0)
		for ship in boats.get_children():
			for offset in [Vector3.ZERO, Vector3.FORWARD * 62, Vector3.BACK * 54, Vector3.LEFT * 10, Vector3.RIGHT * 10]:
				var point: Vector3 = ship.to_global(offset)
				if scene.terrain.get_height(Vector2(point.x, point.z)) >= 0.0:
					afloat = false
	_check("tüm sefer boyunca gövdeler denizde", afloat, null)
	boats.update(30)
	var moved := first.transform
	boats.update(30)
	_check("geçen süreyle hareket eder, duraklatmada sabit kalır", moved != initial and first.transform == moved, null)
	boats.update(90)
	boats.update(30)
	_check("aynı saate dönünce konum ve yön korunur", first.transform == moved, null)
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
	_check("ikinci harekât keşfi devralır", scene != null and scene._ground_objects.size() == 22
		and scene._ground_objects.all(func(o): return o.visible == o.instance_id.begins_with("cape_")), null)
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
		and scene._ground_objects.all(func(o): return o.visible == (o.instance_id.begins_with("cape_") or o.instance_id.begins_with("islet_"))), null)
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
		and scene._ground_objects.all(func(o): return o.visible != (o.instance_id == "north_6" or o.instance_id.begins_with("dock_"))), null)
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
		and scene._ground_objects.all(func(o): return o.visible != (o.instance_id == "dock_7" or o.instance_id == "north_6")), null)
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
	_check("bırakılan harekâtın bölge durumu kayda yazılır (33 nesne)", saved.size() == 33 and state.day == day_before + 1, saved.keys())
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


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
