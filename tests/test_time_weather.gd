extends SceneTree
## Zaman kontrolü ve hava durumu testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_time_weather.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const AirDefenseSystem := preload("res://scripts/systems/air_defense_system.gd")
const GameClock := preload("res://scripts/core/game_clock.gd")
const ReturnSpeed := preload("res://scripts/systems/return_speed.gd")
const FixedBalance := preload("res://tests/fixed_balance.gd")
const Texts := preload("res://scripts/core/texts.gd")
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const AirDefenseScene := preload("res://scenes/entities/air_defense.tscn")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")

class StubRandom extends RefCounted:
	var next_roll := 0.0
	func roll_percent() -> float:
		return next_roll

var _failed := 0
var _total := 0
var _catalog: RefCounted


func _init() -> void:
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale("tr")
	FixedBalance.apply(_catalog)
	for munition in _catalog.get_all_munitions():   # atışlar yakından yapılır; asgari menzil test_munitions'ta sınanır
		munition["game_stats"]["min_range"] = 0
	_test_weather_catalog()
	_test_clock_basics()
	_test_clock_scaling()
	_test_frame_rate_independence()
	_test_pause_blocks_game()
	_test_return_speed()
	_test_defense_time_independence()
	_test_weather_hit_modifier()
	_test_random_conditions()
	_test_texts()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _new_clock(start := 1.0) -> RefCounted:
	return GameClock.new(_catalog.settings["time_modes"], _catalog.settings["time_settings"], start)


func _make_aircraft(at: Vector2) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_tb2"), at, Vector2(2048, 2048))
	a.set_runway(90.0)   # testlerdeki hareketler doğuya: kalkış düz gider
	return a


## Bir kareyi, ana görev sahnesindeki gibi uygular: gerçek süre -> GameClock adımları -> oyun kuralları.
func _frame(clock: RefCounted, real_dt: float, aircraft: Node2D, system: RefCounted = null) -> void:
	for step in clock.steps(real_dt):
		aircraft.tick(step)
		if system != null:
			system.tick(step)


func _run_real_seconds(clock: RefCounted, seconds: float, fps: int, aircraft: Node2D, system: RefCounted = null) -> void:
	var frames := int(round(seconds * fps))
	for i in frames:
		_frame(clock, 1.0 / fps, aircraft, system)


# --- Hava durumu kataloğu ---

## KURALLAR §4: açık hava 0, alternatif (bulutlu) −5.
func _test_weather_catalog() -> void:
	_check("açık hava değiştiricisi 0", float(_catalog.get_weather("clear")["game_stats"]["hit_modifier"]) == 0.0, [])
	_check("bulutlu değiştiricisi −5", float(_catalog.get_weather("cloudy")["game_stats"]["hit_modifier"]) == -5.0, [])
	_check("dört hava seçeneği var", _catalog.get_all_weather().size() == 4, _catalog.get_all_weather().size())
	_check("başlangıç havası katalogda", not _catalog.get_weather(str(_catalog.settings["start_weather_id"])).is_empty(), [])


# --- GameClock ---

func _test_clock_basics() -> void:
	var clock := _new_clock()
	_check("modlar 0,1,2,5", clock.get_modes() == [0.0, 1.0, 2.0, 5.0], clock.get_modes())
	_check("başlangıç 1x, duraklatılmamış", clock.multiplier == 1.0 and not clock.is_paused(), [])
	var changes := [0]
	clock.speed_changed.connect(func(_m): changes[0] += 1)
	_check("tanımsız çarpan (3x) reddedilir", not clock.set_speed(3.0) and clock.multiplier == 1.0, [])
	_check("2x geçerli", clock.set_speed(2.0) and clock.multiplier == 2.0, [])
	clock.set_speed(2.0)
	_check("aynı hıza geçmek sinyal üretmez", changes[0] == 1, changes[0])
	clock.set_speed(0.0)
	_check("duraklatma", clock.is_paused(), [])
	_check("duraklatmada adım üretilmez", clock.steps(1.0).is_empty() and clock.elapsed == 0.0, clock.elapsed)
	clock.toggle_pause()
	_check("duraklatmadan çıkış son hıza (2x) döner", clock.multiplier == 2.0, clock.multiplier)
	clock.toggle_pause()
	_check("toggle tekrar duraklatır", clock.is_paused(), [])


func _sum(steps: Array) -> float:
	var total := 0.0
	for s in steps:
		total += s
	return total


