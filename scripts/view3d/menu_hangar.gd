extends Node3D
## Ana menü arka planı (UI/UX v2.0 §17, UI-02): mevcut hava üssü modelinde ana hangarın (2) içinde filodan bir uçak,
## hangar ışıkları ve yavaşça salınan kamera. Yalnızca görünümdür; oyun saatini, kaydı veya kuralları etkilemez.
## Mevcut modeller (BaseModel, uçak modelleri) aynen kullanılır.

const BaseModel := preload("res://scripts/view3d/base_model.gd")
const AircraftCatalog := preload("res://scripts/view3d/aircraft/catalog.gd")
const Models := preload("res://scripts/view3d/models.gd")

## Kamera uçağın önünde, hangar kapısına yakın durur ve uçağa bakar; ileri-geri yavaş bir yay çizer.
const CAMERA_OFFSET := Vector3(-16.0, 5.0, 19.0)   # uçaktan kameraya; daha uzakta hangar kapı kanatlarının içinde kalır
const LOOK_HEIGHT := 2.0
const SWAY_SECONDS := 70.0
const SWAY_DEGREES := 9.0
const FRAME_SHIFT := 0.2   # uçak sağ tarafta görünsün (sol taraf menüye ayrılır); uzaklığa oranla
const AIRCRAFT_SPOT := BaseModel.HANGAR_END + Vector3(4, 0, -2)   # ana hangarın içi
const AIRCRAFT_YAW := 2.1   # burun kameraya üç çeyrek açıyla döner (radyan; 0 = -z)
const HANGAR_FLOOR := 0.64

var camera: Camera3D
var sun: DirectionalLight3D
var environment: Environment
var aircraft: Node3D
var moving := true
var camera_offset := CAMERA_OFFSET
var _time := 0.0
var _focus := Vector3.ZERO


## level: data/view3d.json › quality kademesi (glow, shadows). model_scale: data/view3d.json › model_scale.
func build(type_id: String, title: String, model_scale: float, level: Dictionary) -> void:
	_environment(bool(level.get("glow", true)))
	_lights(bool(level.get("shadows", true)))
	var ground := PlaneMesh.new()
	ground.size = Vector2(1600, 1600)
	Models.part(self, ground, Vector3(0, -0.02, 0), Models.material(Color(0.16, 0.19, 0.13), 1.0))
	var base := BaseModel.new()
	add_child(base)
	base.build(360.0)
	if AircraftCatalog.BUILDERS.has(type_id):
		aircraft = AircraftCatalog.build_display(type_id, title)
		aircraft.scale = Vector3.ONE * model_scale
		aircraft.position = AIRCRAFT_SPOT + Vector3(0, HANGAR_FLOOR + float(aircraft.get_meta("ground_height", 0.0)) * model_scale, 0)
		aircraft.rotation.y = AIRCRAFT_YAW
		add_child(aircraft)
	_focus = AIRCRAFT_SPOT + Vector3(0, LOOK_HEIGHT, 0)
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.far = 3000.0
	add_child(camera)
	camera.current = true
	place_camera()


func _process(delta: float) -> void:
	if moving and camera != null:
		_time += delta
		place_camera()


func place_camera() -> void:
	var angle := deg_to_rad(SWAY_DEGREES) * sin(_time / SWAY_SECONDS * TAU)
	var offset := camera_offset.rotated(Vector3.UP, angle)
	camera.position = _focus + offset
	camera.look_at(_focus, Vector3.UP)
	camera.h_offset = -offset.length() * FRAME_SHIFT


func _environment(glow: bool) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.09, 0.14, 0.22)
	sky_material.sky_horizon_color = Color(0.55, 0.45, 0.38)
	sky_material.ground_horizon_color = Color(0.3, 0.27, 0.24)
	sky_material.ground_bottom_color = Color(0.08, 0.09, 0.1)
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.15
	environment.glow_enabled = glow
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.05
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


func _lights(shadows: bool) -> void:
	sun = DirectionalLight3D.new()   # alçak akşam güneşi kapıdan içeri vurur
	sun.light_color = Color(1.0, 0.74, 0.52)
	sun.light_energy = 0.9
	sun.rotation = Vector3(deg_to_rad(-14.0), deg_to_rad(-100.0), 0)
	sun.shadow_enabled = shadows
	add_child(sun)
	var spot := SpotLight3D.new()   # uçağın üstünde sahne ışığı
	spot.position = AIRCRAFT_SPOT + Vector3(-4, 12.5, 0)   # iç tavanın (14.5) altında
	spot.rotation = Vector3(-PI / 2.0, 0, 0)
	spot.light_color = Color(0.92, 0.96, 1.0)
	spot.light_energy = 14.0
	spot.spot_range = 34.0
	spot.spot_angle = 55.0
	spot.shadow_enabled = shadows
	add_child(spot)
	var rim := OmniLight3D.new()   # kapı tarafından soğuk dolgu ışığı (vurgu rengine yakın)
	rim.position = AIRCRAFT_SPOT + Vector3(-18, 6, 14)
	rim.light_color = Color(0.45, 0.85, 0.8)
	rim.light_energy = 2.4
	rim.omni_range = 28.0
	add_child(rim)
