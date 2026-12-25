extends SceneTree
## Girit donanması (KURALLAR §123): devriye gemileri, gemi savunması, lojistik gemisinin patlaması, parça kümesi.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const ShipTargetView := preload("res://scripts/view3d/ship_target_view.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_fleet_save.json"
	OptionsService.path = "user://test_fleet_options.json"
	MissionSave.path = "user://test_fleet_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	# Paket kuralı: görev grubundaki yer (§197)
	var reader: RefCounted = preload("res://scripts/data/content_packages.gd").new()
	var sea := {"world_size": [1000, 1000]}
	var ship := {"id": "s1", "target_id": "submarine", "class": "submarine", "speed": 6, "route": [[10, 10], [90, 10], [90, 90]], "offset": [-26, 30]}
	var read: Variant = reader._ships([ship], sea)
	_check("gruptaki gemi ve denizaltı sınıfı okunur", read is Array and read[0]["offset"] == [-26.0, 30.0] and read[0]["ship_class"] == "submarine", read)
	_check("bozuk yer, rıhtıma uğrayan grup gemisi ve bilinmeyen sınıf reddedilir", reader._ships([ship.merged({"offset": [5000, 0]}, true)], sea) == null
		and reader._ships([ship.merged({"dock_seconds": 60}, true)], sea) == null and reader._ships([ship.merged({"class": "battleship"}, true)], sea) == null
		and reader._ships([ship.merged({"return_factor": 5.0}, true)], sea) == null
		and reader._ships([ship.merged({"return_factor": 1.0}, true)], sea)[0]["return_factor"] == 1.0, null)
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
	_fleet(scene)
	await _blasts(scene)
	_group(scene)
	_finish()


func _fleet(scene: Node) -> void:
	var ships: Array = scene._ground_objects.filter(func(o): return o.ship_class != "")
	var classes := {}
	for ship in ships:
		classes[ship.ship_class] = int(classes.get(ship.ship_class, 0)) + 1
	_check("1 uçak gemisi, 3 fırkateyn, 3 korvet, 1 denizaltı devriyede (§197)", classes == {"carrier": 1, "frigate": 3, "corvette": 3, "submarine": 1}, classes)
	_task_group(scene)
	var dry: Array = []
	var near_base := INF
	var home: Vector2 = scene._aircraft.get_recovery_point()
	for i in scene.naval_patrol.ships.size():
		var path: Curve2D = scene.naval_patrol.route_of(i)
		var length := path.get_baked_length()
		for k in 200:
			var at := path.sample_baked(length * k / 200.0)
			near_base = minf(near_base, at.distance_to(home))
			if scene.terrain.get_surface(at) > 0.05:
				dry.append([scene.naval_patrol.ships[i].instance_id, Vector2i(at)])
	_check("rotaların her noktası denizde", dry.is_empty(), dry.slice(0, 6))
	_check("hiçbir rota ana üsse 12 km'den yaklaşmaz", near_base * scene._unit_m > 12000.0, near_base * scene._unit_m / 1000.0)
	var before: Array = ships.map(func(s): return s.position)
	scene.naval_patrol.update(30.0)
	var moved := range(ships.size()).all(func(i): return ships[i].position.distance_to(before[i]) > 50.0 and ships[i].is_moving())
	_check("gemiler yol alır", moved, range(ships.size()).map(func(i): return ships[i].position.distance_to(before[i])))
	var guns := {}
	for ship in ships:
		if ship.onboard_defense == null:   # denizaltı silahsızdır (§197)
			continue
		guns[ship.instance_id] = [ship.onboard_defense.defense_id if "defense_id" in ship.onboard_defense else "",
			ship.onboard_defense.weapon_range * scene._unit_m / 1000.0, ship.onboard_defense.position == ship.position]
	var frigate: Node2D = scene._find_ground_object("frigate_1")
	var corvette: Node2D = scene._find_ground_object("corvette_1")
	_check("fırkateyn ve uçak gemisi ESSM (19 km), korvet RAM (10 km); savunma gemiyle gider",
		absf(guns["frigate_1"][1] - 19.0) < 0.3 and absf(guns["corvette_1"][1] - 10.0) < 0.2 and absf(guns["carrier_1"][1] - 19.0) < 0.3
		and guns.values().all(func(g): return g[2]), guns)
	_carrier_defenses(scene)
	_check("gemi adları sınıfına göre", frigate.display_name == "Fırkateyn" or frigate.display_name == "Frigate", frigate.display_name)
	var view: Node3D = scene.target_views["frigate_1"]
	scene.naval_traffic.update(30.0)
	_check("gemi görünümü gerçek boyda, konumu kuraldan", view is ShipTargetView
		and Vector2(view.position.x, view.position.z).distance_to(frigate.position) < 0.1
		and absf(view._model.get_child(0).scale.x * 116.0 - 135.0 * scene._target_enlarge("ships") / scene._unit_m) < 0.1, [view.position, view._model.get_child(0).scale])
	var carrier: Node3D = scene.target_views["carrier_1"]
	_check("uçak gemisi büyük ve tek hedef", scene._find_ground_object("carrier_1").max_hp == 1800
		and carrier._model.get_child(0).scale.x > view._model.get_child(0).scale.x * 2.0, carrier._model.get_child(0).scale)
	# Savunma: uçak fırkateynin 8 km yakınında yüksekte → kilitlenir ve ateş eder.
	var aircraft: Node2D = scene._aircraft
	aircraft.position = frigate.position + Vector2(800, 0)
	_check("fırkateynin savunması uçağı görür", scene.sight.engages(frigate.onboard_defense, frigate.onboard_defense.weapon_range) or
		frigate.onboard_defense.position.distance_to(aircraft.position) <= frigate.onboard_defense.weapon_range, frigate.onboard_defense.weapon_range)
	corvette.apply_damage(corvette.max_hp)
	scene.naval_patrol.update(31.0)
	var stopped: Vector2 = corvette.position
	scene.naval_patrol.update(60.0)
	scene.naval_traffic.update(60.0)
	_check("batan korvet durur, savunması susar, yana yatar", corvette.position == stopped and corvette.onboard_defense.is_disabled
		and absf(scene.target_views["corvette_1"].rotation.z) > 0.3, scene.target_views["corvette_1"].rotation)


