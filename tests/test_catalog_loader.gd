extends SceneTree
## CatalogLoader testleri. Çalıştırma:
##   godot --headless --path . --script tests/test_catalog_loader.gd
## Geçici dosyalar user://catalog_test/ altına yazılır.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const TMP_DIR := "user://catalog_test"

var _failed := 0
var _total := 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	_test_valid_data()
	_test_missing_field()
	_test_wrong_type()
	_test_duplicate_id()
	_test_invalid_reference()
	_test_range_error()
	_test_world_bounds_spawn()
	_test_syntax_error()
	_test_missing_file()
	_test_ground_target_data()
	_test_ground_object_states()
	_test_munition_data()
	_test_seed_setting()
	_test_air_defense_data()
	_test_time_weather_data()
	_test_mission_rule_data()
	_test_multiple_errors_reported()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _test_valid_data() -> void:
	var loader := CatalogLoader.new()
	_check("gerçek veri geçerli", loader.load_all(), loader.errors)
	_check("araç kimlikle çözülür", not loader.get_aircraft("uav_tb2").is_empty(), [])
	_check("harita kimlikle çözülür", not loader.get_map("island_01").is_empty(), [])
	_check("bilinmeyen kimlik boş döner", loader.get_map("yok").is_empty(), [])


func _test_missing_field() -> void:
	var errs := _run({"aircraft": func(d): d["aircraft"][0].erase("game_stats")})
	_expect_error("eksik alan (game_stats)", errs, "game_stats")


func _test_wrong_type() -> void:
	var errs := _run({"aircraft": func(d): d["aircraft"][0]["game_stats"]["move_speed"] = "hızlı"})
	_expect_error("yanlış tip (move_speed)", errs, "move_speed")


func _test_duplicate_id() -> void:
	var errs := _run({"maps": func(d): d["maps"].append(d["maps"][0].duplicate(true))})
	_expect_error("tekrarlı id", errs, "duplicate id")


func _test_invalid_reference() -> void:
	var errs := _run({"settings": func(d): d["start_aircraft_id"] = "yok_01"})
	_expect_error("geçersiz referans", errs, "invalid reference")


func _test_range_error() -> void:
	var errs := _run({"settings": func(d): d["input_settings"]["zoom_min"] = 5.0})
	_expect_error("aralık hatası (zoom_min > zoom_max)", errs, "zoom_min")


func _test_world_bounds_spawn() -> void:
	var errs := _run({"maps": func(d): d["maps"][0]["spawn_points"][0]["position"] = [5000, 10]})
	_expect_error("spawn harita dışında", errs, "outside map bounds")


func _test_syntax_error() -> void:
	var paths := _write_variant({})
	var f := FileAccess.open(paths["maps"], FileAccess.WRITE)
	f.store_string("{ \"schema_version\": 1, \"maps\": [ }")
	f.close()
	var loader := CatalogLoader.new()
	_check("JSON sözdizimi hatası reddedilir", not loader.load_all(paths), [])
	_expect_error("JSON sözdizimi mesajı", loader.errors, "syntax error")


func _test_missing_file() -> void:
	var paths := _write_variant({})
	paths["aircraft"] = TMP_DIR + "/yok.json"
	var loader := CatalogLoader.new()
	_check("eksik dosya reddedilir", not loader.load_all(paths), [])
	_expect_error("eksik dosya mesajı", loader.errors, "file not found")


func _test_multiple_errors_reported() -> void:
	_expect_error("tek noktalı nehir reddedilir",
		_run({"maps": func(d): d["maps"][0]["visual"]["rivers"] = [{"points": [[1, 1]], "width": [4, 8]}]}), "'points'")
	_expect_error("geçersiz görev türü reddedilir",
		_run({"missions": func(d): d["missions"][0]["objective"] = "escort"}), "'objective'")
	var errs := _run({
		"aircraft": func(d): d["aircraft"][0]["game_stats"]["hp"] = -5,
		"maps": func(d): d["maps"][0]["visual"]["sea_color"] = "mavi",
	})
	_check("birden fazla hata birlikte raporlanır", errs.size() >= 2, errs)


# --- Yardımcılar ---

