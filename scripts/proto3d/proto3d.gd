extends Node3D
## 3D DENEMESİ (yalnızca `3d-deneme` dalı). Amaç: görünümü ve "dağın arkasına saklanma" kuralını denemek.
## Uçuş mantığı 2D oyunun uçağıdır (görünmeden çalışır); 3D sahne onu yalnızca gösterir ve yükseklik ekler.
## Menü, kayıt, sis, mühimmat yoktur.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const TerrainBuilder := preload("res://scripts/view3d/terrain_builder.gd")
const Models := preload("res://scripts/view3d/models.gd")
const AircraftModels := preload("res://scripts/view3d/aircraft/catalog.gd")
const InputSetup := preload("res://scripts/core/input_setup.gd")
const WATER_SHADER := preload("res://scripts/view3d/water.gdshader")
const SETTINGS_PATH := "res://data/proto3d.json"
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")

var settings: Dictionary
var model: RefCounted                  # TerrainModel
var aircraft: Node2D                   # 2D uçuş mantığı
var level := 1                         # yükseklik kademesi
var altitude := 0.0
var terrain_warning := false
var sam_state := "out"                 # out | hidden | seen
var lock_left := 0.0
var shots := 0

var _view: Node3D
var _propellers: Array[Node] = []
var _gear: Node3D
var _exhaust: Node3D                   # yalnızca jetlerde
var _rest := 3.0                       # yerdeyken gövde merkezinin zeminden yüksekliği
var _catalog: RefCounted
var _map_data: Dictionary
var aircraft_id := ""
var _dish: Node3D
var _sam_at := Vector3.ZERO
var _sight_line: MeshInstance3D
var _coverage: MeshInstance3D
var _coverage_cache := {}
var _drop_line: MeshInstance3D
var _target_marker: MeshInstance3D
var _camera: Camera3D
var _hud: Label
var _focus := Vector3.ZERO
var _yaw := 0.4
var _pitch := 0.62
var _distance := 330.0
var _follow := true
var chase := true             # takip kamerası (uçağın arkasından); V ile kuş bakışına geçilir
var _chase_distance := 72.0
var _chase_pitch := 0.37
var _chase_offset := 0.0      # sürükleyerek verilen yan açı
var _chase_yaw := 0.0
var _dragging := false
var _bank := 0.0
var _paused := false
var _reload := 0.0


func _ready() -> void:
	InputSetup.register_actions()
	settings = ViewSettings.read()
	settings.merge(JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH)), true)
	var catalog: RefCounted = CatalogLoader.new()
	if not catalog.load_all():
		push_error("\n".join(catalog.errors))
		return
	var map_data: Dictionary = catalog.get_map(str(settings["map_id"]))
	model = TerrainModel.new()
	model.build(map_data, settings)
	_setup_sky()
	TerrainBuilder.build(self, model, int(map_data["seed"]))
	_setup_water()
	_setup_trees(int(map_data["seed"]))
	_setup_base(map_data)
	_catalog = catalog
	_map_data = map_data
	_setup_aircraft(str(settings["aircraft_id"]))
	_setup_defense()
	_setup_camera()
	_setup_hud()
	level = int(settings["start_altitude"])
	_show_coverage()
	model.free_view()


func _setup_sky() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.17, 0.36, 0.66)
	sky_material.sky_horizon_color = Color(0.66, 0.76, 0.86)
	sky_material.ground_horizon_color = Color(0.6, 0.68, 0.76)
	sky_material.ground_bottom_color = Color(0.2, 0.26, 0.32)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.62, 0.72, 0.84)
	environment.fog_density = 0.00016
	environment.fog_aerial_perspective = 0.6
	environment.fog_sky_affect = 0.15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-34), deg_to_rad(-48), 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 1400.0
	add_child(sun)


