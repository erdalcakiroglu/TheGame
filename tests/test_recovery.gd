extends SceneTree
## Valkyrie: rampadan roketli kalkış, paraşütle iniş ve toplama (KURALLAR §70). Çalıştırma:
##   godot --headless --path . --script tests/test_recovery.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const AircraftCatalog := preload("res://scripts/view3d/aircraft/catalog.gd")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")

const BASE := Vector2(1024, 1450)
const STEP := 0.05

var _failed := 0
var _total := 0
var _catalog: RefCounted


## Düz arazi: her yerde aynı yükseklik.
class FlatTerrain extends RefCounted:
	func get_surface(_point: Vector2) -> float:
		return 9.0


func _init() -> void:
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	_test_values()
	_test_launch()
	_test_landing_everywhere()
	_test_descent_and_collection()
	_test_commands()
	_test_return_energy()
	_test_save()
	_test_altitude()
	_test_other_aircraft()
	_test_model()
	_test_view()
	_test_display()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _valkyrie(heading := 0.0) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_valkyrie"), BASE, Vector2(2048, 2048), 60.0)
	a.set_runway(heading, 360.0, 126.0)
	var zone: Dictionary = _catalog.get_map("island_01")["recovery_zone"]
	a.set_recovery_zone(float(zone["side"]), float(zone["radius"]))
	return a


## Uçağı koşul sağlanana ya da süre dolana kadar uçurur; geçen oyun süresini döndürür.
func _run(a: Node2D, until: Callable, seconds: float) -> float:
	var t := 0.0
	while t < seconds and not until.call():
		a.tick(STEP)
		t += STEP
	return t


func _test_values() -> void:
	var data: Dictionary = _catalog.get_aircraft("uav_valkyrie")
	var stats: Dictionary = data["game_stats"]
	_check("Valkyrie: hız 87, 715 sn uçuş, can 70, 6 yuva, radar izi 0,4, fiyat 1000",
		float(stats["move_speed"]) == 87.0 and absf(100.0 / float(stats["energy_per_second"]) - 715.0) < 1.0
		and int(stats["hp"]) == 70 and int(stats["equipment_slots"]) == 6 and float(stats["radar_signature"]) == 0.4
		and int(data["price"]) == 1000, stats)
	_check("Valkyrie: tavan 13.700 m, mühimmat GBU-39, tarama 260 / kamera 600",
		int(data["altitude"]["ceiling_m"]) == 13700 and data["equipment_ids"] == ["gbu39"]
		and int(data["sensors"]["scan_radius"]) == 260 and int(data["sensors"]["camera_range"]) == 600, data["altitude"])
	_check("roket 2,5 sn; paraşüt 8 sn; toplama 20 sn", float(data["launch"]["boost_seconds"]) == 2.5
		and float(data["recovery"]["descent_seconds"]) == 8.0 and float(data["recovery"]["collect_seconds"]) == 20.0, data["recovery"])
	var zones_ok := true
	for map_id in ["island_01", "border_01"]:
		var map: Dictionary = _catalog.get_map(map_id)
		zones_ok = zones_ok and float(map["recovery_zone"]["side"]) == 150.0 and float(map["recovery_zone"]["radius"]) == 35.0
	_check("her haritada toplama alanı: pistin 150 birim solunda, 35 birim yarıçap", zones_ok, [])
	var others: Array = _catalog.get_all_aircraft().filter(func(a): return a["id"] != "uav_valkyrie" and (a.has("launch") or a.has("recovery")))
	_check("rampa ve paraşüt yalnız Valkyrie'de", others.is_empty(), others.map(func(a): return a["id"]))


func _test_launch() -> void:
	var a := _valkyrie()
	var fired := [0]
	a.launched.connect(func(): fired[0] += 1)
	_check("toplama alanı pistin solunda (kuzey pistte batı)", a.get_recovery_point().is_equal_approx(BASE + Vector2(-150, 0)), a.get_recovery_point())
	a.command_move(BASE + Vector2(600, -900))
	_check("ilk komutta roket ateşlenir, uçak rampadan kalkar", fired[0] == 1 and a.phase == a.Phase.TAKEOFF and a.get_airspeed() == 0.0, a.phase)
	a.tick(1.25)
	var half: float = a.get_airspeed()
	_check("roketin yarısında yarı hız", absf(half - 87.0 / 2.0) < 1.0, half)
	_check("kalkış pist yönünde (kuzey), yana sapmadan", absf(a.position.x - BASE.x) < 0.01 and a.position.y < BASE.y, a.position)
	a.tick(1.30)
	_check("2,5 sn sonra seyir hızında", a.get_airspeed() == 87.0 or a.phase != a.Phase.TAKEOFF, a.get_airspeed())
	var gone := BASE.distance_to(a.position)
	_check("roket bitene kadar ~109 birim yol (durgun hâlden ivmeli)", absf(gone - (0.5 * 87.0 * 2.5 + 87.0 * 0.05)) < 4.0, gone)


