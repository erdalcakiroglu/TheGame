extends Node2D
## Görev sahnesinin kökü: katalogları kullanır (hazırlık ekranından gelmediyse kendisi yükler);
## başarısızsa hatayı ekranda gösterir, başarılıysa harita, yer nesneleri, araç, kamera, HUD, denetleyiciler,
## seed'li rastgelelik, hava durumu, oyun saati ve olay kaydını kurar.
## Oyun zamanı tek yerden ilerler: GameClock adımları _advance() ile araç ve savunmaya verilir.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const MissionHud := preload("res://scripts/ui/mission_hud.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const EventLog := preload("res://scripts/systems/event_log.gd")
const AirDefenseSystem := preload("res://scripts/systems/air_defense_system.gd")
const GameClock := preload("res://scripts/core/game_clock.gd")
const MissionController := preload("res://scripts/systems/mission_controller.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const EngineSound := preload("res://scripts/systems/engine_sound.gd")
const VolumeControl := preload("res://scripts/ui/volume_control.gd")
const FogSystem := preload("res://scripts/systems/fog_system.gd")
const FogView := preload("res://scripts/entities/fog_view.gd")
const EffectView := preload("res://scripts/entities/effect_view.gd")
const MotionView := preload("res://scripts/entities/motion_view.gd")
const WeatherView := preload("res://scripts/entities/weather_view.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")
const AirDefenseScene := preload("res://scenes/entities/air_defense.tscn")
const EVENT_LOG_PATH := "user://last_mission_log.json"
const DEFENSE_STREAM_SALT := 0x9E3779B1   # savunma zarları, oyuncunun zar akışından ayrı bir akış kullanır
const WEATHER_VISUAL_SALT := 0x5A5A5A     # bulut yerleşimi: görsel akış, oyun zarlarından ayrı

## Hazırlık ekranı başlatırken bunları doldurur. Doğrudan açılırsa (F6) boş kalır ve varsayılanlar kullanılır.
var catalog: RefCounted = null
var loadout: Dictionary = {}
var weather_id := ""
var mission_id := ""
var difficulty_id := ""
var aircraft_uid := ""   # hangardan seçilen uçak; boşsa varsayılan tip

@onready var _map_view: Node2D = $MapView
@onready var _ground_objects_root: Node2D = $GroundObjects
@onready var _aircraft: Node2D = $Aircraft
@onready var _camera: Camera2D = $Camera
@onready var _command_controller: Node = $CommandController
@onready var _debug_damage_controller: Node = $DebugDamageController

var _ground_objects: Array = []   # oyuncunun ateş edebildiği tüm yer nesneleri (savunma dahil)
var _air_defenses: Array = []
var _defense_system: RefCounted
var _controller: RefCounted      # MissionController
var _combat: RefCounted
var _clock: RefCounted
var _fog: RefCounted             # FogSystem
var _hud: CanvasLayer
var _engine_sound: Node
var _sfx: Node           # SfxPlayer
var _effects: Node2D     # EffectView
var _fog_view: Node2D
var _weather_view: Node2D
var _motion: Node2D      # MotionView: gölge, iz, duman
var _wind_to := Vector2.ZERO
var _shot_count := 0     # ıska noktasını sırayla farklı yöne koymak için
var _speed_keys := {}             # eylem adı -> çarpan
var _event_log := EventLog.new()


func _ready() -> void:
	UiTheme.apply()
	InputSetup.register_actions()
	if catalog == null:
		catalog = CatalogLoader.new()
		if not catalog.load_all():
			_show_errors(catalog.errors)
			return
	var settings: Dictionary = catalog.settings
	var locale_error := Texts.load_locale(str(settings["locale"]))
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	# Hangardan boş yükleme geçerlidir (keşif); yalnızca doğrudan açılışta varsayılan kullanılır.
	if loadout.is_empty() and aircraft_uid == "":
		loadout = settings["default_loadout"]
	if weather_id == "":
		weather_id = str(settings["start_weather_id"])
	if mission_id == "":
		mission_id = str(settings["start_mission_id"])
	if difficulty_id == "":
		difficulty_id = str(settings["start_difficulty_id"])
	if catalog.get_difficulty(difficulty_id).is_empty():
		_show_errors(PackedStringArray(["Zorluk bulunamadı: '%s'" % difficulty_id]))
		return
	var mission_data: Dictionary = _get_mission_data()
	if mission_data.is_empty():
		_show_errors(PackedStringArray(["Görev bulunamadı: '%s'" % mission_id]))
		return
	var input_settings: Dictionary = settings["input_settings"]
	var map_data: Dictionary = _get_map_data(str(mission_data["map_id"]))
	var type_id := str(settings["start_aircraft_id"])
	var aircraft_name := ""
	var aircraft_hp := 0
	var credits := -1   # hangar dışı görevde kredi sınırı yoktur
	if aircraft_uid != "":
		var state: RefCounted = SaveService.load_or_create(catalog)["state"]
		var entry: Dictionary = state.get_aircraft(aircraft_uid)
		credits = state.credits
		if entry.is_empty():
			_show_errors(PackedStringArray(["Hangarda uçak bulunamadı: '%s'" % aircraft_uid]))
			return
		if int(entry["repair_days"]) > 0:
			_show_errors(PackedStringArray(["Uçak tamirde: '%s'" % entry["name"]]))
			return
		type_id = str(entry["type_id"])
		aircraft_hp = int(entry["hp"])
		aircraft_name = str(entry["name"])
	var aircraft_data: Dictionary = catalog.get_aircraft(type_id)
	var weather_data: Dictionary = catalog.get_weather(weather_id)
	if weather_data.is_empty():
		_show_errors(PackedStringArray(["Hava durumu bulunamadı: '%s'" % weather_id]))
		return
	for munition_id in loadout:
		if int(loadout[munition_id]) > 0 and not (aircraft_data["equipment_ids"] as Array).has(str(munition_id)):
			_show_errors(PackedStringArray(["Bu araç '%s' mühimmatını taşıyamaz." % munition_id]))
			return
	var slots := int(aircraft_data["game_stats"]["equipment_slots"])
	if LoadoutRules.total_cost(loadout, catalog) > slots:
		_show_errors(PackedStringArray(["Yükleme maliyeti araç kapasitesini aşıyor."]))
		return
	if credits >= 0 and LoadoutRules.credit_cost(loadout, catalog) > credits:
		_show_errors(PackedStringArray(["Yükleme bedeli eldeki krediyi aşıyor."]))
		return
	var world_size := Vector2(map_data["world_size"][0], map_data["world_size"][1])
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_map_view.setup(map_data)
	_spawn_ground_objects(mission_data)
	_spawn_air_defenses(mission_data, float(aircraft_data["game_stats"]["lock_multiplier"]))
	_aircraft.setup(aircraft_data, Vector2(spawn[0], spawn[1]), world_size, float(map_data["base_radius"]))
	if aircraft_name != "":
		_aircraft.display_name = aircraft_name
	_aircraft.set_runway(float(map_data["runway_heading_deg"]))
	_aircraft.set_loadout(loadout)
	var prices := {}
	for munition in catalog.get_all_munitions():
		prices[str(munition["id"])] = int(munition["game_stats"]["credit_cost"])
	_aircraft.set_ammo_budget(prices, credits)
	if aircraft_hp > 0:
		_aircraft.hp = mini(aircraft_hp, _aircraft.max_hp)
	var wind: Dictionary = weather_data["wind"]
	_wind_to = -Vector2.UP.rotated(deg_to_rad(float(wind["direction_deg"])))
	_aircraft.set_wind(float(wind["speed"]), float(wind["direction_deg"]),
		float(settings["wind_settings"]["speed_effect_per_unit"]), float(settings["wind_settings"]["min_speed_factor"]))
	var ranges := {}
	for munition in catalog.get_all_munitions():
		ranges[str(munition["id"])] = float(munition["game_stats"]["range"])
	_aircraft.set_munition_ranges(ranges)
	_setup_fog(mission_data, world_size, settings["fog_settings"])
	_camera.setup(world_size, input_settings)
	_setup_weather(weather_data, world_size, int(map_data["seed"]))
	_clock = GameClock.new(settings["time_modes"], settings["time_settings"])
	_setup_speed_keys(settings["time_modes"])
	var mission_seed := int(settings["mission_seed"])
	if mission_seed == 0:
		mission_seed = RandomService.make_seed_from_clock()
	var combat := CombatSystem.new(catalog, RandomService.new(mission_seed), _clock)
	combat.hit_modifier = float(weather_data["game_stats"]["hit_modifier"])
	_combat = combat
	_command_controller.setup(_aircraft, _camera, input_settings, _ground_objects, combat)
	_debug_damage_controller.setup(_ground_objects, _camera, settings["debug_settings"],
		float(input_settings["select_min_screen_radius"]))
	_defense_system = AirDefenseSystem.new(_air_defenses, _aircraft, RandomService.new(mission_seed ^ DEFENSE_STREAM_SALT))
	# Görev hedefleri: savunma hariç tüm yer nesneleri. Savunma hedef sayılmaz (KURALLAR §15).
	var objectives: Array = _ground_objects.filter(func(o): return not _air_defenses.has(o))
	_controller = MissionController.new(_aircraft, objectives, _clock, mission_data, settings["scoring"],
		loadout, {"seed": mission_seed, "weather_id": weather_id, "mission_id": mission_id, "aircraft_uid": aircraft_uid,
			"difficulty_id": difficulty_id})
	_controller.finished.connect(_on_mission_finished)
	var hud := MissionHud.new()
	add_child(hud)
	hud.setup(_aircraft, combat, catalog, settings["ui_settings"], _defense_system, _clock, str(weather_data["display_name"]), _controller)
	_hud = hud
	hud.add_panels(_clock, aircraft_data, weather_data, _command_controller, _air_defenses)
	hud.show_mission_name(str(mission_data["display_name"]))
	hud.abandon_requested.connect(_controller.abandon)
	hud.show_message(Texts.t("hud.seed", [mission_seed]))
	_setup_sfx(combat, hud)
	_setup_effects(combat)
	_engine_sound = EngineSound.new()
	add_child(_engine_sound)
	_engine_sound.setup(_aircraft, _clock, catalog.get_engine(str(aircraft_data["engine_sound"])), settings["audio_settings"],
		float(aircraft_data["game_stats"]["move_speed"]))
	hud.add_volume_control(VolumeControl.new())
	_defense_system.activated.connect(func(defense_id: String):
		_hud.show_message(Texts.t("defense.activated"))
		_event_log.record(_clock.elapsed, defense_id, "defense_activated", {}))
	_connect_event_log(combat, aircraft_data, mission_seed, weather_id)


## Gerçek kare süresi GameClock ile oyun adımlarına bölünür; çarpan yalnızca orada uygulanır.
func _process(delta: float) -> void:
	# Görev bitince (enkaz beklemesi) zaman düğmeleri oyunu yeniden ilerletmez.
	if _clock == null or _controller.status != _controller.Status.RUNNING:
		return
	for step in _clock.steps(delta):
		_advance(step)
		if _controller.status != _controller.Status.RUNNING:
			break


func _advance(game_step: float) -> void:
	_aircraft.tick(game_step)
	_defense_system.tick(game_step)
	_update_fog(true)
	_controller.check()


func _unhandled_input(event: InputEvent) -> void:
	if _clock == null:
		return
	if event.is_action_pressed(&"pause_toggle"):
		_clock.toggle_pause()
	else:
		for action in _speed_keys:
			if event.is_action_pressed(action):
				_clock.set_speed(_speed_keys[action])


## 1/2/3 tuşları, time_modes listesinde 0'dan sonraki ilk üç modu seçer.
func _setup_speed_keys(time_modes: Array) -> void:
	var actions := [&"speed_1", &"speed_2", &"speed_3"]
	for i in actions.size():
		if i + 1 < time_modes.size():
			_speed_keys[actions[i]] = float(time_modes[i + 1])


func _exit_tree() -> void:
	if not _event_log.entries.is_empty():
		_event_log.save(EVENT_LOG_PATH)


func _setup_weather(weather_data: Dictionary, world_size: Vector2, map_seed: int) -> void:
	var view: Node2D = WeatherView.new()
	_weather_view = view
	add_child(view)
	view.setup(weather_data, world_size, map_seed ^ WEATHER_VISUAL_SALT)


## lock_multiplier: düşük görünürlüklü araca savunmaların kilitlenme süresi uzar.
func _spawn_air_defenses(mission_data: Dictionary, lock_multiplier: float) -> void:
	for spawn in mission_data["air_defense_spawns"]:
		var defense: Node2D = AirDefenseScene.instantiate()
		_ground_objects_root.add_child(defense)
		var data: Dictionary = catalog.get_air_defense(str(spawn["defense_id"]))
		var pos: Array = spawn["position"]
		defense.setup(str(spawn["id"]), data, Vector2(pos[0], pos[1]))
		var stats := DifficultyRules.defense_stats(data["game_stats"], catalog.get_difficulty(difficulty_id))
		stats["lock_seconds"] = float(stats["lock_seconds"]) * lock_multiplier
		defense.configure(stats)
		if spawn.has("patrol"):
			var to: Array = spawn["patrol"]["to"]
			defense.set_patrol(Vector2(to[0], to[1]), float(spawn["patrol"]["speed"]))
		if spawn.has("activation_range"):
			defense.set_dormant(float(spawn["activation_range"]))
		_air_defenses.append(defense)
		_ground_objects.append(defense)


func _spawn_ground_objects(mission_data: Dictionary) -> void:
	for spawn in mission_data["object_spawns"]:
		var obj: Node2D = GroundObjectScene.instantiate()
		_ground_objects_root.add_child(obj)
		var pos: Array = spawn["position"]
		obj.setup(str(spawn["id"]), catalog.get_ground_target(str(spawn["target_id"])), Vector2(pos[0], pos[1]))
		_ground_objects.append(obj)


## Sis aracın altında, yer nesnelerinin üstünde çizilir; sis altındaki nesneler görünmez ve hedeflenemez.
func _setup_fog(mission_data: Dictionary, world_size: Vector2, fog_settings: Dictionary) -> void:
	_fog = FogSystem.new(world_size, mission_data["fog_zones"], float(fog_settings["cell_size"]))
	var view: Node2D = FogView.new()
	_fog_view = view
	add_child(view)
	move_child(view, _aircraft.get_index())
	view.setup(_fog, Color.html(fog_settings["color"]))
	_aircraft.z_index = 2   # görülmüş yer nesnelerinin (z 1) üstünde kalır
	for obj in _ground_objects:
		obj.visible = _fog.is_revealed(obj.position)
	_update_fog(false)


## Sensör ve kamera ile sisi açar; yeni ortaya çıkan nesneyi duyurur.
func _update_fog(announce: bool) -> void:
	if not _aircraft.is_disabled:
		_fog.reveal(_aircraft.position, _aircraft.get_forward(), _aircraft.sensors)
	# Her adımda bakılır: devriyedeki savunma daha önce açılmış bölgeye de girebilir.
	for obj in _ground_objects:
		if not obj.visible and _fog.is_revealed(obj.position):
			obj.visible = true
			if announce:
				_hud.show_message(Texts.t("fog.spotted", [obj.display_name]))
				_event_log.record(_clock.elapsed, obj.instance_id, "target_spotted", {})
	# Görülen nesne ve yazıları sisin üstünde çizilir (devriye savunması sise girse de görünür kalır).
	for obj in _ground_objects:
		if obj.visible:
			obj.z_index = 1


## Oyun olaylarını sinyallerden dinleyip olay kaydına yazar (kayıt oyun durumunu değiştirmez).
func _connect_event_log(combat: RefCounted, aircraft_data: Dictionary, mission_seed: int, used_weather_id: String) -> void:
	var aircraft_id := str(aircraft_data["id"])
	_event_log.record(_clock.elapsed, "mission", "mission_started",
		{"seed": mission_seed, "mission": mission_id, "aircraft": aircraft_id, "weather": used_weather_id, "difficulty": difficulty_id,
			"loadout": loadout.duplicate()})
	_clock.speed_changed.connect(func(multiplier: float):
		_event_log.record(_clock.elapsed, "clock", "time_speed_changed", {"multiplier": multiplier}))
	_aircraft.move_commanded.connect(func(target: Vector2):
		_event_log.record(_clock.elapsed, aircraft_id, "move_command", {"x": snappedf(target.x, 0.1), "y": snappedf(target.y, 0.1)}))
	_aircraft.move_rejected.connect(func(target: Vector2):
		_event_log.record(_clock.elapsed, aircraft_id, "move_rejected", {"x": snappedf(target.x, 0.1), "y": snappedf(target.y, 0.1)}))
	_aircraft.state_changed.connect(func(new_state: int):
		_event_log.record(_clock.elapsed, aircraft_id, "state_changed", {"state": _aircraft.State.keys()[new_state]}))
	combat.attack_resolved.connect(func(result: Dictionary):
		var event_type := "attack" if result["ok"] else "attack_rejected"
		_event_log.record(_clock.elapsed, aircraft_id, event_type, result.duplicate()))
	_defense_system.defense_fired.connect(func(result: Dictionary):
		_event_log.record(_clock.elapsed, str(result["defense_id"]), "defense_attack", result.duplicate()))
	_aircraft.returning_started.connect(func():
		_event_log.record(_clock.elapsed, aircraft_id, "returning_started", {"energy": int(_aircraft.energy)}))
	_aircraft.serviced.connect(func():
		_event_log.record(_clock.elapsed, aircraft_id, "serviced", {"landing_energy": int(_aircraft.landing_energy)}))
	_aircraft.disabled.connect(func():
		_event_log.record(_clock.elapsed, aircraft_id, "aircraft_disabled", {}))
	for obj in _ground_objects:
		obj.disabled.connect(func():
			_event_log.record(_clock.elapsed, obj.instance_id, "target_disabled", {}))


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	_aircraft.visible = false
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)


