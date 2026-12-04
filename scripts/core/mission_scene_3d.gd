extends "res://scripts/core/mission_scene.gd"
## 3D görev sahnesi. Görev mantığı (uçuş, süre, enerji, panel, sonuç, kayıt) 2D sahneden aynen devralınır;
## burada 2D çizimler gizlenir, aynı durum 3D'de gösterilir, yükseklik eklenir ve komutlar 3D'den alınır.
## 1.1 kapsamı: yer hedefleri (1.2), savunma ve görüş hattı (1.3), sis görünümü (1.4), hava görünümü (1.5) yoktur.

const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const WorldView := preload("res://scripts/view3d/world_3d.gd")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")
const CameraRig := preload("res://scripts/view3d/camera_rig.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")
const Models := preload("res://scripts/view3d/models.gd")

var terrain: RefCounted      # TerrainModel
var altitude: RefCounted     # AltitudeSystem
var world: Node3D
var aircraft_view: Node3D
var camera_rig: Node3D

var _target_marker: MeshInstance3D
var _view_elapsed := 0.0


func _ready() -> void:
	super()
	if _clock == null:
		return   # temel sahne hatayı zaten gösterdi
	var errors := PackedStringArray()
	var view_settings := ViewSettings.read(errors)
	if view_settings.is_empty():
		_clock.set_speed(0.0)
		_clock = null
		_show_errors(errors)
		return
	var map_data: Dictionary = catalog.get_map(str(catalog.get_mission(mission_id)["map_id"]))
	_hide_2d()
	terrain = TerrainModel.new()
	terrain.build(map_data, view_settings)
	world = WorldView.new()
	add_child(world)
	world.build(terrain, map_data)
	aircraft_view = AircraftView.new()
	add_child(aircraft_view)
	var type_id: String = _aircraft.aircraft_id
	aircraft_view.setup(_aircraft, type_id, str(catalog.get_aircraft(type_id)["display_name"]),
		float(view_settings["model_scale"]))
	altitude = AltitudeSystem.new(_aircraft, terrain, view_settings, aircraft_view.rest)
	aircraft_view.update(altitude.altitude, 0.0)
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	camera_rig.setup(_aircraft, aircraft_view, terrain, view_settings["chase_camera"])
	_setup_target_marker()
	_connect_altitude()
	_hud.instrument_panel.altitude_system = altitude
	_hud.controls_help.set_text_key("help.text_3d")
	_aircraft.select()   # 3D'de tek araç hep seçilidir


## 2D dünya mantık için yaşamaya devam eder, ama çizilmez ve girdi almaz.
func _hide_2d() -> void:
	for item in [_map_view, _ground_objects_root, _aircraft, _fog_view, _weather_view, _motion, _effects]:
		item.visible = false
	_camera.enabled = false
	for node in [_camera, _command_controller, _debug_damage_controller]:
		node.process_mode = Node.PROCESS_MODE_DISABLED


func _setup_target_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 8.0
	ring.outer_radius = 11.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.8, 0.15)
	_target_marker = Models.part(world, ring, Vector3.ZERO, material)
	_target_marker.visible = false
	_aircraft.move_commanded.connect(func(target: Vector2):
		_target_marker.position = world.ground(target) + Vector3(0, 2, 0))


func _connect_altitude() -> void:
	altitude.level_changed.connect(func(level: int):
		_hud.show_message(Texts.t("altitude.level", [altitude.level_name()]))
		_sfx.play("click")
		_event_log.record(_clock.elapsed, _aircraft.aircraft_id, "altitude_level", {"level": level}))
	altitude.terrain_warning_changed.connect(func(active: bool):
		if active:
			_hud.show_message(Texts.t("altitude.terrain"))
			_sfx.play("warning"))


func _advance(game_step: float) -> void:
	super(game_step)
	if altitude != null:
		altitude.tick(game_step)


## Hedeflerin 3D görüntüsü henüz yok: "tespit edildi" duyurusu yapılmaz (kayıt ve sis aynen işler).
func _update_fog(_announce: bool) -> void:
	super(false)


func _process(delta: float) -> void:
	super(delta)
	if _clock != null and aircraft_view != null:
		refresh_view()


func refresh_view() -> void:
	aircraft_view.update(altitude.altitude, _clock.elapsed - _view_elapsed)
	_view_elapsed = _clock.elapsed
	_target_marker.visible = _aircraft.state == _aircraft.State.MOVING


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if _clock == null or altitude == null or _controller.status != _controller.Status.RUNNING:
		return
	if event.is_action_pressed(&"altitude_up"):
		altitude.set_level(altitude.level + 1)
	elif event.is_action_pressed(&"altitude_down"):
		altitude.set_level(altitude.level - 1)
	elif event.is_action_pressed(&"move_command"):
		command_at(event.position)


## Ekrandaki noktanın altındaki yere uçma komutu verir.
func command_at(screen: Vector2) -> void:
	var target: Vector2 = camera_rig.pick_ground(screen)
	if target != Vector2.INF:
		_aircraft.command_move(target)
