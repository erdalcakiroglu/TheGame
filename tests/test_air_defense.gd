extends SceneTree
## Hava savunması ve araç canı testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_air_defense.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const AirDefenseSystem := preload("res://scripts/systems/air_defense_system.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const FixedBalance := preload("res://tests/fixed_balance.gd")
const Texts := preload("res://scripts/core/texts.gd")
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const AirDefenseScene := preload("res://scenes/entities/air_defense.tscn")

class StubRandom extends RefCounted:
	var next_roll := 0.0
	var calls := 0
	func roll_percent() -> float:
		calls += 1
		return next_roll

var _failed := 0
var _total := 0
var _catalog: RefCounted


func _init() -> void:
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	FixedBalance.apply(_catalog)
	Texts.load_locale("tr")
	_test_catalog_values()
	FixedBalance.pin_ranges(_catalog)   # menzil kuralı testleri denge değerinden bağımsız
	_test_aircraft_hp()
	_test_defense_fire_rules()
	_test_lock()
	_test_dormant()
	_test_patrol()
	_test_onboard()
	_test_defense_hit_boundary()
	_test_hit_chance_modifiers()
	_test_disabled_states()
	_test_player_can_disable_defense()
	_test_part_damage()
	_test_determinism()
	_test_texts()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _make_aircraft(at: Vector2) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_tb2"), at, Vector2(2048, 2048))
	return a


func _make_defense(at: Vector2) -> Node2D:
	var d: Node2D = AirDefenseScene.instantiate()
	var data: Dictionary = _catalog.get_air_defense("hisar_a")
	d.setup("defense_01", data, at)
	d.configure(data["game_stats"])
	return d


## KURALLAR §55: beş katman. Orta katman (HİSAR A+): can 80, aralık 10 sn, isabet %65, araca hasar 30.
func _test_catalog_values() -> void:
	var data: Dictionary = _catalog.get_air_defense("hisar_a")
	var s: Dictionary = data["game_stats"]
	_check("savunma canı 80", int(data["max_hp"]) == 80, data["max_hp"])
	var layers := ["korkut", "sungur", "hisar_a", "hisar_o", "siper"].map(func(id):
		var stats: Dictionary = _catalog.get_air_defense(id)["game_stats"]
		return [int(stats["range"]), int(stats["ceiling_m"])])
	_check("katman menzil ve tavanları", layers == [[260, 3000], [360, 4000], [500, 10000], [820, 15000], [1300, 20000]], layers)
	var samp: Dictionary = _catalog.get_air_defense("samp_t")
	var ss: Dictionary = samp["game_stats"]
	_check("SAMP/T (§71): can 120, menzil 1410, tavan 20 km, radar, 14 sn, %75, hasar 60, kilit 5 sn",
		int(samp["max_hp"]) == 120 and int(ss["range"]) == 1410 and int(ss["ceiling_m"]) == 20000 and ss["sensor"] == "radar"
		and float(ss["fire_interval"]) == 14.0 and float(ss["hit_chance"]) == 75.0 and int(ss["damage_to_aircraft"]) == 60
		and float(ss["lock_seconds"]) == 5.0, ss)
	# KURALLAR §120: Girit'teki gerçek sistemler. Menzil §52 sıkıştırmasıyla: 500 × √(km / 15).
	var expected := {"tor_m1": [70, 447, 6000, 8.0, 45.0, 30, 3.5], "s300": [130, 1581, 30000, 16.0, 70.0, 70, 6.0],
		"patriot": [120, 1291, 24000, 12.0, 80.0, 60, 5.0]}
	var km := {"tor_m1": 12.0, "s300": 150.0, "patriot": 100.0}
	for id: String in expected:
		var entry: Dictionary = _catalog.get_air_defense(id)
		var es: Dictionary = entry.get("game_stats", {})
		var want: Array = expected[id]
		_check("%s (§120): can, menzil, tavan, aralık, isabet, hasar, kilit" % id, not entry.is_empty() and int(entry["max_hp"]) == want[0]
			and int(es["range"]) == want[1] and int(es["ceiling_m"]) == want[2] and float(es["fire_interval"]) == want[3]
			and float(es["hit_chance"]) == want[4] and int(es["damage_to_aircraft"]) == want[5] and float(es["lock_seconds"]) == want[6]
			and es["sensor"] == "radar" and entry["visual"]["model"] == id, es)
		_check("%s menzili gerçek %d km'nin sıkıştırması" % [id, km[id]], not es.is_empty()
			and absf(float(es["range"]) - 500.0 * sqrt(km[id] / 15.0)) < 0.6, es.get("range"))
	_check("yeni sistemler henüz hiçbir görevde ve bölgede yok", not FileAccess.get_file_as_string("res://data/missions.json").contains("\"tor_m1\"")
		and not FileAccess.get_file_as_string("res://data/missions.json").contains("\"s300\"")
		and not FileAccess.get_file_as_string("res://data/missions.json").contains("\"patriot\""), null)
	_check("yalnız SUNGUR kızılötesi", _catalog.get_air_defense("sungur")["game_stats"]["sensor"] == "infrared"
		and s["sensor"] == "radar", s["sensor"])
	_check("atış aralığı 10 sn", float(s["fire_interval"]) == 10.0, s["fire_interval"])
	_check("savunma isabeti %65", float(s["hit_chance"]) == 65.0, s["hit_chance"])
	_check("araca hasar 30", int(s["damage_to_aircraft"]) == 30, s["damage_to_aircraft"])


