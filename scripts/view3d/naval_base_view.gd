extends Node3D
## Girit deniz üsleri (KURALLAR §110): iskele, dalgakıran, rıhtımdaki gemiler ve binalar. Yalnız görüntüdür:
## vurulamaz, ateş etmez, görev hedefi değildir. Yerleşim harita paketindedir (`map.json › naval_bases`).
## Gerçek ölçek: boyutlar veride metre, bir oyun birimi 10 m. Konumlar oyun birimi; `offset` çıkarılarak yerleştirilir
## (inceleme sahnesi merkezli koordinat kullanır).
const Models := preload("res://scripts/view3d/models.gd")
const ShipModels := preload("res://scripts/view3d/ship_models.gd")
const Buildings := preload("res://scripts/view3d/base_buildings.gd")
const BaseKit := preload("res://scripts/view3d/base_kit.gd")
const HarbourKit := preload("res://scripts/view3d/harbour_kit.gd")
const GROUND_LAYER := preload("res://scripts/view3d/terrain_builder.gd").GROUND_LAYER
# Büyütülmüş üssün derzli beton sahası (`yards`, KURALLAR §136).
const YARD_PIXEL := 0.25          # kaplama dokusunda bir piksel (birim)
const YARD_SLAB := 12.0           # beton plak aralığı (birim)
const YARD := Color("8f8c84")
const JOINT := Color("747169")
# Sahanın çevresindeki sıkışmış toprak ve çakıl kuşağı (KURALLAR §152); genişliği `view3d.json › naval_base`.
const APRON := Color("9a8f76")
const APRON_DARK := Color("7d7460")
const APRON_CELL := 4             # kıyı denetimi: bu kadar pikselde bir zemin yüksekliği okunur
const CRANE_LEG_SHIFT := 0.336    # vinç modelinde ayakların kutu merkezine uzaklığı (boy oranı)
const METRE := 0.1                         # oyun birimi / metre
const DECK := 0.35                         # iskele üstü deniz seviyesinin 3,5 m üstünde
# Tür listeleri ve veri denetimi: `content_packages.gd › naval_valid`.

const LAMP_WARM := Buildings.LAMP_WARM     # sodyum rıhtım lambası
const LAMP_WHITE := Color("eef4ff")
const LAMP_SPACING := 5.0                  # iskele kenarında lamba aralığı (50 m)
# Saha boyaları ve iskele ayrıntıları (KURALLAR §195).
const ROAD_WIDTH := 14.0          # sahadaki servis yolu (birim): iki kamyon şeridi
const ASPHALT := Color("5f6062")
const LINE := Color("d8d8d2")
const MARK_YELLOW := Color("c9a21c")
const BAY := 7.0                  # park yeri genişliği (birim)
const KERB := Color("b9b6ad")
const RAIL := Color("33363a")
const PIPE := Color("8a9096")
const BEACON_RED := Color("b8281e")
const BEACON_GREEN := Color("2f7d45")
const BEACON_WHITE := Color("e6e6e2")

var sites := {}   # id → Node3D
var _size := 1.0   # üssün görsel ölçeği (`scale`, KURALLAR §132)
var _apron := 0.0          # saha çevresindeki çakıl kuşağı (birim)
var _apron_rough := 0.75   # kuşağın dış kenarındaki düzensizlik (0 düz, 1 çok girintili)
var _apron_shore := 0.15   # bu yüksekliğin altında kuşak denize doğru solar (birim)
var parts := {}   # "<üs>/<liste>/<sıra>" → Node3D: görev hedefleri bu parçalara bağlanır (KURALLAR §115)
var _mats := {}
var _lamp_points := PackedVector3Array()
var _lamp_colors := PackedColorArray()
var _halos := MultiMeshInstance3D.new()   # gece ışıkları; gündüz gizli (`set_night`)


