extends Node3D
## Bağımsız arazi inceleme sahnesi. X doğu, -Z kuzey. Bir Godot birimi 10 m.
const Builder := preload("res://scripts/view3d/terrain_builder.gd")
const World := preload("res://scripts/view3d/world_3d.gd")
const Texts := preload("res://scripts/core/texts.gd")
const Flow := preload("res://scripts/core/scene_flow.gd")
const Source := preload("res://scripts/view3d/girit_terrain.gd")
const AirBaseView := preload("res://scripts/view3d/air_base_view.gd")
const HALF := Source.HALF
const VIEWS := [
	[Vector2.ZERO, 17700.0, 82.0, 0.0],
	[Vector2(-7896,-390), 1650.0, 17.0, -29.0],
	[Vector2(-1176,372), 1370.0, 16.0, 42.0],
	[Vector2(5445,1557), 1780.0, 18.0, 138.0],
	[Vector2(-8590,35), 695.0, 21.0, -8.0],
	["olive", 95.0, 22.0, 142.0],
	["shore", 134.0, 18.0, -40.0],
	["vai", 60.0, 14.0, 200.0],
	["base", 1150.0, 27.0, 75.0],
	["souda", 95.0, 20.0, -25.0],
	["kyriamadi", 60.0, 22.0, -100.0],
	["souda_ab", 330.0, 24.0, 200.0],
	["kastelli", 260.0, 24.0, 110.0],
	["tympaki", 280.0, 24.0, 20.0],
]
var catalog: RefCounted
var return_selection := ""
const Flight := preload("res://scripts/view3d/girit_flight.gd")
var from_menu := false
var flight: Flight
var toggle := Button.new()
var air := Button.new()
var terrain: Node3D
var camera := Camera3D.new()
var world := World.new()
var hud := CanvasLayer.new()
var readout := Label.new()
var focus := Vector2.ZERO
var distance := 0.0
var pitch := 0.0
var yaw := 0.0
var regions := 0
var shore: ImageTexture
var nature := preload("res://scripts/view3d/girit_nature.gd").new()
var weather := preload("res://scripts/view3d/weather_3d.gd").new()
var climate := 0
var base: Node3D
var naval: Node3D   # deniz üsleri (KURALLAR §110)
var air_bases: AirBaseView   # hava üsleri (KURALLAR §112)

func _ready() -> void:
	Texts.load_locale(catalog.language if catalog != null else "tr")
	add_child(camera)
	camera.current = true
	camera.far = 70000.0
	camera.fov = 55
	add_child(world)
	world._setup_sky()
	world.sun.rotation_degrees = Vector3(-29, -43, 0)
	world.sun.directional_shadow_max_distance = 2300
	world.environment.fog_density = 0.000046
	world.environment.fog_light_color = Color("b8d4de")
	var source := Source.new()
	var library := catalog
	if library == null:
		library = preload("res://scripts/data/catalog_loader.gd").new()
		if not library.load_all():
			return
	var map: Dictionary = library.get_map("girit")
	if map.is_empty():
		push_error(Texts.t("error.girit_data"))
		return
	terrain = Builder.create_terrain(self, Source.STEP, 512, false, map.ground)
	terrain.mesh_lods = 9
	terrain.mesh_size = 64
	terrain.set_camera(camera)
	source.data_path = map.terrain_path
	if not source.load_regions(terrain):
		push_error("Girit arazi verisi yüklenemedi: " + source.data_path)
		return
	regions = source.regions
	shore = source.shore
	source.build_sea(self)
	add_child(nature)
	var view := preload("res://scripts/view3d/view_settings.gd").read()
	var base_at := Vector2.INF
	if map.get("has_base", false) and not view.is_empty():
		base_at = Vector2(map.spawn_points[0].position[0], map.spawn_points[0].position[1]) - HALF
	var clear := [] if base_at == Vector2.INF else World.base_clearing(base_at, map, view)
	clear.append_array(World.NavalBaseView.clearing(map.get("naval_bases", []), HALF, float(map.get("unit_m", 10.0))))
	var blocked := Callable()
	if map.has("air_bases"):
		air_bases = World.build_air_bases(self, map.air_bases, func(p: Vector2) -> float: return elevation(p - HALF), HALF, float(map.get("unit_m", 10.0)))
		blocked = air_bases.blocks
		for site: Dictionary in map.air_bases:   # bakış noktası: ilk pistin ortası
			var runway: Dictionary = site.runways[0]
			nature.landmarks[site.id] = (Vector2(runway.from[0], runway.from[1]) + Vector2(runway.to[0], runway.to[1])) / 2.0 - HALF
	nature.populate(Rect2(-HALF,HALF*2),elevation, map.vegetation, clear, blocked, air_bases.bounds if air_bases != null else Rect2())
	if map.has("naval_bases"):
		naval = World.NavalBaseView.new()
		add_child(naval)
		naval.build(map.naval_bases, func(p: Vector2) -> float: return elevation(p - HALF), HALF, float(map.get("unit_m", 10.0)))
		# Bakış noktaları: Suda'da Yunan üssü ile Marathi arası, Kyriamadi'de liman.
		nature.landmarks["souda"] = Vector2(8560, 3500) - HALF
		nature.landmarks["kyriamadi"] = Vector2(28000, 5750) - HALF
	if base_at != Vector2.INF:
		_build_base(base_at, map, view)
		nature.landmarks["base"] = base_at
	_apply_quality()
	add_child(weather)
	weather.setup_clouds(world,Color("f7f4ef"),0.38,Vector2(7,3),3519)
	world.environment.fog_height = 90.0
	_build_controls()
	select_view(0)
	if catalog != null:
		_toggle_flight()

