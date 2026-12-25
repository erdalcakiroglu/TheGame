extends RefCounted
## Savaş gemisi modeli (fırkateyn / korvet): devriye gemileri (`naval_traffic.gd`) ve limandaki gemiler
## (`naval_base_view.gd`) aynı modeli kullanır. Yalnız görüntüdür.
const Models := preload("res://scripts/view3d/models.gd")
## Modelin baştan kıça boyu (model birimi): limandaki gemiler gerçek boya bununla ölçeklenir.
const LENGTH := 116.0
const HULL_BLACK := Color("14181c")
const KEEL_RED := Color("6e2a24")

static var _plates: ImageTexture
static var _materials := {}


## Aynı renkte tek malzeme: gemi parçaları birleştirilirken çizim sayısı küçük kalır.
static func _shared(color: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	var key := [color, roughness, metallic]
	if not _materials.has(key):
		_materials[key] = Models.material(color, roughness, metallic)
	return _materials[key]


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
	var red := _shared(KEEL_RED, 0.8)
	var black := _shared(HULL_BLACK, 0.7)
	_shell(ship, keel, water, red, red)
	_shell(ship, water, boot, black, black)
	_shell(ship, boot, rim, side, deck)
	var rail := _shared(Color("c9d0d3"), 0.5, 0.4)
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
	Models.part(ship, dome, at, _shared(Color("d9dcda"), 0.45))


## Yakın savunma topu: beyaz radom ve altında namlu.
static func _ciws(ship: Node3D, at: Vector3, dark: Material, k := 1.0, yaw := 0.0) -> void:
	Models.part(ship, Models.cylinder(1.2 * k, 1.5 * k, 1.4 * k, 12), at + Vector3(0, 0.7, 0) * k, dark)
	Models.part(ship, Models.cylinder(0.9 * k, 0.9 * k, 1.8 * k, 12), at + Vector3(0, 2.3, 0) * k, _shared(Color("d9dcda"), 0.45))
	_dome(ship, at + Vector3(0, 3.2, 0) * k, 0.9 * k)
	Models.part(ship, Models.box(Vector3(0.45, 0.45, 2.6) * k), at + Vector3(0, 2.0, -1.6).rotated(Vector3.UP, yaw) * k, dark, Vector3(0, yaw, 0))


static func _antennas(ship: Node3D, spots: Array, height: float) -> void:
	var dark := _shared(Color("1b2226"), 0.6, 0.4)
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


## Su üstünde seyreden denizaltı (KURALLAR §197): puro gövdenin üst yarısı, kule, kule üstünde periskop ve
## direkler, kule yanlarında yatay dümenler, kıçta haç dümen. Boy öteki gemilerle aynı model ölçeğindedir (LENGTH).
## Burun yerel -Z yönünde, su hattı y = 0; gövdenin çoğu suyun altındadır.
static func build_submarine(ship: Node3D) -> void:
	var black := _paint(Color("23282c"), 0.7, 0.2)
	var dark := Models.material(Color("14181c"), 0.6, 0.3)
	var steel := Models.material(Color("6c747a"), 0.5, 0.5)
	var radius := 7.0
	var sink := -2.6   # gövde ekseninin su hattına göre yeri
	Models.part(ship, Models.cylinder(radius, radius, 78.0, 18), Vector3(0, sink, 2.0), black, Vector3(PI / 2.0, 0, 0))
	var nose := SphereMesh.new()
	nose.radius = radius
	nose.height = radius * 2.0
	nose.radial_segments = 18
	nose.rings = 9
	var bow := Models.part(ship, nose, Vector3(0, sink, -37.0), black)
	bow.scale = Vector3(1.0, 1.0, 2.6)
	Models.part(ship, Models.cylinder(radius, 1.2, 22.0, 18), Vector3(0, sink, 52.0), black, Vector3(-PI / 2.0, 0, 0))
	Models.part(ship, Models.box(Vector3(5.0, 0.5, 70.0)), Vector3(0, sink + radius + 0.1, 0.0), dark)   # üst güverte
	# Kule (yelken): öne ve arkaya incelen blok.
	_block(ship, Vector3(0, sink + radius - 0.5, -12.0), Vector3(4.2, 10.0, 17.0), 0.7, black, dark)
	for side in [-1.0, 1.0]:
		Models.part(ship, Models.box(Vector3(7.0, 0.6, 4.0)), Vector3(side * 5.0, sink + radius + 6.0, -13.0), black)
		Models.part(ship, Models.box(Vector3(9.0, 0.6, 5.0)), Vector3(side * 5.0, sink + 1.0, 58.0), black)
	Models.part(ship, Models.box(Vector3(0.7, 12.0, 5.0)), Vector3(0, sink + 4.0, 58.0), black)   # dikey dümen
	Models.part(ship, Models.cylinder(0.25, 0.3, 7.0, 8), Vector3(0, sink + radius + 13.5, -14.0), steel)
	Models.part(ship, Models.cylinder(0.2, 0.2, 5.0, 8), Vector3(0.9, sink + radius + 12.5, -10.0), steel)
	Models.part(ship, Models.cylinder(0.45, 0.45, 2.4, 8), Vector3(-0.9, sink + radius + 11.2, -8.0), steel)
	_merge(ship)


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


## Uçak gemisi (KURALLAR §123, §170): Ford sınıfı düzeni. Dar su hattı gövdesi, dışa açılan borda, geniş uçuş
## güvertesi (iskelede açılı iniş pisti), kıça yakın küçük ada, dört mancınık, üç asansör, bordadaki silah
## sponsonları. Boy LENGTH ölçeğindedir, burun yerel -Z yönünde, su hattı y = 0. Dönen düğüm radardır.
const CARRIER_DECK := 7.6
## Savunma ateşinin çıktığı noktalar (model birimi): ada direği, ESSM dikey fırlatma hücreleri, RAM lançerleri.
const CARRIER_MAST := Vector3(10.8, 29.0, 24.0)
const CARRIER_VLS: Array[Vector3] = [Vector3(-16.9, 6.6, -9.2), Vector3(15.2, 6.6, 49.5)]
const CARRIER_RAM: Array[Vector3] = [Vector3(11.6, 7.6, -36.0), Vector3(-16.0, 7.6, 55.0)]
## Su hattı gövdesinin yarı genişliği: [z, yarı genişlik], baştan kıça.
const CARRIER_STATIONS := [[-57.0, 0.0], [-49.0, 3.0], [-38.0, 5.6], [-24.0, 7.0], [-6.0, 7.6], [22.0, 7.6], [46.0, 7.4], [57.0, 6.2]]
## Uçuş güvertesi çevresi: iskele kıçtan başa, sancaktan kıça.
const CARRIER_OUTLINE := [Vector2(-11, 58), Vector2(-15.5, 50), Vector2(-16.5, 20), Vector2(-16.5, -4), Vector2(-10, -22),
	Vector2(-8.5, -40), Vector2(-6.5, -58), Vector2(6.5, -58), Vector2(8.5, -40), Vector2(9.5, -30), Vector2(13.5, -24),
	Vector2(13.5, 40), Vector2(11, 52), Vector2(10, 58)]


static func _carrier_beam(z: float) -> float:
	for i in range(1, CARRIER_STATIONS.size()):
		var a: Array = CARRIER_STATIONS[i - 1]
		var b: Array = CARRIER_STATIONS[i]
		if z <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), clampf(inverse_lerp(float(a[0]), float(b[0]), z), 0.0, 1.0))
	return 6.2


