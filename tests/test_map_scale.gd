extends SceneTree
## Harita ölçeği kuralları
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const MapScale := preload("res://scripts/data/map_scale.gd")
var _total := 0
var _failed := 0


func _init() -> void:
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	_scale(catalog)
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Ölçek: konumlar ve yeryüzü ölçüleri çarpılır; üs yapıları ve menzile bağlı değerler değişmez.
func _scale(catalog: RefCounted) -> void:
	var source: Dictionary = catalog.get_map("island_01").duplicate(true)
	source["visual"]["coastlines"] = [{"points": [[0, 0], [5, 10], [10, 5]]}]
	source["visual"]["islands"] = [{"position": [200, 200], "radius": 100}]
	source["visual"]["rivers"] = [{"points": [[20, 30], [40, 50]], "width": [2, 4]}]
	var map := source.duplicate(true)
	map["scale"] = 2.0
	MapScale.apply_map(map)
	var visual: Dictionary = map["visual"]
	var before: Dictionary = source["visual"]
	_check("ölçek 2: dünya, üs noktası, ada, orman, sırt, nehir ve kıyı iki katına çıkar", map["world_size"] == [4096.0, 4096.0]
		and map["spawn_points"][0]["position"] == [float(source["spawn_points"][0]["position"][0]) * 2.0, float(source["spawn_points"][0]["position"][1]) * 2.0]
		and float(visual["islands"][0]["radius"]) == float(before["islands"][0]["radius"]) * 2.0
		and float(visual["forests"][0]["radius"]) == float(before["forests"][0]["radius"]) * 2.0
		and float(visual["ridges"][0]["points"][0][0]) == float(before["ridges"][0]["points"][0][0]) * 2.0
		and float(visual["ridges"][0]["size_range"][1]) == float(before["ridges"][0]["size_range"][1]) * 2.0
		and float(visual["rivers"][0]["points"][1][1]) == float(before["rivers"][0]["points"][1][1]) * 2.0
		and float(visual["coastlines"][0]["points"][2][0]) == float(before["coastlines"][0]["points"][2][0]) * 2.0, map["world_size"])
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
