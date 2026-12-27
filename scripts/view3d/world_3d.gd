extends Node3D
## 3D dünya: gökyüzü, güneş, arazi, su, ağaçlar, üs ve pist. Yalnızca görünümdür.

const TerrainBuilder := preload("res://scripts/view3d/terrain_builder.gd")
const Models := preload("res://scripts/view3d/models.gd")
const BaseModel := preload("res://scripts/view3d/base_model.gd")
const NavalBaseView := preload("res://scripts/view3d/naval_base_view.gd")
const AirBaseView := preload("res://scripts/view3d/air_base_view.gd")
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
var terrain_node: Node3D
var naval_bases: Node3D   # paket haritasındaki deniz üsleri (KURALLAR §110)
var air_bases: AirBaseView   # paket haritasındaki hava üsleri (KURALLAR §112)
var _waves: NoiseTexture2D


## clear_spots: ağaç dikilmeyecek noktalar; clear_discs: [merkez, yarıçap] (yollar, bataryalar). Kurulumdan sonra model.layout serbest bırakılır.
func build(terrain_model: RefCounted, map_data: Dictionary, settings: Dictionary, clear_spots: Array = [],
		clear_discs: Array = []) -> void:
	model = terrain_model
	var seed_value := int(map_data["seed"])
	_setup_sky()
	if map_data.has("terrain_path"):
		var source := preload("res://scripts/view3d/package_terrain.gd").new()
		source.data_path = map_data.terrain_path
		source.half_extent = Vector2(map_data.world_size[0], map_data.world_size[1]) / 2.0
		terrain_node = TerrainBuilder.create_terrain(self, source.STEP, 1024, false, map_data.get("ground", {}))
		terrain_node.mesh_lods = 9
		if not source.load_regions(terrain_node, true):
			push_error("Cannot load terrain")
			return
		model.dem = terrain_node
		sea = source.build_sea(self, source.half_extent)
		vegetation = preload("res://scripts/view3d/package_nature.gd").new()
		add_child(vegetation)
		var unit_m := float(map_data.get("unit_m", 10.0))   # üs yapılarının ölçeği (KURALLAR §117)
		var share := float(map_data.get("visual_scale", 1.0))   # haritanın büyütme payı (§211)
		var base_clear := base_clearing(model.base_position, map_data, settings) if map_data.get("has_base", false) else []
		# Hedef yapılar büyütülerek çizilir (§124): çevrelerinde ağaçsız bırakılan alan da o kadar geniş tutulur.
		var clearance := float(settings.get("target_visual_scale", {}).get("factor", 1.0))
		base_clear.append_array(NavalBaseView.clearing(map_data.get("naval_bases", []), Vector2.ZERO, unit_m, clearance, share))
		for disc: Array in clear_discs:   # batarya mevzileri (yol daireleri paket haritada kullanılmaz)
			if disc.size() > 2:
				base_clear.append([disc[0], disc[1]])
		var blocked := Callable()
		if map_data.has("air_bases"):   # kaplama maskesi bitkilerden önce hazır olmalı
			air_bases = build_air_bases(self, map_data.air_bases, model.get_surface, Vector2.ZERO, unit_m, clearance, share)
			blocked = air_bases.blocks
		vegetation.populate(Rect2(Vector2.ZERO, source.half_extent * 2), model.get_surface, map_data.vegetation, base_clear,
			blocked, air_bases.bounds if air_bases != null else Rect2(), unit_m)
		if map_data.get("has_base", false):
			_setup_base(map_data, settings["airbase"])
		if map_data.has("naval_bases"):
			naval_bases = NavalBaseView.new()
			add_child(naval_bases)
			naval_bases.build(map_data.naval_bases, model.get_surface, Vector2.ZERO, unit_m, share)
		return
	terrain_node = TerrainBuilder.build(self, model, seed_value)
	_setup_water()
	river_view = RiverView.new()
	add_child(river_view)
	river_view.build(model, settings["river"], _waves)
	vegetation = Vegetation.new()
	add_child(vegetation)
	if map_data["visual"].has("lighthouse"):
		var at: Array = map_data["visual"]["lighthouse"]
		var point := Vector2(at[0], at[1])
		clear_discs = clear_discs.duplicate()
		clear_discs.append([point, 35.0])
		_build_lighthouse(point)
	if map_data["visual"].has("piers"):
		_build_piers(map_data["visual"]["piers"])
	vegetation.build(model, settings["vegetation"], seed_value, clear_spots, clear_discs)
	_setup_base(map_data, settings["airbase"])
	model.free_layout()