## Sekiz yönden, üç rüzgârla ve iki pist yönünde üsse dönüş: uçak hep toplama alanına iner.
func _test_landing_everywhere() -> void:
	var misses: Array = []
	var slowest := 0.0
	for heading in [0.0, 90.0]:
		for wind in [[0.0, 0.0], [24.0, 315.0], [32.0, 225.0]]:
			for k in 8:
				var a := _valkyrie(heading)
				a.set_wind(wind[0], wind[1], 0.005, 0.5)
				var start := BASE + Vector2.UP.rotated(TAU * k / 8.0) * 560.0
				a.command_move(start)
				_run(a, func(): return a.phase == a.Phase.LOITER, 60.0)
				var opened := [false]
				a.parachute_opened.connect(func(): opened[0] = true)
				a.command_move(a.get_recovery_point())
				var took := _run(a, func(): return a.is_docked(), 200.0)
				slowest = maxf(slowest, took)
				var off: float = a.position.distance_to(a.get_recovery_point())
				if not a.is_docked() or not opened[0] or off > a.get_recovery_radius():
					misses.append([heading, wind, k, a.phase, off])
	_check("her yön, rüzgâr ve pistte paraşütle toplama alanının içine iner", misses.is_empty(), misses)
	_check("dönüşler sonsuz dolaşmaz (en uzunu 200 sn altında)", slowest < 200.0, slowest)


func _test_descent_and_collection() -> void:
	var a := _valkyrie()
	a.set_wind(24.0, 315.0, 0.005, 0.5)
	a.command_move(BASE + Vector2(400, -600))
	_run(a, func(): return a.phase == a.Phase.LOITER, 60.0)
	a.command_move(a.get_recovery_point())
	_run(a, func(): return a.phase == a.Phase.DESCENT, 200.0)
	_check("paraşüt açılınca alçalma başlar", a.phase == a.Phase.DESCENT and a.get_descent_ratio() < 0.02, a.get_descent_ratio())
	var energy: float = a.energy
	var landed := [-1.0]
	a.recovery_started.connect(func(seconds: float): landed[0] = seconds)
	var started: float = a.get_descent_ratio() * 8.0   # açılış, son adımın içinde oldu
	var took := _run(a, func(): return a.is_docked(), 20.0) + started
	_check("paraşütle iniş 8 sn sürer, enerji harcanmaz", absf(took - 8.0) <= STEP * 1.5 and a.energy == energy, [took, energy, a.energy])
	_check("yere değince iniş sayılır: üste, ikmalde, toplanıyor", a.is_docked() and a.state == a.State.SERVICING
		and a.is_collecting() and landed[0] == 20.0 and not a.is_returning_to_base(), [a.state, landed[0]])
	_check("görev sonu koşulu yere değer değmez sağlanır (üste ve ikmalde)",
		a.is_docked() and (a.state == a.State.READY or a.state == a.State.SERVICING), a.state)
	_check("kalan süre: 20 sn toplama + 10 sn ikmal", absf(a.get_service_remaining() - 30.0) < 0.01, a.get_service_remaining())
	_check("toplanırken uçak ve mühimmat değiştirilemez", not a.can_visit_hangar(), [])
	var landing_spot: Vector2 = a.position
	_check("uçak toplanana kadar alanda yatar", landing_spot.distance_to(a.get_recovery_point()) <= a.get_recovery_radius(), landing_spot)
	a.tick(10.0)
	_check("toplamanın yarısında yerinde", a.position == landing_spot and a.is_collecting(), a.position)
	var back := [false]
	a.recovered.connect(func(): back[0] = true)
	a.tick(10.0)
	_check("toplama bitince uçak rampayla üs noktasına gelir, ikmal başlar", back[0] and a.position == BASE
		and is_equal_approx(a.rotation, 0.0) and not a.is_collecting() and a.state == a.State.SERVICING
		and absf(a.get_service_remaining() - 10.0) < 0.01, [a.position, a.get_service_remaining()])
	_check("ikmalde hangar ziyareti yine açılır", a.can_visit_hangar(), [])
	a.tick(10.0)
	_check("ikmal sonunda hazır, tam enerji", a.state == a.State.READY and a.energy == a.max_energy, [a.state, a.energy])
	a.command_move(BASE + Vector2(0, -800))
	_check("yeniden rampadan kalkar", a.phase == a.Phase.TAKEOFF and a.get_airspeed() == 0.0, a.phase)


