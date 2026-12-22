extends SceneTree
## Bırakma zarfı ve gerçek irtifa (KURALLAR §122).

const ReleaseEnvelope := preload("res://scripts/systems/release_envelope.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	var view: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/view3d.json"))
	var rules: Dictionary = view["release"]
	var glide := {"type": "glide", "speed_ms": 180, "glide_ratio": 2.0}
	var rocket := {"type": "rocket", "speed_ms": 400}

	_check("süzülen: menzil yükseklikle orantılı", is_equal_approx(ReleaseEnvelope.reach_km(15.0, glide, 1000.0, rules), 2.0)
		and is_equal_approx(ReleaseEnvelope.reach_km(15.0, glide, 3000.0, rules), 6.0), ReleaseEnvelope.reach_km(15.0, glide, 3000.0, rules))
	var high := ReleaseEnvelope.reach_km(15.0, glide, 12200.0, rules)
	_check("süzülen: yatay uzaklık yayımlanan azamiyi aşmaz; azamisi irtifadan kısa olan da atılır",
		is_equal_approx(high, 15.0) and is_equal_approx(ReleaseEnvelope.reach_km(5.0, glide, 6100.0, rules), 5.0), high)
	_check("süzülen: hedefin altından veya hizasından atılamaz", ReleaseEnvelope.reach_km(15.0, glide, 0.0, rules) == 0.0
		and ReleaseEnvelope.reach_km(15.0, glide, -500.0, rules) == 0.0, null)
	var low := ReleaseEnvelope.reach_km(8.0, rocket, 0.0, rules)
	var up := ReleaseEnvelope.reach_km(8.0, rocket, 6000.0, rules)
	_check("motorlu: alçakta azaminin payı, yüksekte eğik menzilden yatay erişim", is_equal_approx(low, 8.0 * float(rules["rocket_low_factor"]))
		and is_equal_approx(up, sqrt(64.0 - 36.0)), [low, up])
	var near := ReleaseEnvelope.seconds(3000.0, 0.0, glide, rules)
	var slant := ReleaseEnvelope.seconds(3000.0, 4000.0, glide, rules)
	_check("uçuş süresi eğik mesafeden, sıkıştırılmış zamanla", is_equal_approx(slant, 5000.0 / 180.0 / float(rules["time_compression"]))
		and slant > near, [near, slant])

	var limits := {"mid_height": 140, "high_height": 360, "ceiling_m": 6100}
	var real: Dictionary = AltitudeSystem.for_aircraft(view, limits, 10.0)
	var old: Dictionary = AltitudeSystem.for_aircraft(view, limits)
	_check("gerçek ölçekli haritada kademe yüksekliği göstergedeki metreyle aynı",
		real["altitudes"].map(func(e): return float(e["height"])) == [50.0, 100.0, 305.0, 610.0], real["altitudes"])
	_check("eski haritada kademeler değişmez", float(old["altitudes"][3]["height"]) == 360.0 and float(old["altitudes"][1]["height"]) == 60.0 and float(old["altitudes"][0]["height"]) == 30.0, old["altitudes"])

	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	var missing: Array = []
	var munitions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/munitions.json"))["munitions"]
	for item in munitions:
		if not catalog.get_munition(item["id"]).has("flight"):
			missing.append(item["id"])
	_check("her mühimmatın uçuş verisi var", missing.is_empty(), missing)

	await _girit()
	await _briefing(catalog)
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Girit'te TB2 + MAM-L: menzil irtifayla değişir, alçakta uzaktaki hedefe atılamaz, uçuş süresi eğik mesafeden.
func _girit() -> void:
	load("res://scripts/core/save_service.gd").path = "user://release_save.json"
	load("res://scripts/core/options_service.gd").path = "user://release_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://release_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://release_save.json")
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	load("res://scripts/core/save_service.gd").load_or_create(catalog)
	load("res://scripts/core/scene_flow.gd").start_mission(self, catalog, {"light": 2, "standard": 1}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null:
		_check("Girit Harekâtı sahnesi açılır", false, null)
		return
	for i in 5:
		await process_frame
	var aircraft: Node2D = scene._aircraft
	var combat: RefCounted = scene._combat
	var target: Node2D = scene._find_ground_object("kastelli_f16")
	aircraft.position = target.position + Vector2(500, 0)
	aircraft.command_move(target.position)
	aircraft.select_munition("standard")
	scene.altitude.set_level(3)
	var reaches := []
	for height in [100.0, 305.0, 610.0]:
		scene.altitude.altitude = height
		reaches.append(combat.get_reach("standard", target) * scene._unit_m / 1000.0)
	var ground_m: float = scene.terrain.get_surface(target.position) * scene._unit_m
	_check("MAM-L menzili (km) yükseklikle artar: 2 × hedeften yükseklik", absf(reaches[0] - 2.0 * (1000.0 - ground_m) / 1000.0) < 0.05
		and reaches[1] > reaches[0] * 2.0 and reaches[2] > reaches[1] and reaches[2] <= 15.0, [reaches, ground_m])
	scene.altitude.altitude = 100.0
	_check("alçaktan 5 km'ye atılamaz", combat.range_reason(aircraft, target) == "out_of_range", combat.range_reason(aircraft, target))
	scene.altitude.altitude = ground_m / scene._unit_m + 20.0
	_check("asgari menzilin bile altında erişim: irtifa yetersiz", combat.range_reason(aircraft, target) == "too_low",
		combat.range_reason(aircraft, target))
	scene.altitude.altitude = 610.0
	combat.hit_modifier = 100.0
	var shot: Dictionary = combat.request_attack(aircraft, target)
	var expected := Vector2(500.0 * scene._unit_m, 6100.0 - ground_m).length() / 180.0 / 8.0
	_check("yüksekten atış: uçuş süresi eğik mesafe / hız", shot["ok"] and absf(float(shot["flight_seconds"]) - expected) < 0.2,
		[shot["ok"], shot["reason"], shot.get("flight_seconds"), expected])
	sortie.delete()
	DirAccess.remove_absolute("user://release_save.json")
	DirAccess.remove_absolute("user://release_options.json")


## Görev hazırlığı: Girit kartında TB2'nin alçak–yüksek erişimi.
func _briefing(catalog: RefCounted) -> void:
	var flow = load("res://scripts/core/scene_flow.gd")
	load("res://scripts/core/save_service.gd").load_or_create(catalog)
	var screen: Control = load(flow.BRIEFING_PATH).instantiate()
	screen.mission_id = "girit_strike"
	screen.aircraft_uid = "ac_1"
	root.add_child(screen)
	for i in 3:
		await process_frame
	screen.mission_id = "girit_strike"   # yeni kayıtta kilitli: kart için doğrudan seçilir
	screen.set_aircraft("ac_1")
	var facts: Label = screen.munition_rows["standard"]["facts"]
	_check("hazırlık kartı: MAM-L 2–12 km, ipucu irtifaları açıklar", facts.text.contains("low 2.0 / high 12 km")
		and facts.tooltip_text.contains("6"), [facts.text, facts.tooltip_text])
	screen.queue_free()
	DirAccess.remove_absolute("user://release_save.json")


func _check(name: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)
