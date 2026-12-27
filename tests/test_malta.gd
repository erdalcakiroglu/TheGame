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

	# Haritaya özel büyütme payı (§211): 25 × 0,5 / 5 = 2,5 birim/metre; araç uçağa göre Girit'tekiyle aynı boyda.
	var draw: float = scene._unit_draw("")
	_check("çizim ölçeği haritadan: 2,5 birim/metre (Girit'le aynı)", is_equal_approx(draw, 2.5), draw)
	var own: Array = scene._air_defenses.filter(func(d): return not d.is_onboard())
	_check("sekiz kara savunması karada", own.size() == 8 and own.all(func(d): return scene.terrain.get_surface(d.position) > 0.2),
		own.map(func(d): return [d.instance_id, scene.terrain.get_surface(d.position)]))
	var tor: Node2D = scene._find_ground_object("tor_luqa")
	var tor_view: Node3D = scene.target_views[tor.instance_id]
	_check("Tor-M1 menzili gerçek uzaklık: 12 km = 2400 birim", absf(tor.weapon_range - 2400.0) < 40.0, tor.weapon_range)
	_check("Tor-M1 harita ölçeğiyle çizilir", is_equal_approx(tor_view.real_scale, draw / TargetModels.UNIT)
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
	_check_bases(scene, map, strike)
	_finish()


## Üsler (2.0 MALTA-2, KURALLAR §211).
func _check_bases(scene: Node, map: Dictionary, strike: Dictionary) -> void:
	_check("bir hava üssü, iki deniz üssü", map.get("air_bases", []).map(func(b): return b.id) == ["luqa"]
		and map.get("naval_bases", []).map(func(b): return b.id) == ["grand_harbour", "marsaxlokk"], [])
	var lengths: Array = map.air_bases[0].runways.map(func(w): return Vector2(w.from[0], w.from[1]).distance_to(Vector2(w.to[0], w.to[1])) * 5.0)
	_check("Luqa pistleri gerçek boyda: 3364 m ve 2397 m", absf(lengths[0] - 3364.0) < 5.0 and absf(lengths[1] - 2397.0) < 5.0, lengths)
	var spread := 0.0
	for way: Dictionary in map.air_bases[0].runways:
		for i in 21:
			var at := Vector2(way.from[0], way.from[1]).lerp(Vector2(way.to[0], way.to[1]), i / 20.0)
			spread = maxf(spread, absf(scene.terrain.get_surface(at) - 15.0))
	_check("pistler düz zeminde", spread < 0.3, spread)
	var dry: Array = []
	var wet: Array = []
	for site: Dictionary in map.naval_bases:
		for item: Dictionary in site.buildings:
			var ground: float = scene.terrain.get_surface(Vector2(item.at[0], item.at[1]))
			if item.kind != "crane" and ground < 1.0:   # vinçler iskelenin üstündedir
				dry.append([site.id, item.kind, item.at, ground])
		for item: Dictionary in site.piers:
			var tip := Vector2(item.at[0], item.at[1]) + Vector2.UP.rotated(deg_to_rad(float(item.heading_deg))) * float(item.length_m)
			if scene.terrain.get_surface(tip) > 0.0:
				wet.append([site.id, item.at])
		for item: Dictionary in site.ships:
			if scene.terrain.get_surface(Vector2(item.at[0], item.at[1])) > 0.0:
				wet.append([site.id, "ship"])
	_check("liman yapıları karada", dry.is_empty(), dry)
	_check("iskele uçları ve bağlı gemiler suda", wet.is_empty(), wet)
	var missing: Array = strike.targets.filter(func(t): return scene._find_ground_object(t.id) == null) if strike.has("targets") else []
	var bases := ["luqa", "grand_harbour", "marsaxlokk"]
	var parts: Array = strike.object_spawns.filter(func(s): return bases.has(str(s.get("part", "")).get_slice("/", 0)))
	var unbuilt: Array = parts.filter(func(s): return (scene._base_part(str(s.part)) == null and not "/runways/" in str(s.part)) or not scene.target_views.has(s.id))
	_check("25 üs hedefi yapılarına bağlı", missing.is_empty() and parts.size() == 25 and unbuilt.is_empty(), [parts.size(), unbuilt])
	var yard: Node3D = scene.world.naval_bases.sites["marsaxlokk"].get_node("Yard")
	var truck: Node3D = scene.world.naval_bases.sites["marsaxlokk"].get_node("PropTruck")
	_check("beton sahası rıhtımda, üs süsleri Girit'teki boyda", Vector2(yard.global_position.x, yard.global_position.z).distance_to(Vector2(7340, 7117.5)) < 2.0
		and is_equal_approx(truck.global_transform.basis.get_scale().x, 1.0), [yard.global_position, truck.global_transform.basis.get_scale()])
	var runway: Array = map.air_bases[0].runways
	var close: Array = []
	for spawn: Dictionary in strike.object_spawns + strike.air_defense_spawns:
		if not spawn.has("position") or str(spawn.get("part", "")).begins_with("luqa/"):
			continue
		var p := Vector2(spawn.position[0], spawn.position[1])
		for w: Dictionary in runway:
			if Geometry2D.get_closest_point_to_segment(p, Vector2(w.from[0], w.from[1]), Vector2(w.to[0], w.to[1])).distance_to(p) < 80.0:
				close.append(spawn.id)
	_check("pistin üstünde birlik yok", close.is_empty(), close)
	_check_roads(scene, strike)


## Yollar ve köprüler (2.0 MALTA-3, KURALLAR §212).
func _check_roads(scene: Node, strike: Dictionary) -> void:
	var paths: Array = scene.world.vegetation.road_paths
	var classes: Array = scene.world.vegetation.road_classes()
	_check("yol ağı: ana yollar ve kollar, bir tünel", paths.size() == classes.size() and classes.count("motorway") >= 4
		and classes.count("road") == 6 and scene.world.vegetation.road_tunnels().size() == 1, [paths.size(), classes])
	var wet := 0
	var steep := 0.0
	for path: PackedVector2Array in paths:
		for i in range(1, path.size()):
			if scene.terrain.get_surface(path[i]) < 0.1:
				wet += 1
			var run: float = path[i].distance_to(path[i - 1])
			if run > 2.0:
				steep = maxf(steep, absf(scene.terrain.get_surface(path[i]) - scene.terrain.get_surface(path[i - 1])) / run)
	_check("yollar karada ve en çok %35 eğimli", wet == 0 and steep < 0.35, [wet, steep])
	var near := func(p: Vector2) -> float:
		var best := INF
		for path: PackedVector2Array in paths:
			for q in path:
				best = minf(best, q.distance_to(p))
		return best
	for gate: Array in [["Luqa", Vector2(6870, 6602)], ["Büyük Liman", Vector2(7090, 5906)], ["Marsaxlokk", Vector2(7261, 7050)]]:
		_check("yol %s kapısına ulaşır" % gate[0], near.call(gate[1]) < 3.0, near.call(gate[1]))
	var spans: Array = strike.object_spawns.filter(func(s): return s.target_id == "road_bridge")
	_check("dört köprü hedef, altları boş", spans.size() == 4 and spans.all(func(s):
		return scene.scenery.parts[s.id][0].global_position.y > scene.terrain.get_surface(Vector2(s.position[0], s.position[1])) + 2.0), spans.size())
	var convoy: Node2D = scene._find_ground_object("convoy_centre")
	_check("konvoy yolun üstünde", near.call(convoy.position) < 8.0, near.call(convoy.position))
	var on_road: Array = strike.air_defense_spawns.filter(func(s): return near.call(Vector2(s.position[0], s.position[1])) < 30.0)
	_check("hava savunması yolun üstünde değil", on_road.is_empty(), on_road.map(func(s): return s.id))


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
