extends Node
## Görev mantığı: katalogları kullanır (hazırlık ekranından gelmediyse kendisi yükler); başarısızsa hatayı
## ekranda gösterir, başarılıysa yer nesneleri, araç, HUD, denetleyiciler, seed'li rastgelelik, sis, oyun
## saati, ses ve olay kaydını kurar. Çizim yapmaz; görüntü ve fare komutları mission_scene_3d.gd'dedir.
## Oyun zamanı tek yerden ilerler: GameClock adımları _advance() ile araç ve savunmaya verilir.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const DifficultyRules := preload("res://scripts/systems/difficulty_rules.gd")
const TrainingGuide := preload("res://scripts/systems/training_guide.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const SortieRoster := preload("res://scripts/systems/sortie_roster.gd")
const MissionSaveService := preload("res://scripts/core/mission_save_service.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const MissionHud := preload("res://scripts/ui/mission_hud.gd")
const ModernHud := preload("res://scripts/ui/hud/modern_hud.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const MissionConditions := preload("res://scripts/systems/mission_conditions.gd")
const EventLog := preload("res://scripts/systems/event_log.gd")
const AirDefenseSystem := preload("res://scripts/systems/air_defense_system.gd")
const GameClock := preload("res://scripts/core/game_clock.gd")
const NavalPatrol := preload("res://scripts/systems/naval_patrol.gd")
const ReturnSpeed := preload("res://scripts/systems/return_speed.gd")
const MissionController := preload("res://scripts/systems/mission_controller.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const EngineSound := preload("res://scripts/systems/engine_sound.gd")
const VolumeControl := preload("res://scripts/ui/volume_control.gd")
const DelayQueue := preload("res://scripts/core/delay_queue.gd")
const WorldState := preload("res://scripts/systems/world_state.gd")
const RealRange := preload("res://scripts/systems/real_range.gd")
const FogSystem := preload("res://scripts/systems/fog_system.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")
const AirDefenseScene := preload("res://scenes/entities/air_defense.tscn")
const EVENT_LOG_PATH := "user://last_mission_log.json"
const DEFENSE_STREAM_SALT := 0x9E3779B1   # savunma zarları, oyuncunun zar akışından ayrı bir akış kullanır
const PART_STREAM_SALT := 0x85EBCA77      # savunmada isabet alan parçanın zarı

## Hazırlık ekranı başlatırken bunları doldurur. Doğrudan açılırsa (F6) boş kalır ve varsayılanlar kullanılır.
var catalog: RefCounted = null
var loadout: Dictionary = {}
var weather_id := ""
var weather_choice := ""   # oyuncunun seçimi ("random" olabilir); "Tekrar Dene" bununla açılır (KURALLAR §63)
var mission_id := ""
var difficulty_id := ""
var aircraft_uid := ""   # hangardan seçilen uçak; boşsa varsayılan tip

@onready var _ground_objects_root: Node2D = $GroundObjects
@onready var _aircraft: Node2D = $Aircraft

var _ground_objects: Array = []   # oyuncunun ateş edebildiği tüm yer nesneleri (savunma dahil)
var _air_defenses: Array = []
var _moving_objects: Array = []   # devriye gezen yer hedefleri (gemi, konvoy); savunmaları AirDefenseSystem yürütür
var naval_patrol: RefCounted = null   # NavalPatrol: rıhtımdan çıkıp adayı dolaşan gemiler (KURALLAR §99); yoksa null
var _defense_system: RefCounted
var _controller: RefCounted      # MissionController
var _combat: RefCounted
var _unit_m := 0.0   # haritanın ölçeği (metre / birim, KURALLAR §117); 0: eski harita
var _range_convert := Callable()   # gerçek ölçekli haritada menzil çevirici (KURALLAR §116)
var _clock: RefCounted
var _return_speed: RefCounted   # üsse dönüşte zaman hızı (KURALLAR §16)
var _fog: RefCounted             # FogSystem
var _hud: CanvasLayer
var _engine_sound: Node
var _sfx: Node           # SfxPlayer
var _cues: Node          # DelayQueue
var _wind_to := Vector2.ZERO
var guide: RefCounted = null   # TrainingGuide; yalnız adımları olan (eğitim) görevde
var _guide_start_uid := ""
var _guide_shot := false
var _shot_count := 0     # ıska noktasını sırayla farklı yöne koymak için
var _speed_keys := {}             # eylem adı -> çarpan
var _roster: RefCounted            # SortieRoster: görev içindeki hangar
var _munitions_lost := {}          # görev boyunca düşen uçaklarla yitirilen mühimmat (KURALLAR §72)
var _pending_swap := {}            # hangara girerken seçilmiş yeni uçak: {uid, loadout}
var _speed_before_replacement := 1.0
var _wreck_shown := false          # düşen uçağın enkazı gösterildi: sonuç ekranı ayrıca beklemez
var _slow_again_at := 0.0          # ateş altında yavaşlatma bu oyun saatinden önce yinelenmez
var _event_log := EventLog.new()
## Askıya alınmış görev (MissionSaveService kaydı): doluysa sahne `setup` ile kurulur ve `state` üstüne yazılır.
var resume_data: Dictionary = {}
## Askıdayken satın alınıp bu görevin hangarına işlenmiş olanlar (KURALLAR §176): {munitions: {id: adet}, aircraft: [uid]}.
var _supply_applied := {"munitions": {}, "aircraft": []}
var _restoring := false
var _next_autosave := INF   # otomatik kaydın alınacağı oyun zamanı (SAVE-03)
var _mission_seed := 0
var _combat_random: RefCounted    # atış zarları
var _defense_random: RefCounted   # savunma zarları


func _ready() -> void:
	UiTheme.apply()
	InputSetup.register_actions()
	if catalog == null:
		catalog = CatalogLoader.new()
		if not catalog.load_all():
			_show_errors(catalog.errors)
			return
	var settings: Dictionary = catalog.settings
	var locale_error := Texts.load_locale(catalog.language)
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	# Hangardan boş yükleme geçerlidir (keşif); yalnızca doğrudan açılışta varsayılan kullanılır.
	if loadout.is_empty() and aircraft_uid == "":
		loadout = settings["default_loadout"]
	if weather_id == "":
		weather_id = str(settings["start_weather_id"])
	var mission_seed := int(settings["mission_seed"])
	if mission_seed == 0:
		mission_seed = RandomService.make_seed_from_clock()
	if not resume_data.is_empty():
		mission_seed = str(resume_data["setup"]["seed"]).to_int()
		weather_choice = str(resume_data["setup"].get("weather_choice", weather_id))
	else:
		weather_choice = weather_id
	_mission_seed = mission_seed
	# Rastgele hava (KURALLAR §63): görev seed'inden; kayıttan dönen görev kaydedilen havayla açılır.
	if weather_id == MissionConditions.RANDOM:
		weather_id = MissionConditions.pick_weather(catalog, mission_seed)
	if mission_id == "":
		mission_id = str(settings["start_mission_id"])
	if difficulty_id == "":
		difficulty_id = str(settings["start_difficulty_id"])
	if catalog.get_difficulty(difficulty_id).is_empty():
		_show_errors(PackedStringArray([Texts.t("error.difficulty_not_found", [difficulty_id])]))
		return
	var mission_data: Dictionary = _get_mission_data()
	if mission_data.is_empty():
		_show_errors(PackedStringArray([Texts.t("error.mission_not_found", [mission_id])]))
		return
	var map_data: Dictionary = _get_map_data(str(mission_data["map_id"]))
	var type_id := str(settings["start_aircraft_id"])
	var aircraft_name := ""
	var aircraft_hp := 0
	var stock := {}          # hangardan uçulan görevde depodaki mühimmat; hangar dışı görevde sınırsız
	var stock_limited := false
	var hangar: Array = []
	var region: Dictionary = {}
	if aircraft_uid != "":
		var state: RefCounted = SaveService.load_or_create(catalog)["state"]
		region = state.worlds.get(str(mission_data.get("world_id", "")), {})
		var entry: Dictionary = state.get_aircraft(aircraft_uid)
		stock = state.munitions.duplicate()
		stock_limited = true
		hangar = state.aircraft
		if entry.is_empty():
			_show_errors(PackedStringArray([Texts.t("error.aircraft_not_found", [aircraft_uid])]))
			return
		if int(entry["repair_days"]) > 0:
			_show_errors(PackedStringArray([Texts.t("error.aircraft_in_repair", [entry["name"]])]))
			return
		type_id = str(entry["type_id"])
		aircraft_hp = int(entry["hp"])
		aircraft_name = str(entry["name"])
	var aircraft_data: Dictionary = catalog.get_aircraft(type_id)
	var weather_data: Dictionary = catalog.get_weather(weather_id)
	if weather_data.is_empty():
		_show_errors(PackedStringArray([Texts.t("error.weather_not_found", [weather_id])]))
		return
	for munition_id in loadout:
		if int(loadout[munition_id]) > 0 and not (aircraft_data["equipment_ids"] as Array).has(str(munition_id)):
			_show_errors(PackedStringArray([Texts.t("error.munition_incompatible", [munition_id])]))
			return
	var slots := int(aircraft_data["game_stats"]["equipment_slots"])
	if LoadoutRules.total_cost(loadout, catalog) > slots:
		_show_errors(PackedStringArray([Texts.t("error.loadout_over_capacity")]))
		return
	if stock_limited and resume_data.is_empty() and not LoadoutRules.fits_stock(loadout, stock):
		_show_errors(PackedStringArray([Texts.t("error.loadout_over_stock")]))
		return
	var world_size := Vector2(map_data["world_size"][0], map_data["world_size"][1])
	var spawn: Array = map_data["spawn_points"][0]["position"]
	# Gerçek ölçekli haritada menziller gerçek uzaklığa çevrilir (KURALLAR §116).
	_range_convert = RealRange.converter(map_data, preload("res://scripts/view3d/view_settings.gd").read().get("range_scale", {}))
	_unit_m = float(map_data.get("unit_m", 0.0))
	preload("res://scripts/ui/kit/ui_format.gd").map_unit_m = _unit_m
	_spawn_ground_objects(mission_data)
	_spawn_air_defenses(mission_data, resume_data.get("state", region).get("targets", {}))
	_setup_naval_patrol(map_data)
	_aircraft.range_convert = _range_convert
	_aircraft.setup(aircraft_data, Vector2(spawn[0], spawn[1]), world_size, float(map_data["base_radius"]))
	_aircraft.set_endurance_scale(float(map_data.get("endurance_scale", 1.0)))
	_aircraft.set_flight_feel(catalog.settings.get("flight_feel", {}))
	if aircraft_name != "":
		_aircraft.display_name = aircraft_name
	_aircraft.set_runway(float(map_data["runway_heading_deg"]), float(map_data["runway_length"]), float(map_data["runway_click_width"]))
	_aircraft.set_recovery_zone(float(map_data["recovery_zone"]["side"]), float(map_data["recovery_zone"]["radius"]))
	_aircraft.set_pattern_side(str(map_data.get("pattern_side", "nearest")))
	_aircraft.set_loadout(loadout)
	# Depo = stoktan yükleme düşülmüş hali; sürdürülen görevde kayıttaki depo bunun üstüne yazılır.
	_aircraft.set_ammo_depot(LoadoutRules.subtract_counts(stock, loadout), stock_limited)
	if aircraft_hp > 0:
		_aircraft.hp = mini(aircraft_hp, _aircraft.max_hp)
	var wind: Dictionary = weather_data["wind"]
	_wind_to = -Vector2.UP.rotated(deg_to_rad(float(wind["direction_deg"])))
	_aircraft.set_wind(float(wind["speed"]), float(wind["direction_deg"]),
		float(settings["wind_settings"]["speed_effect_per_unit"]), float(settings["wind_settings"]["min_speed_factor"]))
	var ranges := {}
	var min_ranges := {}
	for munition in catalog.get_all_munitions():
		ranges[str(munition["id"])] = _real_range(float(munition["game_stats"]["range"]))
		min_ranges[str(munition["id"])] = _real_range(float(munition["game_stats"]["min_range"]))
	_aircraft.set_munition_ranges(ranges, min_ranges)
	_setup_fog(mission_data, world_size, settings["fog_settings"])
	_clock = GameClock.new(settings["time_modes"], settings["time_settings"], float(settings["time_settings"]["start_multiplier"]))
	_setup_speed_keys(settings["time_modes"])
	_return_speed = ReturnSpeed.new(_clock, float(settings["time_settings"]["return_multiplier"]))
	_combat_random = RandomService.new(mission_seed)
	_defense_random = RandomService.new(mission_seed ^ DEFENSE_STREAM_SALT)
	var combat := CombatSystem.new(catalog, _combat_random, _clock)
	combat.hit_modifier = float(weather_data["game_stats"]["hit_modifier"])
	combat.part_random = RandomService.new(mission_seed ^ PART_STREAM_SALT)
	_combat = combat
	combat.range_convert = _range_convert
	combat.timed_flight = true
	_defense_system = AirDefenseSystem.new(_air_defenses, _aircraft, _defense_random)
	_defense_system.hit_rules = settings.get("defense_hit", {})
	_defense_system.weather_modifiers = weather_data["game_stats"].get("defense_hit_modifier", {})
	# Görev hedefleri: savunma hariç tüm yer nesneleri. Savunma hedef sayılmaz (KURALLAR §15).
	var objectives: Array = _mission_objectives(mission_data)
	_controller = MissionController.new(_aircraft, objectives, _clock, mission_data, settings["scoring"],
		loadout, {"seed": mission_seed, "weather_id": weather_id, "mission_id": mission_id, "aircraft_uid": aircraft_uid,
			"difficulty_id": difficulty_id})
	_controller.finished.connect(_on_mission_finished)
	# Doğrudan açılışta (hangarsız) yalnızca eldeki uçağın mühimmatı değiştirilebilir.
	if hangar.is_empty():
		hangar = [{"uid": "", "type_id": type_id, "name": _aircraft.display_name, "hp": _aircraft.hp, "repair_days": 0}]
	_roster = SortieRoster.new(hangar, aircraft_uid)
	if aircraft_uid != "" and resume_data.is_empty():   # yeni görev: eski teslim listesi bu göreve işlenmez
		_supply_applied = (SaveService.load_or_create(catalog)["state"].mission_supply as Dictionary).duplicate(true)
	if mission_data.get("air_start", false):
		_aircraft.free_flight = true
		_aircraft.start_free_flight(Rect2(Vector2.ZERO, world_size), _aircraft.position, 0.0)
	else:
		_controller.has_spare = func(): return not _roster.spares().is_empty()
	_aircraft.hangar_change.connect(_on_hangar_change)
	_aircraft.disabled.connect(_on_aircraft_disabled)
	# Görev HUD'u (UI-07). ModernHud eski MissionHud'dan türer: veri ve komutlar onda kalır.
	var hud: MissionHud = ModernHud.new()
	add_child(hud)
	hud.setup(_aircraft, combat, catalog, settings["ui_settings"], _defense_system, _clock, str(weather_data["display_name"]), _controller)
	_hud = hud
	hud.add_panels(_clock, aircraft_data, weather_data, _air_defenses)
	hud.show_mission_name(str(mission_data["display_name"]))
	# Eğitim görevi: görev içi adım listesi (KURALLAR §79). Yalnız gösterir; başarı koşulu değişmez.
	var task_ids: Array = mission_data.get("tasks", [])
	if not task_ids.is_empty():
		guide = TrainingGuide.new(task_ids)
		_guide_start_uid = aircraft_uid
		combat.attack_launched.connect(func(_result: Dictionary): _guide_shot = true)
		hud.set_tasks(mission_data.get("task_texts", []))
		guide.task_completed.connect(func(_index: int): hud.set_task_states(guide.done))
	hud.abandon_requested.connect(_controller.abandon)
	hud.save_exit_requested.connect(save_and_exit)
	_cues = DelayQueue.new()
	add_child(_cues)
	_cues.setup(_clock)
	_setup_sfx(combat, hud)
	combat.attack_launched.connect(_on_attack_launched)
	combat.attack_resolved.connect(_on_attack_effect)
	_defense_system.defense_fired.connect(_on_defense_effect)
	_setup_engine_sound(aircraft_data)
	hud.setup_hangar(_roster, get_stock_info)
	hud.hangar_requested.connect(request_hangar)
	hud.add_volume_control(VolumeControl.new())
	_defense_system.activated.connect(func(defense_id: String):
		_hud.show_message(Texts.t("defense.activated"))
		_event_log.record(_clock.elapsed, defense_id, "defense_activated", {}))
	_connect_event_log(combat, aircraft_data, mission_seed, weather_id)
	if not _restores_after_view():
		if resume_data.is_empty():
			apply_world()
		else:
			restore_state(resume_data["state"])


func _setup_engine_sound(aircraft_data: Dictionary) -> void:
	if _engine_sound != null:
		_engine_sound.queue_free()
	_engine_sound = EngineSound.new()
	add_child(_engine_sound)
	_engine_sound.setup(_aircraft, _clock, catalog.get_engine(str(aircraft_data["engine_sound"])), catalog.settings["audio_settings"],
		float(aircraft_data["game_stats"]["move_speed"]))


## Hangarda yüklenebilecek mühimmat: {limited, stock}. `stock` = depo + yerdeki uçağın üstündeki (düşmemişse; yükleme
## değişince ya da uçak değişince üstündeki depoya döner). Hangar dışı görevde `limited` false, `stock` boş.
func get_stock_info() -> Dictionary:
	if not _aircraft.is_depot_limited():
		return {"limited": false, "stock": {}}
	var on_board: Dictionary = {} if _aircraft.is_disabled else _aircraft.get_ammo_counts()
	return {"limited": true, "stock": LoadoutRules.sum_counts(_aircraft.get_depot(), on_board)}


## Üste uçak ve mühimmat değiştirme komutu (KURALLAR §51). Uçak düşmüşse yedek hangardan çıkar.
func request_hangar(uid: String, new_loadout: Dictionary) -> bool:
	if _controller.status != _controller.Status.RUNNING or _roster.block_reason(uid) != "":
		return false
	var data: Dictionary = catalog.get_aircraft(str(_roster.get_entry(uid)["type_id"]))
	for munition_id in new_loadout:
		if int(new_loadout[munition_id]) > 0 and not (data["equipment_ids"] as Array).has(str(munition_id)):
			return false
	var info := get_stock_info()
	if LoadoutRules.total_cost(new_loadout, catalog) > int(data["game_stats"]["equipment_slots"]) \
			or (info["limited"] and not LoadoutRules.fits_stock(new_loadout, info["stock"])):
		return false
	if _aircraft.is_disabled:
		if uid == _roster.current_uid:
			return false
		_roster.switch_to(uid, 0, _aircraft.max_hp, true)
		_munitions_lost = LoadoutRules.sum_counts(_munitions_lost, _aircraft.drop_ammo())   # düşen uçağın mühimmatı yitirildi
		_change_aircraft(uid, new_loadout)
		_aircraft.needs_sortie = true
		_aircraft.begin_hangar_visit(_aircraft.get_service_seconds(), 0.5)
		_clock.set_speed(_speed_before_replacement)
		return true
	if not _aircraft.can_visit_hangar():
		return false
	if uid == _roster.current_uid:
		loadout = new_loadout.duplicate()
		_aircraft.apply_loadout(new_loadout)
		_aircraft.restart_service()
		_run_for_hangar()
		return true
	_pending_swap = {"uid": uid, "loadout": new_loadout.duplicate()}
	_aircraft.begin_hangar_visit(_aircraft.get_service_seconds())
	_run_for_hangar()
	return true


## Hangar işlemi oyun zamanıyla ilerler: oyun duraklatılmışken (ör. askıdan dönülen görev duraklatılmış açılır)
## seçim yapılırsa oyun son hızında sürer; yoksa uçak "hangarda" bekler ve komut almaz (KURALLAR §177).
func _run_for_hangar() -> void:
	if _clock.is_paused():
		_clock.toggle_pause()


func _on_hangar_change() -> void:
	if _pending_swap.is_empty():
		return
	_roster.switch_to(str(_pending_swap["uid"]), _aircraft.hp, _aircraft.max_hp, false)
	_change_aircraft(str(_pending_swap["uid"]), _pending_swap["loadout"])
	_pending_swap = {}


## Araç düğümünü, sesi, göstergeleri ve savunmaların kilidini yeni uçağa göre kurar.
func _change_aircraft(uid: String, new_loadout: Dictionary) -> void:
	var entry: Dictionary = _roster.get_entry(uid)
	var data: Dictionary = catalog.get_aircraft(str(entry["type_id"]))
	aircraft_uid = uid
	_wreck_shown = false
	loadout = new_loadout.duplicate()
	_aircraft.reconfigure(data, str(entry["name"]), int(entry["hp"]))
	_aircraft.apply_loadout(new_loadout)
	for defense in _air_defenses:
		defense.reset_lock()
	_controller.set_aircraft_uid(uid)
	_hud.set_aircraft_data(data)
	_setup_engine_sound(data)
	_event_log.record(_clock.elapsed, str(data["id"]), "aircraft_changed", {"uid": uid, "loadout": loadout.duplicate()})
	_on_aircraft_changed(data)


## Hızlı oynarken ateş altına girince oyun 1×'e iner: oyuncu tepki verebilsin. Oyuncu yeniden hızlandırırsa
## `slow_under_fire_seconds` (oyun saniyesi) boyunca bir daha yavaşlatılmaz. 0: kapalı.
func _slow_under_fire(_result: Dictionary) -> void:
	var quiet := float(catalog.settings["ui_settings"].get("slow_under_fire_seconds", 0.0))
	if quiet <= 0.0 or _clock.multiplier <= 1.0 or _clock.elapsed < _slow_again_at:
		return
	_slow_again_at = _clock.elapsed + quiet
	if _clock.set_speed(1.0):
		_hud.show_message(Texts.t("defense.slowed"))


## Görüntü katmanı yeni uçağın modelini ve yükseklik değerlerini kurar.
func _on_aircraft_changed(_aircraft_data: Dictionary) -> void:
	pass


## Yedek varsa görev bitmez: enkaz görüldükten sonra oyun durur ve yedek seçtirilir.
func _on_aircraft_disabled() -> void:
	if _roster.spares().is_empty():
		return
	_pending_swap = {}
	await get_tree().create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"])).timeout
	offer_replacement()


func offer_replacement() -> void:
	if _controller.status != _controller.Status.RUNNING or not _aircraft.is_disabled or _hud.is_replacement_open():
		return
	_wreck_shown = true
	_speed_before_replacement = _clock.multiplier if _clock.multiplier > 0.0 else 1.0
	_clock.set_speed(0.0)
	_hud.open_hangar(true)


## Gerçek kare süresi GameClock ile oyun adımlarına bölünür; çarpan yalnızca orada uygulanır.
func _process(delta: float) -> void:
	# Görev bitince (enkaz beklemesi) zaman düğmeleri oyunu yeniden ilerletmez.
	if _clock == null or _controller.status != _controller.Status.RUNNING:
		return
	for step in _clock.steps(delta):
		_advance(step)
		if _controller.status != _controller.Status.RUNNING:
			break
	autosave_if_due()


func _advance(game_step: float) -> void:
	if naval_patrol != null:   # gemiler ve üzerlerindeki savunma, savunma ve çatışma adımından önce yerleşir
		naval_patrol.update(_clock.elapsed)
	_aircraft.tick(game_step)
	_return_speed.update(_aircraft.is_returning_to_base())
	_defense_system.tick(game_step)
	for object in _moving_objects:
		object.patrol_step(game_step)
	_combat.tick(game_step)
	_update_fog(true)
	if _controller.route != null and not _aircraft.is_disabled:
		_controller.route.update(_aircraft.position, _aircraft.is_airborne())
	_controller.check()
	if guide != null:
		guide.update(_guide_facts())


## Görev hedefleri: savunma hariç yer nesneleri; bölge harekâtında yalnız `objective_ids` içindekiler (KURALLAR §82).
func _mission_objectives(mission_data: Dictionary) -> Array:
	var objectives: Array = _ground_objects.filter(func(o): return not _air_defenses.has(o))
	if mission_data.has("objective_ids"):
		var wanted: Array = mission_data["objective_ids"]
		objectives = objectives.filter(func(o): return wanted.has(o.instance_id))
	return objectives


## Eğitim adımlarının koşulları (TrainingGuide.CONDITIONS): şu an doğru olanlar. 3D sahne yüksekliği ekler.
func _guide_facts() -> Dictionary:
	var objectives: Array = _mission_objectives(_get_mission_data())
	return {
		"airborne": _aircraft.is_airborne(),
		"moved": _aircraft.is_airborne() and _aircraft.phase != _aircraft.Phase.TAKEOFF and _aircraft.state == _aircraft.State.MOVING,
		"any_spotted": objectives.any(func(o): return o.visible),
		"all_spotted": objectives.all(func(o): return o.visible),
		"defense_spotted": _air_defenses.any(func(d): return d.visible),
		"target_inspected": _hud.target_info != null and _hud.target_info.visible,
		"shot_fired": _guide_shot,
		"any_disabled": objectives.any(func(o): return o.is_disabled),
		"all_disabled": objectives.all(func(o): return o.is_disabled),
		"aircraft_swapped": _roster.current_uid != _guide_start_uid,
		"returned": _controller.status == _controller.Status.COMPLETED,
	}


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


func _spawn_air_defenses(mission_data: Dictionary, saved: Dictionary = {}) -> void:
	for spawn in mission_data["air_defense_spawns"]:
		var defense: Node2D = AirDefenseScene.instantiate()
		_ground_objects_root.add_child(defense)
		var data: Dictionary = catalog.get_air_defense(str(spawn["defense_id"]))
		var pos: Array = spawn["position"]
		defense.setup(str(spawn["id"]), data, Vector2(pos[0], pos[1]))
		if data["visual"].has("size_m") and _unit_m > 0.0:   # gerçek ölçekli haritada araç boyu (§127)
			defense.set_visual_size(float(data["visual"]["size_m"]) / _unit_m)
		var stats := _real_defense(DifficultyRules.defense_stats(data["game_stats"], catalog.get_difficulty(difficulty_id)))
		defense.configure(stats, catalog.settings.get("defense_degrade", {}))
		if spawn.has("patrol"):
			var to: Array = spawn["patrol"]["to"]
			defense.set_patrol(Vector2(to[0], to[1]), float(spawn["patrol"]["speed"]))
		if spawn.has("activation_range"):
			defense.set_dormant(_real_range(float(spawn["activation_range"])))
		defense.place_deployment(saved.get(defense.instance_id, {}))
		_air_defenses.append(defense)
		_ground_objects.append(defense)
	for host in _ground_objects.duplicate():
		if not _air_defenses.has(host):
			_spawn_onboard_defense(host)


## Gemideki hava savunması (KURALLAR §67): hedef verisindeki `onboard_defense` savunmanın değerlerini
## (`defense_id`, zorlukla) alır. Ayrıca vurulamaz: `_ground_objects`'e girmez, görev hedefi ya da ödül değildir.
func _spawn_onboard_defense(host: Node2D) -> void:
	var spec_source: Dictionary = catalog.get_ground_target(host.target_id)
	var spec: Dictionary = spec_source.get("onboard_defense", {})
	if spec_source.get("unarmed", false):   # hava savunması olmayan gemi (denizaltı, §197)
		return
	# `own`: hedefin kendi gemi savunması (§123); yoksa eski devriye gemisi kuralı (§99).
	if host.ship_class != "" and not spec.get("own", false):
		spec = {"defense_id": "hisar_o" if host.ship_class == "frigate" else "hisar_a", "active_min_hp_percent": 50}
	if spec.is_empty():
		return
	# Birden çok savunma taşıyan gemi (§170): `onboard_extra` sıradakileri verir; ilki ana savunmadır.
	var specs: Array = [spec]
	if spec.get("own", false):
		specs.append_array(spec_source.get("onboard_extra", []))
	for extra: Dictionary in specs:
		_add_onboard_defense(host, extra)


func _add_onboard_defense(host: Node2D, spec: Dictionary) -> void:
	var data: Dictionary = catalog.get_air_defense(str(spec["defense_id"]))
	var defense: Node2D = AirDefenseScene.instantiate()
	_ground_objects_root.add_child(defense)
	var order: int = host.onboard_defenses.size()
	defense.setup(host.instance_id + "_defense" + ("" if order == 0 else "_%d" % (order + 1)), data, host.position)
	defense.set_meta("mount", str(spec.get("mount", "")))
	defense.display_name = Texts.t("defense.onboard", [host.display_name, data["display_name"]])
	var stats := _real_defense(DifficultyRules.defense_stats(data["game_stats"], catalog.get_difficulty(difficulty_id)))
	defense.configure(stats, catalog.settings.get("defense_degrade", {}))
	defense.host = host
	defense.host_min_hp_percent = float(spec["active_min_hp_percent"])
	defense.follow_host()
	if host.onboard_defense == null:
		host.onboard_defense = defense
	host.onboard_defenses.append(defense)
	_air_defenses.append(defense)


## Devriye gemileri (KURALLAR §99): rota harita verisindedir (`visual.naval_route`); gemi konumu görev saatinden
## hesaplanır, görünüm yalnız okur.
func _setup_naval_patrol(map_data: Dictionary) -> void:
	var route: Dictionary = map_data.get("visual", {}).get("naval_route", {})
	var ships: Array = _ground_objects.filter(func(o): return o.ship_class != "")
	ships = ships.filter(func(o): return not o.route.is_empty() or not route.is_empty())
	if ships.is_empty():
		return
	naval_patrol = NavalPatrol.new(route)
	naval_patrol.rules = catalog.settings.get("naval_damage", {})
	for ship in ships:
		if ship.route.is_empty():
			naval_patrol.add_ship(ship)
		else:
			naval_patrol.add_looping_ship(ship, ship.route, ship.route_speed, ship.route_dock, ship.route_port, ship.route_offset, ship.route_return_factor)
	naval_patrol.update(0.0)


func _real_range(value: float) -> float:
	return float(_range_convert.call(value)) if _range_convert.is_valid() else value


## Savunmanın menzili de haritanın ölçeğine çevrilir (KURALLAR §117); katalog kaydı değişmez.
func _real_defense(stats: Dictionary) -> Dictionary:
	if not _range_convert.is_valid():
		return stats
	var converted := stats.duplicate()
	converted["range"] = _real_range(float(stats["range"]))
	return converted


func _spawn_ground_objects(mission_data: Dictionary) -> void:
	for spawn in mission_data["object_spawns"]:
		var obj: Node2D = GroundObjectScene.instantiate()
		_ground_objects_root.add_child(obj)
		var pos: Array = spawn["position"]
		obj.setup(str(spawn["id"]), catalog.get_ground_target(str(spawn["target_id"])), Vector2(pos[0], pos[1]))
		obj.ship_class = str(spawn.get("ship_class", ""))
		obj.part = str(spawn.get("part", ""))
		obj.parts = spawn.get("parts", [])
		obj.route = spawn.get("route", [])
		obj.route_speed = float(spawn.get("speed", 0.0))
		obj.route_dock = float(spawn.get("dock_seconds", 0.0))
		obj.route_port = spawn.get("port", [])
		var offset: Array = spawn.get("offset", [0, 0])
		obj.route_offset = Vector2(offset[0], offset[1])
		obj.route_return_factor = float(spawn.get("return_factor", 0.0))
		var visual: Dictionary = catalog.get_ground_target(str(spawn["target_id"]))["visual"]
		if visual.has("size_m") and _unit_m > 0.0:   # gerçek ölçekli parça: boy metreden türer (KURALLAR §117)
			obj.set_visual_size(float(visual["size_m"]) / _unit_m)
		if obj.ship_class != "":
			obj.display_name = Texts.t("navy." + obj.ship_class)
		obj.set_facing(float(spawn.get("facing_deg", 180.0)))
		if spawn.has("patrol"):   # gemi, konvoy (KURALLAR §65)
			var to: Array = spawn["patrol"]["to"]
			obj.set_patrol(Vector2(to[0], to[1]), float(spawn["patrol"]["speed"]))
			_moving_objects.append(obj)
		_ground_objects.append(obj)


## Sis altındaki nesneler görünmez ve hedeflenemez.
func _setup_fog(mission_data: Dictionary, world_size: Vector2, fog_settings: Dictionary) -> void:
	_fog = FogSystem.new(world_size, mission_data["fog_zones"], float(fog_settings["cell_size"]))
	for obj in _ground_objects:
		obj.visible = _is_spotted(obj)
	_update_fog(false)
	for defense in _air_defenses:
		defense.follow_host()


## Sensör ve kamera ile sisi açar; yeni ortaya çıkan nesneyi duyurur.
## Kameranın baktığı yön: normalde burnun yönü; 3D'de atakta hedefe döner (KURALLAR §57).
func camera_direction() -> Vector2:
	return _aircraft.get_forward()


## Sensör ve kamera şu an keşif yapıyor mu? 3D sahne tekerler yerdeyken de kapatır (KURALLAR §50).
func _sensors_active() -> bool:
	return not _aircraft.is_disabled and _aircraft.is_airborne()


func _update_fog(announce: bool) -> void:
	# Sensör ve kamera yalnız havada çalışır: görev başında pistten hedef görülmez.
	if _sensors_active():
		_fog.reveal(_aircraft.position, camera_direction(), _aircraft.sensors)
	# Her adımda bakılır: devriyedeki savunma daha önce açılmış bölgeye de girebilir.
	for obj in _ground_objects:
		if not obj.visible and _is_spotted(obj):
			obj.visible = true
			if announce:
				_hud.show_message(Texts.t("fog.spotted", [obj.display_name]))
				_event_log.record(_clock.elapsed, obj.instance_id, "target_spotted", {})



## Nesne görüldü mü: sisi açılmış yerdeki nesne görülür. Dağ deposu kamuflajlıdır: ayrıca kapısının önden
## görülmesi gerekir (KURALLAR §92); arkadan ya da yandan geçen uçak yalnız yamacı görür.
func _is_spotted(obj: Node2D) -> bool:
	if not _fog.is_revealed(obj.position):
		return false
	if obj.protection.is_empty():
		return true
	if not _sensors_active():
		return false
	return _fog.sight.spots(obj) if _fog.sight != null else obj.is_exposed_to(_aircraft.position)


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
	_defense_system.defense_fired.connect(_slow_under_fire)
	_aircraft.returning_started.connect(func():
		_event_log.record(_clock.elapsed, aircraft_id, "returning_started", {"energy": int(_aircraft.energy)}))
	_aircraft.serviced.connect(func():
		_event_log.record(_clock.elapsed, aircraft_id, "serviced", {"landing_energy": int(_aircraft.landing_energy)}))
	_aircraft.parachute_opened.connect(func():
		_event_log.record(_clock.elapsed, aircraft_id, "parachute_opened", {"energy": int(_aircraft.energy)}))
	_aircraft.recovered.connect(func(): _event_log.record(_clock.elapsed, aircraft_id, "recovered", {}))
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
	overlay.setup(ErrorOverlay.data_title(), messages)
	add_child(overlay)


## Görev bitti: sonucu olay kaydına yazar ve sonuç ekranına geçer.
func _on_mission_finished(result: Dictionary) -> void:
	if _engine_sound != null:
		_engine_sound.update()   # iniş anında bitti: sönme, son uçuş sesinden başlar
		_engine_sound.release()
	_clock.set_speed(0.0)
	_hud.close_hangar()
	result["previous_aircraft"] = _roster.get_previous_results()
	result["munitions_lost"] = _munitions_lost.duplicate()
	_event_log.record(_clock.elapsed, "mission", "mission_finished", result.duplicate(true))
	if _controller.free_flight:
		MissionSaveService.delete()
		SceneFlow.go_to_mission_center(get_tree(), catalog, mission_id)
		return
	_apply_to_fleet(result)
	MissionSaveService.delete()   # biten görevin askı kaydı kalmaz
	# Uçak düştüyse enkaz patlaması görülsün diye sonuç ekranı kısa süre bekler (kayıt hemen yazılır).
	# Oyuncu enkazı zaten gördüyse (yedek uçak penceresi açıldıysa) bekleme yinelenmez.
	if FleetRules.LOSS_REASONS.has(str(result["reason"])) and _cues != null and not _wreck_shown:
		_cues.run_while_paused = true
		await get_tree().create_timer(float(catalog.settings["ui_settings"]["wreck_delay_seconds"])).timeout
	SceneFlow.go_to_results(get_tree(), result, catalog, loadout, weather_choice)


## Ses geri bildirimi: oyun olaylarını sinyallerden dinler, oyun durumunu değiştirmez.
func _setup_sfx(combat: RefCounted, hud: Node) -> void:
	var sfx := SfxPlayer.new()
	_sfx = sfx
	sfx.setup(catalog)
	add_child(sfx)
	sfx.attach_buttons(hud)
	_defense_system.lock_started.connect(func(_id: String): sfx.play("lock_on"))
	_defense_system.lock_started.connect(_reveal_locker)
	_defense_system.activated.connect(func(_id: String): sfx.play("warning"))
	_aircraft.selected_changed.connect(func(is_selected: bool):
		if is_selected:
			sfx.play("select"))
	_aircraft.move_commanded.connect(func(_target): sfx.play("move"))
	_aircraft.move_rejected.connect(func(_target): sfx.play("error"))
	_aircraft.move_blocked.connect(func(_reason): sfx.play("error"))
	_aircraft.returning_started.connect(func(): sfx.play("warning"))
	# İsabet ve patlama sesleri, görüntüdeki mühimmat varınca çalar (_cues bu noktadan önce kurulur).
	_aircraft.disabled.connect(func():
		if _plays_down_sound_on_disable():
			_cues.after(_defense_flight_time() if _aircraft.disabled_reason == "hp" else 0.0, sfx.play.bind("aircraft_down")))
	_aircraft.serviced.connect(func(): sfx.play("select"))
	_aircraft.launched.connect(func(): sfx.play("launch"))   # rampadan roket ateşlendi (KURALLAR §70)
	combat.attack_launched.connect(func(_result: Dictionary): sfx.play("launch"))
	combat.attack_resolved.connect(func(result: Dictionary):
		sfx.play("error" if not result["ok"] else ("hit" if result["hit"] else "miss")))
	_defense_system.defense_fired.connect(func(result: Dictionary):
		sfx.play("defense_fire")
		if result["hit"]:
			_cues.after(_defense_flight_time(), sfx.play.bind("aircraft_hit")))
	for obj in _ground_objects:
		obj.disabled.connect(func(): sfx.play("explosion"))


## Görüntü katmanı (3D) bunları doldurur: atış ve savunma ateşinin gösterimi, mühimmat uçuş süreleri.

## Düşme sesi uçak devre dışı kalınca mı çalar? 3D görünüm düşen uçak yere çarpınca çalar.
func _plays_down_sound_on_disable() -> bool:
	return true

func _on_attack_launched(_result: Dictionary) -> void:
	pass


func _on_attack_effect(_result: Dictionary) -> void:
	pass


func _on_defense_effect(_result: Dictionary) -> void:
	pass


## 3D görev, büyütülmüş harita ve kaydırılmış konumlar için bunları değiştirir.
func _get_mission_data() -> Dictionary:
	return catalog.get_mission(mission_id)


func _get_map_data(map_id: String) -> Dictionary:
	return catalog.get_map(map_id)


func _defense_flight_time() -> float:
	return 0.0


func _miss_offset() -> Vector2:
	_shot_count += 1
	return Vector2(42.0, 0.0).rotated(_shot_count * 2.4)


## Uçağa kilitlenen savunma keşfedilmemiş olsa da hemen görünür (radar uyarısı yerini verir, KURALLAR §131).
## Gemideki savunmada gemi görünür.
func _reveal_locker(defense_id: String) -> void:
	for defense in _air_defenses:
		if defense.instance_id == defense_id:
			var seen: Node2D = defense.host if defense.is_onboard() else defense
			seen.visible = true
			_warn_lock(defense)


## Kilit uyarısına ek öğüt (KURALLAR §138); arazisi olan 3D görevde verilir.
func _warn_lock(_defense: Node2D) -> void:
	pass


func _onboard_defenses() -> Array:
	return _air_defenses.filter(func(d): return d.is_onboard())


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
	# Bölge durumu önce yazılır: görevin sayıldığı üs günü, yeni hasarın onarımını da başlatır (KURALLAR §83).
	var world_id := _world_id()
	if world_id != "":
		var snapshot := WorldState.capture(_ground_objects, _fog)
		WorldState.keep_routes(state, world_id, mission_id, snapshot, _controller.route.snapshot() if _controller.route != null else {}, result["success"])
	result["fleet"] = FleetRules.apply_mission_result(state, result, catalog)
	SaveService.save(state)


## Görevin kalıcı bölgesi (KURALLAR §82); hangarsız doğrudan açılışta kariyer kaydı olmadığından boştur.
func _world_id() -> String:
	return str(_get_mission_data().get("world_id", "")) if aircraft_uid != "" else ""


## Yeni açılan harekâta bölgenin kayıtlı durumunu yazar: önceki harekâtlarda tespit edilen ve vurulan hedefler,
## açılmış sis. Ses ve olay üretmez. Askıdan dönen görevde çağrılmaz (görev kaydı zaten daha yenidir).
func apply_world() -> void:
	var world_id := _world_id()
	if world_id == "":
		return
	var career: RefCounted = SaveService.load_or_create(catalog)["state"]
	var snapshot: Dictionary = career.worlds.get(world_id, {})
	if snapshot.is_empty():
		return
	_restoring = true
	if _controller.route != null:
		_controller.route.restore(snapshot.get("routes", {}).get(mission_id, {}), false)
	WorldState.apply(snapshot, _ground_objects, _fog, WorldState.confirmed_ids(catalog, career.best_scores, world_id))
	if naval_patrol != null:   # hasarlı gemi görev başında limanda ya da kaldığı yerdedir (§183)
		naval_patrol.settle()
	for defense in _onboard_defenses():
		defense.follow_host()
	_restoring = false
	# Hedefler önceki harekâtlardan tamamsa görev açılır açılmaz bitmesin: uçak uçup inince biter (KURALLAR §94).
	if _controller.all_objectives_done():
		_aircraft.needs_sortie = true


# --- Görev kaydı (SAVE-01) ----------------------------------------------------------------------------------------

## Şu an kaydedilebilir mi? Görev bittiyse ya da uçak düştüyse (yedek seçimi ve enkaz beklemesi gerçek süreyle
## işler) kayıt alınmaz.
func can_save() -> bool:
	return _clock != null and _controller != null and _controller.status == _controller.Status.RUNNING \
		and not _aircraft.is_disabled


## Görevi askıya alınabilir biçimde diske yazar. Kariyer kaydına dokunmaz.
func save_mission() -> bool:
	return can_save() and MissionSaveService.write(capture())


## Otomatik kayıt (SAVE-03): oyun zamanıyla `save_settings.autosave_seconds` aralığında aynı yuvaya yazar. Oyun zorla
## kapanırsa görev en çok bu kadar geriden sürer. Kaydedilemeyen anda (uçak düştü, görev bitti) atlanır ve ilk
## uygun karede alınır. Hangarsız doğrudan açılışta (kariyer uçağı yok) çalışmaz. Kayıt alındıysa true.
func autosave_if_due() -> bool:
	if aircraft_uid == "" or _clock == null:
		return false
	var interval := float(catalog.settings["save_settings"]["autosave_seconds"])
	if _next_autosave == INF:
		_next_autosave = _clock.elapsed + interval
	if _clock.elapsed < _next_autosave or not save_mission():
		return false
	_next_autosave = _clock.elapsed + interval
	if _hud.get_message() == "":   # süren bir iletiyi (isabet, uyarı) örtmez
		_hud.show_message(Texts.t("save.autosaved"))
	return true


## "Kaydet ve Çık" (SAVE-02): görev askıya alınır ve ana menüye dönülür; kaydedilemezse görev sürer.
func save_and_exit() -> void:
	if save_mission():
		SceneFlow.go_to_menu(get_tree())
	else:
		_hud.show_message(Texts.t("save.failed"))


## Görev askıdayken satın alınanlar hangara eklenir (KURALLAR §176): kariyer kaydındaki teslim listesiyle bu görev
## kaydına işlenmiş olanın farkı kadar mühimmat depoya, yeni uçaklar yedek listesine girer. Aynı kayıt yeniden
## açılırsa fark yine aynıdır; işlendikten sonra alınan kayıt farkı sıfırlar.
func _apply_fleet_supply(applied: Dictionary) -> void:
	if aircraft_uid == "":
		return
	var fleet: RefCounted = SaveService.load_or_create(catalog)["state"]
	var supply: Dictionary = fleet.mission_supply
	var done: Dictionary = MissionSaveService.int_map(applied.get("munitions", {}))
	var extra := {}
	for munition_id in supply["munitions"]:
		var count: int = int(supply["munitions"][munition_id]) - int(done.get(munition_id, 0))
		if count > 0:
			extra[munition_id] = count
	_aircraft.add_to_depot(extra)
	for uid in supply["aircraft"]:
		_roster.add_entry(fleet.get_aircraft(str(uid)))
	_supply_applied = supply.duplicate(true)


## Kayıt içeriği: {summary, setup, state}. setup ile sahne baştan kurulur, state üstüne yazılır.
func capture() -> Dictionary:
	var progress: Vector2i = _controller.get_objective_progress()
	var targets := {}
	for obj in _ground_objects + _onboard_defenses():
		targets[obj.instance_id] = obj.to_save()
	return {
		"summary": {
			"mission_id": mission_id, "aircraft_name": _aircraft.display_name, "recon": _controller.is_recon(),
			"elapsed": _clock.elapsed, "time_limit": _controller.get_time_limit(),
			"targets_done": progress.x, "targets_total": progress.y,
			"hp": _aircraft.hp, "max_hp": _aircraft.max_hp, "energy": _aircraft.energy, "max_energy": _aircraft.max_energy,
			"saved_at": Time.get_datetime_string_from_system(true),
		},
		"setup": {
			"content": catalog.get_mission(mission_id).get("fingerprint", ""),
			"mission_id": mission_id, "weather_id": weather_id, "weather_choice": weather_choice, "difficulty_id": difficulty_id,
			"aircraft_uid": aircraft_uid, "loadout": loadout.duplicate(), "seed": str(_mission_seed),
		},
		"state": {
			"route": _controller.route.snapshot() if _controller.route != null else {},
			"clock": _clock.to_save(), "return_speed": _return_speed.to_save(),
			"random": {"combat": _combat_random.to_save(), "part": _combat.part_random.to_save(), "defense": _defense_random.to_save()},
			"aircraft": _aircraft.to_save(), "targets": targets, "fog": _fog.to_save(), "combat": _combat.to_save(),
			"roster": _roster.to_save(), "pending_swap": _pending_swap.duplicate(true), "shot_count": _shot_count, "log": _event_log.entries.duplicate(true),
			"speed_before_replacement": _speed_before_replacement, "munitions_lost": _munitions_lost.duplicate(),
			"supply_applied": _supply_applied.duplicate(true),
		},
	}


## Kurulmuş sahnenin üstüne kayıttaki durumu yazar. Ses ve yeni oyun olayı üretmez; görev duraklatılmış açılır.
func restore_state(state: Dictionary) -> void:
	_restoring = true
	if _sfx != null:
		_sfx.silent = true
	_combat_random.from_save(state["random"]["combat"])
	_combat.part_random.from_save(state["random"]["part"])
	_defense_random.from_save(state["random"]["defense"])
	_roster.from_save(state["roster"])
	_aircraft.from_save(state["aircraft"])
	_apply_fleet_supply(state.get("supply_applied", {}))
	for obj in _ground_objects + _onboard_defenses():
		if (state["targets"] as Dictionary).has(obj.instance_id):
			obj.from_save(state["targets"][obj.instance_id])
	for defense in _onboard_defenses():
		defense.follow_host()
	_fog.from_save(state["fog"])
	if _controller.route != null:
		_controller.route.restore(state.get("route", {}), true)
	_combat.from_save(state["combat"], _find_ground_object)
	_pending_swap = {}
	if not (state["pending_swap"] as Dictionary).is_empty():
		_pending_swap = {"uid": str(state["pending_swap"]["uid"]), "loadout": MissionSaveService.int_map(state["pending_swap"]["loadout"])}
	_shot_count = int(state["shot_count"])
	_event_log.entries = (state.get("log", []) as Array).duplicate(true)
	_speed_before_replacement = float(state["speed_before_replacement"])
	_munitions_lost = MissionSaveService.int_map(state.get("munitions_lost", {}))
	_return_speed.from_save(state["return_speed"])
	_clock.from_save(state["clock"])
	_event_log.record(_clock.elapsed, "mission", "mission_resumed", {})
	if _sfx != null:
		_sfx.silent = false
	_restoring = false
	_hud.show_message(Texts.t("save.resumed"))


## 3D sahne kurulumunu bitirdikten sonra kendisi geri yükler (yükseklik ve görüntü de kayıttan gelir).
func _restores_after_view() -> bool:
	return false