## height: harita noktası → zemin yüksekliği (oyun birimi; deniz 0).
## unit_m: haritanın ölçeği (metre / birim, KURALLAR §117); görünüm 10 m/birimde kurulur ve kökü ölçeklenir.
func build(source: Array, ground: Callable, origin := Vector2.ZERO, unit_m := Buildings.BUILD_UNIT_M,
		share := 1.0) -> void:
	var by := Buildings.factor(unit_m) * share
	scale = Vector3.ONE * by
	var list := Buildings.rescaled(Buildings.shared(source, share), by)
	var offset := origin / by
	var height := func(p: Vector2) -> float: return float(ground.call(p * by)) / by
	_mats = Buildings.materials()
	var look: Dictionary = preload("res://scripts/view3d/view_settings.gd").read().get("naval_base", {})
	_apron = float(look.get("yard_apron", 0.0))
	_apron_rough = float(look.get("yard_apron_rough", _apron_rough))
	_apron_shore = float(look.get("yard_apron_shore", _apron_shore))
	for site: Dictionary in list:
		var node := Node3D.new()
		node.name = str(site.id).capitalize().replace(" ", "")
		add_child(node)
		sites[str(site.id)] = node
		_size = float(site.get("scale", 1.0))
		var facing := _sea_heading(site)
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
						part = _detailed(node, items[i], height, offset, facing) if _size > 1.0 else null
						if part == null:
							part = _building(node, items[i], height, offset)
				parts["%s/%s/%d" % [site.id, key, i]] = part
		for yard: Array in site.get("yards", []):
			_yard(node, yard, height, offset, site.get("marks", []))
		for link: Dictionary in site.get("links", []):
			_link(node, link.points, height, offset)
		BaseKit.fence(node, site.get("fence", []), height, offset)
		BaseKit.props(node, site.get("props", []), height, offset, _lamp)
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
		clearance := 1.0, share := 1.0) -> Array:
	var by := Buildings.factor(unit_m) * share
	var list := Buildings.rescaled(Buildings.shared(source, share), by)
	var offset := origin / by
	var discs := []
	for site: Dictionary in list:
		for item: Dictionary in site.get("buildings", []):
			var size: Array = item.size_m
			discs.append([_point(item.at) - offset, Vector2(size[0], size[1]).length() * float(site.get("scale", 1.0)) * METRE * 0.5 * clearance + 2.0])
		for yard: Array in site.get("yards", []):   # sahada bitki ve kaya olmaz: karelerle örtülür
			var rect := Rect2(yard[0], yard[1], yard[2] - yard[0], yard[3] - yard[1])
			var step := maxf(minf(rect.size.x, rect.size.y) / 4.0, 8.0)
			var x := rect.position.x + step * 0.5
			while x < rect.end.x:
				var y := rect.position.y + step * 0.5
				while y < rect.end.y:
					discs.append([Vector2(x, y) - offset, step])
					y += step
				x += step
		for pier: Dictionary in site.get("piers", []):
			discs.append([_point(pier.at) - offset, float(pier.width_m) * float(site.get("scale", 1.0)) * METRE + 3.0])
		for prop: Dictionary in site.get("props", []):   # iri süsler (sığınak, kızak)
			if HarbourKit.CLEAR.has(prop.kind):
				discs.append([_point(prop.at) - offset, float(HarbourKit.CLEAR[prop.kind]) / by])
		for link: Dictionary in site.get("links", []):
			for i in link.points.size() - 1:
				var a := _point(link.points[i])
				var b := _point(link.points[i + 1])
				for k in int(a.distance_to(b) / ROAD_WIDTH) + 2:
					discs.append([a.move_toward(b, k * ROAD_WIDTH) - offset, ROAD_WIDTH * 0.8])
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
		if _size > 1.0:
			_rubble(body, Vector3(width, top + 2.0, length))
		_lamp(Vector3(tip.x, top + (7.5 if _size > 1.0 else 0.8), tip.y), Color("8cff9a"), 1.8)
		return body
	if _size > 1.0:
		_dress_pier(body, Vector3(width, top + 2.0, length))
		_detail_pier(body, Vector3(width, top + 2.0, length), str(pier.get("use", "cargo")) == "fuel")
		var end := root + forward * (length - 2.5)
		_lamp(Vector3(end.x, top + 7.0, end.y), Color("ff5040"), 1.8)
	var along := spacing * 0.5
	while along < length:
		for edge in [-1.0, 1.0]:
			var p: Vector2 = root + forward * along + side * edge
			_lamp(Vector3(p.x, top + 1.0, p.y), LAMP_WARM, 2.2)
		along += spacing
	return body


