extends Node3D
## 3D dünya: gökyüzü, güneş, arazi, su, ağaçlar, üs ve pist. Yalnızca görünümdür.

const TerrainBuilder := preload("res://scripts/view3d/terrain_builder.gd")
const Models := preload("res://scripts/view3d/models.gd")
const WATER_SHADER := preload("res://scripts/view3d/water.gdshader")

const TREE_CHUNK := 384.0

var model: RefCounted   # TerrainModel
var sky_material: ProceduralSkyMaterial   # hava görünümü bunları değiştirir (weather_3d.gd)
var environment: Environment
var sun: DirectionalLight3D


## clear_spots: ağaç dikilmeyecek noktalar. Kurulumdan sonra model.map_view serbest bırakılır.
func build(terrain_model: RefCounted, map_data: Dictionary, clear_spots: Array = []) -> void:
	model = terrain_model
	var seed_value := int(map_data["seed"])
	_setup_sky()
	TerrainBuilder.build(self, model, seed_value)
	_setup_water()
	_setup_trees(seed_value, clear_spots)
	_setup_base(map_data)
	model.free_view()


## Haritadaki noktanın zemin (veya su) üstündeki 3D karşılığı.
func ground(point: Vector2) -> Vector3:
	return Vector3(point.x, model.get_surface(point), point.y)


func _setup_sky() -> void:
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.17, 0.36, 0.66)
	sky_material.sky_horizon_color = Color(0.66, 0.76, 0.86)
	sky_material.ground_horizon_color = Color(0.6, 0.68, 0.76)
	sky_material.ground_bottom_color = Color(0.2, 0.26, 0.32)
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment = Environment.new()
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
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-34), deg_to_rad(-48), 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 900.0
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
func _setup_trees(seed_value: int, clear_spots: Array) -> void:
	var rng := RandomNumberGenerator.new()   # görsel akış: oyun zarlarından ayrı
	rng.seed = seed_value + 3
	var places: Array[Transform3D] = []
	var shades: Array[Color] = []
	for tree in model.map_view._trees:
		for i in 7:
			var at: Vector2 = tree[0] + Vector2(rng.randf_range(-15, 15), rng.randf_range(-15, 15))
			var height: float = model.get_height(at)
			if height < 2.5 or height > 105.0 or at.distance_to(model.base_position) < 190.0 \
					or clear_spots.any(func(spot): return at.distance_to(spot) < 45.0):
				continue
			var size := rng.randf_range(0.65, 1.25)
			places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size, size)),
				Vector3(at.x, height - 0.3, at.y)))
			var shade := rng.randf_range(0.7, 1.35)
			shades.append(Color(shade, shade * rng.randf_range(0.95, 1.1), shade * 0.9))
	# Ağaçlar bölgelere ayrılır: kameranın görmediği bölge ve gölgesi çizilmez.
	var chunks := {}
	for i in places.size():
		var key := Vector2i(floori(places[i].origin.x / TREE_CHUNK), floori(places[i].origin.z / TREE_CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(i)
	var mesh := Models.tree_mesh()
	for members in chunks.values():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mesh
		multi.instance_count = members.size()
		for i in members.size():
			multi.set_instance_transform(i, places[members[i]])
			multi.set_instance_color(i, shades[members[i]])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		add_child(instance)


func _setup_base(map_data: Dictionary) -> void:
	var at := ground(model.base_position)
	var heading := deg_to_rad(float(map_data["runway_heading_deg"]))
	var length := float(map_data["runway_length"])
	var middle: Vector2 = model.base_position + Vector2.UP.rotated(heading) * length * 0.15
	var runway := Node3D.new()
	runway.position = Vector3(middle.x, at.y + 0.5, middle.y)
	runway.rotation.y = -heading
	add_child(runway)
	Models.part(runway, Models.box(Vector3(30, 0.4, length)), Vector3.ZERO, Models.material(Color(0.09, 0.095, 0.1), 0.9))
	var stripe := Models.material(Color(0.8, 0.8, 0.78), 0.8)
	for i in int(length / 22.0):
		Models.part(runway, Models.box(Vector3(1.0, 0.1, 10)), Vector3(0, 0.26, -length / 2.0 + 11 + i * 22), stripe)
	for offset in [Vector2(55, 30), Vector2(55, -30)]:   # hangarlar pistin yanında
		var hangar := Models.building()
		hangar.position = ground(model.base_position + offset.rotated(heading))
		hangar.rotation.y = -heading
		add_child(hangar)