## Gerçek veriyi okur, verilen değişiklikleri uygular, geçici dosyaya yazar. Anahtarlar: settings/maps/aircraft.
func _write_variant(mutations: Dictionary) -> Dictionary:
	var paths := {}
	for key in CatalogLoader.DEFAULT_PATHS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CatalogLoader.DEFAULT_PATHS[key]))
		if key == "missions" and mutations.has(key):
			var samples: Array = preload("res://tests/fixed_balance.gd").SAMPLES.duplicate(true)
			for sample in samples:
				sample.erase("category")
			data["missions"] = samples + data["missions"]
		if mutations.has(key):
			mutations[key].call(data)
		var path: String = "%s/%s.json" % [TMP_DIR, key]
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		paths[key] = path
	return paths


func _run(mutations: Dictionary) -> PackedStringArray:
	var loader := CatalogLoader.new()
	var ok := loader.load_all(_write_variant(mutations))
	if ok:
		return PackedStringArray()
	return loader.errors


func _expect_error(test_name: String, errs: PackedStringArray, needle: String) -> void:
	var found := false
	for e in errs:
		if needle in e:
			found = true
	_check(test_name, found, errs)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)


func _test_ground_target_data() -> void:
	var errs := _run({"ground_targets": func(d): d["ground_targets"][0].erase("max_hp")})
	_expect_error("yer hedefi: eksik max_hp", errs, "max_hp")
	errs = _run({"ground_targets": func(d): d["ground_targets"][0]["visual"]["shape"] = "ucak"})
	_expect_error("yer hedefi: geçersiz shape", errs, "shape")
	errs = _run({"ground_targets": func(d): d["ground_targets"][0]["visual_states"][1]["min_hp_percent"] = 90})
	_expect_error("yer hedefi: eşikler azalan değil", errs, "descending")
	errs = _run({"ground_targets": func(d): d["ground_targets"][0]["visual_states"][4]["min_hp_percent"] = 0.5})
	_expect_error("yer hedefi: son eşik 0 değil", errs, "min_hp_percent=0")
	errs = _run({"missions": func(d): d["missions"][0]["object_spawns"][0]["target_id"] = "yok"})
	_expect_error("harita: geçersiz target_id", errs, "target_id")
	errs = _run({"missions": func(d): d["missions"][0]["object_spawns"][1]["id"] = "depot_01"})
	_expect_error("harita: tekrarlı nesne id", errs, "duplicate object id")


## Hasar durumları KURALLAR.md §5 ile uyumlu mu: >=75 sağlam, 50-74 hafif, 25-49 orta, 1-24 ağır, 0 devre dışı.
func _test_ground_object_states() -> void:
	var loader := CatalogLoader.new()
	loader.load_all()
	var obj: Node2D = load("res://scenes/entities/ground_object.tscn").instantiate()
	obj.setup("depot_01", loader.get_ground_target("depot"), Vector2.ZERO)  # max_hp 100
	_check("başlangıç: tam can, sağlam", obj.hp == 100 and obj.state_id == "intact", obj.state_id)
	obj.apply_damage(25)
	_check("75 can: sağlam", obj.state_id == "intact", obj.state_id)
	obj.apply_damage(1)
	_check("74 can: hafif hasarlı", obj.state_id == "light_damage", obj.state_id)
	obj.apply_damage(24)
	_check("50 can: hafif hasarlı", obj.state_id == "light_damage", obj.state_id)
	obj.apply_damage(1)
	_check("49 can: orta hasarlı", obj.state_id == "moderate_damage", obj.state_id)
	obj.apply_damage(25)
	_check("24 can: ağır hasarlı", obj.state_id == "heavy_damage", obj.state_id)
	obj.apply_damage(23)
	_check("1 can: ağır hasarlı", obj.hp == 1 and obj.state_id == "heavy_damage", obj.state_id)
	var fired := [0]
	obj.disabled.connect(func(): fired[0] += 1)
	obj.apply_damage(500)
	_check("0 can: devre dışı", obj.hp == 0 and obj.is_disabled and obj.state_id == "disabled", obj.state_id)
	_check("devre dışı sinyali bir kez", fired[0] == 1, fired)
	obj.apply_damage(10)
	_check("devre dışı nesne hasar almaz", obj.hp == 0 and fired[0] == 1, obj.hp)
	obj.repair(1000)
	_check("onarım can üst sınırı aşmaz", obj.hp == 100 and not obj.is_disabled, obj.hp)
	var cmd := CatalogLoader.new()
	cmd.load_all()
	var big: Node2D = load("res://scenes/entities/ground_object.tscn").instantiate()
	big.setup("command_01", cmd.get_ground_target("command_center"), Vector2.ZERO)  # max_hp 150
	big.apply_damage(37)  # 113/150 = %75,3 -> sağlam
	_check("150'lik nesne 113 can: sağlam", big.state_id == "intact", big.state_id)
	big.apply_damage(1)  # 112/150 = %74,67 -> hafif (yuvarlama yok)
	_check("150'lik nesne 112 can: hafif", big.state_id == "light_damage", big.state_id)
	obj.free()
	big.free()


