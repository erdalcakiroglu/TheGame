extends SceneTree
const Texts := preload("res://scripts/core/texts.gd")
## Radar alanında işaret, büyük harita, üsse dönüş ve savunma dışında atış (KURALLAR §130).

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://map_save.json"
	load("res://scripts/core/options_service.gd").path = "user://map_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://map_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://map_save.json")
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null:
		_check("Girit Harekâtı sahnesi açılır", false, null)
		_finish()
		return
	for i in 10:
		await process_frame

	var plane: Node2D = scene._aircraft
	var map: Control = scene.tactical_map
	_check("büyük harita kurulu ve kapalı", map != null and not map.panel.visible, map)
	_check("üste uzaktaki hedeflerin işareti yok", scene.mark_layout().size() <= 3, scene.mark_layout().size())
	var far: Node2D = scene._find_ground_object("souda_ab_hangar_1")
	_check("Suda radar alanı dışında", not scene.within_radar(far), far.position.distance_to(plane.position))

	map.toggle()
	await process_frame
	var spot := Vector2(20000, 6000)
	map.choose(map.to_panel(spot))
	_check("haritadan rota verilir, harita kapanır", not map.panel.visible and plane.state == plane.State.MOVING
		and plane._target.distance_to(spot) < 30.0, [plane.state, plane._target])
	for i in 600:
		plane.tick(1.0 / 20.0)
	map.return_requested.emit()
	_check("üsse dön komutu inişe geçirir", plane._landing and plane._target.distance_to(plane.get_base_position()) < 1.0, plane._target)

	# Savunma dışında atış: Suda'daki hedefe SOM-J menzili Patriot'a yeter, kısa mühimmat yetmez.
	var tor: Node2D = scene._find_ground_object("tor_kastelli")
	var tank: Node2D = scene._find_ground_object("kastelli_fuel")
	tor.visible = true
	tank.visible = true
	plane.selected_munition_id = "light"
	_check("MAM-C Tor dışında kalamaz: uyarı", scene.attack_threat(tank) == tor, scene.attack_threat(tank))
	var km := int(round(scene.sight.effective_range(tor, tor.weapon_range) * scene._unit_m / 1000.0))
	scene.altitude.level = 1
	scene._warn_threat(tank)
	_check("alçakta uyarı yükselmeyi söyler", scene._hud._message_label.text == Texts.t("attack.threat_low", [tor.display_name, km]),
		scene._hud._message_label.text)
	scene.altitude.level = 2
	scene._warn_threat(tank)
	km = int(round(scene.sight.effective_range(tor, tor.weapon_range) * scene._unit_m / 1000.0))
	_check("yüksekte eski uyarı", scene._hud._message_label.text == Texts.t("attack.threat", [tor.display_name, km]),
		scene._hud._message_label.text)
	scene.altitude.level = 1
	var reach: float = scene.sight.effective_range(tor, tor.weapon_range)
	scene._find_ground_object("s300_south").visible = false   # S-300 (150 km) Kastelli'yi de kapsar: burada yalnız Tor denetlenir
	plane.selected_munition_id = "somj"
	var long_radius: float = scene._standoff_radius(tank, 100.0)
	_check("uzun menzilli mühimmatla daire Tor'un dışında", long_radius - tor.position.distance_to(tank.position) > reach, [long_radius, reach])
	# Kilitleyen savunma keşfedilmemiş ve uzakta olsa da görünür (§131).
	var lurker: Node2D = scene._find_ground_object("tor_tympaki")
	lurker.visible = false
	lurker.is_tracking = true
	scene._reveal_locker(lurker.instance_id)
	await process_frame
	await process_frame
	lurker.is_tracking = true
	_check("kilitleyen savunma görünür ve işaretlenebilir", lurker.visible and scene.within_radar(lurker), [lurker.visible, scene.within_radar(lurker)])
	var rules: Dictionary = catalog.settings["defense_hit"]
	var Defense = load("res://scripts/systems/air_defense_system.gd")
	var slow: float = Defense.hit_chance(45, "radar", 100, 1200, 1.0, {}, rules, 40.0)
	var fast: float = Defense.hit_chance(45, "radar", 100, 1200, 1.0, {}, rules, 70.0)
	var stealth: float = Defense.hit_chance(45, "radar", 100, 1200, 0.35, {}, rules, 63.0)
	_check("Tor: yavaş %25, hızlı %45, ANKA-3 %16", is_equal_approx(slow, 25.0) and is_equal_approx(fast, 45.0) and absf(stealth - 15.75) < 0.01, [slow, fast, stealth])
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute("user://map_save.json")
	DirAccess.remove_absolute("user://map_options.json")
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