## İHA ana üssü (KURALLAR §109): görevdeki üs modelinin aynısı; inceleme görünümünde merkezli koordinatta.
func _build_base(at: Vector2, map: Dictionary, view: Dictionary) -> void:
	base = World.BaseModel.new()
	base.position = Vector3(at.x, elevation(at), at.y)
	base.rotation.y = -deg_to_rad(float(map.runway_heading_deg))
	add_child(base)
	base.build(float(map.runway_length), float(map.runway_heading_deg), view["airbase"])


## Görev sahnesiyle aynı kayıtlı görüntü kalitesi (KURALLAR §43): bitki sıklığı ve ayrıntılı ağaç uzaklığı.
func _apply_quality() -> void:
	var settings: Dictionary = preload("res://scripts/view3d/view_settings.gd").read()
	if settings.is_empty():
		return
	var id := preload("res://scripts/view3d/quality.gd").current_id(settings["quality"])
	for level: Dictionary in settings["quality"]["levels"]:
		if level["id"] == id:
			nature.set_density(float(level["vegetation"]))
			nature.lod_distance = float(level["tree_lod"])


func cycle_climate() -> void:
	climate = (climate+1)%3
	var cover: float = [0.38,0.78,0.08][climate]
	weather.cloud_material.set_shader_parameter("cover",cover)
	world.sky_material.sky_cover_modulate = Color(Color("f7f4ef"),cover)
	world.sun.light_energy = [1.35,0.86,1.52][climate]
	air.text = Texts.t("girit.weather").get_slice("|",climate)
	if flight != null and flight.active:
		_flight_environment()
	else:
		_update_camera()


func _build_controls() -> void:
	add_child(hud)
	var row := HBoxContainer.new()
	row.position = Vector2(22,18)
	row.add_theme_constant_override("separation",6)
	hud.add_child(row)
	for i in VIEWS.size():
		var button := Button.new()
		var label: String = Texts.t("girit.views").get_slice("|",i)
		button.text = ("%d  %s" % [(i + 1) % 10,label]) if i < 10 else label   # 1–9 ve 0 tuşları
		button.custom_minimum_size.y = 36
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(select_view.bind(i))
		row.add_child(button)
	air.text = Texts.t("girit.weather").get_slice("|",climate)
	air.focus_mode = Control.FOCUS_NONE
	air.pressed.connect(cycle_climate)
	row.add_child(air)
	toggle.text = Texts.t("girit.fly")
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(_toggle_flight)
	row.add_child(toggle)
	if catalog != null:
		var back := Button.new()
		back.name = "ReturnToMissions"
		back.focus_mode = Control.FOCUS_NONE
		back.text = Texts.t("girit.menu" if from_menu else "girit.back")
		back.pressed.connect(_return_to_missions)
		row.add_child(back)
	readout.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	readout.position = Vector2(22,-64)
	readout.add_theme_constant_override("outline_size",6)
	readout.add_theme_color_override("font_outline_color",Color("10222d"))
	hud.add_child(readout)
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-6,-12)
	cross.add_theme_constant_override("outline_size",3)
	hud.add_child(cross)