func _setup_water() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var waves := NoiseTexture2D.new()
	waves.width = 512
	waves.height = 512
	waves.seamless = true
	waves.as_normal_map = true
	waves.bump_strength = 6.0
	waves.noise = noise
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter("waves", waves)
	var plane := PlaneMesh.new()
	plane.size = Vector2(24000, 24000)
	Models.part(self, plane, Vector3(1024, 0, 1024), material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bed := PlaneMesh.new()   # harita dışında deniz tabanı
	bed.size = Vector2(24000, 24000)
	Models.part(self, bed, Vector3(1024, -36, 1024), Models.material(Color(0.02, 0.08, 0.12), 1.0))


## Orman alanları 2D haritadaki yerlerdedir; her noktanın çevresine birkaç ağaç dikilir.
func _setup_trees(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 3
	var places: Array[Transform3D] = []
	var shades: Array[Color] = []
	for tree in model.map_view._trees:
		for i in 7:
			var at: Vector2 = tree[0] + Vector2(rng.randf_range(-15, 15), rng.randf_range(-15, 15))
			var height: float = model.get_height(at)
			var sam_spot := Vector2(settings["sam"]["position"][0], settings["sam"]["position"][1])
			if height < 2.5 or height > 105.0 or at.distance_to(model.base_position) < 190.0 or at.distance_to(sam_spot) < 45.0:
				continue
			var size := rng.randf_range(0.65, 1.25)
			places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size, size)),
				Vector3(at.x, height - 0.3, at.y)))
			var shade := rng.randf_range(0.7, 1.35)
			shades.append(Color(shade, shade * rng.randf_range(0.95, 1.1), shade * 0.9))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = Models.tree_mesh()
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
		multi.set_instance_color(i, shades[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	add_child(instance)


func _setup_base(map_data: Dictionary) -> void:
	var at := _ground(model.base_position)
	var direction := Vector2.UP.rotated(deg_to_rad(float(map_data["runway_heading_deg"])))
	var length := float(map_data["runway_length"])
	var middle: Vector2 = model.base_position + direction * length * 0.15
	var runway := Node3D.new()
	runway.position = Vector3(middle.x, at.y + 0.5, middle.y)
	runway.rotation.y = -deg_to_rad(float(map_data["runway_heading_deg"]))
	add_child(runway)
	Models.part(runway, Models.box(Vector3(30, 0.4, length)), Vector3.ZERO, Models.material(Color(0.09, 0.095, 0.1), 0.9))
	var stripe := Models.material(Color(0.8, 0.8, 0.78), 0.8)
	for i in int(length / 22.0):
		Models.part(runway, Models.box(Vector3(1.0, 0.1, 10)), Vector3(0, 0.26, -length / 2.0 + 11 + i * 22), stripe)
	for offset in [Vector2(55, 30), Vector2(55, -30)]:
		var hangar := Models.building()
		hangar.position = _ground(model.base_position + offset)
		add_child(hangar)
	for spot in settings["buildings"]:
		var building := Models.building()
		building.position = _ground(Vector2(spot[0], spot[1]))
		add_child(building)


## Başka bir uçağa geçer; yeni uçak üste, yerde başlar.
func set_aircraft(id: String) -> void:
	for old in [aircraft, _view]:
		remove_child(old)
		old.queue_free()
	shots = 0
	_reload = 0.0
	_bank = 0.0
	_setup_aircraft(id)
	_target_marker.visible = false
	_follow = true
	_reset_chase()
	_chase_yaw = -aircraft.rotation


func next_aircraft() -> void:
	var ids: Array = _catalog.get_all_aircraft().map(func(a): return str(a["id"]))
	set_aircraft(ids[(ids.find(aircraft_id) + 1) % ids.size()])


func _setup_aircraft(id: String) -> void:
	aircraft_id = id
	var data: Dictionary = _catalog.get_aircraft(id)
	var map_data := _map_data
	aircraft = AircraftScene.instantiate()
	add_child(aircraft)
	aircraft.visible = false   # yalnızca uçuş mantığı
	var world := Vector2(map_data["world_size"][0], map_data["world_size"][1])
	aircraft.setup(data, model.base_position, world, float(map_data["base_radius"]))
	aircraft.set_runway(float(map_data["runway_heading_deg"]))
	_view = Node3D.new()
	add_child(_view)
	var body: Node3D = AircraftModels.build(id, str(data["display_name"]))
	body.name = "Body"
	body.scale = Vector3.ONE * float(settings["model_scale"])
	_view.add_child(body)
	_propellers = body.find_children("Propeller*", "Node3D", false, false)
	_gear = body.get_node("Gear")
	_exhaust = body.get_node_or_null("Exhaust")
	_rest = float(body.get_meta("ground_height")) * float(settings["model_scale"]) + 0.5
	altitude = model.get_surface(model.base_position) + _rest
	_focus = Vector3(model.base_position.x, altitude, model.base_position.y)
	_update_view(0.0)


func _setup_defense() -> void:
	var sam: Dictionary = settings["sam"]
	var at := Vector2(sam["position"][0], sam["position"][1])
	var node := Models.air_defense(float(sam["mast_height"]))
	node.position = _ground(at)
	add_child(node)
	_dish = node.get_node("Dish")
	_sam_at = node.position + Vector3(0, float(sam["mast_height"]) + 2.0, 0)
	var label := Label3D.new()
	label.text = "Hava savunması"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 18
	label.outline_size = 6
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.55, 0.45)
	label.position = Vector3(0, float(sam["mast_height"]) + 16.0, 0)
	node.add_child(label)
	_sight_line = _line_instance()
	_drop_line = _line_instance()
	_coverage = MeshInstance3D.new()
	_coverage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coverage)
	var marker := TorusMesh.new()
	marker.inner_radius = 8.0
	marker.outer_radius = 11.0
	_target_marker = Models.part(self, marker, Vector3.ZERO, _flat(Color(1.0, 0.8, 0.15)))
	_target_marker.visible = false


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.far = 20000.0
	_camera.near = 2.0
	_camera.fov = 55.0
	add_child(_camera)
	_camera.make_current()
	_reset_chase()
	_chase_yaw = -aircraft.rotation
	_update_camera()


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(_hud)