func _test_aircraft_hp() -> void:
	var a := _make_aircraft(Vector2(500, 500))
	_check("araç canı 100", a.hp == 100 and a.max_hp == 100, a.hp)
	var fired := [0]
	a.disabled.connect(func(): fired[0] += 1)
	a.apply_damage(30)
	_check("30 hasar: can 70", a.hp == 70 and not a.is_disabled, a.hp)
	a.apply_damage(500)
	_check("can 0'ın altına inmez, araç devre dışı", a.hp == 0 and a.is_disabled and a.state == a.State.DISABLED, a.hp)
	_check("devre dışı sinyali bir kez", fired[0] == 1, fired)
	a.apply_damage(10)
	_check("devre dışı araç hasar almaz, sinyal tekrarlanmaz", a.hp == 0 and fired[0] == 1, [])
	_check("devre dışı araç hareket edemez", not a.command_move(Vector2(600, 600)), [])
	a.free()
	# Hareket halindeyken devre dışı kalırsa durur
	var m := _make_aircraft(Vector2(500, 500))
	m.command_move(Vector2(900, 500))
	m.apply_damage(1000)
	var before: Vector2 = m.position
	m.tick(1.0)
	_check("hareket halindeki araç devre dışı kalınca durur", m.position == before and m.state == m.State.DISABLED, m.position)
	m.free()
	# Devre dışı araç ateş edemez
	var combat := CombatSystem.new(_catalog, StubRandom.new())
	var plane := _make_aircraft(Vector2(1000, 1100))
	plane.set_loadout({"light": 1})
	plane.select_munition("light")
	plane.apply_damage(1000)
	var target := _make_defense(Vector2(1000, 1000))
	var r: Dictionary = combat.request_attack(plane, target)
	_check("devre dışı araç atış yapamaz", not r["ok"] and r["reason"] == "aircraft_disabled", r)
	plane.free()
	target.free()


