extends Node2D
## Görev sahnesinin kökü: katalogları kullanır (hazırlık ekranından gelmediyse kendisi yükler);
## başarısızsa hatayı ekranda gösterir, başarılıysa harita, yer nesneleri, araç, kamera, HUD, denetleyiciler,
## seed'li rastgelelik ve olay kaydını kurar.

const InputSetup := preload("res://scripts/core/input_setup.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const MissionHud := preload("res://scripts/ui/mission_hud.gd")
const CombatSystem := preload("res://scripts/systems/combat_system.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const RandomService := preload("res://scripts/systems/random_service.gd")
const EventLog := preload("res://scripts/systems/event_log.gd")
const AirDefenseSystem := preload("res://scripts/systems/air_defense_system.gd")
const AirDefenseScene := preload("res://scenes/entities/air_defense.tscn")
const DEFENSE_STREAM_SALT := 0x9E3779B1   # savunma zarları, oyuncunun zar akışından ayrı bir akış kullanır
const Texts := preload("res://scripts/core/texts.gd")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")
const EVENT_LOG_PATH := "user://last_mission_log.json"

## Hazırlık ekranı başlatırken bu ikisini doldurur. Doğrudan açılırsa (F6) boş kalır ve varsayılanlar kullanılır.
var catalog: RefCounted = null
var loadout: Dictionary = {}

@onready var _map_view: Node2D = $MapView
@onready var _ground_objects_root: Node2D = $GroundObjects
@onready var _aircraft: Node2D = $Aircraft
@onready var _camera: Camera2D = $Camera
@onready var _command_controller: Node = $CommandController
@onready var _debug_damage_controller: Node = $DebugDamageController

var _ground_objects: Array = []   # oyuncunun ateş edebildiği tüm yer nesneleri (savunma dahil)
var _air_defenses: Array = []
var _defense_system: RefCounted
var _event_log := EventLog.new()
var _mission_time := 0.0   # Geçici: GameClock (0.0.9) gelene kadar gerçek süre


func _ready() -> void:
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
	if loadout.is_empty():
		loadout = settings["default_loadout"]
	var input_settings: Dictionary = settings["input_settings"]
	var map_data: Dictionary = catalog.get_map(str(settings["start_map_id"]))
	var aircraft_data: Dictionary = catalog.get_aircraft(str(settings["start_aircraft_id"]))
	var slots := int(aircraft_data["game_stats"]["equipment_slots"])
	if LoadoutRules.total_cost(loadout, catalog) > slots:
		_show_errors(PackedStringArray(["Yükleme maliyeti araç kapasitesini aşıyor."]))
		return
	var world_size := Vector2(map_data["world_size"][0], map_data["world_size"][1])
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_map_view.setup(map_data)
	_spawn_ground_objects(map_data)
	_spawn_air_defenses(map_data)
	_aircraft.setup(aircraft_data, Vector2(spawn[0], spawn[1]), world_size)
	_aircraft.set_loadout(loadout)
	_camera.setup(world_size, input_settings)
	var mission_seed := int(settings["mission_seed"])
	if mission_seed == 0:
		mission_seed = RandomService.make_seed_from_clock()
	var combat := CombatSystem.new(catalog, RandomService.new(mission_seed))
	_command_controller.setup(_aircraft, _camera, input_settings, _ground_objects, combat)
	_debug_damage_controller.setup(_ground_objects, _camera, settings["debug_settings"],
		float(input_settings["select_min_screen_radius"]))
	_defense_system = AirDefenseSystem.new(_air_defenses, _aircraft, RandomService.new(mission_seed ^ DEFENSE_STREAM_SALT))
	var hud := MissionHud.new()
	add_child(hud)
	hud.setup(_aircraft, combat, catalog, settings["ui_settings"], _defense_system)
	hud.show_message(Texts.t("hud.seed", [mission_seed]))
	_connect_event_log(combat, aircraft_data, mission_seed)


func _process(delta: float) -> void:
	_mission_time += delta
	if _defense_system != null:
		_defense_system.tick(delta)   # 0.0.9: GameClock çarpanı burada uygulanacak


func _exit_tree() -> void:
	if not _event_log.entries.is_empty():
		_event_log.save(EVENT_LOG_PATH)


func _spawn_air_defenses(map_data: Dictionary) -> void:
	for spawn in map_data["air_defense_spawns"]:
		var defense: Node2D = AirDefenseScene.instantiate()
		_ground_objects_root.add_child(defense)
		var data: Dictionary = catalog.get_air_defense(str(spawn["defense_id"]))
		var pos: Array = spawn["position"]
		defense.setup(str(spawn["id"]), data, Vector2(pos[0], pos[1]))
		defense.configure(data["game_stats"])
		_air_defenses.append(defense)
		_ground_objects.append(defense)


func _spawn_ground_objects(map_data: Dictionary) -> void:
	for spawn in map_data["object_spawns"]:
		var obj: Node2D = GroundObjectScene.instantiate()
		_ground_objects_root.add_child(obj)
		var pos: Array = spawn["position"]
		obj.setup(str(spawn["id"]), catalog.get_ground_target(str(spawn["target_id"])), Vector2(pos[0], pos[1]))
		_ground_objects.append(obj)


## Oyun olaylarını sinyallerden dinleyip olay kaydına yazar (kayıt oyun durumunu değiştirmez).
func _connect_event_log(combat: RefCounted, aircraft_data: Dictionary, mission_seed: int) -> void:
	var aircraft_id := str(aircraft_data["id"])
	_event_log.record(_mission_time, "mission", "mission_started",
		{"seed": mission_seed, "aircraft": aircraft_id, "loadout": loadout.duplicate()})
	_aircraft.move_commanded.connect(func(target: Vector2):
		_event_log.record(_mission_time, aircraft_id, "move_command", {"x": snappedf(target.x, 0.1), "y": snappedf(target.y, 0.1)}))
	_aircraft.move_rejected.connect(func(target: Vector2):
		_event_log.record(_mission_time, aircraft_id, "move_rejected", {"x": snappedf(target.x, 0.1), "y": snappedf(target.y, 0.1)}))
	_aircraft.state_changed.connect(func(new_state: int):
		_event_log.record(_mission_time, aircraft_id, "state_changed", {"state": _aircraft.State.keys()[new_state]}))
	combat.attack_resolved.connect(func(result: Dictionary):
		var event_type := "attack" if result["ok"] else "attack_rejected"
		_event_log.record(_mission_time, aircraft_id, event_type, result.duplicate()))
	_defense_system.defense_fired.connect(func(result: Dictionary):
		_event_log.record(_mission_time, str(result["defense_id"]), "defense_attack", result.duplicate()))
	_aircraft.disabled.connect(func():
		_event_log.record(_mission_time, aircraft_id, "aircraft_disabled", {}))
	for obj in _ground_objects:
		obj.disabled.connect(func():
			_event_log.record(_mission_time, obj.instance_id, "target_disabled", {}))


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	_aircraft.visible = false
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
