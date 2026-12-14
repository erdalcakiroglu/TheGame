extends SceneTree
## Görev kataloğu ve sis testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_missions.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FogSystem := preload("res://scripts/systems/fog_system.gd")
const MapLayout := preload("res://scripts/view3d/map_layout.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
## Gerçek ayar dosyasına dokunulmaz.
const SaveService := preload("res://scripts/core/save_service.gd")
const TEST_SAVE := "user://test_missions_save.json"
const TEST_OPTIONS := "user://test_missions_options.json"
const Texts := preload("res://scripts/core/texts.gd")

const SENSORS := {"scan_radius": 100, "camera_range": 300, "camera_angle_deg": 60}

var _failed := 0
var _total := 0


func _init() -> void:
	OptionsService.path = TEST_OPTIONS
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	SaveService.path = TEST_SAVE   # gerçek kayda dokunulmaz
	_clean_save()
	DirAccess.remove_absolute(TEST_OPTIONS)
	var catalog := CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(catalog)
	Texts.load_locale("tr")
	var missions: Array = catalog.get_available_missions()   # 14 kariyer görevi (eğitim §78 ayrı)
	_check("on dört görev", missions.size() == 14, missions.size())
	for m in missions:
		var spawn_point: Array = catalog.get_map(str(m["map_id"]))["spawn_points"][0]["position"]
		var base := Vector2(spawn_point[0], spawn_point[1])
		var size: Array = catalog.get_map(str(m["map_id"]))["world_size"]
		var fog := FogSystem.new(Vector2(size[0], size[1]), m["fog_zones"], 24.0)
		var spawns: Array = m["object_spawns"] + m["air_defense_spawns"]
		_check("%s: tüm nesneler başta sisli" % m["id"], spawns.all(func(s): return not fog.is_revealed(Vector2(s["position"][0], s["position"][1]))), spawns)
		_check("%s: üs sis dışında" % m["id"], fog.is_revealed(base), [])

	# Sensör ve kamera
	var f := FogSystem.new(Vector2(1000, 1000), [{"position": [500, 500], "radius": 600}], 20.0)
	var changes := [0]
	f.changed.connect(func(): changes[0] += 1)
	_check("başta sisli", not f.is_revealed(Vector2(500, 500)), [])
	f.reveal(Vector2(500, 800), Vector2.UP, SENSORS)
	_check("çevresel sensör arkayı da açar", f.is_revealed(Vector2(500, 870)), [])
	_check("kamera ileriyi açar", f.is_revealed(Vector2(500, 540)), [])
	_check("kamera menzili ötesi sisli", not f.is_revealed(Vector2(500, 440)), [])
	_check("koni dışı (yan) sisli", not f.is_revealed(Vector2(700, 800)), [])
	_check("arkada sensör ötesi sisli", not f.is_revealed(Vector2(500, 960)), [])
	_check("değişiklik bir kez bildirilir", changes[0] == 1 and not f.reveal(Vector2(500, 800), Vector2.UP, SENSORS) and changes[0] == 1, changes)
	f.reveal(Vector2(100, 100), Vector2.RIGHT, SENSORS)
	_check("açılan yer açık kalır", f.is_revealed(Vector2(500, 540)), [])

	# Görev sahnesi: her görev kendi yerleşimiyle açılır, nesneler gizlidir
	for m in missions:
		SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", str(m["id"]))
		for i in 3:
			await process_frame
		var scene := current_scene
		var count: int = m["object_spawns"].size() + m["air_defense_spawns"].size()
		_check("%s: sahne açılır, %d nesne" % [m["id"], count], scene.name == "MissionScene" and scene._ground_objects.size() == count, scene._ground_objects.size())
		_check("%s: nesneler gizli" % m["id"], scene._ground_objects.all(func(o): return not o.visible), [])
		_check("%s: hedef sayısı" % m["id"], scene._controller.get_objective_progress() == Vector2i(0, m["object_spawns"].size()), [])
		var target: Node2D = scene._ground_objects[0]
		_check("%s: gizli nesne tıklanamaz" % m["id"], scene.target_at(_screen_of(scene, target)) == null, [])
		scene.set_process(false)
		# Menzil üsse ulaşsa da arazi kalkıştaki uçağı gizler (ilk kare: uçak pistte).
		_check("%s: savunmalar pistteki uçağı görmez" % m["id"], scene._air_defenses.all(func(d):
			return not scene.sight.defense_sees(d.position, d.weapon_range)), [])
		_check("%s: yerdeyken sensör hedef açmaz" % m["id"], _reveal_parked(scene, target), [])
		scene._aircraft.phase = scene._aircraft.Phase.LOITER
		scene.altitude.altitude = 360.0
		scene._aircraft.position = target.position + Vector2(0, 120)
		scene._update_fog(true)
		_check("%s: yaklaşınca görünür ve tıklanır" % m["id"], target.visible and scene.target_at(_screen_of(scene, target)) == target, [])
		scene.queue_free()
		current_scene = null
		await process_frame

	# Sonuç ekranı → tekrar dene aynı görevi açar; hazırlığa dön görevi seçili getirir
	var result := {"success": false, "reason": "abandoned", "elapsed": 1.0, "aircraft_hp": 100, "aircraft_max_hp": 100,
		"energy_left": 90, "targets_down": 0, "targets_total": 3, "munitions_used": {}, "score": 0, "seed": 1,
		"weather_id": "clear", "mission_id": "guarded_command"}
	await _test_mobile_visibility(catalog)
	await _test_second_map(catalog)
	await _test_recon(catalog)
	SceneFlow.go_to_results(self, result, catalog, {"light": 2}, "clear")
	for i in 3:
		await process_frame
	SceneFlow.go_to_preparation(self, catalog, "guarded_command")
	for i in 3:
		await process_frame
	_check("hazırlık: son görev seçili", current_scene.mission_id == "guarded_command", current_scene.mission_id)
	_check("hazırlık: açıklama görünür", current_scene.description_label.text.contains("hava savunması"), current_scene.description_label.text)

	print("\n%d test, %d başarısız" % [_total, _failed])
	DirAccess.remove_absolute(TEST_OPTIONS)
	_clean_save()
	quit(1 if _failed > 0 else 0)


## Pistteki uçak hedefin dibine konsa da sis açılmaz.
func _reveal_parked(scene: Node, target: Node2D) -> bool:
	var home: Vector2 = scene._aircraft.position
	scene._aircraft.position = target.position + Vector2(0, 120)
	scene._update_fog(false)
	scene._aircraft.position = home
	return not target.visible


## Devriye savunması: görülünce sisin üstüne alınır, uzaklaşıp hareket etse de görünür kalır.
func _test_mobile_visibility(catalog: RefCounted) -> void:
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "guarded_command")
	for i in 3:
		await process_frame
	var scene := current_scene
	var patrol: Node2D = scene._air_defenses[0]
	var start := patrol.position
	scene.set_process(false)
	scene._aircraft.phase = scene._aircraft.Phase.LOITER
	scene.altitude.altitude = 360.0
	scene._aircraft.position = patrol.position + Vector2(0, 120)
	scene._update_fog(false)
	scene.refresh_view()
	_check("devriye savunması görülünce 3D'de de görünür", patrol.visible and scene.target_views[patrol.instance_id].visible, [patrol.visible])
	scene._aircraft.position = Vector2(1024, 1450)
	patrol.patrol_step(20.0)
	scene._update_fog(false)
	_check("hareket etse de görünür ve tıklanır", patrol.position != start and patrol.visible and scene.target_at(_screen_of(scene, patrol)) == patrol, patrol.position)