func _test_defense_fire_rules() -> void:
	var stub := StubRandom.new()
	stub.next_roll = 0.0   # her zar isabet
	var aircraft := _make_aircraft(Vector2(1000, 1250))        # savunmaya 250 (menzil içi)
	var defense := _make_defense(Vector2(1000, 1000))
	var system := AirDefenseSystem.new([defense], aircraft, stub)
	var shots: Array = []
	system.defense_fired.connect(func(res): shots.append(res))
	system.tick(9.9)
	_check("10 sn dolmadan ateş yok", shots.is_empty() and stub.calls == 0, shots)
	system.tick(0.1)
	_check("10. saniyede ateş eder", shots.size() == 1, shots.size())
	_check("isabet: araca 30 hasar", aircraft.hp == 70 and shots[0]["damage"] == 30, aircraft.hp)
	_check("sonuç alanları okunabilir", shots[0].has("defense_name") and shots[0].has("aircraft_hp") and shots[0].has("hit_chance"), shots[0])
	system.tick(9.0)
	_check("atıştan sonra süre yeniden başlar", shots.size() == 1, shots.size())
	system.tick(1.0)
	_check("ikinci atış 10 sn sonra", shots.size() == 2 and aircraft.hp == 40, shots.size())
	# Menzil dışı: ateş yok, hazır bekler
	aircraft.position = Vector2(1000, 1000 + 301)
	system.tick(30.0)
	_check("menzil dışı (301) ateş yok", shots.size() == 2, shots.size())
	_check("menzil dışında savunma hazır bekler", defense.cooldown == 0.0, defense.cooldown)
	aircraft.position = Vector2(1000, 1000 + 300)
	system.tick(2.9)
	_check("tam menzilde (300) kilitlenirken ateş yok", shots.size() == 2 and defense.is_locking(), defense.lock_left)
	system.tick(0.1)
	_check("3 sn kilitten sonra ateş eder", shots.size() == 3 and not defense.is_locking(), shots.size())
	_check("üçüncü isabet: can 10, araç hâlâ ayakta", aircraft.hp == 10 and not aircraft.is_disabled, aircraft.hp)
	# Devre dışı araca ateş edilmez
	aircraft.apply_damage(1000)
	var calls := stub.calls
	system.tick(30.0)
	_check("devre dışı araca ateş edilmez", shots.size() == 3 and stub.calls == calls, shots.size())
	aircraft.free()
	defense.free()


## Kilitlenme: hazır savunma bile 3 sn bekler; menzilden çıkmak kilidi sıfırlar.
func _test_lock() -> void:
	var stub := StubRandom.new()
	var aircraft := _make_aircraft(Vector2(1000, 1700))
	var defense := _make_defense(Vector2(1000, 1000))
	var system := AirDefenseSystem.new([defense], aircraft, stub)
	var locks := [0]
	var shots := [0]
	system.lock_started.connect(func(_id): locks[0] += 1)
	system.defense_fired.connect(func(_r): shots[0] += 1)
	system.tick(20.0)
	_check("menzil dışında kilit yok", locks[0] == 0 and not defense.is_tracking and defense.cooldown == 0.0, locks)
	aircraft.position = Vector2(1000, 1250)
	for i in 29:
		system.tick(0.1)
	_check("2,9 sn: kilitleniyor, ateş yok, sinyal bir kez", defense.is_locking() and shots[0] == 0 and locks[0] == 1, [defense.lock_left, shots, locks])
	aircraft.position = Vector2(1000, 1700)
	system.tick(0.1)
	_check("menzilden çıkınca kilit sıfırlanır", not defense.is_tracking and defense.lock_left == 3.0 and shots[0] == 0, defense.lock_left)
	aircraft.position = Vector2(1000, 1250)
	for i in 29:
		system.tick(0.1)
	_check("dönünce süre baştan sayılır", shots[0] == 0 and locks[0] == 2, shots)
	system.tick(0.1)
	_check("30 küçük adımda kilit tamamlanır ve ateş eder", shots[0] == 1, [shots, defense.lock_left])
	defense.apply_damage(1000)
	system.tick(0.1)
	_check("devre dışı savunma izlemez", not defense.is_locking() and not defense.is_tracking, [])
	aircraft.free()
	defense.free()


