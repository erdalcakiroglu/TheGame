extends Node3D
## Hava koşulunun 3D görünümü: gökyüzü ve güneş, bulut, pus, yağmur, şimşek ve deniz durumu (data/view3d.json › weather).
## Yalnızca görünümdür; isabet ve rüzgar etkisi data/weather.json'dan oyun kurallarında uygulanır.

const RAIN_REACH := 220.0
const FLASH_SECONDS := 0.45

signal lightning_struck      # çakma anı
signal thunder               # sesi gecikmeli gelir

var rain: GPUParticles3D     # yağmur yoksa null
var bolt: MeshInstance3D      # şimşek yoksa null

var _camera: Camera3D
var cloud_material: ShaderMaterial
var _wind := Vector2.ZERO
var _drift := Vector2.ZERO
var _clock: RefCounted
var _world: Node3D
var _rng := RandomNumberGenerator.new()   # görsel akış: oyun zarlarından ayrı
var _storm: Dictionary = {}
var _next_strike := 0.0
var _flash_left := 0.0
var _thunder_left := -1.0
var _calm: Dictionary = {}   # çakmadan önceki ışık değerleri


## wind_to: rüzgarın estiği yön ve hızı (harita düzlemi).
func setup(world: Node3D, look: Dictionary, wind_to: Vector2, visual_seed: int, camera: Camera3D, clock: RefCounted) -> void:
	_camera = camera
	_clock = clock
	_world = world
	_storm = look.get("lightning", {})
	if not _storm.is_empty():
		_rng.seed = visual_seed + 11
		_next_strike = _rng.randf_range(float(_storm["min_interval"]), float(_storm["max_interval"])) * 0.5
		bolt = MeshInstance3D.new()
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		glow.albedo_color = Color(4.0, 4.3, 5.0)
		glow.disable_fog = true
		bolt.material_override = glow
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.visible = false
		add_child(bolt)
	var sky: ProceduralSkyMaterial = world.sky_material
	sky.sky_top_color = Color.html(look["sky_top"])
	sky.sky_horizon_color = Color.html(look["sky_horizon"])
	sky.ground_horizon_color = Color.html(look["sky_horizon"]).darkened(0.08)
	var cover := float(look["cloud_cover"])
	if cover > 0.0:
		setup_clouds(world, Color.html(look["cloud_color"]), cover, wind_to, visual_seed)
	var environment: Environment = world.environment
	environment.ambient_light_energy = float(look["ambient_energy"])
	environment.fog_light_color = Color.html(look["fog_color"])
	environment.fog_density = float(look["fog_density"])
	# Açık havada uzaktaki sırtlar gökyüzünün rengini alır. Yoğun siste gri tonu koru.
	environment.fog_aerial_perspective = lerpf(0.88, 0.48, cover)
	environment.fog_height = 45.0
	environment.fog_height_density = lerpf(0.000035, 0.00011, cover)
	environment.fog_sky_affect = float(look["fog_sky_affect"])
	world.sun.light_energy = float(look["sun_energy"])
	world.sun.light_color = Color.html(look["sun_color"])
	if world.sea.has_method("set_state"):
		world.sea.set_state(look["sea"], wind_to)
	if world.base != null:
		world.base.set_wet(int(look["rain_drops"]) > 0)
	if int(look["rain_drops"]) > 0:
		_setup_rain(int(look["rain_drops"]), float(look.get("rain_length", 5.5)), float(look.get("rain_opacity", 0.49)), wind_to, visual_seed)


func setup_clouds(world: Node3D, color: Color, cover: float, wind_to: Vector2, visual_seed: int) -> void:
	_world = world
	world.sky_material.sky_cover_modulate = Color(color, cover)
	_wind = wind_to
	var layer := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	layer.mesh = quad
	layer.extra_cull_margin = 30000
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_material = ShaderMaterial.new()
	cloud_material.shader = preload("res://scripts/view3d/cloud_layer.gdshader")
	cloud_material.render_priority = -100
	cloud_material.set_shader_parameter("pattern", _cloud_texture(visual_seed))
	cloud_material.set_shader_parameter("cover", cover)
	layer.material_override = cloud_material
	add_child(layer)


func _process(delta: float) -> void:
	if cloud_material != null:
		if _clock == null or _clock.multiplier != 0.0:
			_drift += _wind * delta
		cloud_material.set_shader_parameter("drift", _drift)
		cloud_material.set_shader_parameter("sun_dir", _world.sun.global_basis.z)
		cloud_material.set_shader_parameter("shade", clampf(_world.sun.light_energy * 0.28, 0.0, 0.23))
		cloud_material.set_shader_parameter("tint", _world.sky_material.sky_cover_modulate)
	if bolt != null and _clock.multiplier != 0.0:
		advance_storm(delta)
	if rain == null:
		return
	rain.speed_scale = 0.0 if _clock.multiplier == 0.0 else 1.0
	var ahead := -_camera.global_basis.z
	rain.global_position = _camera.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * RAIN_REACH * 0.6 \
		+ Vector3(0, 60, 0)