## Büyütülmüş iskele: kenarlarda sarı şerit, babalar, usturmaçalar ve lamba direkleri (gövdenin çocukları).
func _dress_pier(body: MeshInstance3D, size: Vector3) -> void:
	var yellow := Models.material(Color(0.82, 0.66, 0.1), 0.7)
	var dark := Models.material(Color(0.08, 0.08, 0.09), 0.6, 0.3)
	var steel := Models.material(Color(0.45, 0.47, 0.49), 0.5, 0.5)
	var bollard := Models.cylinder(0.5, 0.6, 1.2, 10)
	var fender := Models.cylinder(0.9, 0.9, _deck(), 10)
	var pole := Models.cylinder(0.2, 0.3, 7.0, 8)
	var top := size.y * 0.5
	for edge in [-1.0, 1.0]:
		var x: float = edge * size.x * 0.5
		Models.part(body, Models.box(Vector3(1.0, 0.2, size.z)), Vector3(x - edge * 1.6, top + 0.1, 0), yellow)
		var z := -size.z * 0.5 + 6.0
		var i := 0
		while z < size.z * 0.5 - 3.0:
			Models.part(body, bollard, Vector3(x - edge * 0.7, top + 0.6, z), dark)
			Models.part(body, fender, Vector3(x + edge * 0.6, top - _deck() * 0.55, z + 5.0), dark)
			if i % 3 == 1:
				Models.part(body, pole, Vector3(x - edge * 2.6, top + 3.5, z + 6.0), steel)
				Models.part(body, Models.box(Vector3(1.4, 0.5, 0.9)), Vector3(x - edge * 2.6, top + 7.2, z + 6.0), steel)
			z += 14.0
			i += 1


## İskele üstü ayrıntılar (KURALLAR §195), tek ağda: kenar bordürü, beton derzleri, ucunda fener ve sarı şerit.
## Yük iskelesinde asfalt şerit, kesik çizgi, geniş iskelede vinç rayları ve yük istifleri; yakıt iskelesinde
## (`use: fuel`) ikiz boru hattı ve dolum kolları. Yerel eksen: uç -z, kök +z.
func _detail_pier(body: MeshInstance3D, size: Vector3, fuel: bool) -> void:
	var t := {}
	var top := size.y * 0.5
	var w := size.x
	var l := size.z
	for edge in [-1.0, 1.0]:
		HarbourKit.add(t, KERB, Models.box(Vector3(0.6, 0.5, l)), Vector3(edge * (w * 0.5 - 0.3), top + 0.25, 0))
	var z := -l * 0.5 + 12.0
	while z < l * 0.5 - 1.0:
		HarbourKit.add(t, JOINT, Models.box(Vector3(w - 1.2, 0.08, 0.3)), Vector3(0, top + 0.04, z))
		z += 12.0
	if fuel:
		for side in [-1.0, 1.0]:
			HarbourKit.add(t, PIPE if side < 0.0 else BEACON_WHITE, Models.cylinder(0.5, 0.5, l - 10.0, 8),
				Vector3(side * 0.9, top + 1.4, 0), Vector3(PI / 2.0, 0, 0))
		z = -l * 0.5 + 8.0
		var n := 0
		while z < l * 0.5 - 5.0:
			HarbourKit.add(t, RAIL, Models.box(Vector3(3.6, 0.9, 0.5)), Vector3(0, top + 0.45, z))
			if n % 3 == 1:   # dolum kolu: direk, denize uzanan mafsallı boru ve kırmızı vana
				for side in [-1.0, 1.0]:
					var x: float = side * (w * 0.5 - 3.4)
					HarbourKit.add(t, PIPE, Models.cylinder(0.35, 0.45, 5.0, 8), Vector3(x, top + 2.5, z))
					HarbourKit.add(t, PIPE, Models.cylinder(0.25, 0.25, 4.6, 8), Vector3(x + side * 1.9, top + 5.6, z), Vector3(0, 0, -side * PI / 3.0))
					HarbourKit.add(t, BEACON_RED, Models.cylinder(0.6, 0.6, 0.3, 10), Vector3(x, top + 1.5, z + 0.7))
					HarbourKit.add(t, PIPE, Models.cylinder(0.25, 0.25, absf(x) - 0.9, 8), Vector3(x * 0.5 + side * 0.45, top + 1.0, z), Vector3(0, 0, PI / 2.0))
			z += 14.0
			n += 1
	else:
		var lane := clampf(w * 0.34, 5.0, 10.0)
		HarbourKit.add(t, ASPHALT, Models.box(Vector3(lane, 0.12, l - 4.0)), Vector3(0, top + 0.06, 0))
		z = -l * 0.5 + 6.0
		while z < l * 0.5 - 6.0:
			HarbourKit.add(t, LINE, Models.box(Vector3(0.35, 0.08, 4.0)), Vector3(0, top + 0.16, z))
			z += 9.0
		if w >= 20.0:
			for edge in [-1.0, 1.0]:
				for gauge in [0.0, 2.4]:
					HarbourKit.add(t, RAIL, Models.box(Vector3(0.35, 0.16, l - 8.0)), Vector3(edge * (w * 0.5 - 3.6 - gauge), top + 0.08, 0))
			z = -l * 0.5 + 30.0
			var k := 0
			while z < l * 0.5 - 20.0:   # yük istifleri: sandık ve brandalı palet
				var x := (1.0 if k % 2 == 0 else -1.0) * (lane * 0.5 + 2.6)
				HarbourKit.add(t, HarbourKit.OLIVE, Models.box(Vector3(3.2, 2.2, 5.0)), Vector3(x, top + 1.1, z))
				HarbourKit.add(t, HarbourKit.STEEL, Models.box(Vector3(2.6, 1.4, 3.4)), Vector3(x, top + 0.7, z + 5.6))
				z += 46.0
				k += 1
	HarbourKit.add(t, MARK_YELLOW, Models.box(Vector3(w - 1.2, 0.1, 1.2)), Vector3(0, top + 0.1, -l * 0.5 + 0.9))
	for i in 4:   # uç feneri: kırmızı beyaz kuşaklı
		HarbourKit.add(t, BEACON_RED if i % 2 == 0 else BEACON_WHITE, Models.cylinder(0.8 - i * 0.1, 0.9 - i * 0.1, 1.6, 10),
			Vector3(0, top + 0.8 + i * 1.6, -l * 0.5 + 2.5))
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	detail.mesh = HarbourKit.commit(t)
	body.add_child(detail)