## Kapalı savunma: yarıçap dışında hiçbir şey yapmaz; açılınca yalnızca kilit süresi bekler.
func _test_dormant() -> void:
	var stub := StubRandom.new()
	var aircraft := _make_aircraft(Vector2(1000, 1331))
	var defense := _make_defense(Vector2(1000, 1000))
	defense.set_dormant(330.0)
	var system := AirDefenseSystem.new([defense], aircraft, stub)
	var opened := [0]
	var shots := [0]
	system.activated.connect(func(_id): opened[0] += 1)
	system.defense_fired.connect(func(_r): shots[0] += 1)
	system.tick(30.0)
	_check("331'de kapalı kalır", defense.is_dormant and opened[0] == 0 and not defense.is_tracking and shots[0] == 0, [opened, shots])
	aircraft.position = Vector2(1000, 1330)
	system.tick(0.1)
	_check("330'da açılır; menzil dışında kilit ve ateş yok", not defense.is_dormant and opened[0] == 1 and not defense.is_tracking and shots[0] == 0, [opened, shots])
	aircraft.position = Vector2(1000, 1250)
	system.tick(2.9)
	_check("menzilde önce kilitlenir", defense.is_locking() and shots[0] == 0, defense.lock_left)
	system.tick(0.1)
	_check("kilit dolunca ateş (ek dolum beklemez)", shots[0] == 1, shots)
	aircraft.position = Vector2(1000, 1600)
	system.tick(1.0)
	_check("açılan savunma yeniden kapanmaz", not defense.is_dormant and opened[0] == 1, [])
	aircraft.free()
	defense.free()


## Devriye: iki nokta arasında gidip gelir, menzil onunla taşınır, devre dışı kalınca durur.
func _test_patrol() -> void:
	var aircraft := _make_aircraft(Vector2(400, 1000))
	var defense := _make_defense(Vector2(1000, 1000))
	defense.set_patrol(Vector2(800, 1000), 8.0)
	var system := AirDefenseSystem.new([defense], aircraft, StubRandom.new())
	system.tick(10.0)
	_check("10 sn'de 80 birim ilerler", defense.position.is_equal_approx(Vector2(920, 1000)), defense.position)
	_check("menzil dışında izlemez", not defense.is_tracking, [])
	system.tick(15.0)
	_check("25 sn'de uca varır", defense.position.is_equal_approx(Vector2(800, 1000)), defense.position)
	system.tick(10.0)
	_check("uçtan geri döner", defense.position.is_equal_approx(Vector2(880, 1000)), defense.position)
	aircraft.position = Vector2(700, 1000)
	system.tick(0.1)
	_check("menzil savunmayla taşınır: yaklaşınca kilitlenir", defense.is_tracking, defense.position)
	system.tick(15.0)
	_check("başlangıca döner", defense.position.is_equal_approx(Vector2(999.2, 1000)), defense.position)
	defense.apply_damage(1000)
	var stopped: Vector2 = defense.position
	system.tick(10.0)
	_check("devre dışı savunma durur", defense.position == stopped, defense.position)
	var a := _make_defense(Vector2(1000, 1000))
	var b := _make_defense(Vector2(1000, 1000))
	a.set_patrol(Vector2(800, 1000), 8.0)
	b.set_patrol(Vector2(800, 1000), 8.0)
	for i in 600:
		a.patrol_step(0.1)
	b.patrol_step(60.0)
	_check("adım boyu konumu değiştirmez", a.position.distance_to(b.position) < 0.01, [a.position, b.position])
	for node in [aircraft, defense, a, b]:
		node.free()


