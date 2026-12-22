extends SceneTree
## Girit Harekâtı'nın kara savunmaları (KURALLAR §127): 1 Patriot, 1 S-300, 5 Tor-M1.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://defense_save.json"
	load("res://scripts/core/options_service.gd").path = "user://defense_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://defense_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://defense_save.json")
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

	var own: Array = scene._air_defenses.filter(func(d): return not d.is_onboard())
	var kinds := {}
	for defense in own:
		kinds[defense.target_id] = int(kinds.get(defense.target_id, 0)) + 1
	_check("1 Patriot, 1 S-300, 5 Tor-M1 karada", kinds == {"patriot": 1, "s300": 1, "tor_m1": 5}, kinds)
	var s300: Node2D = scene._find_ground_object("s300_south")
	_check("S-300 menzili gerçek uzaklık (150 km), aracı gerçek boyda", absf(s300.weapon_range - 15000.0) < 100.0 and scene.target_views[s300.instance_id].real_scale > 0.0,
		[s300.weapon_range, scene.target_views[s300.instance_id].real_scale])
	var patriot: Node2D = scene._find_ground_object("patriot_souda")
	var tor: Node2D = scene._find_ground_object("tor_kyriamadi")
	_check("menziller gerçek uzaklık: Patriot 100 km, Tor 12 km", absf(patriot.weapon_range - 10000.0) < 100.0 and absf(tor.weapon_range - 1200.0) < 20.0,
		[patriot.weapon_range, tor.weapon_range])
	_check("hepsi karada", own.all(func(d): return scene.terrain.get_surface(d.position) > 0.2), own.map(func(d): return scene.terrain.get_surface(d.position)))
	# Ana üs ve batıya kalkış hattı hiçbir savunmanın menzilinde değil.
	var home: Vector2 = scene._aircraft.get_recovery_point()
	var covering: Array = own.filter(func(d): return Geometry2D.get_closest_point_to_segment(d.position, home, home + Vector2(-3000, 0)).distance_to(d.position) <= d.weapon_range)
	_check("ana üs ve kalkış hattı menzil dışında", covering.is_empty(), covering.map(func(d): return d.instance_id))
	var view: Node3D = scene.target_views[tor.instance_id]
	_check("araç gerçek boyda (§124 büyütmesiyle), eski ölçekte değil", absf(view.get_view_size() - 8.0 / 10.0 * scene._target_enlarge(tor.target_id)) < 0.01
		and view.real_scale > 0.0 and is_equal_approx(view._model.scale.x, view.real_scale), [view.get_view_size(), view._model.scale])
	patriot.apply_damage(patriot.max_hp)
	_check("Patriot vurulabilir", patriot.is_disabled, patriot.hp)
	# S-300'ü koruyan birlikler (KURALLAR §161): yalnız görüntü, karada, mevziyle ve birbirleriyle çakışmaz.
	var guards: Array = scene.scenery.batteries
	var guard_kinds: Array = guards.map(func(b): return b["kind"])
	_check("S-300 çevresinde 2 tank, 2 topçu, 3 piyade mevzii", guard_kinds.count("tank_battery") == 2 and guard_kinds.count("artillery_battery") == 2
		and guard_kinds.count("infantry_position") == 3, guard_kinds)
	_check("birlikler karada ve S-300'e 8 km'den yakın", guards.all(func(b): return scene.terrain.get_surface(b["position"]) > 0.2 and b["position"].distance_to(s300.position) < 800.0), guards.map(func(b): return [b["id"], scene.terrain.get_surface(b["position"])]))
	var clash: Array = []
	for i in guards.size():
		if guards[i]["position"].distance_to(s300.position) < 200.0:
			clash.append(guards[i]["id"])
		for j in range(i + 1, guards.size()):
			if guards[i]["position"].distance_to(guards[j]["position"]) < 180.0:
				clash.append([guards[i]["id"], guards[j]["id"]])
	_check("birlikler mevziyle ve birbirleriyle çakışmıyor", clash.is_empty(), clash)
	var infantry: Array = guards.filter(func(b): return b["kind"] == "infantry_position")
	_check("piyade mevziinde askerler var, bataryada yok", infantry.all(func(b): return b["soldiers"] != null) and guards.filter(func(b): return b["kind"] != "infantry_position").all(func(b): return b["soldiers"] == null), infantry.map(func(b): return b["soldiers"]))
	_check("birlikler hedef değil", guards.all(func(b): return scene._find_ground_object(b["id"]) == null), guard_kinds)
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute("user://defense_save.json")
	DirAccess.remove_absolute("user://defense_options.json")
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
