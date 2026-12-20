extends RefCounted
## Savaş gemisi modeli (fırkateyn / korvet): devriye gemileri (`naval_traffic.gd`) ve limandaki gemiler
## (`naval_base_view.gd`) aynı modeli kullanır. Yalnız görüntüdür.
const Models := preload("res://scripts/view3d/models.gd")
## Modelin baştan kıça boyu (model birimi): limandaki gemiler gerçek boya bununla ölçeklenir.
const LENGTH := 116.0
const HULL_BLACK := Color("14181c")
const KEEL_RED := Color("6e2a24")

static var _plates: ImageTexture


## Boyalı çelik (KURALLAR §141): levha dikişi, benek ve dikey akıntı izi taşıyan doku; düz "maket" yüzeyi kırar.
static func _paint(color: Color, roughness := 0.62, metallic := 0.25) -> StandardMaterial3D:
	var mat := Models.material(color, roughness, metallic)
	mat.albedo_texture = _plate_texture()
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE / 18.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static func _plate_texture() -> ImageTexture:
	if _plates != null:
		return _plates
	var image := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 41
	noise.frequency = 0.045
	for y in 256:
		for x in 256:
			var shade := 0.93 + noise.get_noise_2d(x, y) * 0.09 + noise.get_noise_2d(x * 9.0, y * 0.5) * 0.07
			var row := y / 40
			if y % 40 < 2 or (x + row * 37) % 72 < 2:   # levha dikişleri
				shade *= 0.72
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	_plates = ImageTexture.create_from_image(image)
	return _plates


## Su altı kızılı, siyah su hattı şeridi ve borda (kesitler aynı noktalardan) ile güverte korkuluğu.
static func _hull(ship: Node3D, points: Array, keel_scale: Vector2, depth: float, sheer: float, sheer_from: float,
		freeboard: float, side: Material, deck: Material) -> void:
	var keel := PackedVector3Array()
	var water := PackedVector3Array()
	var boot := PackedVector3Array()
	var rim := PackedVector3Array()
	for point: Vector2 in points:
		var top := Vector3(point.x, freeboard + maxf(0, -point.y - sheer_from) * sheer, point.y)
		var low := Vector3(point.x * keel_scale.x, -depth, point.y * keel_scale.y)
		keel.append(low)
		water.append(low.lerp(top, (depth + 0.3) / (depth + top.y)))
		boot.append(low.lerp(top, (depth + 1.5) / (depth + top.y)))
		rim.append(top)
	var red := Models.material(KEEL_RED, 0.8)
	var black := Models.material(HULL_BLACK, 0.7)
	_shell(ship, keel, water, red, red)
	_shell(ship, water, boot, black, black)
	_shell(ship, boot, rim, side, deck)
	var rail := Models.material(Color("c9d0d3"), 0.5, 0.4)
	for i in rim.size():
		var a := rim[i] * Vector3(0.97, 1, 0.99)
		var span := rim[(i + 1) % rim.size()] * Vector3(0.97, 1, 0.99) - a
		var axes := Basis.looking_at(span.normalized(), Vector3.UP)
		for h in [0.8, 1.5]:
			var wire := Models.part(ship, Models.box(Vector3(0.14, 0.14, span.length())), a + span * 0.5 + Vector3(0, h, 0), rail)
			wire.basis = axes
		for k in int(span.length() / 3.2) + 1:
			Models.part(ship, Models.box(Vector3(0.18, 1.5, 0.18)), a + span * minf(k * 3.2 / span.length(), 1.0) + Vector3(0, 0.75, 0), rail)


## Baş topu: döner taban, eğimli kule ve namlu.
static func _gun(ship: Node3D, at: Vector3, mat: Material, dark: Material) -> void:
	Models.part(ship, Models.cylinder(3.0, 3.3, 0.9, 16), at + Vector3(0, 0.45, 0), dark)
	_block(ship, at + Vector3(0, 0.9, 0), Vector3(4.6, 2.6, 5.4), 0.62, mat, mat)
	Models.part(ship, Models.box(Vector3(0.55, 0.55, 8.0)), at + Vector3(0, 2.6, -5.4), dark, Vector3(0.08, 0, 0))


