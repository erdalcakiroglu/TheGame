extends RefCounted

const CareerRules := preload("res://scripts/systems/career_rules.gd")
## Katalog yükleyici: JSON dosyalarını okur, doğrular ve kimlikle çözümler.
## Hatalar `errors` içinde toplanır (hepsi birden); sessiz varsayım yapılmaz.
## Kapsam (0.0.9): game_settings, maps, aircraft, ground_targets, munitions, air_defense, weather.
## Adlar ve açıklamalar veri dosyalarında değil dil dosyasındadır (L10N): doğrulamadan sonra `localize()` seçili dili
## yükler ve `display_name`, `description`, `info_card` alanlarını kimlikle anahtarlanmış metinlerden doldurur
## (ör. `data.mission.<id>.name`). Ekranlar bu alanları eskisi gibi okur.

const TrainingGuide := preload("res://scripts/systems/training_guide.gd")
const MapScale := preload("res://scripts/data/map_scale.gd")
const Texts := preload("res://scripts/core/texts.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

const Packages := preload("res://scripts/data/content_packages.gd")
var packages := Packages.new()
const SUPPORTED_SCHEMA_VERSION := 1
const DEFAULT_PATHS := {
	"settings": "res://data/game_settings.json",
	"maps": "res://data/maps.json",
	"missions": "res://data/missions.json",
	"aircraft": "res://data/aircraft.json",
	"ground_targets": "res://data/ground_targets.json",
	"munitions": "res://data/munitions.json",
	"air_defense": "res://data/air_defense.json",
	"weather": "res://data/weather.json",
	"sounds": "res://data/sounds.json",
}
const AIRCRAFT_SHAPES := ["tb2", "anka", "akinci", "flying_wing", "delta_canard", "aksungur", "mq9b", "wing_loong2", "global_hawk", "valkyrie"]
const WEATHER_EFFECTS := ["none", "clouds", "rain", "fog"]
const SOUND_WAVEFORMS := ["sine", "square", "triangle", "noise"]
const SOUND_FADES := ["linear", "none"]
const LOCALE_PATH_FORMAT := "res://data/locales/%s.json"
const GROUND_TARGET_SHAPES := ["depot", "command", "radar", "naval", "air_defense", "bridge", "airfield", "ship", "convoy", "thaad", "tunnel", "base_part"]
const SCENERY_KINDS := Packages.SCENERY_KINDS   # yalnız görüntü olan birlikler (KURALLAR §93, §161)
const CAMP_BUILDINGS := ["barracks", "dormitory"]
const DEFENSE_MODELS := ["gun", "manpads", "tracked", "vls", "long_range", "samp_t", "tor_m1", "s300", "patriot"]
const MUNITION_CLASSES := ["light", "standard", "heavy", "bomb", "standoff"]
const MISSION_GRADES := ["easy", "medium", "hard"]

var errors: PackedStringArray = PackedStringArray()
var language := ""   # yüklü oyun dili (localize sonrası)
var settings: Dictionary = {}
var _maps: Dictionary = {}
var _aircraft: Dictionary = {}
var _ground_targets: Dictionary = {}
var _munitions: Dictionary = {}
var _air_defense: Dictionary = {}
var _weather: Dictionary = {}
var _sounds: Dictionary = {}
var _engines: Dictionary = {}
var _missions: Dictionary = {}
var _worlds: Dictionary = {}   # kalıcı bölgeler (KURALLAR §82): kimlik -> {map_id, object_spawns, air_defense_spawns, fog_zones}


## Tüm katalogları yükler. Başarılıysa true; aksi halde `errors` dolu olur.
func load_all(paths: Dictionary = DEFAULT_PATHS, content_roots: Array = Packages.roots()) -> bool:
	packages = Packages.new()
	errors = PackedStringArray()
	settings = {}
	_maps = {}
	_aircraft = {}
	_ground_targets = {}
	_munitions = {}
	_air_defense = {}
	_weather = {}
	_sounds = {}
	_engines = {}
	_missions = {}
	var missions_root := _read_root(paths["missions"])
	var maps_root := _read_root(paths["maps"])
	var weather_root := _read_root(paths["weather"])
	var sounds_root := _read_root(paths["sounds"])
	var aircraft_root := _read_root(paths["aircraft"])
	var targets_root := _read_root(paths["ground_targets"])
	var munitions_root := _read_root(paths["munitions"])
	var defense_root := _read_root(paths["air_defense"])
	var settings_root := _read_root(paths["settings"])
	# Sıra önemli: haritalar yer hedeflerine ve hava savunmasına, araçlar mühimmatlara referans verir.
	if not sounds_root.is_empty():
		_sounds = _validate_list(sounds_root, "sounds", paths["sounds"], _validate_sound)
		_engines = _validate_list(sounds_root, "engines", paths["sounds"], _validate_engine)
	if not weather_root.is_empty():
		_weather = _validate_list(weather_root, "weather", paths["weather"], _validate_weather)
	if not defense_root.is_empty():
		_air_defense = _validate_list(defense_root, "air_defense", paths["air_defense"], _validate_air_defense)
	if not munitions_root.is_empty():
		_munitions = _validate_list(munitions_root, "munitions", paths["munitions"], _validate_munition)
	if not targets_root.is_empty():
		_ground_targets = _validate_list(targets_root, "ground_targets", paths["ground_targets"], _validate_ground_target)
	_worlds = {}
	_expand_worlds(missions_root, str(paths["missions"]))
	if not maps_root.is_empty():
		_maps = _validate_list(maps_root, "maps", paths["maps"], _validate_map)
		# Harita ölçeği (KURALLAR §62): harita ve o haritadaki görevler, denetimden önce tek sayıyla büyütülür.
		for map in _maps.values():
			MapScale.apply_map(map)
		for mission in (missions_root.get("missions", []) as Array if typeof(missions_root.get("missions")) == TYPE_ARRAY else []):
			if typeof(mission) == TYPE_DICTIONARY and _maps.has(mission.get("map_id")):
				MapScale.apply_mission(mission, MapScale.of(_maps[mission["map_id"]]))
	if not missions_root.is_empty():
		_missions = _validate_list(missions_root, "missions", paths["missions"], _validate_mission)
		for mission: Dictionary in _missions.values():
			if mission.has("requires") and (not _missions.has(mission["requires"]) or mission["requires"] == mission["id"]):
				_err("%s › %s" % [paths["missions"], mission["id"]], "requires invalid reference: '%s'" % str(mission["requires"]))
	if not aircraft_root.is_empty():
		_aircraft = _validate_list(aircraft_root, "aircraft", paths["aircraft"], _validate_aircraft)
	if not settings_root.is_empty():
		_validate_settings(settings_root, str(paths["settings"]).get_file())
	if errors.is_empty():
		settings = settings_root
		if _missions.has("training_graduation"):
			packages.scan(content_roots, _maps, _missions)
			for issue in packages.issues:
				push_warning(issue)
			for map: Dictionary in packages.maps.values():
				_derive_endurance(map)
			_maps.merge(packages.maps)
			# Paket görevinin hedef türleri çekirdek katalogda olmalı (KURALLAR §115).
			for id: String in packages.missions.keys():
				if packages.missions[id].object_spawns.any(func(spawn): return not _ground_targets.has(spawn.target_id)) \
					or packages.missions[id].air_defense_spawns.any(func(spawn): return get_air_defense(spawn.defense_id).is_empty()):
					push_warning("%s: unknown target type" % id)
					packages.missions.erase(id)
			var ordered := {}
			for id in _missions:
				ordered[id] = _missions[id]
				if id == "training_graduation":
					ordered.merge(packages.missions)
			_missions = ordered
		localize()
	if not errors.is_empty():
		settings = {}
		_maps = {}
		_aircraft = {}
		_ground_targets = {}
		_munitions = {}
		_air_defense = {}
		_weather = {}
		_sounds = {}
		_engines = {}
		_missions = {}
		_worlds = {}
	return errors.is_empty()


## Üssü olan paket haritası `endurance_scale` vermediyse çarpan haritanın boyundan türer (KURALLAR §111, §117):
## en kısa menzilli uçak, yakıt uyarısına düşmeden üsten en uzak köşeye gidip dönebilmeli. Sonuç
## `terrain_defaults.json › endurance › step` katına yukarı yuvarlanır, en az 1, en çok `max`.
func _derive_endurance(map: Dictionary) -> void:
	if map.has("endurance_scale") or not map.get("has_base", false) or _aircraft.is_empty():
		return
	var rules: Dictionary = map.get("endurance", {})
	var home := Vector2(map.spawn_points[0].position[0], map.spawn_points[0].position[1])
	var size := Vector2(map.world_size[0], map.world_size[1])
	var far := 0.0
	for corner in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		far = maxf(far, home.distance_to(corner))
	var shortest := INF
	for craft: Dictionary in _aircraft.values():
		var stats: Dictionary = craft["game_stats"]
		var usable := float(stats["energy"]) - float(stats["low_energy_threshold"])
		shortest = minf(shortest, float(stats["move_speed"]) * usable / float(stats["energy_per_second"]))
	var step := float(rules.get("step", 0.5))
	map["endurance_scale"] = clampf(ceilf(2.0 * far / shortest / step) * step, 1.0, float(rules.get("max", 10.0)))


func get_mission(mission_id: String) -> Dictionary:
	return _missions.get(mission_id, {})


## Kalıcı bölge tanımı (KURALLAR §82); yoksa boş.
func get_world(world_id: String) -> Dictionary:
	return _worlds.get(world_id, {})


## Görevin hedef sayısı: bölge harekâtında yalnız `objective_ids`, eski görevde bütün hedefler.
static func objective_count(mission: Dictionary) -> int:
	if mission.has("route"):
		var count := 0
		for group in mission["route"]:
			count += int(group["need"])
		return count
	return (mission.get("objective_ids", mission.get("object_spawns", [])) as Array).size()


func training_completed(best_scores: Dictionary) -> bool:
	var training := get_all_missions().filter(func(m): return m.get("category") == "training")
	return not training.is_empty() and training.all(func(m): return best_scores.has(m.id))


## Puan ve kariyer toplamına giren görevler.
func get_scored_missions() -> Array:
	return get_available_missions().filter(func(m): return not m.get("free_flight", false))


## Görev kayıtları, dosyadaki sırayla (kapalı kategoriler dahil).
func get_all_missions() -> Array:
	return _missions.values()


## Oyuncuya sunulan görevler (KURALLAR §78): `mission_settings.available_categories` içindeki kategoriler.
## Ayar yoksa hepsi. Kategorisi yazılmamış görev "career" sayılır.
func get_available_missions() -> Array:
	var allowed: Array = settings.get("mission_settings", {}).get("available_categories", [])
	if allowed.is_empty():
		return get_all_missions()
	return get_all_missions().filter(func(m): return allowed.has(str(m.get("category", "career"))))


## Görev kilitliyse önce başarıyla tamamlanması gereken görevin kimliği (`requires`); açıksa "".
func mission_requirement(mission_id: String, best_scores: Dictionary, fleet: RefCounted = null) -> String:
	var required := str(get_mission(mission_id).get("requires", ""))
	if packages.missions.has(mission_id):
		for entry in get_all_missions():
			if entry.get("category") == "training" and not best_scores.has(entry.id):
				return entry.id
	if required == "" or best_scores.has(required):
		return ""
	# Geçici finalle kazanılmış seviye hakkı yalnızca seviye geçişinde geçerlidir.
	if fleet != null and fleet.legacy_level_two:
		for entry in settings.get("career_levels", []):
			if entry.get("final_mission_id") == required and CareerRules.level(fleet, self) > int(entry["level"]):
				return ""
	return required


## Görev oyuncuya sunuluyor ve kilidi açık mı.
func is_mission_open(mission_id: String, best_scores: Dictionary, fleet: RefCounted = null) -> bool:
	return get_available_missions().any(func(m): return str(m["id"]) == mission_id) \
		and mission_requirement(mission_id, best_scores, fleet) == ""


## Zorluk kaydı (game_settings.difficulty_levels); yoksa boş sözlük.
func get_difficulty(difficulty_id: String) -> Dictionary:
	for level in get_all_difficulties():
		if level["id"] == difficulty_id:
			return level
	return {}


## Zorluk kayıtları, dosyadaki sırayla.
func get_all_difficulties() -> Array:
	return settings.get("difficulty_levels", [])


## Oyun dilini yükler (verilmezse options.json › language, yoksa game_settings › locale) ve katalogdaki adları,
## açıklamaları ve bilgi kartlarını dil dosyasından doldurur. Dil değişince yeniden çağrılabilir. Eksik ad hata sayılır.
func localize(language_id := "") -> bool:
	if language_id == "":
		language_id = OptionsService.load_language(settings.get("languages", []), str(settings.get("locale", "")))
	var locale_error := Texts.load_locale(language_id)
	if locale_error != "":
		errors.append(locale_error)
		return false
	language = language_id
	var groups := [["aircraft", _aircraft.values()], ["munition", _munitions.values()], ["mission", _missions.values()],
		["weather", _weather.values()], ["air_defense", _air_defense.values()], ["ground_target", _ground_targets.values()],
		["map", _maps.values()], ["difficulty", get_all_difficulties()]]
	var missing := PackedStringArray()
	for group in groups:
		for entry: Dictionary in group[1]:
			if entry.has("translations"):
				var localized: Dictionary = entry.translations.get(language_id, entry.translations.en)
				entry.display_name = localized.name
				entry.description = localized.get("description", "")
				continue
			var prefix := "data.%s.%s." % [group[0], entry["id"]]
			if not Texts.has_key(prefix + "name"):
				missing.append(prefix + "name")
				continue
			entry["display_name"] = Texts.t(prefix + "name")
			if Texts.has_key(prefix + "description"):
				entry["description"] = Texts.t(prefix + "description")
			if Texts.has_key(prefix + "summary") and typeof(Texts.value(prefix + "rows")) == TYPE_ARRAY:
				entry["info_card"] = {"summary": Texts.t(prefix + "summary"), "rows": Texts.value(prefix + "rows")}
	for entry: Dictionary in _missions.values():
		var steps: Variant = Texts.value("data.mission.%s.steps" % entry["id"])   # isteğe bağlı adım listesi (eğitim)
		if typeof(steps) == TYPE_ARRAY:
			entry["steps"] = steps
		if entry.has("tasks"):   # görev içi adım metinleri, koşullarla aynı sayıda ve sırada (§79)
			var texts: Variant = Texts.value("data.mission.%s.tasks" % entry["id"])
			if typeof(texts) != TYPE_ARRAY or (texts as Array).size() != (entry["tasks"] as Array).size():
				missing.append("data.mission.%s.tasks (%d)" % [entry["id"], (entry["tasks"] as Array).size()])
			else:
				entry["task_texts"] = texts
		if not entry.has("description"):
			missing.append("data.mission.%s.description" % entry["id"])
	if not missing.is_empty():
		errors.append("%s: missing texts: %s" % [language_id, ", ".join(missing)])
	return missing.is_empty()


func get_sound(sound_id: String) -> Dictionary:
	return _sounds.get(sound_id, {})


func get_engine(engine_id: String) -> Dictionary:
	return _engines.get(engine_id, {})


func get_all_engines() -> Array:
	return _engines.values()


func get_all_sounds() -> Array:
	return _sounds.values()


func get_weather(weather_id: String) -> Dictionary:
	return _weather.get(weather_id, {})


## Hava durumu kayıtları, dosyadaki sırayla.
func get_all_weather() -> Array:
	return _weather.values()


func get_air_defense(defense_id: String) -> Dictionary:
	return _air_defense.get(defense_id, {})


func get_map(map_id: String) -> Dictionary:
	return _maps.get(map_id, {})


func get_aircraft(aircraft_id: String) -> Dictionary:
	return _aircraft.get(aircraft_id, {})


## Uçak tipleri, dosyadaki sırayla.
func get_all_aircraft() -> Array:
	return _aircraft.values()


func get_ground_target(target_id: String) -> Dictionary:
	return _ground_targets.get(target_id, {})


func get_munition(munition_id: String) -> Dictionary:
	return _munitions.get(munition_id, {})


## Mühimmat kayıtları, dosyadaki sırayla.
func get_all_munitions() -> Array:
	return _munitions.values()


# --- Dosya okuma ---------------------------------------------------------

## Dosyayı okur, sözdizimini ve schema_version'ı denetler. Hata varsa boş Dictionary döner (hata kaydedilmiştir).
func _read_root(path: String) -> Dictionary:
	var file := path.get_file()
	if not FileAccess.file_exists(path):
		_err(file, "file not found: %s" % path)
		return {}
	var json := JSON.new()
	var parse_result := json.parse(FileAccess.get_file_as_string(path))
	if parse_result != OK:
		_err(file, "JSON syntax error (line %d): %s" % [json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		_err(file, "root must be an object ({ })")
		return {}
	var root: Dictionary = json.data
	if not _check_number(root, "schema_version", file, 1.0, INF, true):
		return {}
	if int(root["schema_version"]) != SUPPORTED_SCHEMA_VERSION:
		_err(file, "unsupported schema_version: %d (expected %d)" % [int(root["schema_version"]), SUPPORTED_SCHEMA_VERSION])
		return {}
	return root


## Liste halindeki katalogu doğrular; id -> kayıt sözlüğü döndürür. Tekrarlı id hata sayılır.
func _validate_list(root: Dictionary, key: String, path: String, validator: Callable) -> Dictionary:
	var result := {}
	var file := path.get_file()
	if typeof(root.get(key)) != TYPE_ARRAY or (root[key] as Array).is_empty():
		_err(file, "'%s' must be a list with at least one item" % key)
		return result
	var items: Array = root[key]
	for i in items.size():
		var ctx := "%s › %s[%d]" % [file, key, i]
		if typeof(items[i]) != TYPE_DICTIONARY:
			_err(ctx, "item must be an object")
			continue
		var item: Dictionary = items[i]
		if not _check_string(item, "id", ctx):
			continue
		var id: String = item["id"]
		ctx = "%s (%s)" % [ctx, id]
		if result.has(id):
			_err(ctx, "duplicate id: '%s'" % id)
			continue
		validator.call(item, ctx)
		result[id] = item
	return result


# --- Katalog doğrulayıcıları ----------------------------------------------

func _validate_aircraft(a: Dictionary, ctx: String) -> void:
	_check_string(a, "sprite_id", ctx, true)
	if _check_string(a, "engine_sound", ctx) and not _engines.has(a["engine_sound"]):
		_err(ctx, "engine_sound invalid reference: '%s' (not in sounds.json)" % a["engine_sound"])
	_check_number(a, "price", ctx, 0.0, INF, true)
	var limits := _get_dict(a, "altitude", ctx)
	if not limits.is_empty():
		var actx := ctx + " › altitude"
		_check_number(limits, "ceiling_m", actx, 0.0, INF, false, true)
		if _check_number(limits, "mid_height", actx, 0.0, INF, false, true) \
				and _check_number(limits, "high_height", actx, 0.0, INF, false, true) \
				and float(limits["high_height"]) <= float(limits["mid_height"]):
			_err(actx, "high_height must be greater than mid_height")
	var stats := _get_dict(a, "game_stats", ctx)
	if not stats.is_empty():
		var sctx := ctx + " › game_stats"
		_check_number(stats, "hp", sctx, 0.0, INF, false, true)
		_check_number(stats, "energy", sctx, 0.0, INF, false, true)
		_check_number(stats, "move_speed", sctx, 0.0, INF, false, true)
		_check_number(stats, "equipment_slots", sctx, 0.0, INF, true)
		_check_number(stats, "radar_signature", sctx, 0.0, 1.0, false, true)
		if stats.has("external_somj_signature"):
			_check_number(stats, "external_somj_signature", sctx, 0.0, 1.0)
		var energy_ok := _check_number(stats, "energy", sctx, 0.0, INF, false, true)
		_check_number(stats, "energy_per_second", sctx, 0.0, INF, false, true)
		_check_number(stats, "service_seconds", sctx, 0.0, INF)
		if _check_number(stats, "low_energy_threshold", sctx, 0.0, INF) and energy_ok \
				and float(stats["low_energy_threshold"]) >= float(stats["energy"]):
			_err(sctx, "low_energy_threshold must be less than energy")
	var sensors := _get_dict(a, "sensors", ctx)
	if not sensors.is_empty():
		var ssctx := ctx + " › sensors"
		_check_number(sensors, "scan_radius", ssctx, 0.0, INF, false, true)
		_check_number(sensors, "camera_range", ssctx, 0.0, INF, false, true)
		_check_number(sensors, "camera_angle_deg", ssctx, 0.0, 360.0, false, true)
	var flight := _get_dict(a, "flight", ctx)
	if not flight.is_empty():
		var fctx := ctx + " › flight"
		_check_number(flight, "turn_rate_deg", fctx, 0.0, 360.0, false, true)
		_check_number(flight, "loiter_speed", fctx, 0.0, INF, false, true)
		_check_number(flight, "takeoff_distance", fctx, 0.0, INF, false, true)
		_check_number(flight, "final_length", fctx, 0.0, INF, false, true)
		_check_number(flight, "landing_speed", fctx, 0.0, INF, false, true)
		_check_number(flight, "slowdown_distance", fctx, 0.0, INF, false, true)
		_check_number(flight, "rollout_distance", fctx, 0.0, INF, false, true)
		_check_number(flight, "return_reserve_energy", fctx, 0.0, INF)
	if a.has("launch"):   # rampadan roketli kalkış (KURALLAR §70)
		var launch := _get_dict(a, "launch", ctx)
		_check_number(launch, "boost_seconds", ctx + " › launch", 0.0, INF, false, true)
	if a.has("recovery"):   # paraşütle iniş ve toplama (KURALLAR §70)
		var recovery := _get_dict(a, "recovery", ctx)
		var rctx := ctx + " › recovery"
		for key in ["release_height", "deploy_seconds", "descent_seconds"]:
			_check_number(recovery, key, rctx, 0.0, INF, false, true)
		_check_number(recovery, "wind_drift", rctx, 0.0, INF)
		_check_number(recovery, "collect_seconds", rctx, 0.0, INF)
	var instruments := _get_dict(a, "instrument_display", ctx)
	if not instruments.is_empty():
		var ictx := ctx + " › instrument_display"
		for key in ["speed_scale", "cruise_altitude", "climb_rate", "energy_warning"]:
			_check_number(instruments, key, ictx, 0.0, INF, false, true)
	if typeof(a.get("equipment_ids")) != TYPE_ARRAY:
		_err(ctx, "'equipment_ids' must be a list")
	else:
		var seen_equipment := {}
		for e in a["equipment_ids"]:
			if typeof(e) != TYPE_STRING or e == "":
				_err(ctx, "'equipment_ids' must contain only non-empty strings")
			elif not _munitions.has(e):
				_err(ctx, "equipment_ids invalid reference: '%s' (not in munitions.json)" % e)
			elif seen_equipment.has(e):
				_err(ctx, "equipment_ids duplicate: '%s'" % e)
			seen_equipment[e] = true
	var visual := _get_dict(a, "visual", ctx)
	if not visual.is_empty():
		var vctx := ctx + " › visual"
		_check_number(visual, "size", vctx, 0.0, INF, false, true)
		if _check_string(visual, "shape", vctx) and not AIRCRAFT_SHAPES.has(visual["shape"]):
			_err(vctx, "'shape' invalid: '%s' (allowed: %s)" % [visual["shape"], ", ".join(AIRCRAFT_SHAPES)])
		for color_key in ["color", "outline_color", "selection_color", "target_color", "range_color", "sensor_color"]:
			_check_color(visual, color_key, vctx)


func _validate_munition(m: Dictionary, ctx: String) -> void:
	if _check_string(m, "class", ctx) and not MUNITION_CLASSES.has(m["class"]):
		_err(ctx, "'class' invalid: '%s' (allowed: %s)" % [m["class"], ", ".join(MUNITION_CLASSES)])
	_check_string(m, "effect_id", ctx, true)
	if m.has("flight"):   # bırakma zarfı (KURALLAR §122)
		var flight := _get_dict(m, "flight", ctx)
		var fctx := ctx + " › flight"
		_check_number(flight, "speed_ms", fctx, 0.0, INF, false, true)
		if _check_string(flight, "type", fctx) and not ["glide", "rocket", "cruise"].has(flight["type"]):
			_err(fctx, "'type' must be glide, rocket or cruise")
		if str(flight.get("type", "")) == "glide":
			_check_number(flight, "glide_ratio", fctx, 0.0, INF, false, true)
	var stats := _get_dict(m, "game_stats", ctx)
	if not stats.is_empty():
		var sctx := ctx + " › game_stats"
		_check_number(stats, "damage", sctx, 0.0, INF, true, true)
		_check_number(stats, "base_hit_chance", sctx, 0.0, 100.0)
		_check_number(stats, "range", sctx, 0.0, INF, false, true)
		var has_minimum := _check_number(stats, "min_range", sctx, 0.0, INF)
		_check_number(stats, "speed", sctx, 0.0, INF, false, true)
		if _check_string(stats, "guidance", sctx) and not ["laser", "gps"].has(stats["guidance"]):
			_err(sctx, "'guidance' must be laser or gps")
		var reach: Variant = stats.get("range")
		if has_minimum and (reach is float or reach is int):
			if float(stats["min_range"]) >= float(reach):
				_err(sctx, "min_range must be less than range")
		_check_number(stats, "capacity_cost", sctx, 0.0, INF, true, true)
		_check_number(stats, "credit_cost", sctx, 0.0, INF, true)
	# Depo ve tedarik (KURALLAR §72): paket büyüklüğü, paket fiyatı, teslim süresi, başlangıç ve üst sınır.
	var supply := _get_dict(m, "supply", ctx)
	if not supply.is_empty():
		var pctx := ctx + " › supply"
		_check_number(supply, "pack_size", pctx, 0.0, INF, true, true)
		_check_number(supply, "pack_price", pctx, 0.0, INF, true)
		_check_number(supply, "delivery_days", pctx, 0.0, INF, true, true)
		var has_start := _check_number(supply, "starting_stock", pctx, 0.0, INF, true)
		if _check_number(supply, "max_stock", pctx, 0.0, INF, true, true) and has_start \
				and float(supply["max_stock"]) < float(supply["starting_stock"]):
			_err(pctx, "max_stock cannot be less than starting_stock")


func _validate_map(m: Dictionary, ctx: String) -> void:
	if _check_string(m, "asset_path", ctx, true):
		var asset_path: String = m["asset_path"]
		if asset_path != "" and not ResourceLoader.exists(asset_path):
			_err(ctx, "asset_path not found: '%s'" % asset_path)
	var size_ok := _check_number_array(m, "world_size", ctx, 2, 0.0, true)
	_check_number(m, "seed", ctx, -INF, INF, true)
	if m.has("scale"):   # isteğe bağlı harita ölçeği (KURALLAR §62)
		_check_number(m, "scale", ctx, 0.1, 20.0)
	if m.has("endurance_scale"):   # isteğe bağlı dayanım çarpanı (KURALLAR §111)
		_check_number(m, "endurance_scale", ctx, 0.5, 10.0)
	_check_number(m, "base_radius", ctx, 0.0, INF, false, true)
	_check_number(m, "runway_heading_deg", ctx, 0.0, 360.0)
	_check_number(m, "runway_length", ctx, 0.0, INF, false, true)
	_check_number(m, "runway_click_width", ctx, 0.0, INF, false, true)
	var zone := _get_dict(m, "recovery_zone", ctx)   # paraşütle inen uçağın toplama alanı (KURALLAR §70)
	if not zone.is_empty():
		_check_number(zone, "side", ctx + " › recovery_zone", 0.0, INF, false, true)
		_check_number(zone, "radius", ctx + " › recovery_zone", 0.0, INF, false, true)
	if m.has("pattern_side") and not ["left", "right", "nearest"].has(m["pattern_side"]):   # meydan turu yanı (KURALLAR §25)
		_err(ctx, "pattern_side must be \"left\", \"right\" or \"nearest\": '%s'" % str(m["pattern_side"]))
	_validate_spawn_points(m, ctx, size_ok)
	var visual := _get_dict(m, "visual", ctx)
	if not visual.is_empty():
		_validate_map_visual(visual, ctx + " › visual")


func _validate_spawn_points(m: Dictionary, ctx: String, world_size_ok: bool) -> void:
	if typeof(m.get("spawn_points")) != TYPE_ARRAY or (m["spawn_points"] as Array).is_empty():
		_err(ctx, "'spawn_points' must be a list with at least one item")
		return
	var seen := {}
	var points: Array = m["spawn_points"]
	for i in points.size():
		var sctx := "%s › spawn_points[%d]" % [ctx, i]
		if typeof(points[i]) != TYPE_DICTIONARY:
			_err(sctx, "item must be an object")
			continue
		var sp: Dictionary = points[i]
		if _check_string(sp, "id", sctx):
			if seen.has(sp["id"]):
				_err(sctx, "duplicate spawn id: '%s'" % sp["id"])
			seen[sp["id"]] = true
		if _check_number_array(sp, "position", sctx, 2) and world_size_ok:
			var pos: Array = sp["position"]
			var size: Array = m["world_size"]
			if float(pos[0]) < 0.0 or float(pos[0]) > float(size[0]) or float(pos[1]) < 0.0 or float(pos[1]) > float(size[1]):
				_err(sctx, "position outside map bounds: %s" % [pos])


## Görev: harita, süre sınırı, hedef ve savunma yerleşimi, sis bölgeleri.
func _validate_route(m: Dictionary, ctx: String) -> void:
	var groups: Variant = m.get("route")
	if typeof(groups) != TYPE_ARRAY or groups.is_empty() or m.has("objective_ids") or m.get("objective") != "recon":
		_err(ctx, "invalid route")
		return
	if m.has("capacity"):
		_check_number(m, "capacity", ctx, 1, 99, true)
	var stage := 1
	var seen := {}
	for group in groups:
		if typeof(group) != TYPE_DICTIONARY or typeof(group.get("points")) != TYPE_ARRAY or group.points.is_empty():
			_err(ctx, "invalid route points")
			continue
		if group.has("stage") and _check_number(group, "stage", ctx, stage, 1 if seen.is_empty() else stage + 1, true):
			stage = int(group.stage)
		elif stage > 1:
			_err(ctx, "route stage missing")
		if group.has("label") and group.label not in ["west", "east", "a", "b", "c", "d"]:
			_err(ctx, "invalid route label")
		if group.has("ordered") and typeof(group.ordered) != TYPE_BOOL:
			_err(ctx, "invalid route order")
		if group.has("units") and (not _check_number(group, "units", ctx, 1, 99, true) or not m.has("capacity") or group.get("ordered", false)):
			_err(ctx, "invalid route units")
			continue
		var limit := int(group.get("units", 1)) * int(group.points.size())
		_check_number(group, "need", ctx, limit if group.has("units") else 1, limit, true)
		for point in group.points:
			if not _check_number_array({"point": point}, "point", ctx, 2, 0):
				continue
			var size: Array = m.get("world_size", [])
			if size.size() != 2 or point[0] > size[0] or point[1] > size[1] or seen.has(str(point)):
				_err(ctx, "invalid or duplicate route point")
			seen[str(point)] = true


func _validate_mission(m: Dictionary, ctx: String) -> void:
	if m.has("free_flight") and (typeof(m.free_flight) != TYPE_BOOL or m.has("route") or m.has("objective_ids")):
		_err(ctx, "free_flight requires a boolean and no route or targets")
	if m.has("base_raid"):
		_check_number(m, "base_raid", ctx, 1, 4, true)
	_check_number(m, "time_limit_seconds", ctx, 0.0)   # 0: süre sınırı yok (KURALLAR §84)
	if _check_string(m, "objective", ctx) and not ["strike", "recon"].has(m["objective"]):
		_err(ctx, "'objective' must be 'strike' or 'recon'")
	# İsteğe bağlı görev derecesi (KURALLAR: zorluk seçiminden ayrıdır); Görev Merkezi'nde etiket olarak gösterilir.
	if m.has("grade") and not MISSION_GRADES.has(m["grade"]):
		_err(ctx, "'grade' must be 'easy', 'medium' or 'hard'")
	if m.has("tasks"):   # eğitim adımlarının koşulları (KURALLAR §79)
		if typeof(m["tasks"]) != TYPE_ARRAY or (m["tasks"] as Array).is_empty():
			_err(ctx, "'tasks' must be a non-empty list")
		else:
			for task in m["tasks"]:
				if not TrainingGuide.CONDITIONS.has(task):
					_err(ctx, "'tasks' unknown condition: '%s'" % str(task))
	if m.has("category") and not ["training", "career", "preview", "operation"].has(m["category"]):
		_err(ctx, "'category' must be 'training', 'career', 'preview' or 'operation'")
	# İsteğe bağlı görev ödül çarpanı (KURALLAR §30): zor görev, beklenen uçak kaybını karşılayacak kadar öder.
	if m.has("bonus_goals"):
		var goals: Variant = m["bonus_goals"]
		if typeof(goals) != TYPE_DICTIONARY:
			_err(ctx, "bonus_goals must be a dictionary")
		else:
			for mode in ["easy", "normal", "hard"]:
				var goal: Variant = goals.get(mode)
				var path := ctx + " › bonus_goals › " + str(mode)
				if typeof(goal) != TYPE_DICTIONARY or not (goal.has("energy") or goal.has("minutes")):
					_err(path, "expected energy or minutes")
					continue
				_check_number(goal, "credits", path, 1, 10000, true)
				if goal.has("energy"):
					_check_number(goal, "energy", path, 1, 100, true)
				if goal.has("minutes"):
					_check_number(goal, "minutes", path, 1, 120, true)
	if m.has("reward_multiplier"):
		_check_number(m, "reward_multiplier", ctx, 0.0, 10.0, false, true)
	var placed := m.duplicate()   # yerleşim denetimi harita boyutunu da ister
	var size_ok := false
	if _check_string(m, "map_id", ctx):
		if _maps.has(m["map_id"]):
			var size: Variant = _maps[m["map_id"]].get("world_size")
			size_ok = typeof(size) == TYPE_ARRAY and (size as Array).size() == 2
			placed["world_size"] = size
		else:
			_err(ctx, "map_id invalid reference: '%s' (not in maps.json)" % m["map_id"])
	# Nesne kimlikleri hedefler ve hava savunmaları arasında benzersiz olmalı (olay kaydı için).
	var seen := {}
	_validate_spawn_list(placed, ctx, size_ok, "object_spawns", "target_id", _ground_targets, "ground_targets.json", seen)
	_validate_spawn_list(placed, ctx, size_ok, "air_defense_spawns", "defense_id", _air_defense, "air_defense.json", seen)
	_validate_scenery(placed, ctx, size_ok, seen)
	_validate_activation_ranges(placed, ctx)
	_validate_patrols(placed, ctx, size_ok)
	if m.has("route"):
		_validate_route(placed, ctx + " › route")
	elif not m.get("free_flight", false) and typeof(m.get("object_spawns")) == TYPE_ARRAY and (m["object_spawns"] as Array).is_empty():
		_err(ctx, "'object_spawns' must contain at least one target")
	if typeof(m.get("fog_zones")) != TYPE_ARRAY:
		_err(ctx, "'fog_zones' must be a list")
		return
	var zones: Array = m["fog_zones"]
	for i in zones.size():
		var zctx := "%s › fog_zones[%d]" % [ctx, i]
		if typeof(zones[i]) != TYPE_DICTIONARY:
			_err(zctx, "item must be an object")
			continue
		_check_number_array(zones[i], "position", zctx, 2)
		_check_number(zones[i], "radius", zctx, 0.0, INF, false, true)


## Kalıcı bölgeler (KURALLAR §82): `worlds` listesi okunur ve `world_id` taşıyan her göreve bölgenin haritası,
## hedefleri, savunmaları ve sisi kopyalanır; görev yalnız kendi hedeflerini (`objective_ids`) seçer. Böylece oyunun
## geri kalanı bölge harekâtını sıradan görev gibi görür. Ölçekleme ve denetimden önce çalışır.
func _expand_worlds(root: Dictionary, path: String) -> void:
	var list: Variant = root.get("worlds", [])
	if typeof(list) != TYPE_ARRAY:
		_err(path, "'worlds' must be a list")
		return
	for world in list:
		if typeof(world) != TYPE_DICTIONARY or typeof(world.get("id")) != TYPE_STRING or world["id"] == "":
			_err(path, "worlds: each item must be an object with an 'id'")
		elif _worlds.has(world["id"]):
			_err(path, "worlds: duplicate id '%s'" % world["id"])
		else:
			_worlds[world["id"]] = world
	if typeof(root.get("missions")) != TYPE_ARRAY:
		return
	for mission in root["missions"]:
		if typeof(mission) != TYPE_DICTIONARY or not mission.has("world_id"):
			continue
		var ctx := "%s › %s" % [path, str(mission.get("id", "?"))]
		if not _worlds.has(mission["world_id"]):
			_err(ctx, "world_id invalid reference: '%s'" % str(mission["world_id"]))
			continue
		var world: Dictionary = _worlds[mission["world_id"]]
		for key in ["map_id", "object_spawns", "air_defense_spawns", "fog_zones", "scenery"]:
			if mission.has(key):
				_err(ctx, "'%s' comes from the world and cannot be set on the mission" % key)
			elif world.has(key):
				mission[key] = (world[key] as Array).duplicate(true) if typeof(world[key]) == TYPE_ARRAY else world[key]
		var known := {}
		for spawn in (world.get("object_spawns", []) as Array if typeof(world.get("object_spawns")) == TYPE_ARRAY else []):
			if typeof(spawn) == TYPE_DICTIONARY:
				known[spawn.get("id")] = true
		if mission.has("route"):
			continue
		var ids: Variant = mission.get("objective_ids")
		if typeof(ids) != TYPE_ARRAY or (ids as Array).is_empty():
			_err(ctx, "'objective_ids' must be a non-empty list")
			continue
		var seen := {}
		for id in ids:
			if not known.has(id) or seen.has(id):
				_err(ctx, "objective_ids invalid or repeated reference: '%s'" % str(id))
			seen[id] = true


## İsteğe bağlı `activation_range`: varsa savunma kapalı başlar; yarıçap savunma menzilinden küçük olamaz.
func _validate_activation_ranges(m: Dictionary, ctx: String) -> void:
	if typeof(m.get("air_defense_spawns")) != TYPE_ARRAY:
		return
	for spawn in m["air_defense_spawns"]:
		if typeof(spawn) != TYPE_DICTIONARY or not spawn.has("activation_range"):
			continue
		var sctx := ctx + " › air_defense_spawns › " + str(spawn.get("id", "?"))
		var stats: Variant = _air_defense.get(str(spawn.get("defense_id", "")), {}).get("game_stats")
		if _check_number(spawn, "activation_range", sctx, 0.0, INF, false, true) and typeof(stats) == TYPE_DICTIONARY \
				and stats.has("range") and float(spawn["activation_range"]) < float(stats["range"]):
			_err(sctx, "activation_range cannot be less than the defense range")


## İsteğe bağlı `patrol`: savunma ya da yer hedefi (gemi, konvoy) başlangıç konumu ile `to` arasında `speed` hızıyla
## gidip gelir (KURALLAR §33, §65).
func _validate_patrols(m: Dictionary, ctx: String, world_size_ok: bool) -> void:
	for key in ["air_defense_spawns", "object_spawns"]:
		if typeof(m.get(key)) != TYPE_ARRAY:
			continue
		for spawn in m[key]:
			if typeof(spawn) != TYPE_DICTIONARY or not spawn.has("patrol"):
				continue
			var sctx := ctx + " › %s › %s › patrol" % [key, str(spawn.get("id", "?"))]
			var patrol: Variant = spawn["patrol"]
			if typeof(patrol) != TYPE_DICTIONARY:
				_err(sctx, "must be an object")
				continue
			_check_number(patrol, "speed", sctx, 0.0, INF, false, true)
			if _check_number_array(patrol, "to", sctx, 2) and world_size_ok:
				var to: Array = patrol["to"]
				var size: Array = m["world_size"]
				if to[0] < 0 or to[1] < 0 or to[0] > size[0] or to[1] > size[1]:
					_err(sctx, "'to' outside map bounds")


func _validate_spawn_list(m: Dictionary, ctx: String, world_size_ok: bool, list_key: String, ref_key: String,
		catalog: Dictionary, catalog_file: String, seen: Dictionary) -> void:
	if typeof(m.get(list_key)) != TYPE_ARRAY:
		_err(ctx, "'%s' must be a list" % list_key)
		return
	var spawns: Array = m[list_key]
	for i in spawns.size():
		var octx := "%s › %s[%d]" % [ctx, list_key, i]
		if typeof(spawns[i]) != TYPE_DICTIONARY:
			_err(octx, "item must be an object")
			continue
		var sp: Dictionary = spawns[i]
		if sp.has("ship_class") and (sp.get("target_id") != "patrol_ship" or sp.ship_class not in ["frigate", "corvette"]):
			_err(octx, "invalid ship_class for patrol_ship")
		if _check_string(sp, "id", octx):
			if seen.has(sp["id"]):
				_err(octx, "duplicate object id: '%s'" % sp["id"])
			seen[sp["id"]] = true
		if _check_string(sp, ref_key, octx) and not catalog.has(sp[ref_key]):
			_err(octx, "%s invalid reference: '%s' (not in %s)" % [ref_key, sp[ref_key], catalog_file])
		if _check_number_array(sp, "position", octx, 2) and world_size_ok:
			var pos: Array = sp["position"]
			var size: Array = m["world_size"]
			if float(pos[0]) < 0.0 or float(pos[0]) > float(size[0]) or float(pos[1]) < 0.0 or float(pos[1]) > float(size[1]):
				_err(octx, "position outside map bounds: %s" % [pos])


## Yalnız görüntü olan tank ve topçu bataryaları (isteğe bağlı, KURALLAR §93) ve hedefin kapı yönü (`facing_deg`).
func _validate_scenery(m: Dictionary, ctx: String, world_size_ok: bool, seen: Dictionary) -> void:
	for spawn in (m["object_spawns"] as Array if typeof(m.get("object_spawns")) == TYPE_ARRAY else []):
		if typeof(spawn) == TYPE_DICTIONARY and spawn.has("facing_deg"):
			_check_number(spawn, "facing_deg", ctx + " › object_spawns › " + str(spawn.get("id", "?")), 0.0, 360.0)
	if not m.has("scenery"):
		return
	_validate_spawn_list(m, ctx, world_size_ok, "scenery", "kind", _scenery_kinds(), "SCENERY_KINDS", seen)
	if typeof(m["scenery"]) == TYPE_ARRAY:
		for item in m["scenery"]:
			if typeof(item) == TYPE_DICTIONARY:
				_check_number(item, "facing_deg", ctx + " › scenery › " + str(item.get("id", "?")), 0.0, 360.0)


static func _scenery_kinds() -> Dictionary:
	var kinds := {}
	for kind in SCENERY_KINDS:
		kinds[kind] = true
	return kinds


## Ses: art arda çalınan parçalar (dalga biçimi, frekans geçişi, süre, ses seviyesi).
func _validate_sound(s: Dictionary, ctx: String) -> void:
	if typeof(s.get("segments")) != TYPE_ARRAY or (s["segments"] as Array).is_empty():
		_err(ctx, "'segments' must be a list with at least one item")
		return
	var segments: Array = s["segments"]
	for i in segments.size():
		var sctx := "%s › segments[%d]" % [ctx, i]
		if typeof(segments[i]) != TYPE_DICTIONARY:
			_err(sctx, "item must be an object")
			continue
		var seg: Dictionary = segments[i]
		if _check_string(seg, "waveform", sctx) and not SOUND_WAVEFORMS.has(seg["waveform"]):
			_err(sctx, "'waveform' invalid: '%s' (allowed: %s)" % [seg["waveform"], ", ".join(SOUND_WAVEFORMS)])
		if _check_string(seg, "fade", sctx) and not SOUND_FADES.has(seg["fade"]):
			_err(sctx, "'fade' invalid: '%s' (allowed: %s)" % [seg["fade"], ", ".join(SOUND_FADES)])
		_check_number(seg, "start_freq", sctx, 0.0, 20000.0)
		_check_number(seg, "end_freq", sctx, 0.0, 20000.0)
		_check_number(seg, "duration", sctx, 0.0, 10.0, false, true)
		_check_number(seg, "volume", sctx, 0.0, 1.0)


## Motor sesi döngüsü: katmanlar birlikte çalınır; döngü eklerinde tıkırtı olmaması için
## süre içinde her frekans tam sayıda devir yapmalıdır.
func _validate_engine(e: Dictionary, ctx: String) -> void:
	var duration_ok := _check_number(e, "duration", ctx, 0.0, 10.0, false, true)
	_check_number(e, "volume_db", ctx, -80.0, 12.0)
	_check_number(e, "min_pitch", ctx, 0.0, 4.0, false, true)
	_check_number(e, "max_pitch", ctx, 0.0, 4.0, false, true)
	_check_number(e, "tremolo_depth", ctx, 0.0, 1.0)
	if _check_number(e, "tremolo_freq", ctx, 0.0, 20000.0) and duration_ok:
		_check_whole_cycles(float(e["tremolo_freq"]), float(e["duration"]), ctx)
	if typeof(e.get("layers")) != TYPE_ARRAY or (e["layers"] as Array).is_empty():
		_err(ctx, "'layers' must be a list with at least one item")
		return
	var layers: Array = e["layers"]
	for i in layers.size():
		var lctx := "%s › layers[%d]" % [ctx, i]
		if typeof(layers[i]) != TYPE_DICTIONARY:
			_err(lctx, "item must be an object")
			continue
		var layer: Dictionary = layers[i]
		if _check_string(layer, "waveform", lctx) and not SOUND_WAVEFORMS.has(layer["waveform"]):
			_err(lctx, "'waveform' invalid: '%s' (allowed: %s)" % [layer["waveform"], ", ".join(SOUND_WAVEFORMS)])
		_check_number(layer, "volume", lctx, 0.0, 1.0)
		_check_number(layer, "smoothing", lctx, 0.0, 0.99)
		if _check_number(layer, "freq", lctx, 0.0, 20000.0) and duration_ok:
			_check_whole_cycles(float(layer["freq"]), float(e["duration"]), lctx)


func _check_whole_cycles(freq: float, duration: float, ctx: String) -> void:
	if not is_equal_approx(freq * duration, roundf(freq * duration)):
		_err(ctx, "frequency × duration must be an integer (loop): %s × %s" % [freq, duration])


func _validate_weather(w: Dictionary, ctx: String) -> void:
	if _check_string(w, "visual_effect", ctx) and not WEATHER_EFFECTS.has(w["visual_effect"]):
		_err(ctx, "'visual_effect' invalid: '%s' (allowed: %s)" % [w["visual_effect"], ", ".join(WEATHER_EFFECTS)])
	_check_number(w, "difficulty_level", ctx, 0.0, INF, true)
	var wind := _get_dict(w, "wind", ctx)
	if not wind.is_empty():
		_check_number(wind, "speed", ctx + " › wind", 0.0, INF)
		_check_number(wind, "direction_deg", ctx + " › wind", 0.0, 360.0)
	var stats := _get_dict(w, "game_stats", ctx)
	if not stats.is_empty():
		_check_number(stats, "hit_modifier", ctx + " › game_stats", -100.0, 100.0)
		var defense_hit := _get_dict(stats, "defense_hit_modifier", ctx + " › game_stats")
		if not defense_hit.is_empty():
			for sensor in ["radar", "infrared"]:
				_check_number(defense_hit, sensor, ctx + " › game_stats › defense_hit_modifier", -100.0, 100.0)
	var visual := _get_dict(w, "visual", ctx)
	if not visual.is_empty():
		var vctx := ctx + " › visual"
		_check_color(visual, "tint", vctx)
		_check_color(visual, "cloud_color", vctx)
		_check_number(visual, "cloud_count", vctx, 0.0, INF, true)
		_check_number(visual, "cloud_alpha", vctx, 0.0, 1.0)
		_check_range(visual, "cloud_radius_range", vctx)


## Hava savunması: yer nesnesi alanları (can, görünüm, hasar durumları) + atış değerleri.
func _validate_air_defense(d: Dictionary, ctx: String) -> void:
	_validate_ground_target(d, ctx)
	var stats := _get_dict(d, "game_stats", ctx)
	if not stats.is_empty():
		var sctx := ctx + " › game_stats"
		_check_number(stats, "range", sctx, 0.0, INF, false, true)
		_check_number(stats, "fire_interval", sctx, 0.0, INF, false, true)
		_check_number(stats, "hit_chance", sctx, 0.0, 100.0)
		_check_number(stats, "damage_to_aircraft", sctx, 0.0, INF, true, true)
		_check_number(stats, "lock_seconds", sctx, 0.0, INF)
		_check_number(stats, "ceiling_m", sctx, 0.0, INF, false, true)
		if _check_string(stats, "sensor", sctx) and not ["radar", "infrared"].has(stats["sensor"]):
			_err(sctx, "'sensor' must be 'radar' or 'infrared'")
	var visual := _get_dict(d, "visual", ctx)
	if not visual.is_empty() and _check_string(visual, "model", ctx + " › visual") and not DEFENSE_MODELS.has(visual["model"]):
		_err(ctx + " › visual", "'model' invalid: '%s' (allowed: %s)" % [visual["model"], ", ".join(DEFENSE_MODELS)])


func _validate_ground_target(t: Dictionary, ctx: String) -> void:
	_check_string(t, "sprite_id", ctx, true)
	_check_number(t, "max_hp", ctx, 0.0, INF, true, true)
	var visual := _get_dict(t, "visual", ctx)
	if not visual.is_empty():
		var vctx := ctx + " › visual"
		if _check_string(visual, "shape", vctx) and not GROUND_TARGET_SHAPES.has(visual["shape"]):
			_err(vctx, "'shape' invalid: '%s' (allowed: %s)" % [visual["shape"], ", ".join(GROUND_TARGET_SHAPES)])
		_check_number(visual, "size", vctx, 0.0, INF, false, true)
		if visual.has("size_m"):   # isteğe bağlı: gerçek boy; ölçekli haritada `size` yerine bundan türer (KURALLAR §117)
			_check_number(visual, "size_m", vctx, 0.0, INF, false, true)
		if visual.has("soldiers"):   # isteğe bağlı: çevresindeki asker sayısı (KURALLAR §58)
			_check_number(visual, "soldiers", vctx, 0, 30, true)
		if visual.has("buildings"):   # isteğe bağlı: çevresindeki kışla ve yatakhaneler (KURALLAR §58)
			if not visual["buildings"] is Array or visual["buildings"].size() > 4 \
					or not visual["buildings"].all(func(b): return CAMP_BUILDINGS.has(b)):
				_err(vctx, "'buildings' must be an array of at most 4 items (allowed: %s)" % ", ".join(CAMP_BUILDINGS))
		_check_color(visual, "color", vctx)
		_check_color(visual, "outline_color", vctx)
	if t.has("protection"):   # isteğe bağlı: dağ deposu (KURALLAR §92)
		var protection := _get_dict(t, "protection", ctx)
		_check_number(protection, "front_arc_deg", ctx + " › protection", 0.0, 360.0, false, true)
		_check_number(protection, "armor", ctx + " › protection", 0.0, INF, true)
		_check_number(protection, "hit_penalty", ctx + " › protection", 0.0, 100.0)
	_validate_visual_states(t, ctx)


## Hasar durumları: sağlamdan başlayıp azalan eşikler; sonuncusu 0 (devre dışı) olmalı.
func _validate_visual_states(t: Dictionary, ctx: String) -> void:
	if typeof(t.get("visual_states")) != TYPE_ARRAY or (t["visual_states"] as Array).size() < 2:
		_err(ctx, "'visual_states' must be a list with at least two items")
		return
	var states: Array = t["visual_states"]
	var seen := {}
	var previous := INF
	var valid := true
	for i in states.size():
		var sctx := "%s › visual_states[%d]" % [ctx, i]
		if typeof(states[i]) != TYPE_DICTIONARY:
			_err(sctx, "item must be an object")
			valid = false
			continue
		var st: Dictionary = states[i]
		if _check_string(st, "id", sctx):
			if seen.has(st["id"]):
				_err(sctx, "duplicate state id: '%s'" % st["id"])
			seen[st["id"]] = true
		if _check_number(st, "min_hp_percent", sctx, 0.0, 100.0):
			var v := float(st["min_hp_percent"])
			if v >= previous:
				_err(sctx, "min_hp_percent must be in descending order (value: %s)" % v)
				valid = false
			previous = v
		else:
			valid = false
	if valid and float(states[states.size() - 1]["min_hp_percent"]) != 0.0:
		_err(ctx, "the last visual_states item must have min_hp_percent=0 (disabled)")


func _validate_map_visual(v: Dictionary, ctx: String) -> void:
	if v.has("naval_route"):
		var route_ctx := ctx + " › naval_route"
		if typeof(v["naval_route"]) != TYPE_DICTIONARY:
			_err(route_ctx, "expected an object")
		else:
			var route: Dictionary = v["naval_route"]
			if _check_number(route, "period_seconds", route_ctx, 1, INF, false, true):
				_check_number(route, "dock_seconds", route_ctx, 0, float(route.period_seconds) - 1, false, true)
			if typeof(route.get("points")) != TYPE_ARRAY or route.points.size() < 3:
				_err(route_ctx, "expected at least three patrol points")
			else:
				for point in route.points:
					_check_number_array({"point": point}, "point", route_ctx, 2, 0)
	if v.has("piers"):
		if typeof(v["piers"]) != TYPE_ARRAY:
			errors.append(ctx + " › piers: dizi bekleniyor")
		else:
			for anchor in v["piers"]:
				_check_number_array({"pier": anchor}, "pier", ctx, 2)
	if v.has("lighthouse"):
		_check_number_array(v, "lighthouse", ctx, 2)
	for color_key in ["sea_color", "shallow_color", "foam_color", "sand_color", "land_color", "land_light_color", "land_dark_color",
			"forest_color", "forest_light_color", "mountain_color", "mountain_light_color", "mountain_shadow_color", "snow_color",
			"river_color", "road_color", "grid_color", "border_color", "base_color", "runway_color"]:
		_check_color(v, color_key, ctx)
	_check_number(v, "grid_step", ctx, 0.0, INF, false, true)
	_check_number(v, "island_radius_ratio", ctx, 0.0, 0.5, false, true)
	_check_number(v, "island_noise", ctx, 0.0, 0.5)
	_check_number(v, "island_point_count", ctx, 8.0, INF, true)
	_check_number(v, "tree_spacing", ctx, 8.0, INF)   # çok sık ağaç harita açılışını yavaşlatır
	_check_number(v, "snow_min_size", ctx, 0.0, INF)
	_validate_terrain(v, ctx)
	if v.has("islands"):
		_validate_islands(v["islands"], ctx)
	if v.has("lakes"):
		_validate_coastlines(v["lakes"], ctx)
	if v.has("coastlines"):
		_validate_coastlines(v["coastlines"], ctx)


## İsteğe bağlı çizilmiş kıyılar: her biri {points: en az 3 nokta, noise}.
func _validate_coastlines(list: Variant, ctx: String) -> void:
	if typeof(list) != TYPE_ARRAY:
		_err(ctx, "'coastlines' must be a list")
		return
	for i in (list as Array).size():
		var cctx := "%s › coastlines[%d]" % [ctx, i]
		var coast: Variant = list[i]
		if typeof(coast) != TYPE_DICTIONARY:
			_err(cctx, "must be an object")
			continue
		_check_number(coast, "noise", cctx, 0.0, INF)
		if typeof(coast.get("points")) != TYPE_ARRAY or (coast["points"] as Array).size() < 3:
			_err(cctx, "'points' must be a list of at least 3 points")
			continue
		for point in coast["points"]:
			if typeof(point) != TYPE_ARRAY or (point as Array).size() != 2:
				_err(cctx, "each point must be [x, y]")
				break


## İsteğe bağlı ada listesi: her biri {position: [x, y], radius}.
## Arazi süsleri: dağ sırtları {points, size_range}, ormanlar {position, radius}, nehirler {points, width}.
func _validate_terrain(v: Dictionary, ctx: String) -> void:
	for key in ["ridges", "forests", "rivers"]:
		if typeof(v.get(key)) != TYPE_ARRAY:
			_err(ctx, "'%s' must be a list" % key)
			continue
		var items: Array = v[key]
		for i in items.size():
			var ictx := "%s › %s[%d]" % [ctx, key, i]
			if typeof(items[i]) != TYPE_DICTIONARY:
				_err(ictx, "must be an object")
				continue
			var item: Dictionary = items[i]
			if key == "forests":
				_check_number_array(item, "position", ictx, 2)
				_check_number(item, "radius", ictx, 0.0, INF, false, true)
				continue
			_check_range(item, "size_range" if key == "ridges" else "width", ictx)
			var points: Variant = item.get("points")
			if typeof(points) != TYPE_ARRAY or (points as Array).size() < 2 \
					or not (points as Array).all(func(p): return typeof(p) == TYPE_ARRAY and (p as Array).size() == 2):
				_err(ictx, "'points' must contain at least two [x, y] points")


func _validate_islands(islands: Variant, ctx: String) -> void:
	if typeof(islands) != TYPE_ARRAY or (islands as Array).is_empty():
		_err(ctx, "'islands' must be a non-empty list")
		return
	for i in (islands as Array).size():
		var ictx := ctx + " › islands[%d]" % i
		if typeof(islands[i]) != TYPE_DICTIONARY:
			_err(ictx, "must be an object")
			continue
		_check_number_array(islands[i], "position", ictx, 2)
		_check_number(islands[i], "radius", ictx, 0.0, INF, false, true)
		if islands[i].has("stretch"):   # isteğe bağlı: eksenler boyunca uzatma
			_check_number_array(islands[i], "stretch", ictx, 2)


func _validate_settings(s: Dictionary, ctx: String) -> void:
	var languages: Variant = s.get("languages")
	if typeof(languages) != TYPE_ARRAY or (languages as Array).is_empty():
		_err(ctx, "'languages' must be a non-empty list of language ids")
	else:
		for id in languages:
			if typeof(id) != TYPE_STRING or not FileAccess.file_exists(LOCALE_PATH_FORMAT % id):
				_err(ctx, "language file not found: %s" % (LOCALE_PATH_FORMAT % str(id)))
	if _check_string(s, "locale", ctx) and typeof(languages) == TYPE_ARRAY and not (languages as Array).has(s["locale"]):
		_err(ctx, "'locale' must be one of 'languages': '%s'" % s["locale"])
	_check_number(s, "mission_seed", ctx, 0.0, 2147483647.0, true)
	var ui := _get_dict(s, "ui_settings", ctx)
	if not ui.is_empty():
		_check_number(ui, "message_seconds", ctx + " › ui_settings", 0.0, INF, false, true)
		_check_number(ui, "wreck_delay_seconds", ctx + " › ui_settings", 0.0, 10.0, false, true)
	var saving := _get_dict(s, "save_settings", ctx)
	if not saving.is_empty():
		_check_number(saving, "autosave_seconds", ctx + " › save_settings", 10.0, 3600.0, false, true)
	if _check_string(s, "start_mission_id", ctx) and not _missions.has(s["start_mission_id"]):
		_err(ctx, "start_mission_id invalid reference: '%s' (not in missions.json)" % s["start_mission_id"])
	_validate_difficulties(s, ctx)
	var fleet := _get_dict(s, "fleet_settings", ctx)
	if not fleet.is_empty():
		var flctx := ctx + " › fleet_settings"
		if _check_string(fleet, "aircraft_id", flctx) and not _aircraft.has(fleet["aircraft_id"]):
			_err(flctx, "aircraft_id invalid reference: '%s' (not in aircraft.json)" % fleet["aircraft_id"])
		for key in ["starting_aircraft", "repair_hp_per_day", "replacement_days"]:
			_check_number(fleet, key, flctx, 0.0, INF, true, true)
		if _check_number(fleet, "max_aircraft", flctx, 0.0, INF, true, true) and fleet.has("starting_aircraft") \
				and float(fleet["max_aircraft"]) < float(fleet["starting_aircraft"]):
			_err(flctx, "max_aircraft cannot be less than starting_aircraft")
		if fleet.has("starting_aircraft_ids"):
			if not (fleet["starting_aircraft_ids"] is Array) or (fleet["starting_aircraft_ids"] as Array).is_empty():
				_err(flctx, "starting_aircraft_ids must be a non-empty list")
			else:
				for type_id in fleet["starting_aircraft_ids"]:
					if not _aircraft.has(type_id):
						_err(flctx, "starting_aircraft_ids invalid reference: '%s' (not in aircraft.json)" % str(type_id))
				if fleet.has("max_aircraft") and float(fleet["max_aircraft"]) < float((fleet["starting_aircraft_ids"] as Array).size()):
					_err(flctx, "max_aircraft cannot be less than the starting_aircraft_ids count")
	var economy := _get_dict(s, "economy_settings", ctx)
	if not economy.is_empty():
		_check_number(economy, "starting_credits", ctx + " › economy_settings", 0.0, INF, true)
		_check_number(economy, "daily_credits", ctx + " › economy_settings", 0.0, INF, true)
		_check_number(economy, "credits_per_score_point", ctx + " › economy_settings", 0.0, INF)
		_check_number(economy, "repair_cost_per_hp", ctx + " › economy_settings", 0.0, INF, true)
	var wind := _get_dict(s, "wind_settings", ctx)
	if not wind.is_empty():
		_check_number(wind, "speed_effect_per_unit", ctx + " › wind_settings", 0.0, 0.05)
		_check_number(wind, "min_speed_factor", ctx + " › wind_settings", 0.0, 1.0, false, true)
	if s.has("career_levels"):   # kariyer seviyeleri ve uçak kilidi (KURALLAR §86)
		if typeof(s["career_levels"]) != TYPE_ARRAY:
			_err(ctx, "'career_levels' must be a list")
		else:
			for i in (s["career_levels"] as Array).size():
				var lctx := "%s › career_levels[%d]" % [ctx, i]
				var entry: Variant = s["career_levels"][i]
				if typeof(entry) != TYPE_DICTIONARY or int(entry.get("level", 0)) != i + 1 or typeof(entry.get("aircraft_ids")) != TYPE_ARRAY:
					_err(lctx, "must be an object with 'level' %d and an 'aircraft_ids' list" % (i + 1))
					continue
				for type_id in (entry["aircraft_ids"] as Array) + ([entry["gift_aircraft_id"]] if entry.has("gift_aircraft_id") else []):
					if not _aircraft.has(type_id):
						_err(lctx, "invalid aircraft reference: '%s'" % str(type_id))
				if entry.has("gift_aircraft_id") and not (entry["aircraft_ids"] as Array).has(entry["gift_aircraft_id"]):
					_err(lctx, "gift_aircraft_id must be one of the level's aircraft_ids")
				if entry.has("final_mission_id") and not _missions.has(entry["final_mission_id"]):
					_err(lctx, "final_mission_id invalid reference: '%s'" % str(entry["final_mission_id"]))
	var emergency_ids: Variant = s.get("fleet_settings", {}).get("emergency_aircraft_ids") if typeof(s.get("fleet_settings")) == TYPE_DICTIONARY else null
	if emergency_ids != null:   # acil durum uçakları (KURALLAR §87)
		if typeof(emergency_ids) != TYPE_ARRAY or (emergency_ids as Array).is_empty() \
				or (emergency_ids as Array).any(func(id): return not _aircraft.has(id)):
			_err(ctx + " › fleet_settings", "emergency_aircraft_ids must be a non-empty list of aircraft ids")
	var legacy_ids: Variant = s.get("fleet_settings", {}).get("legacy_aircraft_ids") if typeof(s.get("fleet_settings")) == TYPE_DICTIONARY else null
	if legacy_ids != null:   # eski kayıtlardaki uçak kimlikleri (KURALLAR §174)
		if typeof(legacy_ids) != TYPE_DICTIONARY:
			_err(ctx + " › fleet_settings", "legacy_aircraft_ids must be an object of old id to current id")
		else:
			for old_id in legacy_ids:
				if _aircraft.has(old_id) or not _aircraft.has(legacy_ids[old_id]):
					_err(ctx + " › fleet_settings", "legacy_aircraft_ids '%s' must be an unused id that points to an aircraft id" % str(old_id))
	if s.has("enemy_repair"):   # düşman onarımı (KURALLAR §83)
		var repair := _get_dict(s, "enemy_repair", ctx)
		_check_number(repair, "percent_per_day", ctx + " › enemy_repair", 0.0, 100.0, false, true)
		_check_number(repair, "damage_slowdown", ctx + " › enemy_repair", 0.0, 1.0)
		if repair.has("defense_return_days"):
			_check_number(repair, "defense_return_days", ctx + " › enemy_repair", 1, INF, true)
	if s.has("naval_damage"):   # hasarlı gemi kuralı (KURALLAR §183)
		var naval := _get_dict(s, "naval_damage", ctx)
		_check_number(naval, "return_below_percent", ctx + " › naval_damage", 0.0, 100.0)
		_check_number(naval, "immobile_below_percent", ctx + " › naval_damage", 0.0, 100.0)
		_check_number(naval, "return_speed_factor", ctx + " › naval_damage", 0.0, 1.0, false, true)
		_check_number(naval, "repair_percent_per_day", ctx + " › naval_damage", 0.0, 100.0, false, true)
	var degrade := _get_dict(s, "defense_degrade", ctx)
	if not degrade.is_empty():
		var gctx := ctx + " › defense_degrade"
		_check_number(degrade, "sensor_share", gctx, 0.0, 1.0)
		_check_number(degrade, "part_hp_share", gctx, 0.0, 1.0, false, true)
		_check_number(degrade, "range_loss", gctx, 0.0, 0.95)
		_check_number(degrade, "interval_gain", gctx, 0.0, 10.0)
		_check_number(degrade, "lock_gain", gctx, 0.0, 10.0)
	var defense_hit := _get_dict(s, "defense_hit", ctx)
	if not defense_hit.is_empty():
		var dctx := ctx + " › defense_hit"
		_check_number(defense_hit, "falloff_start", dctx, 0.0, 0.99)
		_check_number(defense_hit, "range_penalty", dctx, 0.0, 100.0)
		_check_number(defense_hit, "signature_penalty", dctx, 0.0, 100.0)
		if defense_hit.has("slow_penalty"):
			_check_number(defense_hit, "slow_penalty", dctx, 0.0, 100.0)
			_check_number(defense_hit, "slow_speed", dctx, 0.0, INF)
			_check_number(defense_hit, "fast_speed", dctx, float(defense_hit.get("slow_speed", 0.0)) + 1.0, INF)
		_check_number(defense_hit, "min_chance", dctx, 0.0, 100.0)
	var fog := _get_dict(s, "fog_settings", ctx)
	if not fog.is_empty():
		_check_number(fog, "cell_size", ctx + " › fog_settings", 8.0, 256.0)
		_check_color(fog, "color", ctx + " › fog_settings")
	if _check_string(s, "start_aircraft_id", ctx) and not _aircraft.has(s["start_aircraft_id"]):
		_err(ctx, "start_aircraft_id invalid reference: '%s' (not in aircraft.json)" % s["start_aircraft_id"])
	_validate_time_settings(s, ctx)
	var audio := _get_dict(s, "audio_settings", ctx)
	if not audio.is_empty():
		var actx := ctx + " › audio_settings"
		_check_number(audio, "master_volume_db", actx, -80.0, 12.0)
		_check_number(audio, "default_volume_percent", actx, 0.0, 100.0, true)
		_check_number(audio, "voices", actx, 0.0, 64.0, true, true)
		_check_number(audio, "mix_rate", actx, 8000.0, 48000.0, true)
		_check_number(audio, "engine_fade_out_seconds", actx, 0.0, 10.0, false, true)
	var scoring := _get_dict(s, "scoring", ctx)
	if not scoring.is_empty():
		var scx := ctx + " › scoring"
		_check_number(scoring, "points_per_target", scx, 0.0, INF, true)
		_check_number(scoring, "survival_bonus", scx, 0.0, INF, true)
		_check_number(scoring, "points_per_energy", scx, 0.0, INF, true)
	# İsteğe bağlı (KURALLAR §63): hazırlık ekranında seçili gelen hava ("random" ya da bir hava) ve rastgele seçimin ağırlıkları.
	if s.has("briefing_weather_id") and (typeof(s["briefing_weather_id"]) != TYPE_STRING
			or (s["briefing_weather_id"] != "random" and not _weather.has(s["briefing_weather_id"]))):
		_err(ctx, "briefing_weather_id must be 'random' or a weather id: '%s'" % s["briefing_weather_id"])
	if s.has("weather_random_weights"):
		var weights: Variant = s["weather_random_weights"]
		if typeof(weights) != TYPE_DICTIONARY:
			_err(ctx, "'weather_random_weights' must be an object")
		else:
			for id in weights:
				if not _weather.has(id):
					_err(ctx, "weather_random_weights invalid reference: '%s' (not in weather.json)" % id)
				_check_number(weights, id, ctx + " › weather_random_weights", 0.0, INF)
	if _check_string(s, "start_weather_id", ctx) and not _weather.has(s["start_weather_id"]):
		_err(ctx, "start_weather_id invalid reference: '%s' (not in weather.json)" % s["start_weather_id"])
	_validate_default_loadout(s, ctx)
	var dbg := _get_dict(s, "debug_settings", ctx)
	if not dbg.is_empty():
		_check_number(dbg, "damage_per_click", ctx + " › debug_settings", 0.0, INF, true, true)
	var inp := _get_dict(s, "input_settings", ctx)
	if inp.is_empty():
		return
	var ictx := ctx + " › input_settings"
	_check_number(inp, "pan_speed", ictx, 0.0, INF, false, true)
	var min_ok := _check_number(inp, "zoom_min", ictx, 0.0, INF, false, true)
	var max_ok := _check_number(inp, "zoom_max", ictx, 0.0, INF, false, true)
	var start_ok := _check_number(inp, "zoom_start", ictx, 0.0, INF, false, true)
	_check_number(inp, "zoom_step", ictx, 1.0, INF, false, true)
	_check_number(inp, "select_min_screen_radius", ictx, 0.0, INF)
	if min_ok and max_ok:
		if float(inp["zoom_min"]) > float(inp["zoom_max"]):
			_err(ictx, "zoom_min (%s) cannot be greater than zoom_max (%s)" % [inp["zoom_min"], inp["zoom_max"]])
		elif start_ok and (float(inp["zoom_start"]) < float(inp["zoom_min"]) or float(inp["zoom_start"]) > float(inp["zoom_max"])):
			_err(ictx, "zoom_start must be between zoom_min and zoom_max")


## time_modes: 0 (duraklat) ile başlayan, artan çarpanlar. time_settings: adım ve kare üst sınırları.
func _validate_difficulties(s: Dictionary, ctx: String) -> void:
	var levels: Variant = s.get("difficulty_levels")
	if typeof(levels) != TYPE_ARRAY or (levels as Array).is_empty():
		_err(ctx, "difficulty_levels must be a non-empty list")
		return
	var ids := {}
	for i in (levels as Array).size():
		var lctx := ctx + " › difficulty_levels[%d]" % i
		var level: Variant = levels[i]
		if typeof(level) != TYPE_DICTIONARY:
			_err(lctx, "must be an object")
			continue
		if _check_string(level, "id", lctx):
			if ids.has(level["id"]):
				_err(lctx, "duplicate id: '%s'" % level["id"])
			ids[level["id"]] = true
		_check_number(level, "hit_chance_modifier", lctx, -100.0, 100.0)
		_check_number(level, "fire_interval_multiplier", lctx, 0.0, INF, false, true)
		_check_number(level, "reward_multiplier", lctx, 0.0, INF)
	if _check_string(s, "start_difficulty_id", ctx) and not ids.has(s["start_difficulty_id"]):
		_err(ctx, "start_difficulty_id invalid reference: '%s'" % s["start_difficulty_id"])


func _validate_time_settings(s: Dictionary, ctx: String) -> void:
	if _check_number_array(s, "time_modes", ctx, 0, 0.0):
		var modes: Array = s["time_modes"]
		if modes.size() < 2 or float(modes[0]) != 0.0:
			_err(ctx, "time_modes must have at least two items and start with 0 (pause)")
		for i in range(1, modes.size()):
			if float(modes[i]) <= float(modes[i - 1]):
				_err(ctx, "time_modes must be in ascending order (value: %s)" % modes[i])
	var ts := _get_dict(s, "time_settings", ctx)
	if not ts.is_empty():
		var tctx := ctx + " › time_settings"
		var step_ok := _check_number(ts, "max_step_seconds", tctx, 0.0, INF, false, true)
		var frame_ok := _check_number(ts, "max_frame_seconds", tctx, 0.0, INF, false, true)
		if step_ok and frame_ok and float(ts["max_step_seconds"]) > float(ts["max_frame_seconds"]):
			_err(tctx, "max_step_seconds cannot be greater than max_frame_seconds")
		var start_ok := _check_number(ts, "start_multiplier", tctx, 0.0, INF, false, true)
		var modes: Variant = s.get("time_modes")
		if start_ok and modes is Array and not (modes as Array).has(ts["start_multiplier"]) \
				and not (modes as Array).map(func(m): return float(m)).has(float(ts["start_multiplier"])):
			_err(tctx, "start_multiplier must be one of time_modes (value: %s)" % ts["start_multiplier"])
		var return_ok := _check_number(ts, "return_multiplier", tctx, 0.0, INF, false, true)
		if return_ok and modes is Array \
				and not (modes as Array).map(func(m): return float(m)).has(float(ts["return_multiplier"])):
			_err(tctx, "return_multiplier must be one of time_modes (value: %s)" % ts["return_multiplier"])


## default_loadout: {mühimmat_id: adet}; kimlikler kayıtlı olmalı, toplam maliyet araç kapasitesini aşmamalı.
func _validate_default_loadout(s: Dictionary, ctx: String) -> void:
	var loadout := _get_dict(s, "default_loadout", ctx)
	if loadout.is_empty():
		return
	var lctx := ctx + " › default_loadout"
	var total := 0
	var valid := true
	for munition_id in loadout:
		if not _munitions.has(munition_id):
			_err(lctx, "invalid reference: '%s' (not in munitions.json)" % munition_id)
			valid = false
		elif not _check_number(loadout, munition_id, lctx, 0.0, INF, true, true):
			valid = false
		else:
			total += int(loadout[munition_id]) * int(_munitions[munition_id]["game_stats"]["capacity_cost"])
	var aircraft_id := str(s.get("start_aircraft_id", ""))
	var stats: Variant = _aircraft.get(aircraft_id, {}).get("game_stats")
	if valid and typeof(stats) == TYPE_DICTIONARY and stats.has("equipment_slots"):
		var slots := int(stats["equipment_slots"])
		if total > slots:
			_err(lctx, "total cost (%d) exceeds the aircraft capacity (%d)" % [total, slots])


# --- Küçük denetim yardımcıları -------------------------------------------

func _err(ctx: String, message: String) -> void:
	errors.append("%s: %s" % [ctx, message])


func _get_dict(d: Dictionary, key: String, ctx: String) -> Dictionary:
	if typeof(d.get(key)) != TYPE_DICTIONARY or (d[key] as Dictionary).is_empty():
		_err(ctx, "'%s' must be a non-empty object" % key)
		return {}
	return d[key]


func _check_string(d: Dictionary, key: String, ctx: String, allow_empty := false) -> bool:
	if not d.has(key):
		_err(ctx, "required field missing: '%s'" % key)
		return false
	if typeof(d[key]) != TYPE_STRING:
		_err(ctx, "'%s' must be a string" % key)
		return false
	if not allow_empty and d[key] == "":
		_err(ctx, "'%s' cannot be empty" % key)
		return false
	return true


func _check_number(d: Dictionary, key: String, ctx: String, min_value := -INF, max_value := INF, integer := false, exclusive_min := false) -> bool:
	if not d.has(key):
		_err(ctx, "required field missing: '%s'" % key)
		return false
	var t := typeof(d[key])
	if t != TYPE_FLOAT and t != TYPE_INT:
		_err(ctx, "'%s' must be a number" % key)
		return false
	var v := float(d[key])
	if integer and not is_equal_approx(v, roundf(v)):
		_err(ctx, "'%s' must be an integer (value: %s)" % [key, v])
		return false
	if v < min_value or v > max_value or (exclusive_min and v <= min_value):
		_err(ctx, "'%s' out of range (value: %s)" % [key, v])
		return false
	return true


func _check_color(d: Dictionary, key: String, ctx: String) -> bool:
	if not _check_string(d, key, ctx):
		return false
	if not (d[key] as String).is_valid_html_color():
		_err(ctx, "'%s' is not a valid color: '%s'" % [key, d[key]])
		return false
	return true


## Sayı listesi denetler. count 0 ise en az bir öğe yeterlidir.
func _check_number_array(d: Dictionary, key: String, ctx: String, count: int, min_value := -INF, exclusive_min := false) -> bool:
	if not d.has(key):
		_err(ctx, "required field missing: '%s'" % key)
		return false
	if typeof(d[key]) != TYPE_ARRAY:
		_err(ctx, "'%s' must be a list" % key)
		return false
	var arr: Array = d[key]
	if (count > 0 and arr.size() != count) or arr.is_empty():
		_err(ctx, "'%s' must have %s item(s)" % [key, str(count) if count > 0 else "at least one"])
		return false
	for item in arr:
		var t := typeof(item)
		if t != TYPE_FLOAT and t != TYPE_INT:
			_err(ctx, "'%s' must contain only numbers" % key)
			return false
		if float(item) < min_value or (exclusive_min and float(item) <= min_value):
			_err(ctx, "'%s' has an out-of-range value: %s" % [key, item])
			return false
	return true


## [en az, en çok] biçiminde, pozitif ve sıralı iki sayı bekler.
func _check_range(d: Dictionary, key: String, ctx: String) -> bool:
	if not _check_number_array(d, key, ctx, 2, 0.0, true):
		return false
	if float(d[key][0]) > float(d[key][1]):
		_err(ctx, "'%s' must be in [min, max] order" % key)
		return false
	return true
