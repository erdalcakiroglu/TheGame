extends SceneTree
## Hasarlı gemi kuralı (KURALLAR §183): üç kat can, %60 altında limana dönüş (yavaş), limanda onarım (günde %1),
## %20 altında olduğu yerde hareketsiz ama batmamış; çok noktalı yangın.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const WorldState := preload("res://scripts/systems/world_state.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_naval_save.json"
	OptionsService.path = "user://test_naval_options.json"
	MissionSave.path = "user://test_naval_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	var rules: Dictionary = catalog.settings.get("naval_damage", {})
	_check("ayar: %60 altında dönüş, %20 altında hareketsiz, yarı hız, günde %1", rules.get("return_below_percent") == 60.0
		and rules.get("immobile_below_percent") == 20.0 and rules.get("return_speed_factor") == 0.5 and rules.get("repair_percent_per_day") == 1.0, rules)
	var hps: Array = ["carrier", "escort_frigate", "escort_corvette", "supply_ship"].map(func(id): return int(catalog.get_ground_target(id)["max_hp"]))
	_check("gemi canları üç kat: 1800, 480, 300, 180", hps == [1800, 480, 300, 180], hps)
	# Onarım: gemi günde tam canın %1'i, öteki hedefler §83
	var ships: Array = WorldState.ship_ids(catalog, "girit_strike")
	_check("bölgedeki deniz araçları: 5 devriye gemisi ve rıhtımdaki lojistik gemileri", ships.has("carrier_1") and ships.has("frigate_1")
		and ships.has("souda_nb_supply") and not ships.has("souda_ab_tower_1") and ships.size() >= 7, ships)
	var limits: Dictionary = WorldState.max_hps(catalog, "girit_strike")
	var snapshot := {"targets": {"carrier_1": {"hp": 900, "visible": true}, "corvette_1": {"hp": 30, "visible": true},
		"frigate_1": {"hp": 0, "visible": true}, "souda_ab_tower_1": {"hp": 30, "visible": true}}}
	var tower_before := 30
	WorldState.repair_day(snapshot, limits, catalog.settings["enemy_repair"], ships, rules)
	_check("bir günde uçak gemisi +18, korvet +3, batık onarılmaz; kule eski kuralla", int(snapshot["targets"]["carrier_1"]["hp"]) == 918
		and int(snapshot["targets"]["corvette_1"]["hp"]) == 33 and int(snapshot["targets"]["frigate_1"]["hp"]) == 0
		and int(snapshot["targets"]["souda_ab_tower_1"]["hp"]) > tower_before + 1, snapshot["targets"])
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
	var patrol: RefCounted = scene.naval_patrol
	var by_id := {}
	for ship: Node2D in patrol.ships:
		by_id[ship.instance_id] = ship
	var frigate: Node2D = by_id["frigate_1"]
	var carrier: Node2D = by_id["carrier_1"]
	var corvette: Node2D = by_id["corvette_2"]
	var time := 400.0
	patrol.update(time)
	_check("sağlam gemiler devriyede", patrol.ships.all(func(s): return s.nav_mode == ""), null)
	# %60 sınırı: hemen üstünde devriye sürer, altında limana döner
	frigate.apply_damage(frigate.max_hp * 39 / 100)
	time += 1.0
	patrol.update(time)
	var cruising: bool = frigate.nav_mode == ""
	var before: Vector2 = frigate.position
	time += 10.0
	patrol.update(time)
	var cruise_speed: float = frigate.position.distance_to(before) / 10.0
	frigate.apply_damage(frigate.max_hp * 3 / 100)
	time += 1.0
	patrol.update(time)
	before = frigate.position
	time += 10.0
	patrol.update(time)
	var slow_speed: float = frigate.position.distance_to(before) / 10.0
	_check("%61 canla devriye, %58 canla limana dönüş", cruising and frigate.nav_mode == "return" and frigate.sailing, [cruising, frigate.nav_mode])
	_check("dönüş hızı seyir hızının yarısı", cruise_speed > 5.0 and absf(slow_speed - frigate.route_speed * 0.5) < 0.3, [cruise_speed, slow_speed])
	var frigate_view: Node3D = scene.target_views[frigate.instance_id]
	frigate_view.show_damage(frigate.get_state_index(), frigate.hp)
	_check("hedef yazısı durumu söyler", frigate_view.label.text.contains(preload("res://scripts/core/texts.gd").t("navy.nav_return")), frigate_view.label.text)
	# Uçak gemisi: rotanın başına, oradan liman yoluyla demir yerine
	carrier.apply_damage(carrier.max_hp / 2)
	var saved: Dictionary = {}
	for step in 4000:
		time += 2.0
		patrol.update(time)
		if step == 30:
			saved = carrier.to_save()
		if frigate.nav_mode == "docked" and carrier.nav_mode == "docked":
			break
	var frigate_berth: Vector2 = patrol.berth(patrol.ships.find(frigate))[0]
	_check("fırkateyn kendi rıhtımına yanaşır ve durur", frigate.nav_mode == "docked" and not frigate.sailing
		and frigate.position.distance_to(Vector2(8915, 3220)) < 1.0 and frigate.position.distance_to(frigate_berth) < 1.0, [frigate.nav_mode, frigate.position])
	_check("uçak gemisi liman yolunu izleyip demir yerine gelir", carrier.nav_mode == "docked" and carrier.position.distance_to(Vector2(9400, 3300)) < 1.0
		and scene.terrain.get_surface(carrier.position) <= 0.0, [carrier.nav_mode, carrier.position])
	_check("dönüş durumu kayda yazılır", saved.get("nav", [""])[0] == "return" and saved.has("position"), saved)
	var parked: Vector2 = carrier.position
	time += 600.0
	patrol.update(time)
	_check("limandaki gemi yerinde kalır", carrier.position == parked and frigate.position == frigate_berth, null)
	# %20 altı: limanda da denizde de batmaz, olduğu yerde kalır
	carrier.apply_damage(carrier.hp - carrier.max_hp * 15 / 100)
	time += 1.0
	patrol.update(time)
	_check("limanda %15 cana inen gemi batmaz, hareketsiz kalır", carrier.nav_mode == "adrift" and not carrier.is_disabled and carrier.position == parked, carrier.nav_mode)
	patrol.update(time + 1.0)
	var at_sea: Vector2 = corvette.position
	corvette.apply_damage(corvette.max_hp * 85 / 100)
	time += 2.0
	patrol.update(time)
	var stopped: Vector2 = corvette.position
	time += 300.0
	patrol.update(time)
	_check("denizde %15 cana inen gemi olduğu yerde kalır, batmaz", corvette.nav_mode == "adrift" and not corvette.is_disabled and not corvette.sailing
		and corvette.position == stopped and stopped.distance_to(at_sea) < 30.0, [corvette.nav_mode, stopped, at_sea])
	var world: Dictionary = corvette.to_world()
	_check("hareketsiz geminin yeri bölge kaydına yazılır", world.has("wreck_pose") and int(world["hp"]) > 0, world)
	# Kayıttan dönüş ve görev başı yerleşimi
	var other: Node2D = by_id["corvette_1"]
	other.from_save(saved.merged({"hp": other.max_hp / 2, "visible": true}, true))
	_check("kayıttaki dönüş durumu geri yüklenir", other.nav_mode == "return" and is_equal_approx(other.nav_at, float(saved["nav"][1])), other.nav_mode)
	other.nav_mode = ""
	other.from_world({"hp": other.max_hp * 40 / 100, "visible": true})
	frigate.nav_mode = ""
	frigate.from_world({"hp": frigate.max_hp, "visible": true})
	patrol.settle()
	var other_berth: Vector2 = patrol.berth(patrol.ships.find(other))[0]
	_check("görev başında %40 canlı gemi limanda, tam canlı gemi devriyede, %15'lik yerinde", other.nav_mode == "docked"
		and other.position.distance_to(other_berth) < 1.0 and other_berth.distance_to(Vector2(8720, 3660)) < 1.0 and frigate.nav_mode == ""
		and corvette.nav_mode == "adrift" and corvette.position == stopped, [other.nav_mode, other.position, frigate.nav_mode])
	# Yangın: hasar arttıkça daha çok noktada
	var view: Node3D = scene.target_views[carrier.instance_id]
	view.show_damage(carrier.get_state_index(), carrier.hp)
	view.update(0.1)
	var fx: Node3D = scene.part_effects
	_check("ağır hasarlı gemide üç yangın noktası", fx.smoke_level(carrier.instance_id) == 3 and fx.smoke_level(carrier.instance_id + "#1") == 3
		and fx.smoke_level(carrier.instance_id + "#2") >= 2, [fx.smoke_level(carrier.instance_id), fx.smoke_level(carrier.instance_id + "#1")])
	var light: Node3D = scene.target_views[other.instance_id]
	other.from_world({"hp": other.max_hp * 70 / 100, "visible": true})
	light.show_damage(other.get_state_index(), other.hp)
	light.update(0.1)
	_check("hafif hasarlı gemide iki alev noktası (§187)", fx.smoke_level(other.instance_id) == 3 and fx.smoke_level(other.instance_id + "#1") == 2
		and fx.smoke_level(other.instance_id + "#2") == 0, fx.smoke_level(other.instance_id))
	scene.naval_traffic.update(1.0)
	var heel: float = light.rotation.z
	_check("hasarlı gemi yana yatar, sağlam gemi yatmaz", heel > deg_to_rad(2.0) and heel < deg_to_rad(8.0), rad_to_deg(heel))
	# Kalıcı hasar görüntüsü ve hafif isabet (§189)
	var charred := func(): return light._meshes().filter(func(mesh): return mesh.has_meta("clean")).size()
	_check("hasarlı geminin yangın noktalarındaki üst yapı kararır", light._charred == 2 and charred.call() > 0, [light._charred, charred.call()])
	other.from_world({"hp": other.max_hp * 90 / 100, "visible": true})
	light.show_damage(other.get_state_index(), other.hp)
	light.update(0.1)
	_check("canı %75'in üstünde isabet almış gemi tek noktada yanar", other.get_state_index() == 0 and light.fire_levels() == [2]
		and fx.smoke_level(other.instance_id) == 2 and light._charred == 1 and charred.call() > 0, [light.fire_levels(), light._charred])
	other.from_world({"hp": other.max_hp, "visible": true})
	light.show_damage(other.get_state_index(), other.hp)
	light.update(0.1)
	_check("canı dolan gemide yangın ve yanık izi kalkar", fx.smoke_level(other.instance_id) == 0 and charred.call() == 0 and light._charred == 0,
		[fx.smoke_level(other.instance_id), charred.call()])
	_check("gemi yangını ölçeği ayardan, kara hedefinden büyük olabilir", fx.fire_scale_for(view.get_view_size(), "ship_fire_share", "ship_fire_max_scale") > fx.fire_scale_for(view.get_view_size()), null)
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