## Görev bitti: sonucu olay kaydına yazar ve sonuç ekranına geçer.
func _on_mission_finished(result: Dictionary) -> void:
	if _engine_sound != null:
		_engine_sound.update()   # iniş anında bitti: sönme, son uçuş sesinden başlar
		_engine_sound.release()
	_clock.set_speed(0.0)
	_event_log.record(_clock.elapsed, "mission", "mission_finished", result.duplicate(true))
	_apply_to_fleet(result)
	# Uçak düştüyse enkaz patlaması görülsün diye sonuç ekranı kısa süre bekler (kayıt hemen yazılır).
	if FleetRules.LOSS_REASONS.has(str(result["reason"])) and _effects != null:
		_effects.run_while_paused = true
		_motion.run_while_paused = true
		await get_tree().create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"])).timeout
	SceneFlow.go_to_results(get_tree(), result, catalog, loadout, weather_id)


## Ses geri bildirimi: oyun olaylarını sinyallerden dinler, oyun durumunu değiştirmez.
func _setup_sfx(combat: RefCounted, hud: Node) -> void:
	var sfx := SfxPlayer.new()
	_sfx = sfx
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(hud)
	_defense_system.lock_started.connect(func(_id: String): sfx.play("lock_on"))
	_defense_system.activated.connect(func(_id: String): sfx.play("warning"))
	_aircraft.selected_changed.connect(func(is_selected: bool):
		if is_selected:
			sfx.play("select"))
	_aircraft.move_commanded.connect(func(_target): sfx.play("move"))
	_aircraft.move_rejected.connect(func(_target): sfx.play("error"))
	_aircraft.move_blocked.connect(func(_reason): sfx.play("error"))
	_aircraft.returning_started.connect(func(): sfx.play("warning"))
	# İsabet ve patlama sesleri, görüntüdeki mühimmat varınca çalar (_effects bu noktadan sonra kurulur).
	_aircraft.disabled.connect(func():
		_effects.after(_defense_flight_time() if _aircraft.disabled_reason == "hp" else 0.0, sfx.play.bind("aircraft_down")))
	_aircraft.serviced.connect(func(): sfx.play("select"))
	combat.attack_resolved.connect(func(result: Dictionary):
		if not result["ok"]:
			sfx.play("error")
		else:
			var target: Node2D = _find_ground_object(str(result["target_id"]))
			sfx.play("launch")
			_effects.after(_flight_time(_aircraft.position, target.position), sfx.play.bind("hit" if result["hit"] else "miss")))
	_defense_system.defense_fired.connect(func(result: Dictionary):
		sfx.play("defense_fire")
		if result["hit"]:
			_effects.after(_defense_flight_time(), sfx.play.bind("aircraft_hit")))
	for obj in _ground_objects:
		obj.disabled.connect(func():
			_effects.after(_flight_time(_aircraft.position, obj.position), sfx.play.bind("explosion")))