## Görev grubu (KURALLAR §197): batı açığında uçak gemisi ortada, iki fırkateyn önde, iki korvet arkada, denizaltı
## en önde. Tur boyunca dizilim bozulmaz, hiçbir gemi karaya çıkmaz; limanlarda birer gemi kalır.
func _task_group(scene: Node) -> void:
	var patrol: RefCounted = scene.naval_patrol
	var carrier: Node2D = scene._find_ground_object("carrier_1")
	var escorts: Array = ["frigate_2", "frigate_3", "corvette_1", "corvette_3", "submarine_1"].map(func(id): return scene._find_ground_object(id))
	var period: float = patrol.route_of(patrol.ships.find(carrier)).get_baked_length() / carrier.route_speed
	var spread := Vector2(INF, 0.0)   # refakatçilerin uçak gemisine en küçük ve en büyük uzaklığı
	var pair := INF                    # iki refakatçi arasındaki en küçük uzaklık
	var dry: Array = []
	var east := 0.0
	var ahead_ok := true
	for k in 120:
		patrol.update(period * k / 120.0)
		east = maxf(east, carrier.position.x)
		for i in escorts.size():
			var ship: Node2D = escorts[i]
			var gap: float = ship.position.distance_to(carrier.position)
			spread = Vector2(minf(spread.x, gap), maxf(spread.y, gap))
			if scene.terrain.get_height(ship.position) >= 0.0:
				dry.append([ship.instance_id, Vector2i(ship.position)])
			for j in i:
				pair = minf(pair, ship.position.distance_to(escorts[j].position))
		var forward: Vector2 = carrier.facing
		ahead_ok = ahead_ok and (escorts[0].position - carrier.position).dot(forward) > 150.0 and (escorts[1].position - carrier.position).dot(forward) > 150.0 \
			and (escorts[2].position - carrier.position).dot(forward) < -150.0 and (escorts[3].position - carrier.position).dot(forward) < -150.0 \
			and (escorts[4].position - carrier.position).dot(forward) > 400.0
	patrol.update(0.0)
	_check("görev grubu adanın batı açığında", east < 2600.0 and scene.terrain.get_height(carrier.position) < 0.0, east)
	_check("refakatçiler tur boyunca uçak gemisinin çevresinde (%.0f–%.0f birim)" % [spread.x, spread.y], spread.x > 300.0 and spread.y < 600.0, spread)
	_check("fırkateynler ve denizaltı önde, korvetler arkada", ahead_ok, ahead_ok)
	_check("refakatçiler birbirine girmez, hiçbiri karaya çıkmaz", pair > 250.0 and dry.is_empty(), [pair, dry.slice(0, 4)])
	var sub: Node2D = escorts[4]
	_check("denizaltı vurulabilir hedef, hava savunması yok", sub.max_hp == 260 and sub.onboard_defenses.is_empty() and sub.ship_class == "submarine"
		and (sub.display_name == "Denizaltı" or sub.display_name == "Submarine"), [sub.max_hp, sub.display_name])
	var home := [scene._find_ground_object("frigate_1"), scene._find_ground_object("corvette_2")]
	# Dönüş hızı (§198): grup gemisi hasarlıyken seyir hızıyla, limandaki gemi yarı hızla döner.
	var factors: Array = [carrier, escorts[0], home[0], home[1]].map(func(s): return patrol.return_factor(patrol.ships.find(s)))
	_check("grup gemileri limana seyir hızıyla, liman gemileri yarı hızla döner", factors == [1.0, 1.0, 0.5, 0.5], factors)
	var hurt: Node2D = escorts[3]
	var hp_before: int = hurt.hp
	patrol.update(1000.0)
	hurt.apply_damage(hurt.max_hp / 2)
	patrol.update(1001.0)
	var from: Vector2 = hurt.position
	patrol.update(1011.0)
	var pace: float = hurt.position.distance_to(from) / 10.0
	_check("hasarlı grup korveti 6 birim/sn ile döner (%.2f)" % pace, hurt.nav_mode == "return" and absf(pace - 6.0) < 0.6, [hurt.nav_mode, pace])
	hurt.hp = hp_before
	hurt.nav_mode = ""
	patrol.update(0.0)
	_check("limanlarda birer gemi kalır", home[0].route_offset == Vector2.ZERO and home[0].position.x > 8000.0 and home[1].position.x > 3000.0 and home[1].position.y > 6400.0, home.map(func(s): return s.position))