func _test_munition_data() -> void:
	var errs := _run({"munitions": func(d): d["munitions"][0]["game_stats"].erase("damage")})
	_expect_error("mühimmat: eksik damage", errs, "damage")
	errs = _run({"munitions": func(d): d["munitions"][1]["class"] = "nukleer"})
	_expect_error("mühimmat: geçersiz class", errs, "class")
	errs = _run({"munitions": func(d): d["munitions"][2]["game_stats"]["base_hit_chance"] = 150})
	_expect_error("mühimmat: isabet şansı %100 üstü", errs, "base_hit_chance")
	errs = _run({"aircraft": func(d): d["aircraft"][0]["equipment_ids"] = ["light", "yok"]})
	_expect_error("araç: geçersiz mühimmat referansı", errs, "invalid reference")
	errs = _run({"settings": func(d): d["default_loadout"] = {"heavy": 1000}})
	_expect_error("varsayılan yükleme kapasiteyi aşıyor", errs, "exceeds the aircraft capacity")
	errs = _run({"settings": func(d): d["economy_settings"]["starting_credits"] = -5})
	_expect_error("ayarlar: negatif başlangıç kredisi", errs, "starting_credits")
	errs = _run({"munitions": func(d): d["munitions"][1]["game_stats"].erase("credit_cost")})
	_expect_error("mühimmat: kredi bedeli zorunlu", errs, "credit_cost")
	errs = _run({"munitions": func(d): d["munitions"][1].erase("supply")})
	_expect_error("mühimmat: tedarik bilgisi zorunlu (§72)", errs, "supply")
	errs = _run({"munitions": func(d): d["munitions"][1]["supply"]["max_stock"] = 1})
	_expect_error("mühimmat: üst sınır başlangıç stoğundan küçük olamaz", errs, "max_stock")
	errs = _run({"munitions": func(d): d["munitions"][0]["supply"]["pack_size"] = 0})
	_expect_error("mühimmat: paket en az 1", errs, "pack_size")
	errs = _run({"settings": func(d): d["economy_settings"].erase("daily_credits")})
	_expect_error("ayarlar: günlük kredi zorunlu", errs, "daily_credits")
	errs = _run({"settings": func(d): d["fleet_settings"]["max_aircraft"] = 2})
	_expect_error("ayarlar: filo sınırı başlangıçtan küçük olamaz", errs, "max_aircraft")
	errs = _run({"settings": func(d): d["start_difficulty_id"] = "yok"})
	_expect_error("ayarlar: geçersiz başlangıç zorluğu", errs, "start_difficulty_id")
	errs = _run({"settings": func(d): d["difficulty_levels"][0]["fire_interval_multiplier"] = 0})
	_expect_error("ayarlar: atış aralığı katsayısı pozitif olmalı", errs, "fire_interval_multiplier")
	errs = _run({"missions": func(d): d["missions"][2]["air_defense_spawns"][1]["activation_range"] = 100})
	_expect_error("görev: etkinleşme yarıçapı menzilden küçük olamaz", errs, "activation_range")
	errs = _run({"missions": func(d): d["missions"][2]["air_defense_spawns"][0]["patrol"]["speed"] = 0})
	_expect_error("görev: devriye hızı pozitif olmalı", errs, "speed")
	errs = _run({"missions": func(d): d["missions"][2]["air_defense_spawns"][0]["patrol"]["to"] = [-50, 100]})
	_expect_error("görev: devriye noktası harita içinde olmalı", errs, "outside map bounds")
	errs = _run({"aircraft": func(d): d["aircraft"][1].erase("price")})
	_expect_error("araç: fiyat zorunlu", errs, "price")
	errs = _run({"weather": func(d):
		var extra: Dictionary = d["weather"][0].duplicate(true)
		extra["id"] = "storm"
		d["weather"].append(extra)})
	_expect_error("dil dosyasında adı olmayan kayıt hata verir (L10N)", errs, "data.weather.storm.name")
	errs = _run({"maps": func(d): d["maps"][0]["visual"]["islands"] = [{"position": [200, 200], "radius": 0}]})
	_expect_error("harita: ada yarıçapı pozitif olmalı", errs, "radius")
	for bad in [[], [{"points": [[10, 20]], "need": 2}], [{"points": [[10, 20], [10, 20]], "need": 1}],
			[{"points": [[10, 20]], "need": 1, "stage": 2}], [{"points": [[99999, 20]], "need": 1}]]:
		errs = _run({"missions": func(d): d["missions"][-1]["route"] = bad})
		_expect_error("geçersiz uçuş rotası", errs, "route")
	for bad_goal in [{"energy": 101, "credits": 1}, {"minutes": 0, "credits": 10}, {"credits": 10}, {"minutes": 1, "credits": -1}]:
		errs = _run({"missions": func(d): d["missions"][0]["bonus_goals"] = {"easy": bad_goal, "normal": bad_goal, "hard": bad_goal}})
		_expect_error("geçersiz ek hedef", errs, "bonus_goals")
	for piers in [true, [[300]], [[300, "x"]]]:
		errs = _run({"maps": func(d): d["maps"][0]["visual"]["piers"] = piers})
		_expect_error("iskeleler koordinat çiftleri ister", errs, "pier")
	for key in ["dock_seconds", "period_seconds"]:
		errs = _run({"maps": func(d):
			var route := {"points": [[100, 100], [120, 150], [140, 120]], "dock_seconds": 5, "period_seconds": 30}
			route[key] = 0
			d["maps"][0]["visual"]["naval_route"] = route})
		_expect_error("gemi rotası pozitif değer ister", errs, key)
	errs = _run({"settings": func(d): d["locale"] = "xx"})
	_expect_error("locale seçilebilir dillerden olmalı", errs, "'locale' must be one of")
	errs = _run({"settings": func(d): d["languages"] = ["tr", "xx"]})
	_expect_error("dil dosyası olmayan dil hata verir", errs, "language file not found")
	errs = _run({"munitions": func(d): d["munitions"][0]["game_stats"]["range"] = 0})
	_expect_error("menzil 0 olamaz", errs, "range")