## Güverte çizgisi: iki nokta arasında ince şerit; `dash` > 0 ise kesik çizgi.
static func _stripe(ship: Node3D, from: Vector2, to: Vector2, width: float, mat: Material, dash := 0.0) -> void:
	var a := Vector3(from.x, CARRIER_DECK + 0.05, from.y)
	var span := Vector3(to.x, CARRIER_DECK + 0.05, to.y) - a
	var axes := Basis.looking_at(span.normalized(), Vector3.UP)
	if dash <= 0.0:
		Models.part(ship, Models.box(Vector3(width, 0.08, span.length())), a + span * 0.5, mat).basis = axes
		return
	for i in int(span.length() / (dash * 2.0)):
		Models.part(ship, Models.box(Vector3(width, 0.08, dash)), a + span.normalized() * (dash * (2.0 * i + 0.5)), mat).basis = axes


static func _frame(ship: Node3D, center: Vector2, half: Vector2, mat: Material) -> void:
	for sx in [-1.0, 1.0]:
		_stripe(ship, center + Vector2(sx * half.x, -half.y), center + Vector2(sx * half.x, half.y), 0.28, mat)
		_stripe(ship, center + Vector2(-half.x, sx * half.y), center + Vector2(half.x, sx * half.y), 0.28, mat)


