extends SceneTree

const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Packages := preload("res://scripts/data/content_packages.gd")
const Saves := preload("res://scripts/core/mission_save_service.gd")
const Suspended := preload("res://scripts/core/suspended_mission.gd")
var root_dir := "user://package_test_" + str(Time.get_ticks_usec())
var failures := 0
var total := 0


func verify(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failures += 1
		print("FAIL ", title)


func _json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _fixture(id: String, version: int, dependency := 2) -> String:   # Girit haritası sürüm 2
	var dir := root_dir.path_join(id + "_v" + str(version))
	DirAccess.make_dir_recursive_absolute(dir.path_join("locales"))
	_json(dir.path_join("mission.json"), {"map_id":"girit", "map_version":dependency,
		"mode":"route", "points":[[220,340], [640,920]]})
	var files := {}
	for lang in ["tr","en"]:
		_json(dir.path_join("locales/%s.json" % lang), {"name":lang + " test", "description":"test"})
	for name in ["mission.json","locales/en.json","locales/tr.json"]:
		files[name] = FileAccess.get_sha256(dir.path_join(name))
	_json(dir.path_join("manifest.json"), {"schema":1, "kind":"mission", "id":id, "version":version, "files":files})
	return dir


func _init() -> void:
	await process_frame
	Saves.path = root_dir.path_join("flight.json")
	var core := Catalog.new()
	verify(core.load_all(Catalog.DEFAULT_PATHS, []) and core.get_mission("girit_recon").is_empty() and not core.get_mission("border_watch").is_empty(), "Paket olmadan kariyer")
	var base: String = Packages.roots()[0]
	print("Content root ", base)
	var catalog := Catalog.new()
	verify(catalog.load_all(Catalog.DEFAULT_PATHS, [base]) and catalog.packages.issues.is_empty(), "Paket yüklenir")
	# Bitki kuşağı kuralları (KURALLAR §106): varsayılanlar geçerli, bozuk kural reddedilir.
	var rules: Dictionary = catalog.get_map("girit").vegetation
	verify(Packages.vegetation_valid(rules) and rules.belts.size() == 5 and rules.belts[2].trees.cypress > rules.belts[2].trees.pine, "Bitki kuşakları geçerli")
	var unsorted := rules.duplicate(true)
	unsorted.belts.reverse()
	var unknown := rules.duplicate(true)
	unknown.belts[0].trees["palm"] = 1
	var dense := rules.duplicate(true)
	dense.density = 9
	var palms := rules.duplicate(true)
	palms.palm_groves[0].at = [1]
	verify(not Packages.vegetation_valid(unsorted) and not Packages.vegetation_valid(unknown) and not Packages.vegetation_valid(dense)
		and not Packages.vegetation_valid(palms), "Bozuk bitki kuralı reddedilir")
	verify(rules.palm_groves.size() == 2 and rules.belts[3].shrubs.has("cushion") and rules.tree_line.carob < rules.tree_line.maple,
		"Hurmalık, yastık çalı, keçiboynuzu ve akçaağaç kuralları")
	# Yaz zemini (KURALLAR §107): çimen soluk ve sarıya dönük, kaya açık gri.
	var ground: Dictionary = catalog.get_map("girit").ground
	verify(Packages.ground_valid(ground) and not ground.grass.has("saturation") and ground.rock.tint[0] > 1.0,
		"Zemin kuralı geçerli: çim kendi rengiyle")
	var plants: Dictionary = catalog.get_map("girit").vegetation.duplicate(true)
	verify(plants.forests.size() == 520 and Packages.vegetation_valid(plants), "Orman kümeleri geçerli")
	plants.forests = [[0, 0, 9000]]
	verify(not Packages.vegetation_valid(plants), "Bozuk orman dairesi reddedilir")
	# Askerî servis yolları (KURALLAR §147): beş yol, hepsi karada; tek noktalı yol reddedilir.
	var heights: RefCounted = load("res://scripts/data/package_heights.gd").open(catalog.get_map("girit").terrain_path)
	var half := Vector2(catalog.get_map("girit").world_size[0], catalog.get_map("girit").world_size[1]) / 2.0
	plants = catalog.get_map("girit").vegetation.duplicate(true)
	var wet_points := 0
	for road in plants.service_roads:
		for point in road:
			if heights.height(half + Vector2(point[0], point[1])) <= 0.0:
				wet_points += 1
	verify(plants.service_roads.size() == 49 and wet_points == 0 and plants.service_road_classes.size() == 49 and plants.road_tunnels.size() == 16, "49 yol parçası, 16 tünel (§171–§173, §181, §193–§194), hepsi karada (%d denizde)" % wet_points)
	plants.service_road_classes[0] = "canal"
	verify(not Packages.vegetation_valid(plants), "Bilinmeyen yol sınıfı reddedilir")
	plants = catalog.get_map("girit").vegetation.duplicate(true)
	var through := 0
	for road in plants.service_roads:
		for point in road:
			for air_base in catalog.get_map("girit").air_bases:
				for area in air_base.clear:
					var outline := PackedVector2Array()
					for p in area.points:
						outline.append(Vector2(p[0], p[1]))
					if Geometry2D.is_point_in_polygon(half + Vector2(point[0], point[1]), outline):
						through += 1
	verify(through == 0, "Servis yolları hava üslerinin içinden geçmez (%d nokta)" % through)
	plants.service_roads = [[[0, 0]]]
	verify(not Packages.vegetation_valid(plants), "Bozuk servis yolu reddedilir")
	var wrong := ground.duplicate(true)
	wrong.grass["tint"] = [1, 1]
	verify(not Packages.ground_valid(wrong) and not Packages.ground_valid({"lava": {}}) and not Packages.ground_valid([]), "Bozuk zemin kuralı reddedilir")
	# Deniz üsleri (KURALLAR §110): Suda, Marathi, Kyriamadi; bozuk kayıt haritayı reddettirir.
	var naval: Array = catalog.get_map("girit").get("naval_bases", [])
	var size: Array = catalog.get_map("girit").world_size
	verify(naval.map(func(s): return s.id) == ["souda", "marathi", "palaiochora"] and Packages.naval_valid(naval, size), "Girit deniz üsleri")
	var bad_ship := naval.duplicate(true)
	bad_ship[0].ships[0]["class"] = "carrier"
	var bad_point := naval.duplicate(true)
	bad_point[2].piers[0].at = [99999, 10]
	var bad_key := naval.duplicate(true)
	bad_key[1]["targets"] = []
	verify(not Packages.naval_valid(bad_ship, size) and not Packages.naval_valid(bad_point, size)
		and not Packages.naval_valid(bad_key, size) and not Packages.naval_valid({}, size), "Bozuk deniz üssü reddedilir")
	# Liman ayrıntıları (KURALLAR §195): saha boyaları, yeni süs türleri ve yakıt iskelesi.
	verify(naval.all(func(s): return s.get("marks", []).size() >= 4) and naval[1].piers[1].get("use") == "fuel"
		and naval[0].props.any(func(p): return p.kind == "gate") and naval[2].props.any(func(p): return p.kind == "boom"), "Liman ayrıntıları veride")
	var bad_mark := naval.duplicate(true)
	bad_mark[0].marks[0].points = [[8368, 3360]]
	var bad_rect := naval.duplicate(true)
	bad_rect[1].marks[2].to = bad_rect[1].marks[2].from
	var bad_use := naval.duplicate(true)
	bad_use[1].piers[1].use = "passenger"
	var bad_prop := naval.duplicate(true)
	bad_prop[0].props[0].kind = "lighthouse"
	var bad_link := naval.duplicate(true)
	bad_link[0].links[0].points = [[8540, 3320]]
	verify(not Packages.naval_valid(bad_mark, size) and not Packages.naval_valid(bad_rect, size) and not Packages.naval_valid(bad_link, size)
		and not Packages.naval_valid(bad_use, size) and not Packages.naval_valid(bad_prop, size), "Bozuk liman ayrıntısı reddedilir")
	verify(naval[0].links.size() == 2 and naval[0].props.any(func(p): return p.kind == "drydock")
		and naval[2].props.any(func(p): return p.kind == "slipway"), "Yüzer havuz, kızak ve kapı bağlantıları veride (§196)")
	# Hava üssü (KURALLAR §112): Suda; bozuk kayıt haritayı reddettirir.
	var air: Array = catalog.get_map("girit").get("air_bases", [])
	verify(air.map(func(s): return s.id) == ["souda_ab", "kastelli", "tympaki"] and air[0].shelters.size() == 5 and air[0].aircraft.size() == 4 and Packages.air_valid(air, size), "Girit hava üsleri")
	verify(catalog.get_map("girit").get("unit_m") == 10.0, "Girit harita ölçeği (KURALLAR §117)")
	var bad_kind := air.duplicate(true)
	bad_kind[0].buildings[0].kind = "terminal"
	var bad_place := air.duplicate(true)
	bad_place[0].taxiways[0].points[0] = [8400.25, 3000]
	var no_runway := air.duplicate(true)
	no_runway[0].runways = []
	var bad_apron := air.duplicate(true)
	bad_apron[0].aprons[0].points = [[8400, 3000], [8410, 3000]]
	var bad_aircraft := air.duplicate(true)
	bad_aircraft[0].aircraft[0].type = "f16"
	verify(not Packages.air_valid(bad_aircraft, size) and not Packages.air_valid(bad_kind, size) and not Packages.air_valid(bad_place, size) and not Packages.air_valid(no_runway, size)
		and not Packages.air_valid(bad_apron, size) and not Packages.air_valid({}, size), "Bozuk hava üssü reddedilir")
	# Menzil (KURALLAR §62, §111): her uçak üsten haritanın en uzak köşesine gidip yakıt uyarısına düşmeden döner.
	var girit: Dictionary = catalog.get_map("girit")
	var home := Vector2(girit.spawn_points[0].position[0], girit.spawn_points[0].position[1])
	var far := 0.0
	for corner in [Vector2.ZERO, Vector2(size[0], 0), Vector2(0, size[1]), Vector2(size[0], size[1])]:
		far = maxf(far, home.distance_to(corner))
	var short := []
	for craft: Dictionary in catalog.get_all_aircraft():
		var stats: Dictionary = craft.game_stats
		var usable := float(stats.energy) - float(stats.low_energy_threshold)
		var reach := float(stats.move_speed) * usable / float(stats.energy_per_second) * float(girit.get("endurance_scale", 1.0))
		if reach < 2.0 * far:
			short.append(craft.id)
	verify(girit.get("endurance_scale", 1.0) == 2.0 and short.is_empty(), "Girit'te her uçak en uzak köşeye gidip döner " + str(short))
	var mission := catalog.get_mission("girit_recon")
	if mission.is_empty():
		print("FAIL Girit missing ", catalog.packages.issues)
		quit(1)
		return
	_fixture("test_route", 1)
	_fixture("test_route", 2)
	_fixture("test_route", 3, 99)
	var invalid := _fixture("test_route", 4)
	_json(invalid.path_join("mission.json"), {})
	_fixture("border_watch", 2)
	var paths := [base, root_dir]
	var extra := Catalog.new()
	verify(extra.load_all(Catalog.DEFAULT_PATHS, paths), "Geçersiz paket ana oyunu engellemez")
	verify(extra.packages.issues.size() == 3, "Bozuk özet, uyumsuz harita ve çakışma reddedilir")
	var route := extra.get_mission("test_route")
	verify(route.get("package_version") == 2 and Catalog.objective_count(route) == 2, "Uyumlu en yeni görev")
	verify(extra.get_map("girit").preview != null and route.map_id == "girit", "Ortak arazi ve önizleme")
	for lang in ["tr", "en"]:
		verify(extra.localize(lang) and route.display_name == lang + " test", "Paket dili " + lang)
	var payload := {"setup":{"mission_id":"girit_recon", "content":mission.fingerprint}, "state":{}, "summary":{}}
	verify(mission.package_version == 2 and catalog.get_map("girit").package_version == 2, "Girit sürüm 2")
	# Eski Girit kayıtları için geçiş yok (kullanıcı kararı): paket öncesi veriyle yazılmış uçuş açılmaz.
	var legacy := {"save_version": Saves.SAVE_VERSION, "catalog_hash": "19ef7716893657d37255db93ebedb9da0d3634d7e9e5428ac1ac9f368a641a01",
		"setup": {"mission_id": "girit_recon"}, "state": {}, "summary": {}}
	_json(Saves.path, legacy)
	verify(Saves.read(extra).status == "catalog", "Paket öncesi Girit kaydı açılmaz")
	verify(Saves.write(payload) and Saves.read(extra).status == "ok", "Yeni görev önceki uçuşu bozmaz")
	verify(Suspended.check(core).status == "content" and not Saves.exists(), "Eksik içerikte kayıt korunur")
	verify(Suspended.check(extra).status == "ok" and Saves.exists(), "Paket geri gelince uçuş açılır")
	payload.setup = {"mission_id":"test_route", "content":route.fingerprint}
	verify(Saves.write(payload) and Saves.read(catalog).status == "content", "Olmayan görev reddedilir")
	_fixture("test_route", 5)
	var updated := Catalog.new()
	verify(updated.load_all(Catalog.DEFAULT_PATHS, paths) and Saves.read(updated).status == "content", "Sürüm değişikliğinde eski uçuş korunur")
	verify(Saves.read(extra).status == "ok", "Uyumlu sürüm okunur")
	Saves.delete()
	var dir := DirAccess.open(root_dir)
	for name in dir.get_directories():
		var path := root_dir.path_join(name)
		for file in ["mission.json","locales/en.json","locales/tr.json","manifest.json"]:
			DirAccess.remove_absolute(path.path_join(file))
		DirAccess.remove_absolute(path.path_join("locales"))
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(root_dir)
	print("%d test, %d başarısız" % [total, failures])
	quit(int(failures > 0))