## KURALLAR §67: gemideki savunma hedefin parçasıdır: hedefle hareket eder, görünürlüğünü alır, canı eşiğin altına
## inince susar (geri açılmaz); değerleri verideki savunmadan gelir.
func _test_onboard() -> void:
	var naval: Dictionary = _catalog.get_ground_target("naval_base")
	var patrol: Dictionary = _catalog.get_ground_target("patrol_ship")
	_check("deniz üssü HİSAR A+, karakol gemisi SUNGUR değerleriyle; susma eşiği %25 ve %50",
		naval["onboard_defense"]["defense_id"] == "hisar_a" and float(naval["onboard_defense"]["active_min_hp_percent"]) == 25.0
		and patrol["onboard_defense"]["defense_id"] == "sungur" and float(patrol["onboard_defense"]["active_min_hp_percent"]) == 50.0,
		[naval.get("onboard_defense"), patrol.get("onboard_defense")])
	var ship: Node2D = load("res://scenes/entities/ground_object.tscn").instantiate()
	ship.setup("ship_01", patrol, Vector2(1000, 1000))
	ship.set_patrol(Vector2(1200, 1000), 10.0)
	var defense: Node2D = AirDefenseScene.instantiate()
	var data: Dictionary = _catalog.get_air_defense("sungur")
	defense.setup("ship_01_defense", data, ship.position)
	defense.configure(data["game_stats"])
	defense.host = ship
	defense.host_min_hp_percent = 50.0
	var aircraft := _make_aircraft(Vector2(1000, 1500))
	var random := StubRandom.new()
	var system := AirDefenseSystem.new([defense], aircraft, random)
	ship.patrol_step(5.0)
	system.tick(0.1)
	_check("gemiyle birlikte hareket eder", defense.position == ship.position and defense.is_onboard(), defense.position)
	ship.visible = false
	system.tick(0.1)
	_check("gemi sis altındaysa savunma da görünmez", not defense.visible, [])
	ship.visible = true
	aircraft.position = ship.position + Vector2(0, 100)
	random.next_roll = 0.0
	system.tick(3.0)
	system.tick(8.0)
	_check("menzildeki uçağa kilitlenip ateş eder", aircraft.hp < aircraft.max_hp and random.calls > 0, [aircraft.hp, random.calls])
	ship.apply_damage(int(ship.max_hp * 0.4))
	system.tick(0.1)
	_check("can %60: savunma çalışır", not defense.is_disabled, ship.hp)
	ship.apply_damage(int(ship.max_hp * 0.15))
	var calls: int = random.calls
	system.tick(30.0)
	_check("can %50'nin altı: savunma susar, ateş etmez, gemi hâlâ hedef", defense.is_disabled and random.calls == calls
		and not ship.is_disabled, [ship.hp, defense.is_disabled])
	for node in [ship, defense, aircraft]:
		node.free()


func _test_defense_hit_boundary() -> void:
	var stub := StubRandom.new()
	var aircraft := _make_aircraft(Vector2(1000, 1100))
	var defense := _make_defense(Vector2(1000, 1000))
	var system := AirDefenseSystem.new([defense], aircraft, stub)
	var shots: Array = []
	system.defense_fired.connect(func(res): shots.append(res))
	stub.next_roll = 64.99
	system.tick(10.0)
	_check("zar 64.99 < 65: isabet", shots[0]["hit"] and aircraft.hp == 70, shots[0])
	stub.next_roll = 65.0
	system.tick(10.0)
	_check("zar 65.0 = şans: ıska", not shots[1]["hit"] and aircraft.hp == 70 and shots[1]["damage"] == 0, shots[1])
	aircraft.free()
	defense.free()


