extends Node3D
## Hava koşulunun 3D görünümü: gökyüzü ve güneş, bulut, pus, yağmur ve deniz durumu (data/view3d.json › weather).
## Yalnızca görünümdür; isabet ve rüzgar etkisi data/weather.json'dan oyun kurallarında uygulanır.

const RAIN_REACH := 220.0

var rain: GPUParticles3D     # yağmur yoksa null

var _camera: Camera3D
var _clock: RefCounted


## wind_to: rüzgarın estiği yön ve hızı (harita düzlemi).
func setup(world: Node3D, look: Dictionary, wind_to: Vector2, visual_seed: int, camera: Camera3D, clock: RefCounted) -> void:
	_camera = camera
	_clock = clock
	var sky: ProceduralSkyMaterial = world.sky_material
	sky.sky_top_color = Color.html(look["sky_top"])
	sky.sky_horizon_color = Color.html(look["sky_horizon"])
	sky.ground_horizon_color = Color.html(look["sky_horizon"]).darkened(0.08)
	var cover := float(look["cloud_cover"])
	if cover > 0.0:
		sky.sky_cover = _cloud_texture(visual_seed, cover)
		sky.sky_cover_modulate = Color(Color.html(look["cloud_color"]), cover)
	var environment: Environment = world.environment
	environment.ambient_light_energy = float(look["ambient_energy"])
	environment.fog_light_color = Color.html(look["fog_color"])
	environment.fog_density = float(look["fog_density"])
	environment.fog_sky_affect = float(look["fog_sky_affect"])
	world.sun.light_energy = float(look["sun_energy"])
	world.sun.light_color = Color.html(look["sun_color"])
	world.sea.set_state(look["sea"], wind_to)
	if int(look["rain_drops"]) > 0:
		_setup_rain(int(look["rain_drops"]), wind_to, visual_seed)


func _process(_delta: float) -> void:
	if rain == null:
		return
	rain.speed_scale = 0.0 if _clock.multiplier == 0.0 else 1.0
	var ahead := -_camera.global_basis.z
	rain.global_position = _camera.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * RAIN_REACH * 0.6 \
		+ Vector3(0, 60, 0)


func _cloud_texture(visual_seed: int, cover: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = visual_seed
	noise.frequency = 0.006
	noise.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.75 - cover * 0.35, 1.0])
	ramp.colors = PackedColorArray([Color.BLACK, Color(0.08, 0.08, 0.08), Color(0.75, 0.75, 0.75)])
	var texture := NoiseTexture2D.new()
	texture.width = 1024
	texture.height = 512
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	return texture


## Yağmur kamerayı izleyen bir kutuda düşer; rüzgar damlaları yatırır.
func _setup_rain(drops: int, wind_to: Vector2, visual_seed: int) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.billboard_keep_scale = true
	material.albedo_color = Color(0.78, 0.83, 0.9, 0.3)
	# Kameraya çok yakın damlalar silinir: ekranda kalın çubuk olmaz.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 35.0
	material.distance_fade_max_distance = 120.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 6.0)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(RAIN_REACH, 50.0, RAIN_REACH)
	process.direction = Vector3(wind_to.x * 0.012, -1.0, wind_to.y * 0.012).normalized()
	process.spread = 1.5
	process.initial_velocity_min = 190.0
	process.initial_velocity_max = 240.0
	process.gravity = Vector3.ZERO
	rain = GPUParticles3D.new()
	rain.amount = drops
	rain.lifetime = 0.9
	rain.preprocess = 0.9
	rain.use_fixed_seed = true
	rain.seed = visual_seed
	rain.local_coords = false
	rain.process_material = process
	rain.draw_pass_1 = quad
	rain.visibility_aabb = AABB(Vector3(-600, -500, -600), Vector3(1200, 1000, 1200))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