func _return_to_missions() -> void:
	if from_menu:
		Flow.go_to_menu(get_tree())
	else:
		Flow.go_to_mission_center(get_tree(),catalog,return_selection)


func _flight_environment() -> void:
	toggle.text = Texts.t("girit.map")
	world.environment.fog_density = [0.000055,0.00021,0.000022][climate]
	world.environment.fog_height_density = [0.000032,0.00052,0.000005][climate]


func _toggle_flight() -> void:
	if flight == null:
		var source := catalog
		if source == null:
			source = preload("res://scripts/data/catalog_loader.gd").new()
			if not source.load_all():
				return
		flight = Flight.new()
		add_child(flight)
		var runway := [] if base == null else [Vector2(base.position.x,base.position.z),-base.rotation.y]
		flight.setup(source,Rect2(-HALF,HALF*2),elevation,camera,readout,runway)
	elif flight.active:
		select_view(0)
		return
	else:
		flight.set_active(true)
	_flight_environment()


func select_view(index: int) -> void:
	var view: Array = VIEWS[index]
	focus = nature.landmarks.get(view[0],Vector2.ZERO) if view[0] is String else view[0]
	distance = view[1]
	pitch = deg_to_rad(view[2])
	yaw = deg_to_rad(view[3])
	if flight != null and flight.active:
		if index != 0:
			var ahead := Vector2.UP.rotated(-yaw)
			flight.deploy(focus-ahead*minf(distance*0.6,700),-yaw,clampf(distance*0.09,45,130))
			return
		flight.set_active(false)
		toggle.text = Texts.t("girit.fly")
	_update_camera()

func elevation(point: Vector2) -> float:
	var h: float = terrain.data.get_height(Vector3(point.x,0,point.y))
	return maxf(h,0) if is_finite(h) else 0.0

func _update_camera() -> void:
	focus = focus.clamp(-HALF,HALF)
	var at := Vector3(focus.x,elevation(focus),focus.y)
	var offset := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var eye := at + offset * distance
	eye.y = maxf(eye.y,elevation(Vector2(eye.x,eye.z))+5)
	camera.near = clampf(distance * 0.001,0.3,15)
	camera.look_at_from_position(eye,at)
	world.environment.fog_density = minf([0.000055,0.00021,0.000022][climate],0.35 / distance)
	world.environment.fog_height_density = [0.000032,0.00052,0.000005][climate] * clampf(2200/distance,0.0,1.0)
	readout.text = Texts.t("girit.help", [Texts.t("girit.height",[at.y*10]) if at.y > 0 else Texts.t("girit.sea"),eye.y*10])

func _process(delta: float) -> void:
	if flight != null and flight.active:
		flight.advance(delta)
		return
	if distance == 0:
		return
	var move := Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if move != Vector2.ZERO:
		focus += move.normalized().rotated(-yaw) * distance * delta * 0.65
		_update_camera()

func _unhandled_input(event: InputEvent) -> void:
	if distance == 0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			select_view(event.keycode - KEY_1)
		elif event.keycode == KEY_0 and VIEWS.size() > 9:
			select_view(9)
		elif event.keycode == KEY_H:
			hud.visible = not hud.visible
		elif event.keycode == KEY_C:
			cycle_climate()
		elif event.keycode == KEY_V:
			_toggle_flight()
		elif event.keycode == KEY_ESCAPE and catalog != null:
			_return_to_missions()
		elif flight != null and flight.active:
			flight.handle(event)
	elif flight != null and flight.active:
		flight.handle(event)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.005
		pitch = clampf(pitch + event.relative.y * 0.004,0.08,1.53)
		_update_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance = clampf(distance * (0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25),35,24000)
			_update_camera()