func _test_commands() -> void:
	var a := _valkyrie()
	_check("toplama alanına verilen komut üsse dönüştür", a.is_base_point(a.get_recovery_point() + Vector2(20, 0)), [])
	_check("alanın dışı değildir", not a.is_base_point(a.get_recovery_point() + Vector2(0, 80)), [])
	a.command_move(BASE + Vector2(0, -700))
	_run(a, func(): return a.phase == a.Phase.LOITER, 60.0)
	a.command_move(a.get_recovery_point())
	_check("üsse dönüş: pist yerine toplama alanına", a.is_returning_to_base() and a.phase == a.Phase.APPROACH, a.phase)
	_run(a, func(): return a.phase == a.Phase.DESCENT, 200.0)
	var reason := [""]
	a.move_blocked.connect(func(r: String): reason[0] = r)
	_check("paraşütteyken komut verilemez, elle yönlendirilemez",
		not a.command_move(BASE + Vector2(300, -300)) and reason[0] == "parachute" and not a.can_steer(), reason[0])
	_run(a, func(): return a.is_docked(), 20.0)
	reason[0] = ""
	_check("toplanırken komut verilemez", not a.command_move(BASE + Vector2(300, -300)) and reason[0] == "servicing", reason[0])


func _test_return_energy() -> void:
	var a := _valkyrie()
	a.command_move(BASE + Vector2(0, -1200))
	_run(a, func(): return a.phase == a.Phase.LOITER, 60.0)
	var path: float = a.position.distance_to(a.get_recovery_point()) + TAU * 87.0 / deg_to_rad(50.0)
	var slow := minf(path, 450.0)
	var expected := ((path - slow) / 87.0 + slow / ((87.0 + 34.0) / 2.0)) * 0.13986
	_check("dönüş enerjisi doğrudan toplama alanına olan yolla hesaplanır", absf(a.get_return_energy() - expected) < 0.01,
		[a.get_return_energy(), expected])
	# Enerjisi azalan Valkyrie kendiliğinden döner ve paraşütle iner, düşmez.
	a.energy = a.get_return_threshold() + 0.5
	var took := _run(a, func(): return a.is_docked() or a.is_disabled, 300.0)
	_check("otomatik dönüşte paraşütle iner, düşmez", a.is_docked() and not a.is_disabled
		and a.position.distance_to(a.get_recovery_point()) <= a.get_recovery_radius(), [took, a.phase, a.energy])


func _test_save() -> void:
	for moment in ["descent", "collect"]:
		var a := _valkyrie()
		a.set_wind(32.0, 225.0, 0.005, 0.5)
		a.command_move(BASE + Vector2(500, -500))
		_run(a, func(): return a.phase == a.Phase.LOITER, 60.0)
		a.command_move(a.get_recovery_point())
		_run(a, func(): return a.phase == a.Phase.DESCENT, 200.0)
		a.tick(3.0)
		if moment == "collect":
			_run(a, func(): return a.is_docked(), 20.0)
			a.tick(7.0)
		var b := _valkyrie()
		b.set_wind(32.0, 225.0, 0.005, 0.5)
		b.from_save(JSON.parse_string(JSON.stringify(a.to_save())))
		for i in 600:
			a.tick(STEP)
			b.tick(STEP)
		_check("kayıttan açılan uçak aynı yolu izler (%s)" % moment, a.position.is_equal_approx(b.position)
			and a.state == b.state and absf(a.get_service_remaining() - b.get_service_remaining()) < 0.001,
			[a.position, b.position, a.state, b.state])
	# Eski kayıtta paraşüt alanları yoktur: açılır, toplama yok sayılır.
	var c := _valkyrie()
	var old: Dictionary = c.to_save()
	for key in ["phase_time", "collect_left", "descent_from", "descent_velocity", "descent_fix"]:
		old.erase(key)
	c.from_save(old)
	_check("eski kayıt açılır", c.is_docked() and not c.is_collecting(), [])


