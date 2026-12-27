extends SceneTree
## Malta haritası (2.0 MALTA-1, KURALLAR §210): 5 m/birim, 9216 × 9216 birim. Ortak araç yapısının (§204–§209)
## Girit'ten farklı ölçekte, yalnız `units` listesiyle kurulan bir harekâtta çalıştığını sınar.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_malta_save.json"
	load("res://scripts/core/options_service.gd").path = "user://test_malta_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://test_malta_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	_check("katalog Malta paketleriyle yüklenir", catalog.load_all(), catalog.errors)
	var map: Dictionary = catalog.get_map("malta")
	_check("harita: 5 m/birim, 9216 × 9216 birim (46 km)", map.get("unit_m") == 5.0 and map.get("world_size") == [9216, 9216], [map.get("unit_m"), map.get("world_size")])
	_check("Girit yerinde ve ilk harita olmayı sürdürür", catalog.packages.first_map_id() == "girit" and not catalog.get_map("girit").is_empty(), catalog.packages.first_map_id())
	var recon: Dictionary = catalog.get_mission("malta_recon")
	var strike: Dictionary = catalog.get_mission("malta_strike")
	_check("serbest uçuş ve harekât görevleri yüklenir", recon.get("free_flight", false) and strike.get("objective") == "strike", [recon.keys(), strike.keys()])
	if strike.is_empty():
		_finish()
		return
	var ids: Array = strike.object_spawns.map(func(s): return s.id)
	_check("harekât yalnız units listesiyle kurulu: 8 savunma, gemiler, tek tek tanklar ve toplar", strike.air_defense_spawns.size() == 8
		and ids.has("carrier_1") and ids.has("tanks_taqali_1") and ids.has("guns_halfar_4") and ids.has("radar_dingli") and ids.has("convoy_centre"),
		[strike.air_defense_spawns.size(), ids.size()])

	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "malta_strike", "ac_1")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	_check("Malta Harekâtı sahnesi açılır", scene != null, null)
	if scene == null:
		_finish()
		return
	for i in 10:
		await process_frame

	# Tek ölçek kuralı (§204) başka ölçekte: çizim ölçeği 25 / 5 = 5 birim/metre (Girit'te 2,5).
	var draw: float = scene._unit_draw("")
	_check("çizim ölçeği haritadan: 5 birim/metre", is_equal_approx(draw, 5.0), draw)
	var own: Array = scene._air_defenses.filter(func(d): return not d.is_onboard())
	_check("sekiz kara savunması karada", own.size() == 8 and own.all(func(d): return scene.terrain.get_surface(d.position) > 0.2),
		own.map(func(d): return [d.instance_id, scene.terrain.get_surface(d.position)]))
	var tor: Node2D = scene._find_ground_object("tor_luqa")
	var tor_view: Node3D = scene.target_views[tor.instance_id]
	_check("Tor-M1 menzili gerçek uzaklık: 12 km = 2400 birim", absf(tor.weapon_range - 2400.0) < 40.0, tor.weapon_range)
	_check("Tor-M1 Girit'tekinin iki katı birimle çizilir (aynı gerçek boy)", is_equal_approx(tor_view.real_scale, draw / TargetModels.UNIT)
		and absf(tor_view.get_view_size() - 8.0 / 5.0 * scene._unit_enlarge(tor.target_id)) < 0.01, [tor_view.real_scale, tor_view.get_view_size()])
	var depot_view: Node3D = scene.target_views["depot_taqali"]
	var tank: Node3D = scene.scenery.parts["tanks_taqali"][0]
	_check("genel hedef ve tank aynı ölçekte", is_equal_approx(depot_view.unit_scale, draw / TargetModels.UNIT)
		and is_equal_approx(tank.global_transform.basis.get_scale().x, draw / TargetModels.UNIT), [depot_view.unit_scale, tank.global_transform.basis.get_scale()])
	# Bataryadaki tek tek hedefler çizilen araçların üstünde (hedef yeri ile görüntü aynı ölçekten).
	var parts: Array = scene.scenery.parts["tanks_taqali"]
	var worst := 0.0
	for i in parts.size():
		var target: Node2D = scene._find_ground_object("tanks_taqali_%d" % (i + 1))
		var at: Vector3 = (parts[i] as Node3D).global_position
		worst = maxf(worst, Vector2(at.x, at.z).distance_to(target.position))
	_check("tank hedefleri çizilen tankların üstünde", parts.size() == 4 and worst < 2.0, worst)
	# Fırlatma ağzı (§207–§209) bu ölçekte de aracın üstünde.
	var mouth: Vector3 = tor_view.get_launch_point()
	_check("Tor-M1 füzesi kulenin üstünden çıkar", mouth.distance_to(tor_view.global_position) < tor_view.get_view_size() * 2.0
		and mouth.y > tor_view.global_position.y, [mouth, tor_view.global_position])
	var hisar_view: Node3D = scene.target_views["hisar_a_rabat"]
	_check("HİSAR-A+ dik fırlatır, ağızda parlama var", hisar_view.is_vertical_launch() and hisar_view.has_launch_blast(), [])
	# Ana üs hiçbir kara savunmasının menzilinde değil.
	var home: Vector2 = scene._aircraft.get_recovery_point()
	var covering: Array = own.filter(func(d): return d.position.distance_to(home) <= d.weapon_range)
	_check("ana üs kara savunmalarının menzili dışında", covering.is_empty(), covering.map(func(d): return d.instance_id))
	# Kışlalar arazi yüklendikten sonra, araç ölçeğiyle ve karada yerleşir (§210).
	var camps: Array = scene.camp_spots
	_check("depo, radar ve komuta merkezinin kışlaları karada kurulu", camps.size() >= 4
		and camps.all(func(spot): return scene.terrain.get_height(spot["position"]) > 1.0), camps.size())
	var fleet: Array = ["frigate_1", "corvette_1", "carrier_1", "submarine_1"].map(func(id): return scene._find_ground_object(id))
	_check("dört gemi denizde", fleet.all(func(s): return s != null and scene.terrain.get_surface(s.position) <= 0.0), fleet.map(func(s): return s == null))
	_finish()


func _finish() -> void:
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", label)
	else:
		_failed += 1
		print("FAIL  ", label, "  ", detail)