func _process(delta: float) -> void:
	if aircraft == null:
		return
	if not _paused:
		step(delta)
	var pan := Input.get_vector(&"pan_left", &"pan_right", &"pan_up", &"pan_down")
	if pan != Vector2.ZERO:
		set_chase(false)
		_follow = false
		_focus += Vector3(pan.x, 0, pan.y).rotated(Vector3.UP, _yaw) * _distance * 0.8 * delta
	if _follow:
		_focus = _focus.lerp(_view.position, minf(1.0, delta * 5.0))
	follow_heading(delta)
	_update_camera()
	_update_hud()


## Uçuşu, yüksekliği ve hava savunmasını bir adım ilerletir.
func step(delta: float) -> void:
	var before := aircraft.rotation
	aircraft.tick(minf(delta, 0.1))
	aircraft.energy = aircraft.max_energy   # denemede yakıt derdi yok
	_update_altitude(delta)
	var turn := wrapf(aircraft.rotation - before, -PI, PI) / maxf(delta, 0.001)
	_bank = lerpf(_bank, clampf(-turn * 1.6, -0.6, 0.6) if aircraft.is_airborne() else 0.0, minf(1.0, delta * 4.0))
	_update_view(delta)
	_update_defense(delta)


## Seçili kademeye tırmanır; öndeki arazi yüksekse üstünden aşacak kadar yükselir. İnişte yere iner.
func _update_altitude(delta: float) -> void:
	var here: float = model.get_surface(aircraft.position)
	var target := here + _rest
	terrain_warning = false
	if aircraft.is_airborne():
		var wanted := float(settings["altitudes"][level]["height"])
		var clearance := float(settings["terrain_clearance"])
		var ahead := here
		for distance in [0.0, 40.0, 80.0, 120.0]:
			ahead = maxf(ahead, model.get_surface(aircraft.position + aircraft.get_forward() * distance))
		terrain_warning = ahead + clearance > wanted and aircraft.get_visual_lift() >= 1.0
		target = lerpf(here + _rest, maxf(wanted, ahead + clearance), aircraft.get_visual_lift())
	var rate := float(settings["climb_rate"]) * (2.0 if terrain_warning else 1.0)
	altitude = move_toward(altitude, target, rate * delta)
	altitude = maxf(altitude, here + _rest)


func _update_view(delta: float) -> void:
	_view.position = Vector3(aircraft.position.x, altitude, aircraft.position.y)
	_view.rotation = Vector3(0, -aircraft.rotation, _bank)
	_gear.visible = aircraft.get_visual_lift() < 0.6
	if _exhaust != null:
		_exhaust.visible = aircraft.is_airborne()
	for propeller in _propellers:
		propeller.get_node("Blur").visible = aircraft.is_airborne()
		if aircraft.is_airborne():
			propeller.rotate_z(delta * 38.0)