## İsabet şansı (KURALLAR §55): menzilin ucunda düşüş, radar izi, hava; alt sınır.
func _test_hit_chance_modifiers() -> void:
	var rules := {"falloff_start": 0.5, "range_penalty": 20, "signature_penalty": 30, "min_chance": 5}
	var rain := {"radar": -5, "infrared": -20}
	_check("kural yoksa savunmanın oranı aynen", AirDefenseSystem.hit_chance(65, "radar", 490, 500, 0.5, rain, {}) == 65.0, [])
	_check("menzilin yarısına kadar düşüş yok", AirDefenseSystem.hit_chance(65, "radar", 250, 500, 1.0, {}, rules) == 65.0, [])
	_check("menzilin 3/4'ünde 10, ucunda 20 puan düşer", is_equal_approx(AirDefenseSystem.hit_chance(65, "radar", 375, 500, 1.0, {}, rules), 55.0)
		and is_equal_approx(AirDefenseSystem.hit_chance(65, "radar", 500, 500, 1.0, {}, rules), 45.0), [])
	_check("radar izi 0,5: radarlıda 15 puan, kızılötesinde etkisiz", is_equal_approx(AirDefenseSystem.hit_chance(65, "radar", 100, 500, 0.5, {}, rules), 50.0)
		and is_equal_approx(AirDefenseSystem.hit_chance(55, "infrared", 100, 360, 0.5, {}, rules), 55.0), [])
	_check("yağmur: kızılötesi 20, radar 5 puan düşer", is_equal_approx(AirDefenseSystem.hit_chance(55, "infrared", 100, 360, 1.0, rain, rules), 35.0)
		and is_equal_approx(AirDefenseSystem.hit_chance(65, "radar", 100, 500, 1.0, rain, rules), 60.0), [])
	_check("hepsi bir arada: alt sınır 5", is_equal_approx(AirDefenseSystem.hit_chance(30, "infrared", 360, 360, 0.5, rain, rules), 5.0), [])
	_check("savunmanın oranı alt sınırdan düşükse o kalır", AirDefenseSystem.hit_chance(0, "radar", 100, 500, 1.0, rain, rules) == 0.0, [])
	# Sistem zarı bu şansa göre atar ve sonuçta hem şansı hem savunmanın oranını yazar.
	var stub := StubRandom.new()
	var aircraft := _make_aircraft(Vector2(1000, 1000 + 230))
	var defense := _make_defense(Vector2(1000, 1000))
	var system := AirDefenseSystem.new([defense], aircraft, stub)
	system.hit_rules = rules
	var shots: Array = []
	system.defense_fired.connect(func(res): shots.append(res))
	var expected := AirDefenseSystem.hit_chance(defense.hit_chance, defense.sensor, 230.0, defense.weapon_range, 1.0, {}, rules)
	stub.next_roll = expected - 0.01
	system.tick(10.0)
	stub.next_roll = expected
	system.tick(10.0)
	_check("zar uzaklığa göre düşen şansla atılır", shots.size() == 2 and shots[0]["hit"] and not shots[1]["hit"]
		and expected < defense.hit_chance and shots[0]["base_hit_chance"] == defense.hit_chance,
		[shots, expected, defense.hit_chance, defense.weapon_range])
	aircraft.free()
	defense.free()


func _test_disabled_states() -> void:
	var stub := StubRandom.new()
	var aircraft := _make_aircraft(Vector2(1000, 1100))
	var defense := _make_defense(Vector2(1000, 1000))
	var system := AirDefenseSystem.new([defense], aircraft, stub)
	defense.apply_damage(80)
	_check("savunma 80 hasarla devre dışı", defense.is_disabled and defense.state_id == "disabled", defense.state_id)
	system.tick(100.0)
	_check("devre dışı savunma ateş etmez", aircraft.hp == 100 and stub.calls == 0, aircraft.hp)
	aircraft.free()
	defense.free()


func _test_player_can_disable_defense() -> void:
	var combat := CombatSystem.new(_catalog, StubRandom.new())   # zar 0.0 = hep isabet
	var aircraft := _make_aircraft(Vector2(1000, 1100))
	aircraft.set_loadout({"standard": 1, "light": 1})
	var defense := _make_defense(Vector2(1000, 1000))            # 80 can
	aircraft.select_munition("standard")
	var r1: Dictionary = combat.request_attack(aircraft, defense)
	_check("standart (40) savunmaya isabet eder", r1["ok"] and r1["hit"] and defense.hp == 40, r1)
	_check("40/80 = %50: hafif hasarlı", defense.state_id == "light_damage", defense.state_id)
	aircraft.select_munition("light")
	combat.request_attack(aircraft, defense)
	_check("hafif (20) sonrası 20/80 = %25: orta hasarlı", defense.hp == 20 and defense.state_id == "moderate_damage", defense.state_id)
	aircraft.free()
	defense.free()