## Görsel geri bildirim: oyun olaylarını sinyallerden dinler, oyun durumunu değiştirmez.
func _setup_effects(combat: RefCounted) -> void:
	_motion = MotionView.new()
	add_child(_motion)
	_motion.setup(_clock, _aircraft, _ground_objects, _wind_to)
	_effects = EffectView.new()
	add_child(_effects)
	_effects.setup(_clock)
	combat.attack_resolved.connect(_on_attack_effect)
	_defense_system.defense_fired.connect(_on_defense_effect)
	# Vurularak düşen uçağın patlaması, gelen mühimmatın varışını bekler.
	_aircraft.disabled.connect(func():
		_effects.spawn("explosion", _aircraft.position, EffectView.DEFENSE_FLIGHT if _aircraft.disabled_reason == "hp" else 0.0))
	for obj in _ground_objects:
		obj.disabled.connect(func():
			_effects.spawn("explosion", obj.position, _flight_time(_aircraft.position, obj.position)))


func _on_attack_effect(result: Dictionary) -> void:
	if not result["ok"]:
		return
	var target: Node2D = _find_ground_object(str(result["target_id"]))
	var at: Vector2 = target.position if result["hit"] else target.position + _miss_offset()
	var flight: float = _flight_time(_aircraft.position, target.position)
	_effects.spawn_munition(_aircraft.position, at, flight)
	_effects.spawn("impact" if result["hit"] else "miss", at, flight)