func _update_defense(delta: float) -> void:
	var sam: Dictionary = settings["sam"]
	_dish.rotate_y(delta * 1.4)
	var flat := Vector2(_sam_at.x, _sam_at.z).distance_to(aircraft.position)
	if not aircraft.is_airborne() or flat > detection_range(level):
		sam_state = "out"
	elif model.has_line_of_sight(_sam_at, _view.position):
		sam_state = "seen"
	else:
		sam_state = "hidden"
	_reload = maxf(0.0, _reload - delta)
	if sam_state != "seen":
		lock_left = float(sam["lock_seconds"])
	elif _reload == 0.0:
		lock_left -= delta
		if lock_left <= 0.0:
			shots += 1
			_reload = float(sam["reload_seconds"])
			lock_left = float(sam["lock_seconds"])
	_sight_line.visible = sam_state != "out"
	if _sight_line.visible:
		_draw_line(_sight_line, _sam_at, _view.position,
			Color(1.0, 0.2, 0.15) if sam_state == "seen" else Color(0.25, 1.0, 0.45))
	_draw_line(_drop_line, _view.position, Vector3(aircraft.position.x, model.get_surface(aircraft.position), aircraft.position.y),
		Color(1, 1, 1, 0.5))
	_target_marker.visible = aircraft.state == aircraft.State.MOVING


## Alçaktaki uçak daha geç fark edilir: kademenin menzil katsayısı.
func detection_range(for_level: int) -> float:
	return float(settings["sam"]["range"]) * float(settings["altitudes"][for_level]["detection_range_factor"])


## Seçili kademede uçan bir uçağı savunmanın görebileceği yerler (kırmızı örtü). Dağ gölgeleri boş kalır.
func visible_cells(for_level: int) -> Array:
	var sam: Dictionary = settings["sam"]
	var center := Vector2(_sam_at.x, _sam_at.z)
	var radius := detection_range(for_level)
	var wanted := float(settings["altitudes"][for_level]["height"])
	var cells: Array = []
	var step_size := 16.0
	var x := center.x - radius
	while x < center.x + radius:
		var y := center.y - radius
		while y < center.y + radius:
			var point := Vector2(x + step_size / 2.0, y + step_size / 2.0)
			if point.distance_to(center) <= radius:
				var flying := maxf(wanted, model.get_surface(point) + float(settings["terrain_clearance"]))
				if model.has_line_of_sight(_sam_at, Vector3(point.x, flying, point.y)):
					cells.append(Rect2(x, y, step_size, step_size))
			y += step_size
		x += step_size
	return cells


func _show_coverage() -> void:
	if not _coverage_cache.has(level):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for rect in visible_cells(level):
			var corners: Array = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
			for i in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = corners[i]
				surface.add_vertex(Vector3(p.x, model.get_surface(p) + 2.5, p.y))
		var mesh := surface.commit()
		_coverage_cache[level] = mesh
	_coverage.mesh = _coverage_cache[level]
	_coverage.material_override = _flat(Color(1.0, 0.12, 0.08, 0.14))


func set_level(new_level: int) -> void:
	level = clampi(new_level, 0, settings["altitudes"].size() - 1)
	_show_coverage()


func set_chase(on: bool) -> void:
	if chase == on:
		return
	chase = on
	if not on:   # kuş bakışı, takip kamerasının baktığı yönden başlar
		_yaw = _chase_yaw + _chase_offset
		_focus = _view.position


func _reset_chase() -> void:
	var camera: Dictionary = settings["chase_camera"]
	_chase_distance = float(camera["distance"])
	_chase_pitch = deg_to_rad(float(camera["pitch_deg"]))
	_chase_offset = 0.0


## Takip kamerası uçağın dönüşünü biraz geriden izler: dönüş hissedilir, görüntü sarsılmaz.
func follow_heading(delta: float) -> void:
	_chase_yaw = lerp_angle(_chase_yaw, -aircraft.rotation, minf(1.0, delta * float(settings["chase_camera"]["turn_follow"])))