static func _placed(ship: Node3D, frame: Transform3D, mesh: Mesh, at: Vector3, mat: Material, rotation := Vector3.ZERO) -> void:
	Models.part(ship, mesh, Vector3.ZERO, mat).transform = frame * Transform3D(Basis.from_euler(rotation), at)


## Güvertede park uçağı (yalnız görüntü): gövde, burun, ok kanat, çift dikey kuyruk. `radome`: erken uyarı uçağı.
static func _jet(ship: Node3D, at: Vector3, yaw: float, jet: Material, dark: Material, radome := false) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 0.75), at)
	_placed(ship, frame, Models.box(Vector3(1.1, 0.9, 5.6)), Vector3(0, 0.9, 0), jet)
	_placed(ship, frame, Models.cylinder(0.0, 0.55, 2.0, 8), Vector3(0, 0.9, -3.8), jet, Vector3(-PI / 2.0, 0, 0))
	_placed(ship, frame, Models.box(Vector3(0.6, 0.4, 1.4)), Vector3(0, 1.5, -1.6), dark)
	for side in [-1.0, 1.0]:
		_placed(ship, frame, Models.box(Vector3(3.0, 0.16, 1.7)), Vector3(side * 1.8, 0.85, 1.0), jet, Vector3(0, -side * 0.5, 0))
		_placed(ship, frame, Models.box(Vector3(1.5, 0.14, 0.9)), Vector3(side * 1.1, 0.85, 2.9), jet, Vector3(0, -side * 0.4, 0))
		_placed(ship, frame, Models.box(Vector3(0.14, 1.3, 1.1)), Vector3(side * 0.55, 1.9, 2.7), dark, Vector3(0, 0, -side * 0.3))
	if radome:
		_placed(ship, frame, Models.cylinder(2.3, 2.3, 0.3, 16), Vector3(0, 2.5, 0.8), jet)
		_placed(ship, frame, Models.cylinder(0.3, 0.4, 1.0, 8), Vector3(0, 1.9, 0.8), dark)


static func _helicopter(ship: Node3D, at: Vector3, yaw: float, body: Material, dark: Material) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), at)
	_placed(ship, frame, Models.box(Vector3(1.3, 1.3, 3.6)), Vector3(0, 1.0, 0), body)
	_placed(ship, frame, Models.box(Vector3(0.4, 0.5, 3.4)), Vector3(0, 1.4, 3.2), body)
	_placed(ship, frame, Models.box(Vector3(0.12, 1.1, 0.7)), Vector3(0, 2.0, 4.7), dark)
	_placed(ship, frame, Models.box(Vector3(1.0, 0.5, 0.9)), Vector3(0, 1.2, -1.6), dark)
	for turn in [0.3, 0.3 + PI / 2.0]:
		_placed(ship, frame, Models.box(Vector3(0.28, 0.06, 6.4)), Vector3(0, 2.0, 0), dark, Vector3(0, turn, 0))


## Bordadaki silah sponsonu: güverte kenarının altında, dışa taşan platform ve desteği.
static func _sponson(ship: Node3D, x: float, z: float, length: float, mat: Material, deck: Material) -> void:
	Models.part(ship, Models.box(Vector3(4.4, 1.0, length)), Vector3(x, 5.1, z), mat)
	Models.part(ship, Models.box(Vector3(4.2, 0.06, length - 0.3)), Vector3(x, 5.62, z), deck)
	_block(ship, Vector3(x * 0.82, 2.4, z), Vector3(4.0, 2.4, length * 0.7), 1.25, mat, mat)
	var rail := _shared(Color("c9d0d3"), 0.5, 0.4)
	var out := signf(x) * 2.1
	Models.part(ship, Models.box(Vector3(0.12, 0.12, length)), Vector3(x + out, 6.5, z), rail)
	for k in int(length / 2.0) + 1:
		Models.part(ship, Models.box(Vector3(0.14, 0.9, 0.14)), Vector3(x + out, 6.05, z - length * 0.5 + minf(k * 2.0, length)), rail)