## KURALLAR §55: vurulan sensör menzili, vurulan rampa atış aralığını ve kilidi kötüleştirir.
func _test_part_damage() -> void:
	var degrade: Dictionary = _catalog.settings["defense_degrade"]
	var plain := _make_defense(Vector2(1000, 1000))
	plain.damage_part("sensor", 20)
	_check("kural yoksa parça hasarı kabiliyeti değiştirmez", plain.weapon_range == plain.get_base_range() and plain.hp == 60, plain.weapon_range)
	plain.free()
	var defense := _make_defense(Vector2(1000, 1000))   # HİSAR A+: can 80, aralık 10, kilit 3 (menzil bu testte sabitlenmiş)
	defense.configure(_catalog.get_air_defense("hisar_a")["game_stats"], degrade)
	var base_range: float = defense.get_base_range()
	_check("parça seçimi: zar < %50 sensör, değilse rampa", defense.pick_part(49.9) == "sensor" and defense.pick_part(50.0) == "launcher", [])
	defense.damage_part("sensor", 20)
	_check("sensöre 20 hasar (parça canı 40'ın yarısı): menzil %75'e iner, can 60", is_equal_approx(defense.weapon_range, base_range * 0.75)
		and defense.hp == 60 and defense.fire_interval == 10.0, [defense.weapon_range, defense.hp])
	defense.reset_lock()
	defense.advance_lock(1.0)   # kilit sürüyor: 2 sn kaldı
	defense.damage_part("launcher", 40)
	_check("rampaya 40 hasar (tam kayıp): aralık 10 → 20 sn, kilit 3 → 6 sn, süren kilit uzar", is_equal_approx(defense.fire_interval, 20.0)
		and is_equal_approx(defense.lock_seconds, 6.0) and is_equal_approx(defense.lock_left, 5.0) and is_equal_approx(defense.weapon_range, base_range * 0.75),
		[defense.fire_interval, defense.lock_seconds, defense.lock_left])
	defense.reset_cooldown()
	_check("yeniden dolum uzamış aralıkla başlar", is_equal_approx(defense.cooldown, 20.0), defense.cooldown)
	defense.damage_part("sensor", 100)
	_check("menzil en çok yarıya iner; can bitince devre dışı", is_equal_approx(defense.weapon_range, base_range * 0.5) and defense.is_disabled, defense.weapon_range)
	defense.free()
	# Atışta parça ayrı zar akışından seçilir; sonuçta yazılır
	var combat := CombatSystem.new(_catalog, StubRandom.new())   # isabet zarı 0 = hep isabet
	var parts := StubRandom.new()
	combat.part_random = parts
	var aircraft := _make_aircraft(Vector2(1000, 1100))
	aircraft.set_loadout({"light": 2})
	aircraft.select_munition("light")
	var target := _make_defense(Vector2(1000, 1000))
	target.configure(_catalog.get_air_defense("hisar_a")["game_stats"], degrade)
	parts.next_roll = 80.0
	var r: Dictionary = combat.request_attack(aircraft, target)
	_check("parça zarı 80: rampa vurulur", r["hit"] and r["part"] == "launcher" and target.launcher_damage == int(r["damage"])
		and target.sensor_damage == 0 and target.fire_interval > 10.0, r)
	parts.next_roll = 10.0
	r = combat.request_attack(aircraft, target)
	_check("parça zarı 10: sensör vurulur, menzil kısalır", r["part"] == "sensor" and target.weapon_range < target.get_base_range(), r)
	_check("parça zarı isabet zarlarını tüketmez", parts.calls == 2, parts.calls)
	aircraft.free()
	target.free()


func _test_determinism() -> void:
	var a := _run_with_repair(99)
	var b := _run_with_repair(99)
	var c := _run_with_repair(100)
	_check("aynı seed: savunma sonuçları aynı", a == b and a.size() == 12, a.size())
	_check("farklı seed: farklı sonuç", a != c, [])


func _run_with_repair(seed_value: int) -> Array:
	var aircraft := _make_aircraft(Vector2(1000, 1100))
	var defense := _make_defense(Vector2(1000, 1000))
	var system := AirDefenseSystem.new([defense], aircraft, RandomService.new(seed_value))
	var outcomes: Array = []
	system.defense_fired.connect(func(res):
		outcomes.append([res["hit"], res["roll"]])
		aircraft.hp = aircraft.max_hp
		aircraft.is_disabled = false)
	for i in 12:
		system.tick(10.0)
	aircraft.free()
	defense.free()
	return outcomes


func _test_texts() -> void:
	for key in ["defense.ready", "defense.reload", "defense.disabled", "defense.hit", "defense.miss", "aircraft.disabled", "state.disabled", "attack.aircraft_disabled", "hud.card"]:
		_check("metin anahtarı var: %s" % key, Texts.has_key(key), [])


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