## Gerçek süreyle ilerler (zaman hızından bağımsız); duraklatmada çağrılmaz.
func advance_storm(delta: float) -> void:
	if _thunder_left >= 0.0:
		_thunder_left -= delta
		if _thunder_left < 0.0:
			thunder.emit()
	if _flash_left > 0.0:
		_flash_left -= delta
		# İki kısa parlama: çak, sön, çak.
		var t := 1.0 - _flash_left / FLASH_SECONDS
		_light(1.0 if t < 0.25 else (0.15 if t < 0.5 else maxf(0.0, 0.7 * (1.0 - (t - 0.5) * 2.0))))
		bolt.visible = t < 0.25 or (t >= 0.5 and t < 0.75)
		if _flash_left <= 0.0:
			_light(0.0)
			bolt.visible = false
			_calm.clear()
		return
	_next_strike -= delta
	if _next_strike <= 0.0:
		strike()


func strike() -> void:
	_next_strike = _rng.randf_range(float(_storm["min_interval"]), float(_storm["max_interval"]))
	if _calm.is_empty():
		_calm = {"sun": _world.sun.light_energy, "ambient": _world.environment.ambient_light_energy,
			"top": _world.sky_material.sky_top_color, "horizon": _world.sky_material.sky_horizon_color}
	_flash_left = FLASH_SECONDS
	_thunder_left = _rng.randf_range(0.4, 2.2)
	# Şimşek kameranın baktığı yönde, uzakta düşer.
	var ahead := -_camera.global_basis.z
	var forward := Vector3(ahead.x, 0, ahead.z).normalized()
	var side := forward.cross(Vector3.UP)
	var ground := _camera.global_position + forward * _rng.randf_range(900.0, 1900.0) + side * _rng.randf_range(-600.0, 600.0)
	ground.y = 0.0
	bolt.mesh = _bolt_mesh(ground, side)
	bolt.visible = true
	_light(1.0)
	lightning_struck.emit()


func _light(amount: float) -> void:
	if _calm.is_empty():
		return
	_world.sun.light_energy = _calm["sun"] + amount * 0.8
	var night := _world.environment.sky.sky_material as ShaderMaterial
	if night:
		night.set_shader_parameter("flash", amount)
	_world.environment.ambient_light_energy = _calm["ambient"] * (1.0 + amount * 1.8)
	_world.sky_material.sky_top_color = (_calm["top"] as Color).lerp(Color(0.72, 0.76, 0.9), amount * 0.6)
	_world.sky_material.sky_horizon_color = (_calm["horizon"] as Color).lerp(Color(0.85, 0.88, 0.98), amount * 0.6)


## Buluttan yere inen kırık çizgi.
func _bolt_mesh(ground: Vector3, side: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := ground + Vector3(0, 650, 0) + side * _rng.randf_range(-90.0, 90.0)
	for i in range(1, 11):
		var to := from.lerp(ground, 1.0 / (11 - i)) + side * (_rng.randf_range(-38.0, 38.0) if i < 10 else 0.0)
		var width := side * lerpf(4.5, 1.5, i / 10.0)
		for point in [from - width, from + width, to - width, from + width, to + width, to - width]:
			surface.add_vertex(point)
		from = to
	return surface.commit()


func _cloud_texture(visual_seed: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = visual_seed
	noise.frequency = 0.006
	noise.fractal_octaves = 5
	var texture := NoiseTexture2D.new()
	texture.width = 1024
	texture.height = 512
	texture.seamless = true
	texture.noise = noise
	return texture


## Yağmur kamerayı izleyen bir kutuda düşer; rüzgar damlaları yatırır.
func _setup_rain(drops: int, length: float, opacity: float, wind_to: Vector2, visual_seed: int) -> void:
	var direction := Vector3(wind_to.x * 0.012, -1.0, wind_to.y * 0.012).normalized()
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/rain_streak.gdshader")
	material.set_shader_parameter("fall", direction)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.21, length)
	material.set_shader_parameter("strength", opacity)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(RAIN_REACH, 50.0, RAIN_REACH)
	process.direction = direction
	process.spread = 1.5
	process.scale_min = 0.7
	process.scale_max = 1.25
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