## Dikey fırlatma hücreleri (ESSM): yükseltilmiş blok ve 2 × 4 kapak. `top` kapakların üst yüzüdür.
static func _vls(ship: Node3D, top: Vector3, mat: Material, dark: Material, white: Material) -> void:
	Models.part(ship, Models.box(Vector3(3.0, 0.9, 4.8)), top + Vector3(0, -0.5, 0), mat)
	Models.part(ship, Models.box(Vector3(2.7, 0.06, 4.5)), top + Vector3(0, -0.04, 0), white)
	for x in [-0.68, 0.68]:
		for z in [-1.65, -0.55, 0.55, 1.65]:
			Models.part(ship, Models.box(Vector3(1.12, 0.12, 0.92)), top + Vector3(x, 0, z), dark)


## RAM lançeri: döner kaide ve dışa bakan, yukarı eğik 21'lik kutu. `top` namlu hizasıdır.
static func _ram(ship: Node3D, top: Vector3, mat: Material, dark: Material) -> void:
	var yaw := -signf(top.x) * PI / 2.0
	Models.part(ship, Models.cylinder(0.75, 0.95, 1.0, 12), top + Vector3(0, -1.5, 0), dark)
	Models.part(ship, Models.box(Vector3(0.5, 1.5, 0.9)), top + Vector3(0, -0.6, 0), mat)
	Models.part(ship, Models.box(Vector3(1.7, 1.5, 2.3)), top, mat, Vector3(0.35, yaw, 0))
	Models.part(ship, Models.box(Vector3(1.45, 1.25, 2.42)), top, dark, Vector3(0.35, yaw, 0))


static func _text(ship: Node3D, text: String, at: Vector3, rotation: Vector3, pixel: float, outline := 14) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.outline_size = outline
	label.pixel_size = pixel
	label.modulate = Color("e6e8e2")
	label.outline_modulate = Color("101418")
	label.double_sided = false
	label.position = at
	label.rotation = rotation
	ship.add_child(label)