static func _dome(ship: Node3D, at: Vector3, radius: float) -> void:
	var dome := SphereMesh.new()
	dome.radius = radius
	dome.height = radius * 2.0
	dome.radial_segments = 16
	dome.rings = 8
	Models.part(ship, dome, at, Models.material(Color("d9dcda"), 0.45))


## Yakın savunma topu: beyaz radom ve altında namlu.
static func _ciws(ship: Node3D, at: Vector3, dark: Material) -> void:
	Models.part(ship, Models.cylinder(1.2, 1.5, 1.4, 12), at + Vector3(0, 0.7, 0), dark)
	Models.part(ship, Models.cylinder(0.9, 0.9, 1.8, 12), at + Vector3(0, 2.3, 0), Models.material(Color("d9dcda"), 0.5))
	_dome(ship, at + Vector3(0, 3.2, 0), 0.9)
	Models.part(ship, Models.box(Vector3(0.45, 0.45, 2.6)), at + Vector3(0, 2.0, -1.6), dark)


static func _antennas(ship: Node3D, spots: Array, height: float) -> void:
	var dark := Models.material(Color("1b2226"), 0.6, 0.4)
	for spot: Vector3 in spots:
		Models.part(ship, Models.box(Vector3(0.16, height, 0.16)), spot + Vector3(0, height * 0.5, 0), dark)


## Borda numarası, iki yanda.
static func _number(ship: Node3D, text: String, half_beam: float, y: float, z: float) -> void:
	for side in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = text
		label.font_size = 96
		label.outline_size = 14
		label.pixel_size = 0.035
		label.modulate = Color("eef0ea")
		label.outline_modulate = Color("101418")
		label.double_sided = false
		label.position = Vector3(side * (half_beam + 0.25), y, z)
		label.rotation.y = side * PI / 2.0
		ship.add_child(label)


## Sabit parçaları malzemeye göre tek ağda toplar (çizim sayısı küçük kalsın); dönen radar ayrı düğümdür.
static func _merge(ship: Node3D) -> void:
	var tools := {}
	for child in ship.get_children():
		var part := child as MeshInstance3D
		if part == null or part.material_override == null:
			continue
		var mat: Material = part.material_override
		if not tools.has(mat):
			tools[mat] = SurfaceTool.new()
		# Dizinli (kutu, silindir) ve dizinsiz (gövde) ağlar karışınca parça kaybolmasın: hepsi dizinsiz eklenir.
		var plain := SurfaceTool.new()
		plain.create_from(part.mesh, 0)
		plain.deindex()
		(tools[mat] as SurfaceTool).append_from(plain.commit(), 0, part.transform)
		ship.remove_child(part)
		part.free()
	for mat: Material in tools:
		Models.part(ship, (tools[mat] as SurfaceTool).commit(), Vector3.ZERO, mat)


# İki yatay kesit arasındaki yüzeyler. Burun yerel -Z yönündedir.
static func _shell(ship: Node3D, lower: PackedVector3Array, upper: PackedVector3Array, side: Material, top: Material) -> void:
	var walls := SurfaceTool.new()
	var lid := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	lid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	for point in upper:
		center += point
	center /= upper.size()
	for i in upper.size():
		var j := (i + 1) % upper.size()
		for v in [upper[i], lower[i], upper[j], lower[i], lower[j], upper[j]]:
			walls.add_vertex(v)
		for v in [upper[i], upper[j], center]:
			lid.add_vertex(v)
	walls.generate_normals()
	lid.generate_normals()
	Models.part(ship, walls.commit(), Vector3.ZERO, side)
	Models.part(ship, lid.commit(), Vector3.ZERO, top)


static func _block(ship: Node3D, at: Vector3, size: Vector3, taper: float, mat: Material, roof: Material) -> void:
	var bottom := PackedVector3Array()
	var upper := PackedVector3Array()
	for corner in [Vector2(-0.8, 1), Vector2(-1, 0.76), Vector2(-1, -0.7), Vector2(-0.62, -1),
			Vector2(0.62, -1), Vector2(1, -0.7), Vector2(1, 0.76), Vector2(0.8, 1)]:
		var p := Vector3(corner.x * size.x, 0, corner.y * size.z) * 0.5
		bottom.append(at + p)
		upper.append(at + p * taper + Vector3.UP * size.y)
	_shell(ship, bottom, upper, mat, roof)