## Kıyı gürültüsüne göre her iskelenin kara ucunu deniz seviyesine yakın tut.
func _build_piers(anchors: Array) -> void:
	var docks := Node3D.new()
	docks.name = "Piers"
	add_child(docks)
	var concrete := Models.material(Color("898987"))
	var steel := Models.material(Color("344350"))
	var yellow := Models.material(Color("efa438"))
	var cargo := [Models.material(Color("a74335")), Models.material(Color("246483")), Models.material(Color("36766a"))]
	for anchor in anchors:
		var at := Vector2(anchor[0], anchor[1])
		for x in range(int(at.x) - 180, int(at.x) + 181, 2):
			if model.get_height(Vector2(x, at.y)) >= 2.0:
				at.x = x
				break
		var pier := Node3D.new()
		docks.add_child(pier)
		pier.position = Vector3(at.x, 3.5, at.y)
		Models.part(pier, Models.box(Vector3(182, 5, 48)), Vector3(-76, -2.5, 0), concrete)
		for x in [-155, -110, -65, -20]:
			for z in [-21, 21]:
				Models.part(pier, Models.box(Vector3(4, 25, 4)), Vector3(x, -13, z), steel)
		for x in [-134, -70]:
			for side in [-1, 1]:
				for dx in [-8, 8]:
					Models.part(pier, Models.box(Vector3(2, 30, 2)), Vector3(x + dx, 15, side * 16), yellow)
				Models.part(pier, Models.box(Vector3(20, 3, 4)), Vector3(x, 29, side * 16), yellow)
			for dx in [-6, 6]:
				Models.part(pier, Models.box(Vector3(2, 3, 72)), Vector3(x + dx, 32, -12), yellow)
			Models.part(pier, Models.box(Vector3(14, 4, 6)), Vector3(x, 35, -30), steel)
			Models.part(pier, Models.box(Vector3(5, 5, 6)), Vector3(x + 9, 28, -22), concrete)
		for row in 3:
			for col in 7:
				var h := 4.0 if (row + col) % 3 == 0 else 8.0
				Models.part(pier, Models.box(Vector3(14, h, 5)), Vector3(-144 + col * 19, h / 2, row * 8 - 8), cargo[(row + col) % 3])


func _build_lighthouse(point: Vector2) -> void:
	var tower := Node3D.new()
	tower.name = "Lighthouse"
	add_child(tower)
	tower.position = ground(point)
	var stone := Models.material(Color("f7eed7"))
	var red := Models.material(Color("c3422d"))
	var iron := Models.material(Color("28343b"))
	var lamp := Models.material(Color("fff2af"))
	lamp.emission_enabled = true
	lamp.emission = Color("ffda76")
	lamp.emission_energy_multiplier = 4.0
	Models.part(tower, Models.cylinder(9.0, 11.0, 7.0), Vector3.DOWN, iron)
	for i in 5:
		Models.part(tower, Models.cylinder(6.4 - i * 0.6, 7.0 - i * 0.6, 7.0),
			Vector3.UP * (6.0 + i * 7.0), stone if i % 2 == 0 else red)
	Models.part(tower, Models.cylinder(5.6, 4.0, 1.6), Vector3.UP * 38.3, iron)
	Models.part(tower, Models.cylinder(3.3, 3.3, 5.0), Vector3.UP * 41.6, lamp)
	for i in 8:
		var post := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 3.3
		Models.part(tower, Models.box(Vector3(0.35, 5.0, 0.35)), post + Vector3.UP * 41.6, iron)
	Models.part(tower, Models.cylinder(0.3, 4.6, 3.5), Vector3.UP * 45.85, red)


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
	environment.fog_aerial_perspective = 0.78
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


## Paket haritasındaki üs için bitki dikilmeyecek daireler: üs alanı ve pist şeridi (arazideki düzlükle aynı ölçüler).
## Hava üsleri: kaplama decal'ı yalnız arazinin ek katmanına düşer (bina ve bitkiye boya taşmaz; `create_terrain`).
static func build_air_bases(parent: Node3D, list: Array, height: Callable, offset := Vector2.ZERO, unit_m := 10.0,
		clearance := 1.0, share := 1.0) -> AirBaseView:
	var view := AirBaseView.new()
	view.name = "AirBases"
	parent.add_child(view)
	view.build(list, height, offset, unit_m, clearance, share)
	return view


static func base_clearing(center: Vector2, map_data: Dictionary, settings: Dictionary) -> Array:
	var direction := Vector2.UP.rotated(deg_to_rad(float(map_data["runway_heading_deg"])))
	var length := float(map_data["runway_length"])
	var strip: Dictionary = settings["runway_flat"]
	var discs := [[center, float(settings["base_flat_core"])]]
	var along := -length * 0.35 - float(strip["margin"])
	while along <= length * 0.65 + float(strip["margin"]):
		discs.append([center + direction * along, float(strip["core"])])
		along += float(strip["core"]) * 0.5
	return discs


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
	if windsock != null and wind_to != Vector2.ZERO:
		windsock.rotation.y = -wind_to.angle()