func _test_altitude() -> void:
	var a := _valkyrie()
	var limits: Dictionary = _catalog.get_aircraft("uav_valkyrie")["altitude"]
	var altitude := AltitudeSystem.new(a, FlatTerrain.new(), AltitudeSystem.for_aircraft(ViewSettings.read(), limits), 0.5)
	var ground: float = altitude.altitude
	a.command_move(BASE + Vector2(0, -900))
	var climbed := 0.0
	var t := 0.0
	while a.phase != a.Phase.LOITER and t < 60.0:
		a.tick(STEP)
		altitude.tick(STEP)
		t += STEP
		if a.phase == a.Phase.TAKEOFF:
			climbed = maxf(climbed, altitude.altitude - ground)
	_check("rampadan kalkışta pist üstünde tırmanır", climbed > 20.0, climbed)
	altitude.set_level(3)
	for i in 400:
		a.tick(STEP)
		altitude.tick(STEP)
	a.command_move(a.get_recovery_point())
	var opened_at := -1.0
	var lowest := INF
	var was_descending := false
	var steady := true
	var last := altitude.altitude
	t = 0.0
	while not a.is_docked() and t < 300.0:
		a.tick(STEP)
		altitude.tick(STEP)
		t += STEP
		if a.phase == a.Phase.DESCENT:
			if opened_at < 0.0:
				opened_at = altitude.altitude - ground
			steady = steady and altitude.altitude <= last + 0.001
			was_descending = true
		last = altitude.altitude
		lowest = minf(lowest, altitude.altitude)
	_check("yüksekten dönen uçak paraşütü yaklaşma yüksekliğinde açar", opened_at > 0.0 and opened_at <= 70.0 + 1.0, opened_at)
	_check("paraşütte hep alçalır, yere değer", was_descending and steady and absf(altitude.altitude - ground) < 0.01, [altitude.altitude, ground])
	_check("yere inince başlangıç kademesine döner", altitude.level == 1, altitude.level)


func _test_other_aircraft() -> void:
	var a: Node2D = AircraftScene.instantiate()
	a.setup(_catalog.get_aircraft("uav_tb2"), BASE, Vector2(2048, 2048), 60.0)
	a.set_runway(0.0, 360.0, 126.0)
	a.set_recovery_zone(150.0, 35.0)
	_check("diğer uçaklar pistten kalkar ve piste iner", not a.uses_recovery() and not a.uses_launcher()
		and not a.is_base_point(a.get_recovery_point()), [])
	a.command_move(BASE + Vector2(0, -600))
	_check("diğer uçak kalkışta hemen seyir hızında", a.get_airspeed() == 40.0, a.get_airspeed())


func _test_model() -> void:
	var model: Node3D = AircraftCatalog.build("uav_valkyrie", "Valkyrie")
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	_check("Valkyrie modeli kurulur: düz karın, takım yok (boş Gear düğümü), dört kumanda yüzeyi, dört ışık", meshes.size() > 40
		and is_equal_approx(float(model.get_meta("ground_height")), 0.44) and model.get_node("Gear").get_child_count() == 0
		and model.get_meta("controls").size() == 4 and model.get_meta("lights").size() == 4
		and model.find_children("Station*", "Node3D", true, false).is_empty(), meshes.size())
	model.free()