## Taş dolgu dalgakıran (KURALLAR §195): düz gövdenin üstüne ve yanlarına yığılmış iri kayalar (tek MultiMesh) ve
## ucunda yeşil beyaz fener. Kayaların yeri ve boyu sıra numarasından türetilir (rastgelelik yok).
func _rubble(body: MeshInstance3D, size: Vector3) -> void:
	var top := size.y * 0.5
	var half := size.x * 0.5 + 2.0
	var rock := SphereMesh.new()
	rock.radius = 1.0
	rock.height = 2.0
	rock.radial_segments = 6
	rock.rings = 3
	var poses: Array[Transform3D] = []
	var rows := int(size.z / 2.0)
	var across := int(half * 2.0 / 2.0) + 1
	for i in rows:
		for k in across:
			var a := fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)
			var b := fposmod(sin(i * 39.346 + k * 11.135) * 24634.6345, 1.0)
			var x := -half + k * 2.0 + (a - 0.5) * 1.4
			var mound := 1.0 - absf(x) / half   # ortada yüksek, kenarda suya iner
			var y := top - 1.6 + mound * 2.4 + (b - 0.5) * 0.6
			var shape := Basis.from_euler(Vector3(a * TAU, b * TAU, 0)) * Basis.from_scale(Vector3(1.2 + a * 0.9, 0.8 + b * 0.6, 1.3 + b * 0.9))
			poses.append(Transform3D(shape, Vector3(x, y, -size.z * 0.5 + i * 2.0 + (b - 0.5) * 1.2)))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = rock
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
	var rocks := MultiMeshInstance3D.new()
	rocks.name = "Rubble"
	rocks.multimesh = batch
	rocks.material_override = _mats.rock
	body.add_child(rocks)
	var t := {}
	for i in 4:
		HarbourKit.add(t, BEACON_GREEN if i % 2 == 0 else BEACON_WHITE, Models.cylinder(0.8 - i * 0.1, 0.9 - i * 0.1, 1.6, 10),
			Vector3(0, top + 1.4 + i * 1.6, -size.z * 0.5 + 2.0))
	var beacon := MeshInstance3D.new()
	beacon.name = "Beacon"
	beacon.mesh = HarbourKit.commit(t)
	body.add_child(beacon)