## Gövde, üst yapı ve radar; burun yerel -Z yönünde, su hattı y = 0, boy ~116 birim (KURALLAR §109'da ölçeklenir).
## Dönen düğüm döner radardır.
static func build(ship: Node3D, frigate: bool) -> Node3D:
	var steel := _paint(Color("707f8a" if frigate else "586a72"))
	var light := _paint(Color("8e9ba3" if frigate else "7a8b90"))
	var deck := _paint(Color("39424a"), 0.95, 0.0)
	var dark := Models.material(Color("1b242b"), 0.55, 0.35)
	var glass := Models.material(Color("0d2433"), 0.08, 0.7)
	var white := Models.material(Color("d7d9cc"))
	_hull(ship, [Vector2(-7, 54), Vector2(-9, 45), Vector2(-10, 30), Vector2(-10, 14), Vector2(-9.7, -6), Vector2(-9, -25),
			Vector2(-7.6, -36), Vector2(-5.6, -45), Vector2(-3, -54), Vector2(0, -62), Vector2(3, -54), Vector2(5.6, -45),
			Vector2(7.6, -36), Vector2(9, -25), Vector2(9.7, -6), Vector2(10, 14), Vector2(10, 30), Vector2(9, 45),
			Vector2(7, 54)], Vector2(0.72, 0.93), 3.0, 0.07, 25.0, 5.2, steel, deck)
	_block(ship, Vector3(0, 5.15, -9), Vector3(17, 5, 49 if frigate else 56), 0.85, steel, deck)
	_block(ship, Vector3(0, 10.15, -16), Vector3(14, 5, 23), 0.78, light, deck)
	_block(ship, Vector3(0, 15.15, -19), Vector3(12, 2.2, 10), 1.12, glass, light)
	_block(ship, Vector3(0, 17.35, -19), Vector3(14, 0.5, 12), 0.98, steel, deck)
	_block(ship, Vector3(0, 14.9, -10), Vector3(7, 12 if frigate else 8, 8), 0.36, steel, dark)
	var peak := 27.0 if frigate else 23.0
	var radar := Node3D.new()
	radar.name = "Radar"
	ship.add_child(radar)
	radar.position = Vector3(0, peak + 6.5, -10)
	Models.part(radar, Models.box(Vector3(7, 2.2, 0.65)), Vector3.ZERO, light)
	Models.part(radar, Models.box(Vector3(6.7, 1.9, 0.12)), Vector3(0, 0, -0.35), dark)
	# Baş güvertedeki dikey fırlatma hücreleri.
	Models.part(ship, Models.box(Vector3(8, 1.2, 10)), Vector3(0, 6.1, -36), steel)
	for x in [-2.7, -0.9, 0.9, 2.7]:
		for z in [-39.2, -37.1, -35.0, -32.9]:
			Models.part(ship, Models.box(Vector3(1.55, 0.2, 1.8)), Vector3(x, 6.8, z), dark)
	Models.part(ship, Models.cylinder(0.13, 0.36, 7), Vector3(0, peak + 3, -10), dark)
	for h in [0, 3]:
		Models.part(ship, Models.box(Vector3(9 - h, 0.32, 0.6)), Vector3(0, peak + h, -10), dark)
	for z in ([1, 10] if frigate else [5]):
		_block(ship, Vector3(0, 10, z), Vector3(7, 6, 6), 0.72, steel, dark)
		_block(ship, Vector3(0, 16, z), Vector3(5.2, 1.3, 4.5), 0.95, dark, dark)
	if frigate:
		_block(ship, Vector3(0, 5.15, 23), Vector3(16, 8, 20), 0.83, steel, deck)
		Models.part(ship, Models.box(Vector3(10, 5.8, 0.45)), Vector3(0, 8.14, 32.65), dark, Vector3(-0.2, 0, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = 5.8
		ring.outer_radius = 6.2
		Models.part(ship, ring, Vector3(0, 5.35, 43), white)
		for x in [-1.6, 1.6]:
			Models.part(ship, Models.box(Vector3(0.5, 0.1, 5)), Vector3(x, 5.45, 43), white)
		Models.part(ship, Models.box(Vector3(3, 0.1, 0.5)), Vector3(0, 5.45, 43), white)
	else:
		_block(ship, Vector3(0, 5.15, 23), Vector3(13, 4, 18), 0.6, dark, deck)
		for x in [-5, 5]:
			Models.part(ship, Models.box(Vector3(0.45, 0.1, 17)), Vector3(x, 5.4, 42), white)
	for side in [-1, 1]:
		for z in range(-23, 12, 4):
			Models.part(ship, Models.box(Vector3(0.55, 0.85, 2)), Vector3(side * 7.7, 8.3, z), dark)
		Models.part(ship, Models.box(Vector3(0.25, 0.8, 12)), Vector3(side * 9.42, 3.2, 21), white)
		# Can filikaları ve eğik füze kovanları.
		_block(ship, Vector3(side * 6.6, 10.2, 8), Vector3(1.8, 1.5, 6.4), 0.8, Models.material(Color("b5521f"), 0.7), dark)
		for z in [4.6, 7.0]:
			Models.part(ship, Models.cylinder(0.75, 0.75, 8.0, 10), Vector3(side * 4.2, 11.6, z + 8.0), light, Vector3(0, 0, PI / 2.0 - side * 0.45))
	_gun(ship, Vector3(0, 5.9, -48), light, dark)
	_ciws(ship, Vector3(0, 15.4, -5), dark)
	_ciws(ship, Vector3(0, 13.2 if frigate else 9.2, 27), dark)
	_dome(ship, Vector3(-4.6, 19.0, -17), 1.5)
	_dome(ship, Vector3(4.6, 19.0, -17), 1.5)
	_antennas(ship, [Vector3(-6, 17.8, -14), Vector3(6, 17.8, -14), Vector3(-5, 13.2, 28), Vector3(5, 13.2, 28)], 8.0)
	for x in range(-5, 6, 2):   # köprüüstü pencere dikmeleri
		Models.part(ship, Models.box(Vector3(0.28, 2.3, 0.28)), Vector3(x, 16.3, -24.6), light)
	for side in [-1, 1]:   # çıpalar
		Models.part(ship, Models.box(Vector3(0.5, 2.6, 1.4)), Vector3(side * 5.3, 4.6, -46), dark)
	_number(ship, "F-451" if frigate else "P-62", 8.0, 3.6, -34)
	_merge(ship)
	return radar


## İkmal (akaryakıt) gemisi: dolgun gövde, kıçta köprüüstü ve baca, ortada yakıt aktarma direkleri.
## Boy savaş gemisiyle aynı model ölçeğindedir (LENGTH). Burun yerel -Z yönünde, su hattı y = 0.
static func build_supply(ship: Node3D) -> void:
	var hull := _paint(Color("5b6872"))
	var light := _paint(Color("98a2a7"))
	var deck := _paint(Color("46352e"), 0.95, 0.0)
	var dark := Models.material(Color("1d262d"), 0.55, 0.35)
	var glass := Models.material(Color("0d2433"), 0.08, 0.7)
	_hull(ship, [Vector2(-9, 54), Vector2(-11, 46), Vector2(-12, 28), Vector2(-12, 10), Vector2(-11.6, -12), Vector2(-11, -30),
			Vector2(-9, -40), Vector2(-7, -48), Vector2(-4, -56), Vector2(0, -62), Vector2(4, -56), Vector2(7, -48),
			Vector2(9, -40), Vector2(11, -30), Vector2(11.6, -12), Vector2(12, 10), Vector2(12, 28), Vector2(11, 46),
			Vector2(9, 54)], Vector2(0.8, 0.95), 4.0, 0.08, 30.0, 6.0, hull, deck)
	# Kıçta yaşam bloğu ve köprüüstü.
	_block(ship, Vector3(0, 6, 40), Vector3(21, 12, 16), 0.95, light, deck)
	_block(ship, Vector3(0, 18, 37), Vector3(18, 2.4, 8), 1.05, glass, light)
	_block(ship, Vector3(0, 20.4, 37), Vector3(19, 0.5, 9), 1.0, light, deck)
	Models.part(ship, Models.cylinder(1.8, 2.2, 9, 12), Vector3(0, 22, 47), dark)
	Models.part(ship, Models.cylinder(0.12, 0.3, 10), Vector3(0, 26, 37), dark)
	# Yakıt aktarma direkleri (iki kapı biçimli direk) ve güverte boruları.
	for z in [-26.0, -2.0]:
		for x in [-6.5, 6.5]:
			Models.part(ship, Models.box(Vector3(1.2, 16, 1.2)), Vector3(x, 14, z), light)
		Models.part(ship, Models.box(Vector3(14, 1.4, 1.6)), Vector3(0, 22, z), light)
		for x in [-8.5, 8.5]:
			Models.part(ship, Models.box(Vector3(0.4, 0.4, 9)), Vector3(x, 20.5, z + 3), dark, Vector3(0.35, 0, 0))
	for x in [-3.5, 3.5]:
		Models.part(ship, Models.box(Vector3(1.2, 1.2, 70)), Vector3(x, 6.8, -10), dark)
	_block(ship, Vector3(0, 6, -46), Vector3(12, 2.5, 10), 0.8, deck, deck)
	var orange := Models.material(Color("b5521f"), 0.7)
	for side in [-1, 1]:
		_block(ship, Vector3(side * 11.0, 13.0, 41), Vector3(2.2, 1.8, 7.0), 0.8, orange, dark)
		for z in range(33, 48, 3):
			Models.part(ship, Models.box(Vector3(0.3, 1.0, 1.6)), Vector3(side * 10.45, 14.6, z), dark)
		for z in [-14.0, 12.0]:   # hortum makaraları
			Models.part(ship, Models.cylinder(1.3, 1.3, 2.4, 12), Vector3(side * 8.0, 7.4, z), orange, Vector3(0, 0, PI / 2.0))
	_dome(ship, Vector3(-6, 22.4, 37), 1.4)
	_dome(ship, Vector3(6, 22.4, 37), 1.4)
	_antennas(ship, [Vector3(-8, 20.8, 34), Vector3(8, 20.8, 34), Vector3(0, 8.4, -50)], 8.0)
	_number(ship, "A-312", 9.6, 3.8, -37)
	_merge(ship)


## Uçak gemisi (KURALLAR §123): düz uçuş güvertesi, sancakta ada, güvertede park uçakları. Boy LENGTH ölçeğindedir,
## burun yerel -Z yönünde, su hattı y = 0. Dönen düğüm radardır.
static func build_carrier(ship: Node3D) -> Node3D:
	var hull := _paint(Color("66747e"))
	var deck := _paint(Color("2e343a"), 0.95, 0.0)
	var light := _paint(Color("8e9ba3"))
	var dark := Models.material(Color("1b242b"), 0.55, 0.35)
	var white := Models.material(Color("d7d9cc"))
	var yellow := Models.material(Color("d8b73a"))
	_hull(ship, [Vector2(-9, 58), Vector2(-11, 44), Vector2(-12, 22), Vector2(-12, 0), Vector2(-11.2, -20), Vector2(-10, -36),
			Vector2(-5, -48), Vector2(0, -58), Vector2(5, -48), Vector2(10, -36), Vector2(11.2, -20), Vector2(12, 0),
			Vector2(12, 22), Vector2(11, 44), Vector2(9, 58)], Vector2(0.72, 0.94), 3.0, 0.0, 30.0, 7.0, hull, deck)
	# Uçuş güvertesi gövdeden geniştir; iskelede açılı pist çıkıntısı.
	var low := PackedVector3Array()
	var top := PackedVector3Array()
	for point in [Vector2(-12, 58), Vector2(-19, 30), Vector2(-19, -8), Vector2(-9, -30), Vector2(-7, -58),
			Vector2(7, -58), Vector2(14, -30), Vector2(14, 58)]:
		low.append(Vector3(point.x, 7.0, point.y))
		top.append(Vector3(point.x, 8.6, point.y))
	_shell(ship, low, top, hull, deck)
	Models.part(ship, Models.box(Vector3(0.5, 0.1, 84)), Vector3(-7, 8.7, 12), white, Vector3(0, -0.14, 0))
	for x in [-14.5, 0.5]:
		Models.part(ship, Models.box(Vector3(0.35, 0.1, 80)), Vector3(x, 8.7, 14), yellow, Vector3(0, -0.14, 0))
	for z in [-52.0, -44.0, -36.0, -28.0]:
		Models.part(ship, Models.box(Vector3(0.5, 0.1, 5)), Vector3(0, 8.7, z), white)
	# Ada: köprüüstü, baca, direk ve döner radar (sancak).
	_block(ship, Vector3(10.5, 8.6, 8), Vector3(6, 8, 18), 0.85, light, deck)
	_block(ship, Vector3(10.5, 16.6, 5), Vector3(5, 3, 8), 1.05, dark, light)
	_block(ship, Vector3(10.5, 19.6, 10), Vector3(4, 5, 6), 0.7, light, dark)
	Models.part(ship, Models.cylinder(0.15, 0.3, 12), Vector3(10.5, 27, 3), dark)
	var radar := Node3D.new()
	radar.name = "Radar"
	ship.add_child(radar)
	radar.position = Vector3(10.5, 32, 3)
	Models.part(radar, Models.box(Vector3(8, 2.4, 0.7)), Vector3.ZERO, light)
	# Güvertede park uçakları (yalnız görüntü): gövde, burun, ok kanat, çift dikey kuyruk.
	var jet := Models.material(Color("9aa5ac"), 0.45, 0.35)
	for spot in [Vector3(9, 8.6, -20), Vector3(9, 8.6, -12), Vector3(9, 8.6, 26), Vector3(9, 8.6, 35),
			Vector3(9, 8.6, 44), Vector3(-13, 8.6, 34), Vector3(-13, 8.6, 43)]:
		Models.part(ship, Models.box(Vector3(1.1, 0.9, 5.6)), spot + Vector3(0, 0.9, 0), jet)
		Models.part(ship, Models.cylinder(0.0, 0.55, 2.0, 8), spot + Vector3(0, 0.9, -3.8), jet, Vector3(-PI / 2.0, 0, 0))
		Models.part(ship, Models.box(Vector3(0.6, 0.4, 1.4)), spot + Vector3(0, 1.5, -1.6), dark)
		for side in [-1.0, 1.0]:
			Models.part(ship, Models.box(Vector3(3.0, 0.16, 1.7)), spot + Vector3(side * 1.8, 0.85, 1.0), jet, Vector3(0, -side * 0.5, 0))
			Models.part(ship, Models.box(Vector3(1.5, 0.14, 0.9)), spot + Vector3(side * 1.1, 0.85, 2.9), jet, Vector3(0, -side * 0.4, 0))
			Models.part(ship, Models.box(Vector3(0.14, 1.3, 1.1)), spot + Vector3(side * 0.55, 1.9, 2.7), dark, Vector3(0, 0, -side * 0.3))
	# Güverte işaretleri: asansör çerçeveleri, mancınık yarıkları, tutma telleri.
	for lift in [Vector2(9.5, -3), Vector2(9.5, 19)]:
		for edge in [-4.0, 4.0]:
			Models.part(ship, Models.box(Vector3(7.0, 0.1, 0.3)), Vector3(lift.x, 8.66, lift.y + edge), yellow)
		for edge in [-3.5, 3.5]:
			Models.part(ship, Models.box(Vector3(0.3, 0.1, 8.0)), Vector3(lift.x + edge, 8.66, lift.y), yellow)
	for x in [-3.0, 3.0]:
		Models.part(ship, Models.box(Vector3(0.45, 0.12, 30)), Vector3(x, 8.66, -40), dark)
	for z in [30.0, 35.0, 40.0, 45.0]:
		Models.part(ship, Models.box(Vector3(16, 0.14, 0.18)), Vector3(-5.5, 8.7, z), white, Vector3(0, -0.14, 0))
	_ciws(ship, Vector3(-12, 8.6, 54), dark)
	_ciws(ship, Vector3(12, 8.6, -30), dark)
	_dome(ship, Vector3(10.5, 25.6, 11), 1.6)
	_dome(ship, Vector3(10.5, 21.0, -1), 1.6)
	_antennas(ship, [Vector3(8, 19.8, 14), Vector3(13, 19.8, 14), Vector3(13, 19.8, 2)], 9.0)
	for z in range(1, 16, 3):
		Models.part(ship, Models.box(Vector3(0.3, 1.0, 1.8)), Vector3(7.75, 14.0, z), dark)
	_number(ship, "R-91", 10.6, 4.2, -28)
	_merge(ship)
	return radar
