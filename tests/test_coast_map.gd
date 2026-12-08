extends SceneTree
## "Kıyı Cephesi" haritası (coast_01) ve harita ölçeği testleri (KURALLAR §62). Çalıştırma:
##   godot --headless --path . --script tests/test_coast_map.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const MapScale := preload("res://scripts/data/map_scale.gd")
const MapLayout := preload("res://scripts/view3d/map_layout.gd")

const MAP_ID := "coast_01"

var _total := 0
var _failed := 0


func _init() -> void:
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	var map: Dictionary = catalog.get_map(MAP_ID)
	_check("harita var, 6000 x 6000", not map.is_empty() and float(map["world_size"][0]) == 6000.0 and float(map["world_size"][1]) == 6000.0, map.get("world_size"))
	var layout: RefCounted = MapLayout.new()
	layout.setup(map)
	var base := Vector2(map["spawn_points"][0]["position"][0], map["spawn_points"][0]["position"][1])
	var runway := float(map["runway_length"])
	var heading := Vector2.UP.rotated(deg_to_rad(float(map["runway_heading_deg"])))
	_check("üs ve pistin iki ucu karada", layout.is_on_land(base) and layout.is_on_land(base + heading * runway * 0.65)
		and layout.is_on_land(base - heading * runway * 0.35), base)
	var missions: Array = catalog.get_all_missions().filter(func(m): return m["map_id"] == MAP_ID)
	_check("haritada en az bir görev var", missions.size() >= 1, missions.size())
	var misplaced: Array = []
	var farthest := 0.0
	var kinds := {}
	for mission in missions:
		for key in ["object_spawns", "air_defense_spawns"]:
			for item in mission[key]:
				var point := Vector2(item["position"][0], item["position"][1])
				var shape := ""
				if key == "object_spawns":
					shape = str(catalog.get_ground_target(str(item["target_id"]))["visual"]["shape"])
					kinds[shape] = true
				# Rotası olan nesnede rotanın başı, ortası ve sonu denetlenir.
				var route: Array = [point]
				if item.has("patrol"):
					var to := Vector2(item["patrol"]["to"][0], item["patrol"]["to"][1])
					route = [point, point.lerp(to, 0.25), point.lerp(to, 0.5), point.lerp(to, 0.75), to]
				for at in route:
					farthest = maxf(farthest, base.distance_to(at))
					if layout.is_on_land(at) == (shape == "ship"):
						misplaced.append([mission["id"], item["id"], at])
	_check("gemi rotası boyunca denizde; diğer hedefler, konvoy rotası ve savunmalar karada", misplaced.is_empty(), misplaced)
	_check("dört yeni hedef tipi bu haritada kullanılır (köprü, havaalanı, gemi, konvoy)",
		["bridge", "airfield", "ship", "convoy"].all(func(k): return kinds.has(k)), kinds.keys())
	# Kalkıştan sonra hedef bölgeye (anakara kıyısına) en yavaş uçakla yaklaşık 10 sn.
	var slowest := INF
	var short_range := INF
	for aircraft in catalog.get_all_aircraft():
		var stats: Dictionary = aircraft["game_stats"]
		slowest = minf(slowest, float(stats["move_speed"]))
		var usable := float(stats["energy"]) * (1.0 - float(stats["low_energy_threshold"]) / 100.0)
		short_range = minf(short_range, float(stats["move_speed"]) * usable / float(stats["energy_per_second"]))
	var lift_off := base + heading * runway * 0.65
	var crossing := _strait(layout, lift_off, heading)
	_check("kalkıştan sonra anakara kıyısı en yavaş uçakla 8-12 sn", crossing / slowest >= 8.0 and crossing / slowest <= 12.0,
		[crossing, slowest, crossing / slowest])
	_check("en kısa menzilli uçak en uzak hedefe gidip döner (enerji uyarısına kadar, iki kat pay)", short_range > farthest * 4.0,
		[short_range, farthest])
	_check("haritanın köşeden köşeye gidiş dönüşü en kısa menzile sığar", short_range > 6000.0 * sqrt(2.0) * 2.0, short_range)
	_scale(catalog)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Kalkış noktasından pist yönünde: üs adasından çıkıp yeniden karaya (anakaraya) varana kadarki uzaklık.
func _strait(layout: RefCounted, from: Vector2, direction: Vector2) -> float:
	var left_island := false
	for step in 400:
		var point := from + direction * step * 5.0
		if not layout.is_on_land(point):
			left_island = true
		elif left_island:
			return step * 5.0
	return -1.0


## Ölçek: konumlar ve yeryüzü ölçüleri çarpılır; üs yapıları ve menzile bağlı değerler değişmez.
func _scale(catalog: RefCounted) -> void:
	var source: Dictionary = catalog.get_map(MAP_ID)
	var map := source.duplicate(true)
	map["scale"] = 2.0
	MapScale.apply_map(map)
	var visual: Dictionary = map["visual"]
	var before: Dictionary = source["visual"]
	_check("ölçek 2: dünya, üs noktası, ada, orman, sırt, nehir ve kıyı iki katına çıkar", map["world_size"] == [12000.0, 12000.0]
		and map["spawn_points"][0]["position"] == [float(source["spawn_points"][0]["position"][0]) * 2.0, float(source["spawn_points"][0]["position"][1]) * 2.0]
		and float(visual["islands"][0]["radius"]) == float(before["islands"][0]["radius"]) * 2.0
		and float(visual["forests"][0]["radius"]) == float(before["forests"][0]["radius"]) * 2.0
		and float(visual["ridges"][0]["points"][0][0]) == float(before["ridges"][0]["points"][0][0]) * 2.0
		and float(visual["ridges"][0]["size_range"][1]) == float(before["ridges"][0]["size_range"][1]) * 2.0
		and float(visual["rivers"][0]["points"][1][1]) == float(before["rivers"][0]["points"][1][1]) * 2.0
		and float(visual["coastlines"][0]["points"][5][0]) == float(before["coastlines"][0]["points"][5][0]) * 2.0, map["world_size"])
	_check("ölçek 2: pist boyu ve üs yarıçapı değişmez", map["runway_length"] == source["runway_length"]
		and map["base_radius"] == source["base_radius"], [map["runway_length"], map["base_radius"]])
	var mission: Dictionary = {"object_spawns": [{"id": "a", "position": [100, 200]}],
		"air_defense_spawns": [{"id": "d", "position": [10, 20], "activation_range": 560, "patrol": {"to": [30, 40], "speed": 8}}],
		"fog_zones": [{"position": [50, 60], "radius": 300}]}
	MapScale.apply_mission(mission, 2.0)
	_check("ölçek 2: görev konumları, devriye ucu ve sis yarıçapı çarpılır; etkinleşme menzili ve hız değişmez",
		mission["object_spawns"][0]["position"] == [200.0, 400.0] and mission["air_defense_spawns"][0]["position"] == [20.0, 40.0]
		and mission["air_defense_spawns"][0]["patrol"]["to"] == [60.0, 80.0] and mission["air_defense_spawns"][0]["patrol"]["speed"] == 8
		and mission["air_defense_spawns"][0]["activation_range"] == 560 and mission["fog_zones"][0]["position"] == [100.0, 120.0]
		and mission["fog_zones"][0]["radius"] == 600.0, mission)
	var same := source.duplicate(true)
	MapScale.apply_map(same)
	_check("ölçek 1: harita değişmez", same == source, null)
	_check("ölçeksiz haritada ölçek 1 sayılır", MapScale.of(catalog.get_map("island_01")) == 1.0, null)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