## Denize bakış: dalgakıran dışındaki iskelelerin ortalama yönü (90°'lik adıma yuvarlanır).
static func _sea_heading(site: Dictionary) -> float:
	var sum := Vector2.ZERO
	for pier: Dictionary in site.get("piers", []):
		if pier.get("kind", "pier") != "breakwater":
			sum += _forward(float(pier.heading_deg))
	return 0.0 if sum == Vector2.ZERO else fposmod(roundf(rad_to_deg(Vector2.UP.angle_to(sum)) / 90.0) * 90.0, 360.0)


## Ayrıntılı rıhtım yapısı (`naval.glb` ve üs modelleri); helikopter pisti kodla çizilir (null döner).
## Ambar ve ofis denize döner; geniş cephe yan yana birkaç yapıya bölünür.
func _detailed(parent: Node3D, item: Dictionary, height: Callable, offset: Vector2, facing: float) -> Node3D:
	var kind := str(item.kind)
	if not kind in ["warehouse", "office", "crane", "tank", "tower"]:
		return null
	var size_m: Array = item.size_m
	var size := Vector3(float(size_m[0]), float(size_m[2]), float(size_m[1])) * METRE * _size
	var heading := float(item.get("heading_deg", 0.0))
	var node: Node3D
	if kind in ["warehouse", "office"]:
		if absf(fposmod(facing - heading, 180.0) - 90.0) < 45.0:
			size = Vector3(size.z, size.y, size.x)
		heading = facing
		var each := size.z * (0.87 if kind == "warehouse" else 1.25)
		var count := maxi(1, roundi(size.x / each))
		var piece_size := Vector3(size.x / count, size.y * (1.0 if kind == "warehouse" else 1.5), size.z)
		node = Node3D.new()
		for i in count:
			var block := BaseKit.piece("shed" if kind == "warehouse" else "harbour_office", piece_size)
			if block == null:
				node.free()
				return null
			block.position.x = -size.x * 0.5 + piece_size.x * (i + 0.5)
			node.add_child(block)
	else:
		node = BaseKit.piece(kind, size, 1 if kind == "tower" else -1)
		if node == null:
			return null
		if kind == "crane":   # ayaklar `at` noktasında, bom ileri uzanır
			node.get_node("Model").position.z = -CRANE_LEG_SHIFT * size.z
	node.name = kind.capitalize()
	parent.add_child(node, true)
	var at := _point(item.at)
	var ground := Buildings.footing(at, heading, size.x, size.z, height)
	var local := at - offset
	node.position = Vector3(local.x, maxf(ground.y, _deck()) if kind == "crane" else ground.y, local.y)
	node.rotation.y = -deg_to_rad(heading)
	if kind in ["warehouse", "office", "tower"]:
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			_lamp(node.transform * Vector3(corner.x * size.x * 0.5, minf(size.y, 6.0), corner.y * size.z * 0.5), LAMP_WARM, 2.4)
	return node


## Derzli, lekeli beton saha: [x0, y0, x1, y1] (harita birimi). Yalnız araziye izdüşer.
## Çevresinde kenarı düzensiz bir çakıl kuşağı vardır: arazideki düz üs zemini çıplak çim olarak kalmaz;
## kuşak deniz seviyesine inen yerde biter.
func _yard(parent: Node3D, yard: Array, height: Callable, offset: Vector2, marks: Array = []) -> void:
	var rect := Rect2(yard[0], yard[1], yard[2] - yard[0], yard[3] - yard[1])
	var margin := int(_apron / YARD_PIXEL) / APRON_CELL * APRON_CELL
	var inner := Vector2i((rect.size / YARD_PIXEL).ceil())
	var pixels := inner + Vector2i(margin, margin) * 2
	var noise := FastNoiseLite.new()
	noise.seed = 136
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var stain := noise.get_image(inner.x, inner.y).get_data()
	var slab := int(YARD_SLAB / YARD_PIXEL)
	var concrete := Image.create_empty(inner.x, inner.y, false, Image.FORMAT_RGBA8)
	for y in inner.y:
		for x in inner.x:
			var color := JOINT if x % slab < 2 or y % slab < 2 else YARD
			concrete.set_pixel(x, y, color.darkened(clampf((stain[y * inner.x + x] - 128) / 400.0, 0.0, 0.2)))
	_paint_marks(concrete, rect.position, marks)
	var image := concrete
	if margin > 0:
		image = _apron_image(rect, pixels, margin, height)
		image.blit_rect(concrete, Rect2i(Vector2i.ZERO, inner), Vector2i(margin, margin))
	image.generate_mipmaps()
	var decal := Decal.new()
	decal.name = "Yard"
	decal.texture_albedo = ImageTexture.create_from_image(image)
	var flat := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	flat.fill(Color(0.5, 0.5, 1.0))
	decal.texture_normal = ImageTexture.create_from_image(flat)
	var matte := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	matte.fill(Color(1.0, 0.88, 0.0))
	decal.texture_orm = ImageTexture.create_from_image(matte)
	var center := rect.get_center()
	var level := float(height.call(center))
	decal.size = Vector3(pixels.x * YARD_PIXEL, 5.0 + _apron, pixels.y * YARD_PIXEL)
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	decal.normal_fade = 0.0
	decal.cull_mask = 1 << (GROUND_LAYER - 1)
	decal.position = Vector3(center.x - offset.x, level, center.y - offset.y)
	parent.add_child(decal, true)