## Görülmemiş savunmanın mühimmatı çizilmez: yerini belli etmez (KURALLAR §23).
func _on_defense_effect(result: Dictionary) -> void:
	var defense: Node2D = _find_ground_object(str(result["defense_id"]))
	var at: Vector2 = _aircraft.position if result["hit"] else _aircraft.position + _miss_offset()
	if defense.visible:
		_effects.spawn_munition(defense.position, at, EffectView.DEFENSE_FLIGHT, _aircraft)
	_effects.spawn("aircraft_hit" if result["hit"] else "miss", at, EffectView.DEFENSE_FLIGHT, _aircraft)


## 3D görev, büyütülmüş harita ve kaydırılmış konumlar için bunları değiştirir.
func _get_mission_data() -> Dictionary:
	return catalog.get_mission(mission_id)


func _get_map_data(map_id: String) -> Dictionary:
	return catalog.get_map(map_id)


func _defense_flight_time() -> float:
	return EffectView.DEFENSE_FLIGHT


## Mühimmatın gösterim süresi; isabet sesi ve patlama bu kadar bekler.
func _flight_time(from: Vector2, to: Vector2) -> float:
	return EffectView.flight_time(from, to)


func _miss_offset() -> Vector2:
	_shot_count += 1
	return Vector2(42.0, 0.0).rotated(_shot_count * 2.4)


func _find_ground_object(instance_id: String) -> Node2D:
	for obj in _ground_objects:
		if obj.instance_id == instance_id:
			return obj
	return null


## Hangardan uçulduysa sonucu kalıcı duruma işler ve kaydeder; sonuç ekranı için özet ekler.
func _apply_to_fleet(result: Dictionary) -> void:
	if aircraft_uid == "":
		return
	var state: RefCounted = SaveService.load_or_create(catalog)["state"]
	result["fleet"] = FleetRules.apply_mission_result(state, result, catalog)
	SaveService.save(state)

