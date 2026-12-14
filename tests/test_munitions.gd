extends SceneTree
## Mühimmat kuralları (KURALLAR §52, §53): asgari menzil, yükseklik çarpanı, güdüm tipi, uçuş süresi.
## Çalıştırma: godot --headless --path . --script tests/test_munitions.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")


## Görüş hattı ve yükseklik çarpanını testin belirlediği sahte görüş kuralı.
class FakeSight extends RefCounted:
	var factor := 1.0
	var clear := true
	var camera := 100000.0

	func weapon_factor() -> float:
		return factor

	func can_attack(_target: Node2D) -> bool:
		return clear

	func designation_reach() -> float:
		return camera


var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	var expected := {"light": [360, 130, "laser"], "standard": [500, 130, "laser"], "heavy": [700, 0, "laser"],
		"teber": [680, 180, "gps"], "tolun": [1300, 0, "gps"],
		"cirit": [360, 160, "laser"], "lumtas": [360, 90, "laser"], "hellfire": [360, 90, "laser"], "brimstone": [580, 0, "laser"],
		"paveway4": [680, 180, "gps"], "gbu39": [1110, 0, "gps"], "ba7": [340, 180, "laser"], "ft9": [290, 0, "gps"], "ft7": [1220, 0, "gps"],
		"somj": [1830, 0, "gps"]}
	_check("15 mühimmat (§73, §75)", _catalog.get_all_munitions().size() == expected.size(), _catalog.get_all_munitions().size())
	for id in expected:
		var s: Dictionary = _catalog.get_munition(id)["game_stats"]
		_check("KURALLAR §52 değerleri: %s" % id, [int(s["range"]), int(s["min_range"]), s["guidance"]] == expected[id], s)
	var combat := CombatSystem.new(_catalog, RandomService.new(1))
	combat.hit_modifier = 100.0
	var sight := FakeSight.new()
	combat.sight = sight
	var target: Node2D = GroundObjectScene.instantiate()
	target.setup("t_1", _catalog.get_ground_target("command_center"), Vector2(1000, 1000))
	var aircraft: Node2D = AircraftScene.instantiate()
	aircraft.setup(_catalog.get_aircraft("uav_heavy"), Vector2(1000, 1030), Vector2(4000, 4000))
	aircraft.set_loadout({"light": 3, "tolun": 2})
	aircraft.select_munition("light")

	var r: Dictionary = combat.request_attack(aircraft, target)
	_check("asgari menzilden yakına atış yok", r["reason"] == "too_close" and aircraft.get_ammo("light") == 3, r["reason"])
	aircraft.position = Vector2(1000, 1300)
	sight.factor = 0.6   # alçak: 360 x 0,6 = 216
	r = combat.request_attack(aircraft, target)
	_check("alçakta azami menzil kısalır", r["reason"] == "out_of_range" and r["range"] == 216, [r["reason"], r["range"]])
	sight.factor = 1.0
	sight.clear = false
	r = combat.request_attack(aircraft, target)
	_check("lazer güdümlü görüş hattı ister", r["reason"] == "no_line_of_sight", r["reason"])
	aircraft.select_munition("tolun")
	r = combat.request_attack(aircraft, target)
	_check("GPS güdümlü arazi arkasından atılır", r["ok"], r["reason"])
	_check("uçuş süresi kapalıyken hasar hemen", target.hp == target.max_hp - 90 and combat.in_flight() == 0, target.hp)

	combat.timed_flight = true
	aircraft.position = Vector2(1000, 1000 + 1100)
	var hp: int = target.hp
	var arrived: Array = []
	combat.attack_resolved.connect(func(result: Dictionary): arrived.append(result))
	r = combat.request_attack(aircraft, target)
	_check("uçuş süresi mesafe / hız (1100 / 110 = 10 sn)", r["ok"] and is_equal_approx(r["flight_seconds"], 10.0), r["flight_seconds"])
	for i in 99:
		combat.tick(0.1)
	_check("yoldayken hasar ve sonuç yok", target.hp == hp and arrived.is_empty() and combat.in_flight() == 1, target.hp)
	combat.tick(0.1)
	_check("varınca hasar işler", target.hp == maxi(0, hp - 90) and arrived.size() == 1 and combat.in_flight() == 0, target.hp)

	# Kamera teması (KURALLAR §76): lazer güdüm ve hareketli hedef kamera menzili ister.
	combat.timed_flight = false
	var depot: Node2D = GroundObjectScene.instantiate()
	depot.setup("t_2", _catalog.get_ground_target("command_center"), Vector2(1000, 1000))
	aircraft.set_loadout({"standard": 3, "tolun": 3})
	aircraft.select_munition("standard")
	aircraft.position = Vector2(1000, 1450)   # 450: MAM-L menzilinde (500), kameranın (400) dışında
	sight.clear = true
	sight.camera = 400.0
	r = combat.request_attack(aircraft, depot)
	_check("lazer güdümlü kamera menzilinin dışından atılmaz", r["reason"] == "beyond_camera" and aircraft.get_ammo("standard") == 3
		and r["range"] == 400 and r["camera_range"] == 400, [r["reason"], r["range"]])
	_check("lazer menzili kamera menziliyle sınırlanır, GPS sınırlanmaz",
		is_equal_approx(combat.get_reach("standard"), 400.0) and is_equal_approx(combat.get_reach("tolun"), 1300.0),
		[combat.get_reach("standard"), combat.get_reach("tolun")])
	aircraft.select_munition("tolun")
	r = combat.request_attack(aircraft, depot)
	_check("GPS güdümlü sabit hedefe kamera menzilinin dışından atılır", r["ok"], r["reason"])
	var ship: Node2D = GroundObjectScene.instantiate()
	ship.setup("t_3", _catalog.get_ground_target("patrol_ship"), Vector2(1000, 1000))
	ship.set_patrol(Vector2(1200, 1000), 6.0)
	r = combat.request_attack(aircraft, ship)
	_check("GPS güdümlü hareketli hedefe kamera menzilinin dışından atılmaz", r["reason"] == "beyond_camera"
		and aircraft.get_ammo("tolun") == 2 and is_equal_approx(combat.get_reach("tolun", ship), 400.0), [r["reason"], combat.get_reach("tolun", ship)])
	aircraft.position = Vector2(1000, 1350)
	sight.clear = false
	r = combat.request_attack(aircraft, ship)
	_check("hareketli hedefe GPS atışı görüş hattı ister", r["reason"] == "no_line_of_sight", r["reason"])
	sight.clear = true
	r = combat.request_attack(aircraft, ship)
	_check("kamera hareketli hedefi görüyorsa GPS atılır", r["ok"], r["reason"])
	aircraft.set_loadout({"somj": 1})
	aircraft.select_munition("somj")
	aircraft.position = Vector2(1000, 2500)
	sight.clear = false
	r = combat.request_attack(aircraft, ship)
	_check("SOM-J (arayıcılı) hareketli hedefe kamera teması olmadan atılır", r["ok"] and not combat.needs_contact("somj", ship), r["reason"])
	var radar: Dictionary = _catalog.get_aircraft("uav_scout")["sensors"]
	_check("ANKA radar haritalama alanı", float(radar["scan_radius"]) == 900.0, radar)

	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
