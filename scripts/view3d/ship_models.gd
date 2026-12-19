extends RefCounted
## Savaş gemisi modeli (fırkateyn / korvet): devriye gemileri (`naval_traffic.gd`) ve limandaki gemiler
## (`naval_base_view.gd`) aynı modeli kullanır. Yalnız görüntüdür.
const Models := preload("res://scripts/view3d/models.gd")
## Modelin baştan kıça boyu (model birimi): limandaki gemiler gerçek boya bununla ölçeklenir.
const LENGTH := 116.0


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
	var steel := Models.material(Color("899ba8" if frigate else "607b89"), 0.66, 0.18)
	var light := Models.material(Color("b5c2c9" if frigate else "96aeb6"))
	var deck := Models.material(Color("435461"))
	var dark := Models.material(Color("202f3b"))
	var glass := Models.material(Color("143346"), 0.2, 0.35)
	var white := Models.material(Color("e6e8d5"))
	var rim := PackedVector3Array()
	var keel := PackedVector3Array()
	for point in [Vector2(-7, 54), Vector2(-9, 45), Vector2(-10, 14), Vector2(-9, -25),
			Vector2(-6, -44), Vector2(0, -62), Vector2(6, -44), Vector2(9, -25),
			Vector2(10, 14), Vector2(9, 45), Vector2(7, 54)]:
		rim.append(Vector3(point.x, 5.2 + maxf(0, -point.y - 25) * 0.05, point.y))
		keel.append(Vector3(point.x * 0.74, -3, point.y * 0.94))
	_shell(ship, keel, rim, steel, deck)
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
	return radar


## İkmal (akaryakıt) gemisi: dolgun gövde, kıçta köprüüstü ve baca, ortada yakıt aktarma direkleri.
## Boy savaş gemisiyle aynı model ölçeğindedir (LENGTH). Burun yerel -Z yönünde, su hattı y = 0.
static func build_supply(ship: Node3D) -> void:
	var hull := Models.material(Color("6f7d86"), 0.7, 0.15)
	var light := Models.material(Color("b9c3c8"))
	var deck := Models.material(Color("4a555c"))
	var dark := Models.material(Color("24313a"))
	var glass := Models.material(Color("143346"), 0.2, 0.35)
	var rim := PackedVector3Array()
	var keel := PackedVector3Array()
	for point in [Vector2(-9, 54), Vector2(-11, 46), Vector2(-12, 10), Vector2(-11, -30),
			Vector2(-7, -48), Vector2(0, -62), Vector2(7, -48), Vector2(11, -30),
			Vector2(12, 10), Vector2(11, 46), Vector2(9, 54)]:
		rim.append(Vector3(point.x, 6.0 + maxf(0, -point.y - 30) * 0.06, point.y))
		keel.append(Vector3(point.x * 0.8, -4, point.y * 0.95))
	_shell(ship, keel, rim, hull, deck)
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


## Uçak gemisi (KURALLAR §123): düz uçuş güvertesi, sancakta ada, güvertede park uçakları. Boy LENGTH ölçeğindedir,
## burun yerel -Z yönünde, su hattı y = 0. Dönen düğüm radardır.
static func build_carrier(ship: Node3D) -> Node3D:
	var hull := Models.material(Color("7d8a93"), 0.7, 0.15)
	var deck := Models.material(Color("3a4249"), 0.9)
	var light := Models.material(Color("b5c2c9"))
	var dark := Models.material(Color("202f3b"))
	var white := Models.material(Color("e6e8d5"))
	var yellow := Models.material(Color("d8b73a"))
	var rim := PackedVector3Array()
	var keel := PackedVector3Array()
	for point in [Vector2(-9, 58), Vector2(-11, 44), Vector2(-12, 0), Vector2(-10, -36), Vector2(0, -58),
			Vector2(10, -36), Vector2(12, 0), Vector2(11, 44), Vector2(9, 58)]:
		rim.append(Vector3(point.x, 7.0, point.y))
		keel.append(Vector3(point.x * 0.72, -3, point.y * 0.94))
	_shell(ship, keel, rim, hull, deck)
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
	# Güvertede park uçakları (yalnız görüntü): gövde, delta kanat, kuyruk.
	for spot in [Vector3(9, 8.6, -20), Vector3(9, 8.6, -12), Vector3(9, 8.6, 26), Vector3(9, 8.6, 35),
			Vector3(9, 8.6, 44), Vector3(-13, 8.6, 34), Vector3(-13, 8.6, 43)]:
		Models.part(ship, Models.box(Vector3(1.0, 1.0, 6.5)), spot + Vector3(0, 0.9, 0), light)
		Models.part(ship, Models.box(Vector3(5.0, 0.2, 2.2)), spot + Vector3(0, 0.8, 0.8), light)
		Models.part(ship, Models.box(Vector3(0.2, 1.4, 1.2)), spot + Vector3(0, 2.0, 2.8), dark)
	return radar
