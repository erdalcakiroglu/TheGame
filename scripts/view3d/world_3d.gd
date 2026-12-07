extends Node3D
## 3D dünya: gökyüzü, güneş, arazi, su, ağaçlar, üs ve pist. Yalnızca görünümdür.

const TerrainBuilder := preload("res://scripts/view3d/terrain_builder.gd")
const Models := preload("res://scripts/view3d/models.gd")
const BaseModel := preload("res://scripts/view3d/base_model.gd")
const SeaView := preload("res://scripts/view3d/sea_view.gd")
const RiverView := preload("res://scripts/view3d/river_view.gd")
const Vegetation := preload("res://scripts/view3d/vegetation.gd")

var model: RefCounted   # TerrainModel
var sky_material: ProceduralSkyMaterial   # hava görünümü bunları değiştirir (weather_3d.gd)
var environment: Environment
var sun: DirectionalLight3D
var base: Node3D          # hava üssü (base_model.gd)
var windsock: Node3D      # rüzgar tulumu; set_wind döndürür
var sea: MeshInstance3D
var river_view: Node3D
var vegetation: Node3D
var _waves: NoiseTexture2D


## clear_spots: ağaç dikilmeyecek noktalar. Kurulumdan sonra model.layout serbest bırakılır.
func build(terrain_model: RefCounted, map_data: Dictionary, settings: Dictionary, clear_spots: Array = []) -> void:
	model = terrain_model
	var seed_value := int(map_data["seed"])
	_setup_sky()
	TerrainBuilder.build(self, model, seed_value)
	_setup_water()
	river_view = RiverView.new()
	add_child(river_view)
	river_view.build(model, settings["river"], _waves)
	vegetation = Vegetation.new()
	add_child(vegetation)
	vegetation.build(model, settings["vegetation"], seed_value, clear_spots)
	_setup_base(map_data, settings["airbase"])
	model.free_layout()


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
	environment.glow_intensity = 0.7   # yalnızca 1'in üstündeki ışıklar parlar (patlama, şimşek, jet alevi)
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.15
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
	_waves = waves
	waves.width = 512
	waves.height = 512
	waves.seamless = true
	waves.as_normal_map = true
	waves.bump_strength = 6.0
	waves.noise = noise
	sea = SeaView.new()
	add_child(sea)
	sea.build(model, waves)
	var bed := PlaneMesh.new()   # harita dışında deniz tabanı
	bed.size = Vector2(24000, 24000)
	Models.part(self, bed, Vector3(1024, -36, 1024), Models.material(Color(0.02, 0.08, 0.12), 1.0))


func _setup_base(map_data: Dictionary, airbase: Dictionary) -> void:
	var heading := deg_to_rad(float(map_data["runway_heading_deg"]))
	base = BaseModel.new()
	base.position = ground(model.base_position)
	base.rotation.y = -heading
	add_child(base)
	base.build(float(map_data["runway_length"]), float(map_data["runway_heading_deg"]), airbase)
	# Rüzgar tulumu üsle birlikte dönmez: rüzgarın estiği yönü gösterir.
	var offset := Vector2(-(BaseModel.EDGE + 13.0), 52).rotated(heading)   # pist kenarının 13 birim batısı
	var at := ground(model.base_position + offset)
	Models.part(self, Models.cylinder(0.3, 0.4, 12.0, 8), at + Vector3(0, 6, 0), Models.material(Color(0.7, 0.72, 0.74), 0.4, 0.5))
	windsock = Node3D.new()
	windsock.position = at + Vector3(0, 11.5, 0)
	add_child(windsock)
	Models.part(windsock, Models.cylinder(0.5, 1.4, 7.0, 10), Vector3(3.5, 0, 0), Models.material(Color(0.95, 0.35, 0.03), 0.8),
		Vector3(0, 0, -PI / 2.0))


## wind_to: rüzgarın estiği yön (harita düzlemi).
func set_wind(wind_to: Vector2) -> void:
	if wind_to != Vector2.ZERO:
		windsock.rotation.y = -wind_to.angle()