func _update_camera() -> void:
	var focus := _focus
	var yaw := _yaw
	var pitch := _pitch
	var distance := _distance
	if chase:
		var forward := Vector3(aircraft.get_forward().x, 0, aircraft.get_forward().y)
		focus = _view.position + forward * float(settings["chase_camera"]["look_ahead"])
		yaw = _chase_yaw + _chase_offset
		pitch = _chase_pitch
		distance = _chase_distance
	_camera.fov = float(settings["chase_camera"]["fov"]) if chase else 55.0
	var at := focus + Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	at.y = maxf(at.y, model.get_surface(Vector2(at.x, at.z)) + 6.0)   # kamera dağın içine girmez
	_camera.position = at
	_camera.look_at(focus)


func _update_hud() -> void:
	var states := {"out": "menzil dışı", "hidden": "DAĞ ARKASINDASIN — görmüyor", "seen": "SENİ GÖRÜYOR"}
	var sam_text: String = states[sam_state]
	if sam_state == "seen":
		sam_text += " — yeniden dolum %.0f sn" % _reload if _reload > 0.0 else " — kilit %.1f sn" % lock_left
	_hud.text = "3D DENEMESİ%s\n%s · T: sonraki uçak (üsten başlar)\nSağ tık: uçur · 1 / 2 / 3: yükseklik · C: görüş örtüsü\nV: takip / kuş bakışı kamera · F: kamerayı sıfırla\nSol sürükle: kamerayı döndür · tekerlek: yakınlaş · Boşluk: duraklat · F11: tam ekran\n\nKademe: %s    Yükseklik: %d m%s\nHava savunması: %s\nAtış sayısı: %d\nFPS: %d" % [
		"  (DURAKLATILDI)" if _paused else "", _catalog.get_aircraft(aircraft_id)["display_name"], settings["altitudes"][level]["name"], roundi(altitude),
		"    ⚠ ARAZİ — yükseliniyor" if terrain_warning else "", sam_text, shots, Engine.get_frames_per_second()]


func _unhandled_input(event: InputEvent) -> void:
	if aircraft == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_1: set_level(0)
			KEY_2: set_level(1)
			KEY_3: set_level(2)
			KEY_C: _coverage.visible = not _coverage.visible
			KEY_F:
				_follow = true
				_reset_chase()
			KEY_V: set_chase(not chase)
			KEY_T: next_aircraft()
			KEY_SPACE: _paused = not _paused
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			if chase:
				_chase_distance = maxf(20.0, _chase_distance / 1.15)
			else:
				_distance = maxf(60.0, _distance / 1.15)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			if chase:
				_chase_distance = minf(400.0, _chase_distance * 1.15)
			else:
				_distance = minf(2600.0, _distance * 1.15)
		elif button.button_index == MOUSE_BUTTON_LEFT or button.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = button.pressed
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			command_at(button.position)
	elif event is InputEventMouseMotion and _dragging:
		var motion := (event as InputEventMouseMotion).relative
		if chase:
			_chase_offset = wrapf(_chase_offset - motion.x * 0.006, -PI, PI)
			_chase_pitch = clampf(_chase_pitch + motion.y * 0.005, 0.05, 1.3)
		else:
			_yaw -= motion.x * 0.006
			_pitch = clampf(_pitch + motion.y * 0.005, 0.12, 1.45)


## Ekrandaki noktanın altındaki zemini bulup uçağı oraya yollar.
func command_at(screen: Vector2) -> void:
	var origin := _camera.project_ray_origin(screen)
	var direction := _camera.project_ray_normal(screen)
	var travelled := 0.0
	while travelled < 8000.0:
		var p := origin + direction * travelled
		if p.y <= model.get_surface(Vector2(p.x, p.z)):
			var target := Vector2(p.x, p.z)
			if aircraft.command_move(target):
				_target_marker.position = _ground(target) + Vector3(0, 2, 0)
			return
		travelled += 4.0


func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x, model.get_surface(point), point.y)


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _line_instance() -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _draw_line(instance: MeshInstance3D, from: Vector3, to: Vector3, color: Color) -> void:
	var mesh := instance.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_add_vertex(from)
	mesh.surface_add_vertex(to)
	mesh.surface_end()
	instance.material_override = _flat(color)