func _test_clock_scaling() -> void:
	var max_step := float(_catalog.settings["time_settings"]["max_step_seconds"])
	var max_frame := float(_catalog.settings["time_settings"]["max_frame_seconds"])
	for mode in [1.0, 2.0, 5.0]:
		var clock := _new_clock(mode)
		var steps: Array = clock.steps(0.2)
		_check("%dx: 0.2 sn gerçek = %.1f sn oyun (çarpan bir kez)" % [int(mode), 0.2 * mode], is_equal_approx(_sum(steps), 0.2 * mode) and is_equal_approx(clock.elapsed, 0.2 * mode), _sum(steps))
		var small := true
		for s in steps:
			if s > max_step + 0.000001:
				small = false
		_check("%dx: her adım üst sınırı aşmaz" % int(mode), small, steps)
	var capped := _new_clock(1.0)
	capped.steps(30.0)  # çok uzun bir kare (ör. pencere donması)
	_check("tek karenin süresi sınırlanır", is_equal_approx(capped.elapsed, max_frame), capped.elapsed)


func _test_frame_rate_independence() -> void:
	for mode in [1.0, 2.0, 5.0]:
		var results := {}
		for fps in [60, 30, 10]:
			var clock := _new_clock(mode)
			var plane := _make_aircraft(Vector2(300, 300))
			plane.command_move(Vector2(1900, 300))   # 1600 birim, hız 40: 40 sn oyun zamanı
			_run_real_seconds(clock, 4.0, fps, plane)
			results[fps] = [clock.elapsed, plane.position.x]
			plane.free()
		var same_time: bool = is_equal_approx(results[60][0], results[10][0]) and is_equal_approx(results[60][0], results[30][0])
		var same_pos: bool = absf(results[60][1] - results[10][1]) < 0.01 and absf(results[60][1] - results[30][1]) < 0.01
		_check("%dx: oyun süresi 10/30/60 FPS'te aynı (%.1f)" % [int(mode), results[60][0]], same_time, results)
		_check("%dx: araç konumu 10/30/60 FPS'te aynı (x=%.1f)" % [int(mode), results[60][1]], same_pos, results)
	# Hız oranı: 5x, 1x'ten 5 kat uzağa gider
	var c1 := _new_clock(1.0)
	var c5 := _new_clock(5.0)
	var p1 := _make_aircraft(Vector2(300, 300))
	var p5 := _make_aircraft(Vector2(300, 300))
	p1.command_move(Vector2(1900, 300))
	p5.command_move(Vector2(1900, 300))
	_run_real_seconds(c1, 2.0, 60, p1)
	_run_real_seconds(c5, 2.0, 60, p5)
	var d1: float = p1.position.x - 300.0
	var d5: float = p5.position.x - 300.0
	_check("5x hız 1x'in 5 katı yol alır (%.1f / %.1f)" % [d5, d1], absf(d5 - 5.0 * d1) < 0.5, [d1, d5])
	# Varışta taşmaz
	var c := _new_clock(5.0)
	var p := _make_aircraft(Vector2(300, 300))
	p.command_move(Vector2(500, 300))
	_run_real_seconds(c, 3.0, 10, p)
	_check("5x ve düşük FPS: hedefe varır, yakınında daire çizer", p.position.distance_to(Vector2(500, 300)) < 100.0 and p.phase == p.Phase.LOITER and p.state == p.State.READY, p.position)
	p1.free()
	p5.free()
	p.free()


# --- Duraklatma ---

func _test_pause_blocks_game() -> void:
	var clock := _new_clock(0.0)
	var plane := _make_aircraft(Vector2(1000, 1100))
	plane.command_move(Vector2(1000, 1500))
	_run_real_seconds(clock, 3.0, 60, plane)
	_check("duraklatmada araç hareket etmez", plane.position == Vector2(1000, 1100), plane.position)
	_check("duraklatmada araç komutu kabul edilir (komut bekler)", plane.state == plane.State.MOVING, [])
	clock.set_speed(1.0)
	_run_real_seconds(clock, 1.0, 60, plane)
	_check("duraklatma kalkınca hareket devam eder", plane.position.distance_to(Vector2(1000, 1100)) > 10.0, plane.position)
	# Atış
	var combat := CombatSystem.new(_catalog, StubRandom.new(), clock)
	var target: Node2D = GroundObjectScene.instantiate()
	target.setup("t", _catalog.get_ground_target("command_center"), Vector2(1000, 1000))
	plane.position = Vector2(1000, 1100)
	plane.set_loadout({"light": 2})
	plane.select_munition("light")
	clock.set_speed(0.0)
	var r: Dictionary = combat.request_attack(plane, target)
	_check("duraklatmada atış reddedilir", not r["ok"] and r["reason"] == "paused", r)
	_check("reddedilen atış mühimmat harcamaz", plane.get_ammo("light") == 2 and target.hp == 150, [])
	clock.set_speed(1.0)
	r = combat.request_attack(plane, target)
	_check("duraklatma kalkınca atış yapılır", r["ok"] and plane.get_ammo("light") == 1, r)
	plane.free()
	target.free()


