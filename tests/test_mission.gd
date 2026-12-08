extends SceneTree
## Enerji, görev sonucu (başarı/başarısızlık), puan ve sonuç ekranı testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_mission.gd

const FixedBalance := preload("res://tests/fixed_balance.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const MissionController := preload("res://scripts/systems/mission_controller.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const GameClock := preload("res://scripts/core/game_clock.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

## Oyuncunun arayüz seçimi (yeni/klasik) testi etkilemesin diye ayrı ayar dosyası.
const TEST_OPTIONS := "user://test_mission_options.json"
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")

var _failed := 0
var _total := 0
var _catalog: RefCounted
var _last_result: Dictionary = {}


func _init() -> void:
	SaveService.path = "user://test_save.json"   # gerçek kayda dokunma
	OptionsService.path = TEST_OPTIONS
	DirAccess.remove_absolute(TEST_OPTIONS)
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale("tr")
	_test_rules_values()
	FixedBalance.pin_energy(_catalog)
	_test_energy()
	_test_low_energy_return()
	_test_energy_depleted()
	_test_attack_while_moving()
	_test_flight()
	_test_success_and_score()
	_test_failures()
	_test_single_finish()
	_test_texts()
	await _test_results_screen_flow()
	print("\n%d test, %d başarısız" % [_total, _failed])
	DirAccess.remove_absolute(TEST_OPTIONS)
	quit(1 if _failed > 0 else 0)


func _make_aircraft(at := Vector2(1000, 1450)) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_01"), at, Vector2(2048, 2048), 60.0)
	return a


func _make_targets() -> Array:
	var targets: Array = []
	for id in ["depot", "command_center", "radar"]:
		var t: Node2D = GroundObjectScene.instantiate()
		t.setup("t_" + id, _catalog.get_ground_target(id), Vector2(900, 900))
		targets.append(t)
	return targets


func _new_controller(aircraft: Node2D, targets: Array, clock: RefCounted, loadout := {"light": 3}) -> RefCounted:
	var s: Dictionary = _catalog.settings
	var c := MissionController.new(aircraft, targets, clock, _catalog.get_mission("three_targets"), s["scoring"], loadout, {"seed": 5, "weather_id": "clear"})
	_last_result = {}
	c.finished.connect(func(r): _last_result = r)
	return c


func _new_clock() -> RefCounted:
	return GameClock.new(_catalog.settings["time_modes"], _catalog.settings["time_settings"])


func _test_rules_values() -> void:
	var s: Dictionary = _catalog.settings
	_check("süre sınırı 15 dk (900 sn), Girit 20 dk", _catalog.get_all_missions().all(func(m): return float(m["time_limit_seconds"]) == (1200.0 if m["map_id"] == "crete_01" else 900.0)), [])
	_check("puan: hedef 100, hayatta kalma 50, enerji 1", int(s["scoring"]["points_per_target"]) == 100 and int(s["scoring"]["survival_bonus"]) == 50 and int(s["scoring"]["points_per_energy"]) == 1, s["scoring"])
	var stats: Dictionary = _catalog.get_aircraft("uav_01")["game_stats"]
	_check("enerji 100, TB2 1200 sn uçar, eşik 20, ikmal 10 sn", float(stats["energy"]) == 100.0 and absf(100.0 / float(stats["energy_per_second"]) - 1200.0) < 1.0 and float(stats["service_seconds"]) == 10.0 and float(stats["low_energy_threshold"]) == 20.0, stats)


func _test_energy() -> void:
	var a := _make_aircraft()
	_check("başlangıç enerjisi 100", a.energy == 100.0 and a.max_energy == 100.0, a.energy)
	_check("başlangıçta üste", a.is_docked(), [])
	a.command_move(Vector2(1000, 1050))   # 400 birim
	for i in 100:
		a.tick(0.1)   # 10 sn x 40 = 400 birim
	_check("10 sn uçuş = 10 enerji", is_equal_approx(a.energy, 90.0), a.energy)
	_check("hedefte hazır, üste değil", a.state == a.State.READY and not a.is_docked(), a.state)
	# Hız çarpanından bağımsız: aynı yol, farklı adım büyüklüğü, aynı enerji
	var b := _make_aircraft()
	b.command_move(Vector2(1000, 1050))
	for i in 4:
		b.tick(2.5)
	_check("enerji adım büyüklüğünden bağımsız", is_equal_approx(b.energy, a.energy), [a.energy, b.energy])
	# Havada beklerken de enerji azalır; üste beklerken azalmaz
	for i in 50:
		a.tick(0.1)
	_check("havada beklerken enerji azalır", is_equal_approx(a.energy, 85.0), a.energy)
	var docked := _make_aircraft()
	for i in 50:
		docked.tick(0.1)
	_check("üste beklerken enerji azalmaz", docked.energy == 100.0 and not docked.is_airborne(), docked.energy)
	docked.free()
	# Üste inişte ikmal: enerji ve mühimmat dolar, harcanan sayaç korunur
	var landed := [0]
	a.serviced.connect(func(): landed[0] += 1)
	a.set_loadout({"light": 2})
	a.consume_ammo("light")
	a.consume_ammo("light")
	a.apply_damage(30)
	a.command_move(a.get_base_position())
	for i in 1200:
		a.tick(0.1)
		if a.state == a.State.SERVICING:
			break
	_check("üse inince ikmal başlar, henüz dolmaz", a.state == a.State.SERVICING and a.energy < a.max_energy and a.get_ammo("light") == 0, [a.state, a.energy])
	_check("ikmalde hareket reddedilir", not a.command_move(Vector2(500, 500)), [])
	for i in 99:
		a.tick(0.1)
	_check("ikmal 10 sn dolmadan bitmez", a.state == a.State.SERVICING and landed[0] == 0, a.get_service_remaining())
	a.tick(0.1)
	_check("10 sn sonunda hazır", a.state == a.State.READY, a.state)
	_check("inişte ikmal bir kez", landed[0] == 1, landed[0])
	_check("ikmal: enerji tam", a.energy == a.max_energy, a.energy)
	_check("ikmal: mühimmat tam", a.get_ammo("light") == 2, a.get_ammo("light"))
	_check("ikmal: can onarılmaz", a.hp == a.max_hp - 30, a.hp)
	_check("inişteki enerji kaydedilir", a.landing_energy > 15.0 and a.landing_energy < 70.0, a.landing_energy)
	_check("harcanan mühimmat korunur", a.get_used_ammo() == {"light": 2}, a.get_used_ammo())
	a.free()
	b.free()


func _test_low_energy_return() -> void:
	var a := _make_aircraft()
	var signals := [0]
	a.returning_started.connect(func(): signals[0] += 1)
	a.energy = 75.0
	a.command_move(Vector2(1000, 1050))
	var threshold := 0.0
	for i in 600:
		threshold = a.get_return_threshold()
		a.tick(0.1)
		if a.state == a.State.RETURNING:
			break
	_check("dönüş eşiği en az 20 enerji", threshold >= 20.0, threshold)
	_check("enerji dönüş eşiğine inince RETURNING", a.state == a.State.RETURNING and a.energy <= threshold, [a.state, a.energy, threshold])
	_check("otomatik dönüş sinyali bir kez", signals[0] == 1, signals[0])
	_check("üsse dönerken komut reddedilir", not a.command_move(Vector2(500, 500)), [])
	for i in 1200:
		a.tick(0.1)
		if a.is_docked() or a.is_disabled:
			break
	_check("üsse iner, düşmez", a.is_docked() and not a.is_disabled, [a.state, a.position])
	_check("inişte enerji 0'ın üstünde", a.landing_energy > 0.0, a.landing_energy)
	a.free()


func _test_energy_depleted() -> void:
	var a := _make_aircraft(Vector2(200, 200))
	a.energy = 1.25   # 1,25 sn uçuş = 50 birimlik yol
	a.command_move(Vector2(1000, 200))
	var disabled_count := [0]
	a.disabled.connect(func(): disabled_count[0] += 1)
	for i in 100:
		a.tick(0.1)
	_check("enerji bitince araç devre dışı", a.is_disabled and a.energy == 0.0 and a.disabled_reason == "energy", [a.energy, a.disabled_reason])
	_check("yalnızca enerjinin yettiği kadar gider (50 birim)", absf(a.position.y - 150.0) < 0.5 and is_equal_approx(a.position.x, 200.0), a.position)
	_check("devre dışı sinyali bir kez", disabled_count[0] == 1, disabled_count[0])
	var blocked := [""]
	a.move_blocked.connect(func(r): blocked[0] = r)
	a.command_move(Vector2(300, 300))
	_check("devre dışı araç komutu reddedilir ('disabled')", blocked[0] == "disabled", blocked[0])
	a.free()


## Hareket halinde ve üsse dönerken atış yapılabilir; atış hareketi durdurmaz. İkmalde atış reddedilir.
func _test_attack_while_moving() -> void:
	var combat := CombatSystem.new(_catalog, RandomService.new(7))
	var target: Node2D = _make_targets()[1]   # komuta tesisi, (900, 900)
	var a := _make_aircraft(Vector2(900, 1300))
	a.set_loadout({"light": 3})
	a.select_munition("light")
	a.command_move(Vector2(900, 900))
	for i in 60:
		a.tick(0.1)   # 240 birim: hedefe 160 kaldı, menzil içinde
	var r: Dictionary = combat.request_attack(a, target)
	_check("hareket halinde atış yapılır", a.state == a.State.MOVING and r["ok"], r)
	var y := a.position.y
	a.tick(0.1)
	_check("atış hareketi durdurmaz", a.state == a.State.MOVING and a.position.y < y, a.position)
	a.state = a.State.RETURNING
	r = combat.request_attack(a, target)
	_check("üsse dönerken atış yapılır", r["ok"], r)
	a.state = a.State.SERVICING
	r = combat.request_attack(a, target)
	_check("ikmalde atış reddedilir", not r["ok"] and r["reason"] == "servicing" and a.get_ammo("light") == 1, r)
	a.free()
	target.free()


## Uçuş davranışı (KURALLAR §25).
func _test_flight() -> void:
	var a := _make_aircraft()
	a.command_move(Vector2(1400, 1450))   # hedef tam doğuda
	for i in 20:
		a.tick(0.1)   # 80 birim: hâlâ kalkışta
	_check("kalkış pist doğrultusunda", is_equal_approx(a.position.x, 1000.0) and a.position.y < 1380.0 and a.phase == a.Phase.TAKEOFF, a.position)
	var biggest := 0.0
	var previous: float = a.rotation
	for i in 400:
		a.tick(0.1)
		biggest = maxf(biggest, absf(wrapf(a.rotation - previous, -PI, PI)))
		previous = a.rotation
		if a.phase == a.Phase.LOITER:
			break
	_check("dönüş hızı sınırlı (ani dönüş yok)", biggest <= deg_to_rad(35.0) * 0.1 + 0.001, rad_to_deg(biggest))
	_check("hedefe varınca bekleme dairesi", a.phase == a.Phase.LOITER and a.state == a.State.READY and a.position.distance_to(Vector2(1400, 1450)) < 10.0, a.position)
	var start: Vector2 = a.position
	var farthest := 0.0
	for i in 100:
		a.tick(0.1)
		farthest = maxf(farthest, a.position.distance_to(start))
	_check("havada durmaz, dar dairede bekler", a.get_current_speed() > 0.0 and farthest > 30.0 and farthest < 100.0, farthest)
	# Arkadaki noktaya: anında geri dönmez
	var behind: Vector2 = a.position - a.get_forward() * 200.0
	a.command_move(behind)
	var forward: Vector2 = a.get_forward()
	a.tick(0.5)
	_check("geri dönüş yay çizerek olur", a.get_forward().dot(forward) > 0.9, a.get_forward().dot(forward))
	a.command_move(a.get_base_position())
	for i in 900:
		a.tick(0.1)
		if a.is_docked():
			break
	_check("iniş pist doğrultusunda", a.is_docked() and is_equal_approx(a.rotation, 0.0) and a.position == a.get_base_position(), [a.position, a.rotation])
	_check("yerde hız 0", a.get_current_speed() == 0.0, [])
	a.free()


func _test_success_and_score() -> void:
	var a := _make_aircraft()
	a.set_loadout({"light": 3})
	var targets := _make_targets()
	var clock := _new_clock()
	var c := _new_controller(a, targets, clock)
	c.check()
	_check("başlangıçta görev sürüyor", c.status == c.Status.RUNNING, [])
	_check("hedef ilerlemesi 0/3", c.get_objective_progress() == Vector2i(0, 3), c.get_objective_progress())
	a.command_move(Vector2(1000, 1100))
	for i in 100:
		a.tick(0.1)
	_check("araç üsten uzakta, hedefler sürüyor: görev devam", c.status == c.Status.RUNNING and not a.is_docked(), [])
	for t in targets:
		t.apply_damage(1000)
	c.check()
	c.check()
	_check("hedefler bitti ama araç üste varmadı: görev devam", c.status == c.Status.RUNNING and c.all_objectives_done(), [])
	a.select_munition("light")
	a.command_move(Vector2(1000, 1450))
	for i in 1200:
		a.tick(0.1)
		c.check()
		if c.status != c.Status.RUNNING:
			break
	_check("hedefler bitti ve araç üste döndü: BAŞARI", c.status == c.Status.COMPLETED and _last_result["success"], _last_result)
	_check("neden: objectives_done", _last_result["reason"] == "objectives_done", _last_result.get("reason"))
	var energy_left := int(a.landing_energy)
	var expected := 3 * 100 + 50 + energy_left * 1
	_check("puan = 3×100 + 50 + kalan enerji (%d)" % expected, _last_result["score"] == expected, _last_result["score"])
	_check("sonuç: devre dışı hedef 3/3", _last_result["targets_down"] == 3 and _last_result["targets_total"] == 3, [])
	_check("sonuç: hiç mühimmat kullanılmadı", _last_result["munitions_used"].is_empty(), _last_result["munitions_used"])
	_check("sonuç: seed ve hava kaydı", _last_result["seed"] == 5 and _last_result["weather_id"] == "clear", [])
	a.free()
	for t in targets:
		t.free()


func _test_failures() -> void:
	# Araç düştü (can 0)
	var a := _make_aircraft()
	var targets := _make_targets()
	var c := _new_controller(a, targets, _new_clock())
	a.apply_damage(1000)
	c.check()
	_check("can 0: BAŞARISIZ (aircraft_lost)", c.status == c.Status.FAILED and _last_result["reason"] == "aircraft_lost" and _last_result["score"] == 0, _last_result)
	a.free()
	# Enerji bitti
	var b := _make_aircraft(Vector2(200, 200))
	b.energy = 1.0
	var c2 := _new_controller(b, targets, _new_clock())
	b.command_move(Vector2(1000, 200))
	for i in 50:
		b.tick(0.1)
	c2.check()
	_check("enerji 0: BAŞARISIZ (energy_depleted)", c2.status == c2.Status.FAILED and _last_result["reason"] == "energy_depleted", _last_result)
	b.free()
	# Süre doldu
	var d := _make_aircraft()
	var clock := _new_clock()
	var c3 := _new_controller(d, targets, clock)
	clock.steps(0.5)
	c3.check()
	_check("süre dolmadan görev sürer", c3.status == c3.Status.RUNNING, [])
	clock.elapsed = 899.9
	c3.check()
	_check("899.9 sn: hâlâ sürer", c3.status == c3.Status.RUNNING, [])
	clock.elapsed = 900.0
	c3.check()
	_check("900 sn: BAŞARISIZ (time_up)", c3.status == c3.Status.FAILED and _last_result["reason"] == "time_up" and _last_result["score"] == 0, _last_result)
	d.free()
	# Terk
	var e := _make_aircraft()
	var c4 := _new_controller(e, targets, _new_clock())
	c4.abandon()
	_check("terk: BAŞARISIZ (abandoned)", c4.status == c4.Status.FAILED and _last_result["reason"] == "abandoned", _last_result)
	e.free()
	# Süre sınırında üste varış başarı sayılır (başarı kontrolü süre kontrolünden önce)
	var f := _make_aircraft()
	var clock2 := _new_clock()
	var c5 := _new_controller(f, targets, clock2)
	for t in targets:
		t.apply_damage(1000)
	clock2.elapsed = 900.0
	c5.check()
	_check("hedefler bitmiş, araç üstte, süre tam dolduğunda: BAŞARI", c5.status == c5.Status.COMPLETED, _last_result)
	f.free()
	for t in targets:
		t.free()


func _test_single_finish() -> void:
	var a := _make_aircraft()
	var targets := _make_targets()
	var count := [0]
	var c := _new_controller(a, targets, _new_clock())
	c.finished.connect(func(_r): count[0] += 1)
	a.apply_damage(1000)
	c.check()
	c.check()
	c.abandon()
	_check("görev bitişi yalnızca bir kez bildirilir", count[0] == 1, count[0])
	a.free()
	for t in targets:
		t.free()
	# Kullanılan mühimmat sonuçta görünür
	var b := _make_aircraft()
	b.set_loadout({"light": 2, "standard": 1})
	b.consume_ammo("light")
	b.consume_ammo("standard")
	var t2 := _make_targets()
	var c2 := _new_controller(b, t2, _new_clock(), {"light": 2, "standard": 1})
	c2.abandon()
	_check("kullanılan ekipman: 1 hafif, 1 standart", _last_result["munitions_used"] == {"light": 1, "standard": 1}, _last_result["munitions_used"])
	b.free()
	for t in t2:
		t.free()


func _test_texts() -> void:
	var keys := ["result.success", "result.failed", "result.time", "result.hp", "result.energy", "result.targets",
		"result.munitions", "result.munition_row", "result.none_used", "result.score", "result.seed", "result.retry",
		"result.to_prep", "result.to_menu", "result.to_base", "hud.abandon", "hud.abandon_confirm", "hud.objectives", "objectives.done",
		"aircraft.returning", "move.blocked_returning", "move.blocked_disabled", "state.returning"]
	for reason in ["objectives_done", "aircraft_lost", "energy_depleted", "time_up", "abandoned"]:
		keys.append("result.reason." + reason)
	for key in keys:
		_check("metin anahtarı var: %s" % key, Texts.has_key(key), [])


## Görev sahnesi uçtan uca: görev biter → sonuç ekranı → tekrar dene → yeni görev.
func _test_results_screen_flow() -> void:
	var menu: Control = load(SceneFlow.MENU_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	SceneFlow.start_mission(self, _catalog, {"light": 2}, "cloudy")
	await process_frame
	await process_frame
	var mission: Node = current_scene
	_check("görev sahnesi açıldı", mission.name == "MissionScene", mission.name)
	mission._controller.abandon()
	await process_frame
	await process_frame
	await process_frame
	var screen: Node = current_scene
	_check("görev bitince sonuç ekranı açılır", screen.name == "ResultsScreen", screen.name)
	_check("sonuç ekranı: terk edildi, başarısız", screen.result["success"] == false and screen.result["reason"] == "abandoned", screen.result)
	_check("sonuç ekranı görev bilgisini taşır", screen.loadout == {"light": 2} and screen.weather_id == "cloudy", [screen.loadout, screen.weather_id])
	SceneFlow.start_mission(self, screen.catalog, screen.loadout, screen.weather_id)
	await process_frame
	await process_frame
	await process_frame
	_check("tekrar dene: yeni görev, aynı yükleme ve hava", current_scene.name == "MissionScene" and current_scene._aircraft.get_ammo("light") == 2 and current_scene.weather_id == "cloudy", [])
	_check("tekrar dene: görev yeniden başladı (süre ~0, araç sağlam)", current_scene._clock.elapsed < 1.0 and current_scene._aircraft.hp == 100, current_scene._clock.elapsed)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
