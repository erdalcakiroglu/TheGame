extends Node3D
## Girit deniz üsleri (KURALLAR §110): iskele, dalgakıran, rıhtımdaki gemiler ve binalar. Yalnız görüntüdür:
## vurulamaz, ateş etmez, görev hedefi değildir. Yerleşim harita paketindedir (`map.json › naval_bases`).
## Gerçek ölçek: boyutlar veride metre, bir oyun birimi 10 m. Konumlar oyun birimi; `offset` çıkarılarak yerleştirilir
## (inceleme sahnesi merkezli koordinat kullanır).
const Models := preload("res://scripts/view3d/models.gd")
const ShipModels := preload("res://scripts/view3d/ship_models.gd")
const Buildings := preload("res://scripts/view3d/base_buildings.gd")
const METRE := 0.1                         # oyun birimi / metre
const DECK := 0.35                         # iskele üstü deniz seviyesinin 3,5 m üstünde
# Tür listeleri ve veri denetimi: `content_packages.gd › naval_valid`.

const LAMP_WARM := Buildings.LAMP_WARM     # sodyum rıhtım lambası
const LAMP_WHITE := Color("eef4ff")
const LAMP_SPACING := 5.0                  # iskele kenarında lamba aralığı (50 m)

var sites := {}   # id → Node3D
var _size := 1.0   # üssün görsel ölçeği (`scale`, KURALLAR §132)
var parts := {}   # "<üs>/<liste>/<sıra>" → Node3D: görev hedefleri bu parçalara bağlanır (KURALLAR §115)
var _mats := {}
var _lamp_points := PackedVector3Array()
var _lamp_colors := PackedColorArray()
var _halos := MultiMeshInstance3D.new()   # gece ışıkları; gündüz gizli (`set_night`)


## height: harita noktası → zemin yüksekliği (oyun birimi; deniz 0).
## unit_m: haritanın ölçeği (metre / birim, KURALLAR §117); görünüm 10 m/birimde kurulur ve kökü ölçeklenir.
func build(source: Array, ground: Callable, origin := Vector2.ZERO, unit_m := Buildings.BUILD_UNIT_M) -> void:
	var by := Buildings.factor(unit_m)
	scale = Vector3.ONE * by
	var list := Buildings.rescaled(source, by)
	var offset := origin / by
	var height := func(p: Vector2) -> float: return float(ground.call(p * by)) / by
	_mats = Buildings.materials()
	for site: Dictionary in list:
		var node := Node3D.new()
		node.name = str(site.id).capitalize().replace(" ", "")
		add_child(node)
		sites[str(site.id)] = node
		_size = float(site.get("scale", 1.0))
		for key: String in ["piers", "ships", "buildings"]:
			var items: Array = site.get(key, [])
			for i in items.size():
				var part: Node3D
				match key:
					"piers":
						part = _pier(node, items[i], offset)
					"ships":
						part = _ship(node, items[i], offset)
					_:
						part = _building(node, items[i], height, offset)
				parts["%s/%s/%d" % [site.id, key, i]] = part
	_build_halos()


## Gece aydınlatması (üs modelindeki gibi): iskele, bina ve gemi ışıkları yalnız gece görünür.
func set_night(enabled: bool) -> void:
	_halos.visible = enabled


func lamp_count() -> int:
	return _lamp_points.size()


func _lamp(at: Vector3, color: Color, size: float) -> void:
	_lamp_points.append(at)
	var tint := color.srgb_to_linear()
	tint.a = size
	_lamp_colors.append(tint)


func _build_halos() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = _lamp_points.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, _lamp_points[i]))
		batch.set_instance_custom_data(i, _lamp_colors[i])
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/airfield_halo.gdshader")
	_halos.name = "NightLights"
	_halos.multimesh = batch
	_halos.material_override = material
	_halos.extra_cull_margin = 8.0
	_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halos.visible = false
	add_child(_halos)