## İkinci harita: pist doğuya bakar, uçak oradan kalkar; ada listesi çizilir.
func _test_second_map(catalog: RefCounted) -> void:
	var rules := preload("res://scripts/systems/difficulty_rules.gd")
	var fleet_rules := preload("res://scripts/systems/fleet_rules.gd")
	_check("zor görev ödülü iki kat: Normal ×2, Zor ×3, Kolay ×1,5", is_equal_approx(rules.reward_multiplier(catalog, "archipelago_strike", "normal"), 2.0)
		and is_equal_approx(rules.reward_multiplier(catalog, "archipelago_strike", "hard"), 3.0)
		and is_equal_approx(rules.reward_multiplier(catalog, "crete_shield", "easy"), 1.5), rules.reward_multiplier(catalog, "archipelago_strike", "normal"))
	_check("orta ve kolay görevlerde ödül çarpanı değişmedi", is_equal_approx(rules.reward_multiplier(catalog, "guarded_command", "normal"), 1.0)
		and is_equal_approx(rules.reward_multiplier(catalog, "guarded_command", "hard"), 1.5)
		and is_equal_approx(rules.reward_multiplier(catalog, "first_sortie", "hard"), 1.0), null)
	var hard_missions: Array = catalog.get_all_missions().filter(func(m): return m.get("grade", "") == "hard")
	_check("derecesi zor olan altı görevin hepsi ×2", hard_missions.size() == 6 and hard_missions.all(func(m): return float(m.get("reward_multiplier", 1.0)) == 2.0),
		hard_missions.map(func(m): return m["id"]))
	_check("442 puanlık zor görev Normal'de 884 kredi öder", fleet_rules.mission_reward(442, catalog, rules.reward_multiplier(catalog, "archipelago_strike", "normal")) == 884, null)
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "archipelago_strike")
	for i in 3:
		await process_frame
	var scene := current_scene
	var aircraft: Node2D = scene._aircraft
	var layout: RefCounted = MapLayout.new()
	layout.setup(catalog.get_map("island_02"))
	_check("takımada: 4 ada", layout._islands.size() == 4, layout._islands.size())
	_check("takımada: üs konumu", aircraft.position == Vector2(225, 1755), aircraft.position)
	aircraft.command_move(Vector2(520, 560))
	for i in 20:
		aircraft.tick(0.1)
	_check("takımada: kalkış doğuya", aircraft.position.x > 230.0 and absf(aircraft.position.y - 1755.0) < 1.0, aircraft.position)
	_check("takımada: üs savunma menzilinde değil", scene._air_defenses.all(func(d): return d.position.distance_to(Vector2(225, 1755)) > d.weapon_range + 200.0), [])