## Uçak gemisi (KURALLAR §170): ESSM dikey fırlatma hücrelerinden, RAM lançerden çıkar; ikisi de gemiyle susar.
func _carrier_defenses(scene: Node) -> void:
	var carrier: Node2D = scene._find_ground_object("carrier_1")
	var aboard: Array = carrier.onboard_defenses
	_check("uçak gemisinde iki savunma: ESSM ve RAM", aboard.size() == 2 and aboard[0] == carrier.onboard_defense
		and aboard[0].target_id == "sea_sparrow" and aboard[1].target_id == "ram" and aboard[1].instance_id == "carrier_1_defense_2"
		and aboard.all(func(d): return scene._air_defenses.has(d) and not scene._ground_objects.has(d)), aboard.map(func(d): return d.instance_id))
	_check("RAM 10 km ve 5.000 m, ESSM 15.000 m tavanlı", absf(aboard[1].weapon_range * scene._unit_m / 1000.0 - 10.0) < 0.2
		and aboard[1].ceiling_m == 5000 and aboard[0].ceiling_m == 15000, [aboard[1].weapon_range, aboard[1].ceiling_m])
	var essm: Node3D = scene.onboard_views[aboard[0].instance_id]
	var ram: Node3D = scene.onboard_views[aboard[1].instance_id]
	var ship: Node3D = scene.target_views["carrier_1"]
	var model: Node3D = ship._model.get_child(0)
	var deck: float = model.to_global(Vector3(0, 7.6, 0)).y
	_check("ESSM dikey fırlatılır, RAM lançerden; çıkış noktaları ayrı ve güverte kenarında", essm.is_vertical_launch() and not ram.is_vertical_launch()
		and essm.get_launch_point().distance_to(ram.get_launch_point()) > 10.0 * model.scale.x
		and essm.get_launch_point().y < deck and essm.get_mast_point().y > deck, [essm.get_launch_point(), ram.get_launch_point(), deck])
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	var size := AABB()
	for mesh: MeshInstance3D in meshes:
		size = size.merge(mesh.transform * mesh.get_aabb())
	_check("model: boy 116 birim, güverte gövdeden geniş, ada sancakta, döner radar", absf(size.size.z - 116.0) < 3.0 and size.size.x > 30.0
		and model.get_node_or_null("Radar") != null and model.get_node("Radar").position.x > 8.0 and meshes.size() < 24, [size.size, meshes.size()])
	carrier.apply_damage(carrier.max_hp * 0.6)
	scene.naval_patrol.update(30.0)
	_check("gemi yarıdan çok hasar alınca iki savunma da susar", aboard.all(func(d): return d.is_disabled), aboard.map(func(d): return d.is_disabled))


func _blasts(scene: Node) -> void:
	var supply: Node2D = scene._find_ground_object("souda_nb_supply")
	_check("lojistik gemisi filonun en zayıfı (§183: üç kat)", supply.max_hp == 180, supply.max_hp)
	var blasts := []
	scene.part_effects.blasted.connect(func(_at, _power): blasts.append(1))
	supply.apply_damage(supply.max_hp)
	scene._on_attack_effect({"ok": true, "hit": true, "target_id": supply.instance_id, "target_disabled": true})
	var first := blasts.size()
	var limit := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < limit and blasts.size() < first + 12:
		await process_frame
	_check("art arda patlamalar ve süren yangın", first >= 2 and blasts.size() >= first + 12
		and scene.part_effects.burn_ages().has(supply.instance_id), [first, blasts.size()])


func _group(scene: Node) -> void:
	var park: Node2D = scene._find_ground_object("kastelli_f16")
	var view: Node3D = scene.target_views[park.instance_id]
	_check("dört F-16 tek hedef", park.parts.size() == 4 and view._nodes.size() == 4, park.parts)
	park.apply_damage(park.max_hp / 2)
	view.show_damage(park.get_state_index(), park.hp)
	_check("yarı hasarda iki uçak yıkık", view._ruined == 2 and not view._wrecked, view._ruined)
	park.apply_damage(park.max_hp)
	view.show_damage(park.get_state_index(), park.hp)
	_check("imhada dördü de yıkık", view._ruined == 4 and view._wrecked, view._ruined)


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