func _test_seed_setting() -> void:
	var errs := _run({"settings": func(d): d["mission_seed"] = -1})
	_expect_error("mission_seed negatif olamaz", errs, "mission_seed")
	errs = _run({"settings": func(d): d["mission_seed"] = 1.5})
	_expect_error("mission_seed tam sayı olmalı", errs, "mission_seed")
	errs = _run({"settings": func(d): d["mission_seed"] = 12345})
	_check("mission_seed sabit değer geçerli", errs.is_empty(), errs)


func _test_air_defense_data() -> void:
	var errs := _run({"air_defense": func(d): d["air_defense"][0]["game_stats"].erase("range")})
	_expect_error("savunma: eksik range", errs, "range")
	errs = _run({"air_defense": func(d): d["air_defense"][0]["game_stats"]["hit_chance"] = 120})
	_expect_error("savunma: isabet şansı %100 üstü", errs, "hit_chance")
	errs = _run({"air_defense": func(d): d["air_defense"][0]["game_stats"]["sensor"] = "lazer"})
	_expect_error("savunma: bilinmeyen algılayıcı", errs, "sensor")
	errs = _run({"air_defense": func(d): d["air_defense"][0]["game_stats"].erase("ceiling_m")})
	_expect_error("savunma: tavan zorunlu", errs, "ceiling_m")
	errs = _run({"maps": func(d): d["maps"][0]["visual"]["coastlines"] = [{"points": [[0, 0], [10, 0]]}]})
	_expect_error("harita: kıyı en az 3 nokta", errs, "points")
	errs = _run({"air_defense": func(d): d["air_defense"][0]["visual"]["model"] = "tank"})
	_expect_error("savunma: bilinmeyen model", errs, "model")
	errs = _run({"ground_targets": func(d): d["ground_targets"][0]["visual"]["soldiers"] = -1})
	_expect_error("hedef: asker sayısı negatif olamaz", errs, "soldiers")
	errs = _run({"ground_targets": func(d): d["ground_targets"][0]["visual"]["buildings"] = ["hangar"]})
	_expect_error("hedef: bilinmeyen bina türü", errs, "buildings")
	errs = _run({"aircraft": func(d): d["aircraft"][0]["flight"].erase("rollout_distance")})
	_expect_error("uçak: pistte yavaşlama mesafesi zorunlu", errs, "rollout_distance")
	errs = _run({"air_defense": func(d): d["air_defense"][0].erase("max_hp")})
	_expect_error("savunma: eksik max_hp", errs, "max_hp")
	errs = _run({"missions": func(d): d["missions"][1]["air_defense_spawns"][0]["defense_id"] = "yok"})
	_expect_error("harita: geçersiz defense_id", errs, "defense_id")
	errs = _run({"missions": func(d): d["missions"][1]["air_defense_spawns"][0]["id"] = "depot_01"})
	_expect_error("harita: savunma ve nesne id çakışması", errs, "duplicate object id")
	errs = _run({"missions": func(d): d["missions"][0].erase("air_defense_spawns")})
	_expect_error("harita: air_defense_spawns zorunlu", errs, "air_defense_spawns")