## Saha boyaları (`marks`, KURALLAR §195): servis yolu (asfalt, kenar çizgisi, kesik orta çizgi), park yerleri ve
## sarı taralı yükleme alanı. Beton dokusuna boyanır; sahanın dışında kalan kısım kırpılır.
func _paint_marks(image: Image, corner: Vector2, marks: Array) -> void:
	var roads: Array = []   # [a, b, yolun başından uzaklık] (piksel): bütün yollar birlikte boyanır
	for mark: Dictionary in marks:
		if str(mark.kind) != "road":
			continue
		var run := 0.0
		for i in mark.points.size() - 1:
			var a := (_point(mark.points[i]) - corner) / YARD_PIXEL
			var b := (_point(mark.points[i + 1]) - corner) / YARD_PIXEL
			roads.append([a, b, run])
			run += a.distance_to(b)
	_paint_roads(image, roads)
	for mark: Dictionary in marks:
		if str(mark.kind) == "road":
			continue
		var area := Rect2i(Vector2i(((_point(mark.from) - corner) / YARD_PIXEL).round()), Vector2i.ZERO)
		area.end = Vector2i(((_point(mark.to) - corner) / YARD_PIXEL).round())
		area = area.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if area.size.x < 8 or area.size.y < 8:
			continue
		var bay := int(BAY / YARD_PIXEL)
		var wide := area.size.x >= area.size.y
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var dx := x - area.position.x
				var dy := y - area.position.y
				var border := dx < 2 or dy < 2 or dx >= area.size.x - 2 or dy >= area.size.y - 2
				if str(mark.kind) == "hatch":
					if border or (dx + dy) % 20 < 6:
						image.set_pixel(x, y, MARK_YELLOW)
				elif border or (dx if wide else dy) % bay < 2:
					image.set_pixel(x, y, LINE)


## Bağlantı yolu (`links`, KURALLAR §196): sahanın dışında, kapıyı arazideki yola bağlayan kısa asfalt; araziye
## izdüşen ayrı bir kaplamadır (saha gibi oyun kuralını etkilemez).
func _link(parent: Node3D, source: Array, height: Callable, offset: Vector2) -> void:
	var box := Rect2(_point(source[0]), Vector2.ZERO)
	for p: Array in source:
		box = box.expand(_point(p))
	box = box.grow(ROAD_WIDTH * 0.5 + 1.0)
	var image := Image.create_empty(int(box.size.x / YARD_PIXEL), int(box.size.y / YARD_PIXEL), false, Image.FORMAT_RGBA8)
	image.fill(Color(ASPHALT, 0.0))
	var roads: Array = []
	var run := 0.0
	var low := INF
	var high := -INF
	for i in source.size() - 1:
		var a := (_point(source[i]) - box.position) / YARD_PIXEL
		var b := (_point(source[i + 1]) - box.position) / YARD_PIXEL
		roads.append([a, b, run])
		run += a.distance_to(b)
	for p: Array in source:
		low = minf(low, float(height.call(_point(p))))
		high = maxf(high, float(height.call(_point(p))))
	_paint_roads(image, roads)
	image.generate_mipmaps()
	var decal := Decal.new()
	decal.name = "Link"
	decal.texture_albedo = ImageTexture.create_from_image(image)
	decal.size = Vector3(box.size.x, high - low + 8.0, box.size.y)
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	decal.normal_fade = 0.0
	decal.cull_mask = 1 << (GROUND_LAYER - 1)
	var center := box.get_center()
	decal.position = Vector3(center.x - offset.x, (low + high) * 0.5, center.y - offset.y)
	parent.add_child(decal, true)