static func build_carrier(ship: Node3D) -> Node3D:
	var hull := _paint(Color("66747e"))
	var deck := _paint(Color("2b3036"), 0.95, 0.0)
	var light := _paint(Color("8e9ba3"))
	var dark := Models.material(Color("1b242b"), 0.55, 0.35)
	var glass := Models.material(Color("0d2433"), 0.08, 0.7)
	var white := Models.material(Color("d7d9cc"))
	var yellow := Models.material(Color("d8b73a"))
	var red := Models.material(Color("a8322a"))
	var steel := Models.material(Color("596168"), 0.5, 0.5)
	var top := CARRIER_DECK
	# Su hattı gövdesi: uçuş güvertesinden dardır (41 m'ye 78 m).
	var points: Array = []
	for i in range(CARRIER_STATIONS.size() - 1, 0, -1):
		points.append(Vector2(-float(CARRIER_STATIONS[i][1]), float(CARRIER_STATIONS[i][0])))
	for station: Array in CARRIER_STATIONS:
		points.append(Vector2(float(station[1]), float(station[0])))
	_hull(ship, points, Vector2(0.78, 0.95), 3.4, 0.0, 30.0, 4.8, hull, deck)
	var bulb := SphereMesh.new()
	bulb.radius = 1.5
	bulb.height = 3.0
	Models.part(ship, bulb, Vector3(0, -2.0, -56.5), _shared(KEEL_RED, 0.8)).scale = Vector3(1, 1, 2.2)
	# Dışa açılan borda (gövdeden güverte kenarına), güverte levhası ve kenar yürüme yolu.
	var flare := PackedVector3Array()
	var under := PackedVector3Array()
	var rim := PackedVector3Array()
	var walk_low := PackedVector3Array()
	var walk_top := PackedVector3Array()
	for point: Vector2 in CARRIER_OUTLINE:
		var z := clampf(point.y, -56.0, 57.0)
		var beam := _carrier_beam(z)
		flare.append(Vector3(clampf(point.x, -beam, beam), 4.7, z))
		under.append(Vector3(point.x, top - 1.0, point.y))
		rim.append(Vector3(point.x, top, point.y))
		walk_low.append(Vector3(point.x * 1.04, top - 0.75, point.y * 1.008))
		walk_top.append(Vector3(point.x * 1.04, top - 0.6, point.y * 1.008))
	_shell(ship, flare, under, hull, hull)
	_shell(ship, walk_low, walk_top, steel, steel)
	_shell(ship, under, rim, hull, deck)
	# Açılı iniş pisti: kenar çizgileri, orta çizgi, emniyet çizgisi ve üç tutma teli.
	var aft := Vector2(4.0, 56.0)
	var fore := Vector2(-12.0, -2.0)
	var along := (fore - aft).normalized()
	var across := Vector2(-along.y, along.x)   # sancağa
	for side in [-1.0, 1.0]:
		_stripe(ship, aft + across * side * 3.8, fore + across * side * 3.8, 0.4, white)
	_stripe(ship, aft, fore, 0.3, yellow)
	_stripe(ship, aft, fore, 0.5, white, 2.2)
	_stripe(ship, aft + along * 6.0 + across * 5.2, fore + across * 5.2, 0.3, red, 1.4)
	for share in [0.17, 0.25, 0.33]:
		var wire: Vector2 = aft.lerp(fore, share)
		_stripe(ship, wire - across * 4.6, wire + across * 4.6, 0.16, steel)
	# Dört mancınık (ikisi başta, ikisi açılı pistte): ray, kenar çizgisi ve jet egzoz saptırıcısı.
	for cat: Array in [[Vector2(-3.0, -20), Vector2(-3.6, -56)], [Vector2(3.0, -20), Vector2(3.6, -56)],
			[Vector2(-5.5, 16), Vector2(-12.2, -2.5)], [Vector2(-9.5, 19), Vector2(-14.6, -1.5)]]:
		var start: Vector2 = cat[0]
		var finish: Vector2 = cat[1]
		var run := (finish - start).normalized()
		var edge := Vector2(-run.y, run.x) * 0.55
		_stripe(ship, start, finish, 0.5, dark)
		_stripe(ship, start + edge, finish + edge, 0.14, white)
		_stripe(ship, start - edge, finish - edge, 0.14, white)
		_stripe(ship, start - run * 2.4 - Vector2(-run.y, run.x) * 1.7, start - run * 2.4 + Vector2(-run.y, run.x) * 1.7, 2.2, steel)
	# Üç güverte kenarı asansörü (ikisi sancakta adanın önünde, biri iskele kıçta) ve altlarındaki hangar ağızları.
	for lift: Vector2 in [Vector2(11.3, -15), Vector2(11.3, 3), Vector2(-14.0, 34)]:
		_frame(ship, lift, Vector2(1.9, 4.0), yellow)
		Models.part(ship, Models.box(Vector3(5.6, 1.7, 8.6)), Vector3(lift.x * 0.93, 5.55, lift.y), dark)
	# Mühimmat asansörleri ve güverte numarası.
	for hatch: Vector2 in [Vector2(5.5, -12), Vector2(5.5, 8), Vector2(-2.0, -14)]:
		_frame(ship, hatch, Vector2(0.9, 1.3), white)
	_text(ship, "91", Vector3(0, top + 0.12, -50.5), Vector3(-PI / 2.0, 0, 0), 0.07, 0)
	# Ada (sancak, kıça yakın): kademeli blok, köprüüstü camı, sabit radar panelleri, direk ve döner radar.
	var island := Vector3(10.8, top, 24.0)
	_block(ship, island, Vector3(4.6, 6.5, 11), 0.9, light, deck)
	_block(ship, island + Vector3(0, 6.5, -0.5), Vector3(4.4, 3.2, 8.5), 0.92, light, light)
	_block(ship, island + Vector3(0, 9.7, -1.0), Vector3(4.8, 1.3, 7.5), 1.04, glass, light)
	_block(ship, island + Vector3(0, 11.0, -0.5), Vector3(3.8, 2.2, 5.5), 0.8, light, dark)
	for side in [-1.0, 1.0]:
		for z in [-2.6, 2.6]:
			Models.part(ship, Models.box(Vector3(0.14, 2.6, 2.6)), island + Vector3(side * 2.27, 4.3, z), dark)
		Models.part(ship, Models.box(Vector3(2.4, 2.4, 0.14)), island + Vector3(0, 4.3, side * 5.3), dark)
		Models.part(ship, Models.box(Vector3(0.4, 0.3, 9.0)), island + Vector3(side * 2.45, 6.5, -0.5), steel)
		_text(ship, "91", island + Vector3(side * 2.4, 1.6, 0), Vector3(0, side * PI / 2.0, 0), 0.026)
	Models.part(ship, Models.cylinder(0.3, 0.6, 9.0, 10), island + Vector3(0, 17.5, 0), dark)
	Models.part(ship, Models.box(Vector3(5.6, 0.3, 1.3)), island + Vector3(0, 16.4, 0), steel)
	Models.part(ship, Models.box(Vector3(3.6, 0.3, 1.0)), island + Vector3(0, 19.4, 0), steel)
	for side in [-1.0, 1.0]:
		Models.part(ship, Models.box(Vector3(0.16, 3.4, 0.16)), island + Vector3(side * 2.6, 14.8, 0), steel, Vector3(0, 0, side * 0.75))
		_dome(ship, island + Vector3(side * 2.3, 17.2, 0), 0.6)
	_dome(ship, island + Vector3(0, 22.3, 0), 0.9)
	_dome(ship, island + Vector3(0, 14.2, 2.4), 1.1)
	_dome(ship, island + Vector3(0, 13.9, -3.2), 0.8)
	Models.part(ship, Models.cylinder(0.2, 0.35, 9.0, 8), Vector3(12.9, top + 4.5, 31.2), dark)
	_dome(ship, Vector3(12.9, top + 9.6, 31.2), 1.0)
	var radar := Node3D.new()
	radar.name = "Radar"
	ship.add_child(radar)
	radar.position = island + Vector3(0, 20.6, 0)
	Models.part(radar, Models.box(Vector3(5.0, 1.5, 0.5)), Vector3(0, 0, -0.9), light)
	Models.part(radar, Models.box(Vector3(4.7, 1.3, 0.1)), Vector3(0, 0, -1.2), dark)
	# Park uçakları: baş sancak, asansör araları, adanın arkası, iskele kıç; bir erken uyarı uçağı ve bir helikopter.
	var jet := Models.material(Color("9aa5ac"), 0.45, 0.35)
	for spot: Array in [[6.2, -47, 0.55], [6.7, -41.5, 0.55], [7.3, -36, 0.55], [11.2, -6, 1.2], [11.4, 10.5, 1.2], [11.4, 15, 1.2],
			[11.3, 34.5, 1.2], [11.2, 39, 1.2], [10.3, 43.5, 1.1], [9.4, 48, 1.0], [8.8, 52.5, 0.9],
			[-13.3, 43, -1.2], [-12.9, 47.5, -1.15], [-14.0, 12, -1.3], [-14.0, 16.5, -1.3]]:
		_jet(ship, Vector3(float(spot[0]), top, float(spot[1])), float(spot[2]), jet, dark)
	_jet(ship, Vector3(-13.2, top, 24.5), -1.3, jet, dark, true)
	_helicopter(ship, Vector3(5.6, top, 25.0), 0.0, jet, dark)
	# Silah sponsonları: ESSM dikey fırlatma hücreleri, RAM lançerleri ve yakın savunma topları.
	_sponson(ship, -16.6, -7.0, 8.0, hull, deck)
	_sponson(ship, 14.6, 47.0, 10.0, hull, deck)
	_sponson(ship, 11.4, -34.0, 8.0, hull, deck)
	_sponson(ship, -15.6, 54.0, 7.0, hull, deck)
	for cells: Vector3 in CARRIER_VLS:
		_vls(ship, cells, light, dark, white)
	for launcher: Vector3 in CARRIER_RAM:
		_ram(ship, launcher, light, dark)
	_ciws(ship, Vector3(-17.4, 5.6, -4.2), dark, 0.6, PI / 2.0)
	_ciws(ship, Vector3(15.4, 5.6, 44.2), dark, 0.6, -PI / 2.0)
	_ciws(ship, Vector3(-16.4, 5.6, 51.8), dark, 0.6, PI / 2.0)
	# Kıç açıklığı, çıpalar ve kamçı antenler.
	Models.part(ship, Models.box(Vector3(9.0, 2.2, 0.5)), Vector3(0, 3.3, 57.0), dark)
	for side in [-1.0, 1.0]:
		Models.part(ship, Models.box(Vector3(0.4, 1.6, 1.2)), Vector3(side * 3.0, 3.4, -50), dark)
	_antennas(ship, [Vector3(13.2, top, -22), Vector3(13.2, top, 9), Vector3(-16.2, top, 22), Vector3(-6.2, top, -57)], 6.0)
	_merge(ship)
	return radar