## Bitki ve kaya dikilmeyecek daireler: [merkez, yarıçap] (binaların ve iskele köklerinin çevresi).
static func clearing(source: Array, origin := Vector2.ZERO, unit_m := Buildings.BUILD_UNIT_M,
		clearance := 1.0) -> Array:
	var by := Buildings.factor(unit_m)
	var list := Buildings.rescaled(source, by)
	var offset := origin / by
	var discs := []
	for site: Dictionary in list:
		for item: Dictionary in site.get("buildings", []):
			var size: Array = item.size_m
			discs.append([_point(item.at) - offset, Vector2(size[0], size[1]).length() * float(site.get("scale", 1.0)) * METRE * 0.5 * clearance + 2.0])
		for pier: Dictionary in site.get("piers", []):
			discs.append([_point(pier.at) - offset, float(pier.width_m) * float(site.get("scale", 1.0)) * METRE + 3.0])
	for disc: Array in discs:   # dünya birimine geri
		disc[0] *= by
		disc[1] *= by
	return discs


static func _point(at: Array) -> Vector2:
	return Vector2(at[0], at[1])


static func _forward(heading_deg: float) -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(heading_deg))


## İskele / dalgakıran: kökü `at` (kıyıda), `heading_deg` yönünde `length_m` uzanır.
func _pier(parent: Node3D, pier: Dictionary, offset: Vector2) -> Node3D:
	var length := float(pier.length_m) * METRE * _size
	var width := float(pier.width_m) * METRE * _size
	var spacing := LAMP_SPACING * maxf(_size * 0.4, 1.0)
	var forward := _forward(float(pier.heading_deg))
	var center := _point(pier.at) - offset + forward * length * 0.5
	var breakwater: bool = pier.get("kind", "pier") == "breakwater"
	var top := 0.25 if breakwater else _deck()
	var body := Models.part(parent, Models.box(Vector3(width, top + 2.0, length)), Vector3(center.x, top * 0.5 - 1.0, center.y),
		_mats.rock if breakwater else _mats.concrete, Vector3(0, -deg_to_rad(float(pier.heading_deg)), 0))
	body.name = "Breakwater" if breakwater else "Pier"
	# Kenarlarda 10 m direkli lambalar; dalgakıranın yalnız ucunda fener.
	var side := Vector2(-forward.y, forward.x) * (width * 0.5 - 0.1)
	var root := _point(pier.at) - offset
	if breakwater:
		var tip := root + forward * length
		_lamp(Vector3(tip.x, top + 0.8, tip.y), Color("8cff9a"), 1.8)
		return body
	var along := spacing * 0.5
	while along < length:
		for edge in [-1.0, 1.0]:
			var p: Vector2 = root + forward * along + side * edge
			_lamp(Vector3(p.x, top + 1.0, p.y), LAMP_WARM, 2.2)
		along += spacing
	return body


func _ship(parent: Node3D, spec: Dictionary, offset: Vector2) -> Node3D:
	var kind := str(spec["class"])
	var big := kind in ["frigate", "destroyer", "supply"]
	var ship := Node3D.new()
	ship.name = kind.capitalize()
	parent.add_child(ship, true)
	if kind == "supply":
		ShipModels.build_supply(ship)
	else:
		ShipModels.build(ship, big)
	var s := float(spec.length_m) * METRE * _size / ShipModels.LENGTH
	# Korvet ve devriye botu devriye gemisindeki gibi daha dolgun ve alçak oranlıdır.
	ship.scale = Vector3(s, s, s) if big else Vector3(s * 1.11, s * 1.11, s)
	var at := _point(spec.at) - offset
	ship.position = Vector3(at.x, 0.0, at.y)
	ship.rotation.y = -deg_to_rad(float(spec.heading_deg))
	# Gece: direk tepesinde beyaz, kıçta sarı ışık.
	_lamp(ship.transform * Vector3(0, 36 if kind == "supply" else 33, 37 if kind == "supply" else -10), LAMP_WHITE, 1.6)
	_lamp(ship.transform * Vector3(0, 8, 52), LAMP_WARM, 1.2)
	return ship


func _building(parent: Node3D, item: Dictionary, height: Callable, offset: Vector2) -> Node3D:
	# Vinç iskele üstünde durur.
	return Buildings.building(parent, Buildings.enlarged(item, _size), height, offset, _mats, _lamp, _deck() if str(item.kind) == "crane" else -INF)


## Rıhtım yüksekliği; büyütülmüş üste iskele de yüksektir.
func _deck() -> float:
	return DECK * minf(_size, 4.0)