func _test_time_weather_data() -> void:
	var errs := _run({"weather": func(d): d["weather"][1]["game_stats"] = {"baska_alan": 1}})
	_expect_error("hava: eksik hit_modifier", errs, "hit_modifier")
	errs = _run({"weather": func(d): d["weather"][1]["visual_effect"] = "kar"})
	_expect_error("hava: geçersiz visual_effect", errs, "visual_effect")
	errs = _run({"weather": func(d): d["weather"][1]["visual"]["cloud_alpha"] = 2.0})
	_expect_error("hava: cloud_alpha 1'in üstünde", errs, "cloud_alpha")
	errs = _run({"settings": func(d): d["start_weather_id"] = "firtina"})
	_expect_error("başlangıç havası geçersiz referans", errs, "start_weather_id")
	errs = _run({"settings": func(d): d["time_modes"] = [1, 2, 5]})
	_expect_error("time_modes 0 ile başlamalı", errs, "time_modes")
	errs = _run({"settings": func(d): d["time_modes"] = [0, 2, 1]})
	_expect_error("time_modes artan olmalı", errs, "ascending")
	errs = _run({"settings": func(d): d["time_settings"]["max_step_seconds"] = 0})
	_expect_error("max_step_seconds 0 olamaz", errs, "max_step_seconds")
	errs = _run({"settings": func(d): d["time_settings"]["max_step_seconds"] = 1.0})
	_expect_error("adım üst sınırı kare sınırından büyük olamaz", errs, "max_frame_seconds")
	errs = _run({"settings": func(d): d["time_settings"]["return_multiplier"] = 3})
	_expect_error("return_multiplier time_modes içinde olmalı", errs, "return_multiplier")
	errs = _run({"settings": func(d): d["time_settings"].erase("return_multiplier")})
	_expect_error("return_multiplier eksik", errs, "return_multiplier")


func _test_mission_rule_data() -> void:
	var errs := _run({"aircraft": func(d): d["aircraft"][0]["game_stats"].erase("energy_per_second")})
	_expect_error("araç: eksik energy_per_second", errs, "energy_per_second")
	errs = _run({"aircraft": func(d): d["aircraft"][0]["altitude"]["high_height"] = 100})
	_expect_error("araç: Yüksek kademe Orta'dan yukarıda olmalı", errs, "high_height")
	errs = _run({"aircraft": func(d): d["aircraft"][0]["game_stats"]["low_energy_threshold"] = 100})
	_expect_error("araç: eşik enerjiden küçük olmalı", errs, "low_energy_threshold")
	errs = _run({"maps": func(d): d["maps"][0].erase("base_radius")})
	_expect_error("harita: eksik base_radius", errs, "base_radius")
	errs = _run({"maps": func(d): d["maps"][0]["visual"]["base_color"] = "mavi"})
	_expect_error("harita: geçersiz base_color", errs, "base_color")
	errs = _run({"missions": func(d): d["missions"][0]["time_limit_seconds"] = -1})
	_expect_error("süre sınırı eksi olamaz (0: sınırsız, KURALLAR §84)", errs, "time_limit_seconds")
	errs = _run({"settings": func(d): d["scoring"].erase("survival_bonus")})
	_expect_error("puanlama: eksik survival_bonus", errs, "survival_bonus")
	errs = _run({"settings": func(d): d["scoring"]["points_per_target"] = 1.5})
	_expect_error("puanlama: tam sayı olmalı", errs, "points_per_target")