## Keşif: mühimmatsız kalkılır, noktalar görülünce sayılır, üsse dönünce başarı; atış gerekmez.
func _test_recon(catalog: RefCounted) -> void:
	SceneFlow.go_to_preparation(self, catalog, "archipelago_recon")
	for i in 3:
		await process_frame
	_check("keşif hazırlığı: mühimmatsız başlatılabilir", current_scene.start_block_reason() == "", current_scene.start_block_reason())
	var picker: OptionButton = current_scene.mission_picker
	picker.select(0)
	picker.item_selected.emit(0)
	_check("taarruza geçince mühimmat zorunlu", current_scene.start_block_reason() != "" and current_scene.mission_id != "archipelago_recon",
		current_scene.mission_id)

	SceneFlow.start_mission(self, catalog, {}, "clear", "archipelago_recon", "")
	for i in 3:
		await process_frame
	_check("doğrudan açılışta boş yükleme varsayılanı alır", not current_scene._aircraft.get_ammo_ids().is_empty(), [])
	var scene := current_scene
	scene.set_process(false)
	var controller: RefCounted = scene._controller
	var results: Array = []
	for c in controller.finished.get_connections():
		controller.finished.disconnect(c["callable"])
	controller.finished.connect(func(r): results.append(r))
	var points: Array = scene._ground_objects.filter(func(o): return not scene._air_defenses.has(o))
	_check("keşif: 4 nokta, savunmalar sayılmaz", controller.is_recon() and controller.get_objective_progress() == Vector2i(0, 4), controller.get_objective_progress())
	points[0].apply_damage(9999)
	_check("keşif: vurmak tespit sayılmaz", controller.get_objective_progress().x == 0, [])
	var aircraft: Node2D = scene._aircraft
	var base: Vector2 = aircraft.position
	aircraft.command_move(base + Vector2(300, 0))
	for i in 60:
		aircraft.tick(0.1)
	for i in points.size():
		scene.altitude.altitude = 360.0
		aircraft.position = points[i].position
		scene._update_fog(false)
	_check("keşif: görülen noktalar sayılır", controller.get_objective_progress() == Vector2i(4, 4), controller.get_objective_progress())
	controller.check()
	_check("keşif: üsse dönmeden bitmez", controller.status == controller.Status.RUNNING, [])
	aircraft.position = base + Vector2(300, 0)
	aircraft.command_move(base)
	var steps := 0
	while not aircraft.is_docked() and steps < 1500:
		aircraft.tick(0.1)
		steps += 1
	controller.check()
	_check("keşif: üste atışsız başarı", results.size() == 1 and results[0]["success"] and results[0]["reason"] == "recon_done"
		and results[0]["objective"] == "recon" and results[0]["munitions_used"].is_empty(), results)
	if results.size() == 1:
		var expected: int = 4 * 100 + 50 + int(results[0]["energy_left"])
		_check("keşif puanı: tespit 100 + hayatta kalma + enerji", results[0]["score"] == expected, [results[0]["score"], expected])
		SceneFlow.go_to_results(self, results[0], catalog, {}, "clear")
		for i in 3:
			await process_frame
		var card: Control = current_scene.cards.get("targets")
		_check("keşif sonucu: tespit kartı 4/4", card != null and card.get_value() == "4/4", card.get_value() if card != null else null)


## Kamerayı noktaya kuş bakışı çevirir ve nesnenin ekran noktasını döndürür.
func _screen_of(scene: Node, target: Node2D) -> Vector2:
	var view: Node3D = scene.target_views[target.instance_id]
	scene.refresh_view()
	var rig: Node3D = scene.camera_rig
	rig.set_chase(false)
	rig._focus = view.position
	rig._follow = false
	rig._distance = 260.0
	rig._apply()
	return rig.camera.unproject_position(view.get_aim_point())


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)


func _clean_save() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".old", TEST_SAVE + ".bak", TEST_SAVE + ".tmp"]:
		DirAccess.remove_absolute(path)