## Görünüm (2.0 Valkyrie-2..3): rampa, roket alevi ve güçlendirici, paraşüt, hava yastıkları, serili paraşüt.
func _test_view() -> void:
	var a := _valkyrie()
	a.set_wind(24.0, 315.0, 0.005, 0.5)
	var view: Node3D = AircraftView.new()
	view.motion = ViewSettings.read()["aircraft_motion"]
	view.ground_height = func(_point: Vector2) -> float: return 9.0
	view.wind_to = Vector2(1, 0)
	view.setup(a, "uav_valkyrie", "Valkyrie", 2.5)
	var parked: float = 9.0 + view.rest   # yerdeki duruşun yüksekliği
	var seat := 9.0 + 2.05 * 2.5          # rampada gövde merkezi
	view.update(parked, 0.0)
	var launcher: Node3D = view._launcher
	_check("rampada: römork uçağın altında, gövde ray üstünde, burun 12° kalkık, güçlendirici takılı, alev sönük",
		launcher != null and launcher.visible and launcher.transform.origin.is_equal_approx(Vector3(BASE.x, 9.0, BASE.y))
		and absf(view.position.y - seat) < 0.01 and absf(view.rotation.x - deg_to_rad(12.0)) < 0.001
		and view._booster.visible and not view.is_boosting() and not view._parachute.visible and not view._airbags.visible,
		[view.position, view.rotation, launcher.transform.origin if launcher != null else null])
	a.command_move(BASE + Vector2(0, -800))
	a.tick(0.5)
	view.update(parked + 2.0, 0.5)
	_check("kalkışta roket alevi yanar, römork üs noktasında kalır, uçak ray eğimiyle yükselir",
		view.is_boosting() and launcher.transform.origin.is_equal_approx(Vector3(BASE.x, 9.0, BASE.y))
		and view.position.y > seat and view._pitch >= deg_to_rad(12.0) - 0.001, [view.position.y, view._pitch])
	_run(a, func(): return a.get_boost_ratio() >= 1.0, 5.0)
	view.update(parked + 40.0, 0.1)
	_check("yanma bitince güçlendirici bırakılır ve düşer, alev söner", not view._booster.visible and not view.is_boosting()
		and view._spent != null and not view._spent.get_node_or_null("Flame"), view._spent)
	for i in 30:
		view.update(parked + 40.0, 0.1)
	_check("bırakılan güçlendirici yere düşüp kalır, sonra kaybolur", view._spent != null and view._spent_motion["landed"]
		and absf(view._spent.position.y - 9.4) < 0.01, view._spent_motion)
	for i in 60:
		view.update(parked + 40.0, 0.1)
	_check("yerdeki güçlendirici süre dolunca silinir", view._spent == null, [])
	_run(a, func(): return a.phase == a.Phase.LOITER, 60.0)
	a.command_move(a.get_recovery_point())
	_run(a, func(): return a.phase == a.Phase.DESCENT, 200.0)
	view.update(parked + 60.0, 0.1)
	var early: Vector3 = view._parachute.scale
	_check("paraşüt açılınca görünür, gölgelik küçük başlar; jet izi söner", view._parachute.visible and early.x < 0.2
		and not view._exhaust.visible, early)
	for i in 20:
		view.update(parked + 50.0, 0.1)
	_check("gölgelik iki saniyede tam açılır", view._parachute.scale.x > 0.95 and view._parachute.scale.y == 1.0, view._parachute.scale)
	_run(a, func(): return a.get_descent_ratio() > 0.7, 10.0)
	view.update(parked + 10.0, 0.1)
	_check("yere yaklaşırken hava yastıkları şişer, uçak düz asılı", view._airbags.visible and view._airbags.scale.y > 0.99
		and absf(view._bank) < 0.2, [view._airbags.scale, view._bank])
	_run(a, func(): return a.is_collecting(), 10.0)
	view.update(parked, 0.1)
	var laid: Node3D = view._laid_canopy
	_check("toplamada: uçak yastıkların üstünde yatar, paraşüt rüzgâr altına serili, römork üs noktasında",
		not view._parachute.visible and laid.visible and laid.transform.origin.x > a.position.x + 20.0
		and absf(view.position.y - (parked + view._bag_lift)) < 0.01 and view._bag_lift > 0.0
		and launcher.transform.origin.is_equal_approx(Vector3(BASE.x, 9.0, BASE.y)) and not view._booster.visible,
		[laid.transform.origin, view.position, a.position])
	a.tick(20.0)
	view.update(parked, 0.1)
	_check("toplama bitince uçak yeni güçlendiriciyle rampada, serili paraşüt ve yastıklar kalkar", not a.is_collecting()
		and absf(view.position.y - seat) < 0.01 and view._booster.visible and not laid.visible and not view._airbags.visible
		and Vector2(view.position.x, view.position.z) == BASE, view.position)
	view.rebuild("uav_tb2", "X", 2.5)
	_check("pistten kalkan uçağa geçince rampa ve paraşüt donanımı kalkar", view._launcher == null and view._parachute == null
		and launcher.is_queued_for_deletion(), [])
	view.free()
	a.free()


## Hangar ve önizleme: Valkyrie römorkun üstünde burnu kalkık; diğer uçaklar değişmez.
func _test_display() -> void:
	var display: Node3D = AircraftCatalog.build_display("uav_valkyrie", "Valkyrie")
	var body: Node3D = display.get_child(1)
	_check("Valkyrie hangarda rampa römorkunun üstünde, burnu kalkık, güçlendirici takılı", display.get_node_or_null("Launcher") != null
		and float(display.get_meta("ground_height")) == 0.0 and is_equal_approx(body.position.y, 2.05)
		and is_equal_approx(body.rotation.x, deg_to_rad(12.0)) and body.get_node("Booster").visible, body.position)
	display.free()
	var other: Node3D = AircraftCatalog.build_display("uav_tb2", "TB2")
	_check("diğer uçaklar hangarda kendi takımı üstünde", other.get_node_or_null("Gear") != null
		and other.get_node_or_null("Launcher") == null, [])
	other.free()


func _check(name: String, ok: bool, info: Variant) -> void:
	_total += 1
	if ok:
		print("  ok  ", name)
	else:
		_failed += 1
		print("  FAIL ", name, "  ", info)