func _paint_roads(image: Image, roads: Array) -> void:
	var half := ROAD_WIDTH * 0.5 / YARD_PIXEL
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	for stage in 2:   # önce asfalt, sonra çizgiler: kavşakta bir parçanın kenar çizgisi ötekinin şeridini kesmez
		for i in roads.size():
			var a: Vector2 = roads[i][0]
			var b: Vector2 = roads[i][1]
			var run: float = roads[i][2]
			var length := a.distance_to(b)
			if length < 1.0:
				continue
			var dir := (b - a) / length
			var box := Rect2(a, Vector2.ZERO).expand(b).grow(half + 1.0)
			var area := Rect2i(Vector2i(box.position.floor()), Vector2i(box.size.ceil())).intersection(bounds)
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					var p := Vector2(x + 0.5, y + 0.5)
					var along := clampf((p - a).dot(dir), 0.0, length)
					var d := p.distance_to(a + dir * along)
					if d > half:
						continue
					if stage == 0:
						image.set_pixel(x, y, ASPHALT.darkened(float((x * 7919 + y * 104729) % 13) / 160.0))
					elif d < 1.2:
						if fmod(run + along, 40.0) < 20.0:
							image.set_pixel(x, y, LINE)
					elif d > half - 4.0 and d < half - 1.0:
						var inside := false
						for j in roads.size():
							if j != i and _segment_distance(p, roads[j][0], roads[j][1]) < half - 4.0:
								inside = true
								break
						if not inside:
							image.set_pixel(x, y, LINE)


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var span := b - a
	var t := clampf((p - a).dot(span) / maxf(span.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + span * t)


## Sahanın çevresindeki çakıl kuşağı: kaba çözünürlükte (piksel başına `APRON_CELL` saha pikseli) üretilir ve
## saha dokusunun boyuna büyütülür; tam çözünürlükte piksel piksel üretmek görev yüklemesini saniyelerce uzatıyordu.
func _apron_image(rect: Rect2, pixels: Vector2i, margin: int, height: Callable) -> Image:
	var size := pixels / APRON_CELL + Vector2i.ONE
	var band := float(margin / APRON_CELL)
	var inner := Vector2(size) - Vector2(band, band) * 2.0
	var step := APRON_CELL * YARD_PIXEL
	var corner := rect.position - Vector2(band, band) * step
	var noise := FastNoiseLite.new()
	noise.seed = 152
	noise.frequency = 0.012 * APRON_CELL
	noise.fractal_octaves = 4
	var rough := noise.get_image(size.x, size.y).get_data()
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(APRON, 0.0))
	for y in size.y:
		var dy := maxf(maxf(band - y - 0.5, y + 0.5 - band - inner.y), 0.0)
		for x in size.x:
			var dx := maxf(maxf(band - x - 0.5, x + 0.5 - band - inner.x), 0.0)
			if dx <= 0.0 and dy <= 0.0 and x > band and y > band and x < size.x - band - 2 and y < size.y - band - 2:
				continue   # betonun altı
			var n := rough[y * size.x + x] / 255.0
			var alpha := clampf((1.0 - sqrt(dx * dx + dy * dy) / band - n * _apron_rough) * 6.0, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			alpha *= clampf(float(height.call(corner + (Vector2(x, y) + Vector2(0.5, 0.5)) * step)) / _apron_shore, 0.0, 1.0)
			var color := APRON.lerp(APRON_DARK, n).darkened(float((x * 7919 + y * 104729) % 17) / 170.0)
			color.a = alpha
			image.set_pixel(x, y, color)
	image.resize(size.x * APRON_CELL, size.y * APRON_CELL, Image.INTERPOLATE_BILINEAR)
	image.crop(pixels.x, pixels.y)
	return image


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
