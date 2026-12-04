extends "res://scripts/core/mission_scene.gd"
## 3D görev sahnesi. Görev mantığı (uçuş, süre, enerji, panel, sonuç, kayıt) 2D sahneden aynen devralınır;
## burada 2D çizimler gizlenir, aynı durum 3D'de gösterilir, yükseklik eklenir ve komutlar 3D'den alınır.
## Henüz yok: savunma ve görüş hattı (1.3), sis görünümü (1.4), hava görünümü ve kanat altı yükleme (1.5).

const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const WorldView := preload("res://scripts/view3d/world_3d.gd")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")
const CameraRig := preload("res://scripts/view3d/camera_rig.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")
const Models := preload("res://scripts/view3d/models.gd")
const GroundTargetView := preload("res://scripts/view3d/ground_target_view.gd")
const Effects3D := preload("res://scripts/view3d/effects_3d.gd")
const GroundRing := preload("res://scripts/view3d/ground_ring.gd")

const CLICK_SLOP := 6.0   # sol düğme bu kadar piksel oynadıysa tık değil kamera sürüklemesidir

var terrain: RefCounted      # TerrainModel
var altitude: RefCounted     # AltitudeSystem
var world: Node3D
var aircraft_view: Node3D
var camera_rig: Node3D
var effects_3d: Node3D
var target_views := {}        # instance_id -> GroundTargetView
var range_rings := {}         # mühimmat_id -> GroundRing
var search_rings: Array = []

var _target_marker: MeshInstance3D
var _view_elapsed := 0.0
var _view_settings: Dictionary
var _press_at := Vector2.INF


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
	var mission_data: Dictionary = catalog.get_mission(mission_id)
	_view_settings = view_settings
	world.build(terrain, map_data, _ground_objects.map(func(o): return o.position))
	effects_3d = Effects3D.new()
	add_child(effects_3d)
	effects_3d.setup(_clock, int(map_data["seed"]) + 7)
	_setup_targets()
	_setup_rings(mission_data)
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
	_connect_crash()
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


func _process(delta: float) -> void:
	super(delta)
	if _clock != null and aircraft_view != null:
		refresh_view()


func refresh_view() -> void:
	var game_delta: float = _clock.elapsed - _view_elapsed
	aircraft_view.update(altitude.altitude, game_delta)
	_view_elapsed = _clock.elapsed
	_target_marker.visible = _aircraft.state == _aircraft.State.MOVING
	for view in target_views.values():
		view.update(game_delta)
	_update_range_rings()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if _clock == null or altitude == null or _controller.status != _controller.Status.RUNNING:
		return
	if event.is_action_pressed(&"altitude_up"):
		altitude.set_level(altitude.level + 1)
	elif event.is_action_pressed(&"altitude_down"):
		altitude.set_level(altitude.level - 1)
	elif event is InputEventMouseButton:
		if event.is_action_pressed(&"move_command"):
			command_at(event.position)
		elif event.is_action_pressed(&"select"):
			_press_at = event.position
		elif event.is_action_released(&"select"):
			if _press_at != Vector2.INF and _press_at.distance_to(event.position) <= CLICK_SLOP:
				inspect_at(event.position)
			_press_at = Vector2.INF


## Sağ tık: hedefin üstündeyse seçili mühimmatla atış, değilse o yere uçma komutu.
func command_at(screen: Vector2) -> void:
	var object := target_at(screen)
	if object != null:
		_combat.request_attack(_aircraft, object)
		return
	var point: Vector2 = camera_rig.pick_ground(screen)
	if point != Vector2.INF:
		_aircraft.command_move(point)


## Sol tık: hedefin bilgisini gösterir; boş yere tıklayınca panel kapanır.
func inspect_at(screen: Vector2) -> void:
	_hud.target_info.show_target(target_at(screen))


## Ekrandaki noktaya en yakın görünür hedef; yoksa null.
func target_at(screen: Vector2) -> Node2D:
	var camera: Camera3D = camera_rig.camera
	var minimum := float(catalog.settings["input_settings"]["select_min_screen_radius"])
	var best: Node2D = null
	var best_distance := 1e9
	for view in target_views.values():
		var aim: Vector3 = view.get_aim_point()
		if not view.target.visible or camera.is_position_behind(aim):
			continue
		var at := camera.unproject_position(aim)
		var edge := camera.unproject_position(aim + camera.global_basis.x * view.target.get_visual_size())
		var distance := screen.distance_to(at)
		if distance <= maxf(minimum, at.distance_to(edge)) and distance < best_distance:
			best = view.target
			best_distance = distance
	return best