# --- Üsse dönüşte zaman hızı (KURALLAR §16) ---

func _test_return_speed() -> void:
	var speed := float(_catalog.settings["time_settings"]["return_multiplier"])
	_check("dönüş hızı 5x ve time_modes içinde", speed == 5.0 and _new_clock().get_modes().has(speed), speed)
	var clock := _new_clock(2.0)
	var rs := ReturnSpeed.new(clock, speed)
	rs.update(true)
	_check("dönüş başlayınca saat 5x", clock.multiplier == 5.0, clock.multiplier)
	rs.update(false)
	_check("dönüş bitince önceki hıza (2x) döner", clock.multiplier == 2.0, clock.multiplier)
	rs.update(true)
	clock.set_speed(1.0)
	rs.update(false)
	_check("dönüşte oyuncunun seçtiği hıza dokunulmaz", clock.multiplier == 1.0, clock.multiplier)
	clock.set_speed(0.0)
	rs.update(true)
	_check("duraklatılmışken dönüş hızı değiştirmez", clock.multiplier == 0.0, clock.multiplier)
	rs.update(false)
	clock.set_speed(5.0)
	rs.update(true)
	rs.update(false)
	_check("zaten 5x iken dönüş bitince 5x kalır", clock.multiplier == 5.0, clock.multiplier)
	# Uçakla: kalkış, uzaklaşma, üs komutu, iniş ve park.
	clock = _new_clock(2.0)
	rs = ReturnSpeed.new(clock, speed)
	var base := Vector2(1000, 1000)
	var plane: Node2D = AircraftScene.instantiate()
	plane.setup(_catalog.get_aircraft("uav_tb2"), base, Vector2(4096, 4096), 60.0)
	plane.set_runway(90.0)
	plane.command_move(Vector2(1800, 1000))
	var seen_fast_outbound := false
	for i in 600:
		_return_frame(clock, plane, rs)
		seen_fast_outbound = seen_fast_outbound or clock.multiplier == 5.0
		if plane.state == plane.State.READY:
			break
	_check("gidişte saat hızlanmaz", not seen_fast_outbound and clock.multiplier == 2.0, clock.multiplier)
	_check("üs komutu kabul edilir", plane.command_move(base), [])
	_return_frame(clock, plane, rs)
	_check("üs komutuyla uçak dönüşte, saat 5x", plane.is_returning_to_base() and clock.multiplier == 5.0, clock.multiplier)
	for i in 3000:
		_return_frame(clock, plane, rs)
		if plane.is_docked():
			break
	_check("uçak üse iner", plane.is_docked(), plane.position)
	_check("park edince saat 2x'e döner", clock.multiplier == 2.0 and not plane.is_returning_to_base(), clock.multiplier)
	plane.free()


func _return_frame(clock: RefCounted, plane: Node2D, rs: RefCounted) -> void:
	for step in clock.steps(1.0 / 30.0):
		plane.tick(step)
		rs.update(plane.is_returning_to_base())


# --- Savunma ve zaman ---

func _defense_shots(speed: float, real_seconds: float, fps: int) -> int:
	var clock := _new_clock(speed)
	var plane := _make_aircraft(Vector2(1000, 1100))
	var defense: Node2D = AirDefenseScene.instantiate()
	var data: Dictionary = _catalog.get_air_defense("hisar_a")
	defense.setup("defense_01", data, Vector2(1000, 1000))
	defense.configure(data["game_stats"])
	var stub := StubRandom.new()
	stub.next_roll = 99.0   # hep ıska: araç sağ kalsın, atışlar sayılsın
	var system := AirDefenseSystem.new([defense], plane, stub)
	var shots := [0]
	system.defense_fired.connect(func(_r): shots[0] += 1)
	_run_real_seconds(clock, real_seconds, fps, plane, system)
	plane.free()
	defense.free()
	return shots[0]