func _setup_targets() -> void:
	for object in _ground_objects:
		if _air_defenses.has(object):
			continue   # savunmaların 3D görüntüsü 1.3'te
		var view := GroundTargetView.new()
		world.add_child(view)
		view.setup(object, _pad_point(object.position, object.get_visual_size()), object.get_visual_size(), effects_3d)
		view.visible = object.visible
		target_views[object.instance_id] = view


## Beton zemin, ayak izindeki en yüksek noktaya oturur: arazi üstünden taşmaz.
func _pad_point(at: Vector2, size: float) -> Vector3:
	var top: float = terrain.get_surface(at)
	for x in range(-4, 5):
		for z in range(-4, 5):
			top = maxf(top, terrain.get_surface(at + Vector2(x * size / 4.0, z * size * 0.85 / 4.0)))
	return Vector3(at.x, top, at.y)


## Menzil halkaları ve görevin arama bölgesi (sis görünümü 1.4'e kadar yerini bu halka tutar).
func _setup_rings(mission_data: Dictionary) -> void:
	for zone in mission_data["fog_zones"]:
		var ring := GroundRing.new()
		world.add_child(ring)
		ring.setup(terrain, Color(1.0, 0.75, 0.2, 0.55), 5.0)
		ring.show_ring(Vector2(zone["position"][0], zone["position"][1]), float(zone["radius"]))
		search_rings.append(ring)
	for munition_id in _aircraft.get_ammo_ids():
		var ring := GroundRing.new()
		world.add_child(ring)
		ring.setup(terrain, Color(1, 1, 1, 0.18), 2.0)
		ring.visible = false
		range_rings[munition_id] = ring


## Eldeki mühimmatların menzili uçağın çevresinde; seçili olanınki belirgin.
func _update_range_rings() -> void:
	var shown := {}
	for ring_data in _aircraft.get_range_rings():
		var ring: MeshInstance3D = range_rings.get(ring_data["id"])
		if ring == null:
			continue
		ring.show_ring(_aircraft.position, ring_data["radius"])
		(ring.mesh as ImmediateMesh).surface_get_material(0).albedo_color = \
			Color(0.4, 1.0, 0.55, 0.85) if ring_data["active"] else Color(1, 1, 1, 0.16)
		shown[ring_data["id"]] = true
	for munition_id in range_rings:
		if not shown.has(munition_id):
			range_rings[munition_id].visible = false


## Mühimmat uçağın altından hedefe uçar; hasar görüntüsü ve patlama vardığında gösterilir.
func _on_attack_effect(result: Dictionary) -> void:
	if not result["ok"]:
		return
	var view: Node3D = target_views.get(str(result["target_id"]))
	if view == null:
		return
	var object: Node2D = view.target
	var hit: bool = result["hit"]
	var destroyed: bool = hit and result["target_disabled"]
	var state_index: int = object.get_state_index()
	var hp: int = object.hp
	var to: Vector3 = view.global_position + Vector3(0, 6, 0)
	if not hit:
		var beside: Vector2 = object.position + _miss_offset().normalized() * (object.get_visual_size() * 1.9)
		to = world.ground(beside)
	effects_3d.launch(aircraft_view.position + Vector3(0, -3, 0), to, _flight_time(_aircraft.position, object.position),
		func():
			if not hit:
				effects_3d.miss(to)
				return
			view.show_damage(state_index, hp)
			if destroyed:
				effects_3d.explosion(view.global_position)
			else:
				effects_3d.impact(to))


## 3D'de mühimmat daha yavaş gösterilir (data/view3d.json › munition): uçuşu görülebilsin.
func _flight_time(from: Vector2, to: Vector2) -> float:
	var munition: Dictionary = _view_settings.get("munition", {})
	if munition.is_empty():
		return super(from, to)
	return clampf(from.distance_to(to) / float(munition["speed"]), float(munition["min_seconds"]), float(munition["max_seconds"]))


## Uçak düşerse (ör. enerji bitince) yerde patlar ve tüter.
func _connect_crash() -> void:
	_aircraft.disabled.connect(func():
		var at: Vector3 = world.ground(_aircraft.position)
		aircraft_view.visible = false
		effects_3d.explosion(at)
		effects_3d.set_smoke("aircraft", at + Vector3(0, 4, 0), 3))


func _on_mission_finished(result: Dictionary) -> void:
	if effects_3d != null:
		effects_3d.run_while_paused = true   # enkaz patlaması görülsün
	super(result)