func _test_defense_time_independence() -> void:
	# 55 sn oyun zamanı: atışlar 10, 20, 30, 40, 50. saniyelerde = 5 atış.
	_check("1x, 60 FPS: 55 sn'de 5 atış", _defense_shots(1.0, 55.0, 60) == 5, _defense_shots(1.0, 55.0, 60))
	_check("1x, 10 FPS: 55 sn'de 5 atış", _defense_shots(1.0, 55.0, 10) == 5, _defense_shots(1.0, 55.0, 10))
	_check("2x: 27.5 sn gerçek = 55 sn oyun, 5 atış", _defense_shots(2.0, 27.5, 30) == 5, _defense_shots(2.0, 27.5, 30))
	_check("5x: 11 sn gerçek = 55 sn oyun, 5 atış", _defense_shots(5.0, 11.0, 60) == 5, _defense_shots(5.0, 11.0, 60))
	_check("5x, 10 FPS: aynı 5 atış", _defense_shots(5.0, 11.0, 10) == 5, _defense_shots(5.0, 11.0, 10))
	_check("duraklatmada savunma ateş etmez", _defense_shots(0.0, 60.0, 60) == 0, _defense_shots(0.0, 60.0, 60))


# --- Hava durumu ---

func _attack_with_weather(weather_id: String, roll: float) -> Dictionary:
	var stub := StubRandom.new()
	stub.next_roll = roll
	var combat := CombatSystem.new(_catalog, stub)
	combat.hit_modifier = float(_catalog.get_weather(weather_id)["game_stats"]["hit_modifier"])
	var plane := _make_aircraft(Vector2(1000, 1100))
	plane.set_loadout({"light": 1})
	plane.select_munition("light")
	var target: Node2D = GroundObjectScene.instantiate()
	target.setup("t", _catalog.get_ground_target("command_center"), Vector2(1000, 1000))
	var r: Dictionary = combat.request_attack(plane, target)
	plane.free()
	target.free()
	return r


func _test_weather_hit_modifier() -> void:
	var clear := _attack_with_weather("clear", 77.0)
	var cloudy := _attack_with_weather("cloudy", 77.0)
	_check("açık hava: hafif şansı %80, zar 77 = isabet", clear["hit_chance"] == 80.0 and clear["hit"], clear)
	_check("bulutlu: hafif şansı %75, zar 77 = ıska", cloudy["hit_chance"] == 75.0 and not cloudy["hit"], cloudy)
	var edge := _attack_with_weather("cloudy", 74.99)
	_check("bulutlu: zar 74.99 = isabet", edge["hit"], edge)


## Rastgele hava ve gün saati (KURALLAR §63): seed'den, ağırlıklı, tekrarlanabilir.
func _test_random_conditions() -> void:
	var Conditions := preload("res://scripts/systems/mission_conditions.gd")
	var ids := ["a", "b", "c"]
	var counts := {"a": 0, "b": 0, "c": 0}
	for seed_value in range(1, 3001):
		counts[Conditions.pick(ids, {"a": 3, "b": 1, "c": 0}, seed_value)] += 1
	_check("ağırlıklı seçim: sıfır ağırlık seçilmez, 3:1 oranı yaklaşık tutar", counts["c"] == 0
		and counts["a"] > counts["b"] * 2.4 and counts["a"] < counts["b"] * 3.8, counts)
	_check("aynı seed aynı seçim; ağırlık yoksa hepsi 1; boş liste boş metin", Conditions.pick(ids, {}, 42) == Conditions.pick(ids, {}, 42)
		and Conditions.pick([], {}, 1) == "" and Conditions.pick(ids, {"a": 0, "b": 0, "c": 0}, 5) == "a", null)
	var weather_ids: Array = _catalog.get_all_weather().map(func(w): return str(w["id"]))
	var seen := {}
	for seed_value in range(1, 200):
		seen[Conditions.pick_weather(_catalog, seed_value)] = true
	_check("rastgele hava: yalnızca katalogdaki havalar, hepsi çıkabilir", seen.keys().all(func(id): return weather_ids.has(id))
		and seen.size() == weather_ids.size(), seen.keys())
	_check("hazırlıkta hava rastgele gelir; ağırlıklar katalogdaki havalara aittir", _catalog.settings["briefing_weather_id"] == "random"
		and (_catalog.settings["weather_random_weights"] as Dictionary).keys().all(func(id): return weather_ids.has(id)), null)


func _test_texts() -> void:
	for key in ["hud.weather", "hud.time", "time.pause", "time.speed", "attack.paused", "briefing.weather"]:
		_check("metin anahtarı var: %s" % key, Texts.has_key(key), [])
	_check("süre biçimi", Texts.t("hud.time", [1, 5, 15, 0]) == "Süre 01:05 / 15:00", Texts.t("hud.time", [1, 5, 15, 0]))


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
