extends RefCounted
## Yer hedeflerinin kodla üretilen 3D modelleri (depo, komuta tesisi, radar, deniz üssü, köprü, havaalanı, gemi, konvoy)
## ve hasar görünümü.
## Hasar renk dışında biçimle de anlaşılır: parçalar yıkılır, moloz ve yanık izi çıkar (KURALLAR §42).

const Models := preload("res://scripts/view3d/models.gd")

const CHAR := Color(0.09, 0.07, 0.055)
const PADDED := ["depot", "command", "radar", "airfield"]   # beton zemine oturan, yıkılınca moloz bırakan yapılar


## size: katalogdaki görsel boyut (yarı genişlik). Yıkılacak parçalar "fall" etiketi taşır (hasar sırası 1–4).
## model: hava savunmasının araç tipi (KURALLAR §55); boşsa genel savunma aracı.
static func build(shape: String, size: float, model := "") -> Node3D:
	var root := Node3D.new()
	var s := size / 36.0
	var concrete := Models.material(Color(0.27, 0.26, 0.22), 0.95)
	# Temel zemine gömülür: eğimli arazide havada kalmaz.
	if shape == "naval":   # rıhtım: kıyıda deniz dibine kadar inen beton blok
		Models.part(root, Models.box(Vector3(size * 2.0, 44, size * 1.7)), Vector3(0, -21.2, 0), concrete)
	elif PADDED.has(shape):   # savunma, gemi ve konvoy araçtır; köprü nehrin üstündedir: beton zemin yok
		Models.part(root, Models.box(Vector3(size * 2.0, 16, size * 1.7)), Vector3(0, -7.2, 0), concrete)
	match shape:
		"air_defense":
			match model:
				"gun":
					_korkut(root, s)
				"manpads":
					_sungur(root, s)
				"tracked":
					_hisar_a(root, s)
				"vls":
					_hisar_o(root, s)
				"long_range":
					_siper(root, s)
				_:
					_air_defense(root, s)
		"command":
			_command(root, s)
		"radar":
			_radar(root, s)
		"naval":
			_naval(root, s)
		"bridge":
			_bridge(root, s)
		"airfield":
			_airfield(root, s)
		"ship":
			_ship(root, s, Vector3.ZERO, false)
			Models.part(root, Models.box(Vector3(22, 0.12, 7) * s), Vector3(-34, 0.15, 0) * s,
				Models.material(Color(0.88, 0.93, 0.95), 0.9))   # dümen suyu
		"convoy":
			_convoy(root, s)
		_:
			_depot(root, s)
	if not PADDED.has(shape) and shape != "naval":
		_finish(root)
		return root
	_add_wreckage(root, size, s)
	_finish(root)
	return root


## Yanık izi ve moloz: yalnız zemine oturan yapılarda.
static func _add_wreckage(root: Node3D, size: float, s: float) -> void:
	var scorch := Node3D.new()
	scorch.name = "Scorch"
	var black := Models.material(CHAR, 1.0)
	Models.part(scorch, Models.cylinder(size * 0.5, size * 0.5, 0.3, 20), Vector3(size * 0.25, 1.0, size * 0.2), black)
	Models.part(scorch, Models.cylinder(size * 0.3, size * 0.3, 0.35, 16), Vector3(-size * 0.55, 1.0, -size * 0.35), black)
	root.add_child(scorch)
	var rubble := Node3D.new()
	rubble.name = "Rubble"
	for i in 18:
		var angle := i * 2.4
		var reach := size * (0.25 + 0.04 * (i % 11) * 2.0)
		var chunk := Models.part(rubble, Models.box(Vector3(3.0 + i % 4, 1.5 + i % 3, 2.5 + i % 5) * s),
			Vector3(cos(angle) * reach, 1.6, sin(angle) * reach * 0.7), Models.material(Color(0.2, 0.18, 0.16), 1.0),
			Vector3(i * 0.7, i * 1.3, i * 0.4))
		chunk.set_meta("from_state", 2 if i < 6 else 3 if i < 11 else 4)
	root.add_child(rubble)


static func _finish(root: Node3D) -> void:
	for node in root.find_children("*", "Node3D", true, false):
		node.set_meta("rest", node.transform)
		if node is MeshInstance3D:
			node.set_meta("color", node.material_override.albedo_color)
	apply_state(root, 0)


## index: 0 sağlam … 4 devre dışı.
static func apply_state(root: Node3D, index: int) -> void:
	var wear: float = [0.0, 0.12, 0.24, 0.38, 0.52][index]
	var order := 0
	for node in root.find_children("*", "Node3D", true, false):
		if node is MeshInstance3D:
			node.material_override.albedo_color = (node.get_meta("color") as Color).lerp(CHAR, wear)
		if node.has_meta("fall"):
			order += 1
			var rest: Transform3D = node.get_meta("rest")
			node.transform = rest
			if index >= int(node.get_meta("fall")):
				var side := 1.0 if order % 2 == 0 else -1.0
				node.position.y = rest.origin.y * 0.4
				node.rotation += Vector3(0.38 * side, 0.12 * order, -0.3 * side)
		if node.has_meta("from_state"):
			node.visible = index >= int(node.get_meta("from_state"))
	var scorch := root.get_node_or_null("Scorch")
	if scorch != null:
		scorch.visible = index >= 1


static func _piece(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, fall := 0, rotation := Vector3.ZERO) -> MeshInstance3D:
	var instance := Models.part(parent, mesh, at, mat, rotation)
	if fall > 0:
		instance.set_meta("fall", fall)
	return instance


## Parçaya yapışık ayrıntı (pencere, kapı...): parça yıkılınca onunla birlikte devrilir.
static func _trim(piece: Node3D, size: Vector3, at: Vector3, color: Color, roughness := 0.8, metallic := 0.0) -> void:
	Models.part(piece, Models.box(size), at, Models.material(color, roughness, metallic))


## İki kemer çatılı ambar, yakıt tankları ve sandıklar.
static func _depot(root: Node3D, s: float) -> void:
	var wall := Color(0.45, 0.37, 0.24)
	for side in [-1.0, 1.0]:
		var z: float = side * 14.0 * s
		var first: bool = side < 0.0
		var hall := _piece(root, Models.box(Vector3(40, 9, 18) * s), Vector3(-8, 4.5, 0) * s + Vector3(0, 0, z), Models.material(wall, 0.85), 4)
		for i in 5:   # yan pencereler
			_trim(hall, Vector3(4, 1.8, 18.4) * s, Vector3(-14.0 + i * 7.0, 1.6, 0) * s, Color(0.1, 0.14, 0.17), 0.2, 0.6)
		_trim(hall, Vector3(0.5, 6.5, 8) * s, Vector3(-20.2, -1.1, 0) * s, Color(0.16, 0.17, 0.18), 0.6, 0.4)
		_trim(hall, Vector3(40.6, 1.2, 18.6) * s, Vector3(0, -4.0, 0) * s, wall.darkened(0.35), 0.9)
		var roof := Models.cylinder(9.4 * s, 9.4 * s, 41.0 * s, 20)
		var shell := _piece(root, roof, Vector3(-8 * s, 9.0 * s, z), Models.material(Color(0.33, 0.35, 0.34), 0.55, 0.35),
			2 if first else 3, Vector3(0, 0, PI / 2.0))
		shell.scale = Vector3(0.55, 1.0, 1.0)   # basık kemer
		_piece(root, Models.box(Vector3(0.6, 6.5, 8) * s), Vector3(12.2 * s, 3.4 * s, z), Models.material(Color(0.16, 0.17, 0.18), 0.6, 0.4), 3)
	for i in 3:
		var tank := _piece(root, Models.cylinder(5.2 * s, 5.2 * s, 11.0 * s, 20), Vector3(25, 6.0, -17.0 + i * 15.0) * s,
			Models.material(Color(0.62, 0.62, 0.57), 0.45, 0.45), 2 + i % 3)
		Models.part(tank, Models.cylinder(5.4 * s, 5.4 * s, 0.9 * s, 20), Vector3(0, 3.0, 0) * s, Models.material(Color(0.55, 0.13, 0.08), 0.6))
		Models.part(tank, Models.cylinder(1.6 * s, 3.8 * s, 1.4 * s, 16), Vector3(0, 6.1, 0) * s, Models.material(Color(0.45, 0.46, 0.43), 0.5, 0.4))
		_trim(tank, Vector3(7, 0.8, 0.8) * s, Vector3(-7.0, -4.2, 0) * s, Color(0.3, 0.32, 0.34), 0.4, 0.6)
	for i in 5:
		_piece(root, Models.box(Vector3(4, 3.5, 4) * s), Vector3(15, 2.2, -20.0 + i * 6.5) * s,
			Models.material(Color(0.24, 0.28, 0.16), 0.9), 1 + i % 3, Vector3(0, i * 0.3, 0))


## Beton sığınak, üst kat, anten direği, çanak ve koruma duvarları.
static func _command(root: Node3D, s: float) -> void:
	var body := Color(0.4, 0.43, 0.46)
	var dark := Color(0.12, 0.15, 0.19)
	var block := _piece(root, Models.box(Vector3(38, 11, 28) * s), Vector3(0, 5.5, 0) * s, Models.material(body, 0.85), 4)
	for i in 6:
		_trim(block, Vector3(3.2, 2.2, 28.4) * s, Vector3(-14.5 + i * 5.8, 1.2, 0) * s, dark, 0.2, 0.7)
	for z in [-8.0, 0.0, 8.0]:
		_trim(block, Vector3(38.4, 2.2, 3.2) * s, Vector3(0, 1.2, z) * s, dark, 0.2, 0.7)
	_trim(block, Vector3(5, 6, 0.6) * s, Vector3(14, -2.5, 14.2) * s, Color(0.2, 0.14, 0.09))
	_trim(block, Vector3(38.8, 0.9, 28.8) * s, Vector3(0, 5.6, 0) * s, body.darkened(0.25))
	var upper := _piece(root, Models.box(Vector3(22, 8, 18) * s), Vector3(-5, 15, 0) * s, Models.material(body.lightened(0.12), 0.85), 3)
	for z in [-5.0, 0.0, 5.0]:
		_trim(upper, Vector3(22.4, 2.4, 3.4) * s, Vector3(0, 0.5, z) * s, dark, 0.2, 0.7)
	var cover := _piece(root, Models.box(Vector3(24, 1.2, 20) * s), Vector3(-5, 19.6, 0) * s, Models.material(Color(0.2, 0.22, 0.24), 0.5, 0.4), 2)
	for x in [-7.0, 0.0, 6.0]:   # çatı üniteleri
		_trim(cover, Vector3(4, 2, 3.4) * s, Vector3(x, 1.5, -4.0 + absf(x) * 0.6) * s, Color(0.5, 0.52, 0.5), 0.5, 0.4)
	for i in 4:
		_piece(root, Models.box(Vector3(3.5, 2.4, 0.4) * s), Vector3(-13.0 + i * 5.6, 15.5, 9.2) * s,
			Models.material(dark, 0.2, 0.7), 3)
	_piece(root, Models.cylinder(0.35 * s, 0.7 * s, 24.0 * s, 8), Vector3(10, 23, -7) * s, Models.material(Color(0.55, 0.14, 0.1), 0.6), 1)
	_piece(root, Models.cylinder(5.0 * s, 1.0 * s, 1.6 * s, 20), Vector3(10, 13.5, 6) * s, Models.material(Color(0.7, 0.71, 0.68), 0.4, 0.3),
		2, Vector3(0.6, 0.3, 0))
	for i in 8:
		var along := -33.0 + i * 9.4
		for side in [-1.0, 1.0]:
			_piece(root, Models.box(Vector3(8, 4, 2.4) * s), Vector3(along, 2.5, side * 30.0) * s,
				Models.material(Color(0.36, 0.33, 0.24), 1.0), 3 if i % 3 == 0 else 0)


## Hava savunması: tekerlekli taşıyıcı, araca dönen fırlatıcı ("Turret") ve dönen radar ("Dish").
static func _air_defense(root: Node3D, s: float) -> void:
	var olive := Color(0.23, 0.27, 0.15)
	_piece(root, Models.box(Vector3(14, 4, 30) * s), Vector3(0, 4.5, 0) * s, Models.material(olive, 0.75, 0.15), 4)
	_piece(root, Models.box(Vector3(13, 5, 7) * s), Vector3(0, 8.5, -11) * s, Models.material(olive.lightened(0.08), 0.7, 0.2), 3)
	for x in [-7.5, 7.5]:
		for z in [-11.0, 0.0, 9.0]:
			_piece(root, Models.cylinder(3.0 * s, 3.0 * s, 2.4 * s, 14), Vector3(x, 3.0, z) * s,
				Models.material(Color(0.05, 0.05, 0.05), 0.95), 0, Vector3(0, 0, PI / 2.0))
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 8.5, 6) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	_piece(turret, Models.cylinder(5.0 * s, 5.6 * s, 3.0 * s, 16), Vector3.ZERO, Models.material(olive, 0.7, 0.2))
	for x in [-4.2, 0.0, 4.2]:
		_piece(turret, Models.cylinder(1.6 * s, 1.6 * s, 17.0 * s, 12), Vector3(x, 5.0, -1.0) * s,
			Models.material(Color(0.56, 0.58, 0.5), 0.55, 0.25), 2 if x < 0.0 else 4, Vector3(-PI / 2.0 + 0.6, 0, 0))
	_piece(root, Models.cylinder(0.6 * s, 0.8 * s, 9.0 * s, 8), Vector3(0, 13, -9) * s, Models.material(olive, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 18.5, -9) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(10, 5, 0.9) * s), Vector3.ZERO, Models.material(Color(0.6, 0.62, 0.56), 0.4, 0.45))


# --- Hava savunma araçları (KURALLAR §55). Araç burnu -z yönündedir; "Turret" -z ekseniyle uçağa döner,
# "Dish" kendi ekseninde döner. Ölçüler 36 boyutlu araca göredir, s ile ölçeklenir.

const OLIVE := Color(0.23, 0.27, 0.15)
const SAND := Color(0.42, 0.4, 0.3)
const TYRE := Color(0.05, 0.05, 0.05)
const GLASS := Color(0.1, 0.14, 0.17)
const STEEL := Color(0.3, 0.32, 0.3)


## Yerden `elevation` radyan yükselen, -z yönüne bakan boru: `base` dip ucudur.
static func _tube(parent: Node3D, base: Vector3, length: float, radius: float, elevation: float, color: Color,
		s: float, fall := 0) -> MeshInstance3D:
	var direction := Vector3(0, sin(elevation), -cos(elevation))
	return _piece(parent, Models.cylinder(radius * s, radius * s, length * s, 12), (base + direction * length / 2.0) * s,
		Models.material(color, 0.5, 0.3), fall, Vector3(-PI / 2.0 + elevation, 0, 0))


static func _wheels(root: Node3D, s: float, half_width: float, zs: Array, radius: float) -> void:
	for x in [-half_width, half_width]:
		for z in zs:
			_piece(root, Models.cylinder(radius * s, radius * s, 2.2 * s, 14), Vector3(x, radius, z) * s,
				Models.material(TYRE, 0.95), 0, Vector3(0, 0, PI / 2.0))


## Paletli şasi (ACV-30 benzeri): gövde, iki palet ve yol tekerlekleri.
static func _tracked_hull(root: Node3D, s: float, color: Color) -> void:
	var hull := _piece(root, Models.box(Vector3(12, 4.5, 28) * s), Vector3(0, 5.2, 0) * s, Models.material(color, 0.75, 0.15), 4)
	_trim(hull, Vector3(12.4, 1.0, 6) * s, Vector3(0, 1.4, -12) * s, color.darkened(0.25))   # eğik burun plakası
	_trim(hull, Vector3(3, 1.4, 2.4) * s, Vector3(-3.5, 2.6, -10) * s, GLASS, 0.2, 0.6)   # sürücü kapağı
	for side in [-1.0, 1.0]:
		_piece(root, Models.box(Vector3(3.2, 4.2, 30) * s), Vector3(side * 7.4, 2.4, 0) * s, Models.material(Color(0.12, 0.12, 0.1), 0.95))
		for z in [-10.5, -5.0, 0.5, 6.0, 11.5]:
			_piece(root, Models.cylinder(1.9 * s, 1.9 * s, 3.6 * s, 12), Vector3(side * 7.4, 2.0, z) * s,
				Models.material(TYRE, 0.9), 0, Vector3(0, 0, PI / 2.0))


## Kamyon şasisi: uzun şasi, kabin ve `axles` aks dizisi.
static func _truck(root: Node3D, s: float, width: float, length: float, axles: Array, color: Color) -> void:
	_piece(root, Models.box(Vector3(width, 2.6, length) * s), Vector3(0, 4.3, 0) * s, Models.material(STEEL, 0.8, 0.3), 4)
	var cab_z := -length / 2.0 + 4.6
	var cab := _piece(root, Models.box(Vector3(width, 7, 8.6) * s), Vector3(0, 9.0, cab_z) * s, Models.material(color, 0.7, 0.2), 3)
	_trim(cab, Vector3(width - 1.6, 2.4, 0.4) * s, Vector3(0, 1.4, -4.4) * s, GLASS, 0.2, 0.6)
	for side in [-1.0, 1.0]:
		_trim(cab, Vector3(0.4, 2.2, 3.6) * s, Vector3(side * width / 2.0, 1.4, -1.6) * s, GLASS, 0.2, 0.6)
	_wheels(root, s, width / 2.0 + 0.3, axles, 2.8)


## KORKUT: paletli araç, iki 35 mm namlulu kule ve kule arkasında dönen arama radarı.
static func _korkut(root: Node3D, s: float) -> void:
	_tracked_hull(root, s, SAND)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 7.5, 1) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	var body := _piece(turret, Models.box(Vector3(10, 5, 11) * s), Vector3(0, 2.5, 0) * s, Models.material(SAND.lightened(0.06), 0.7, 0.2))
	_trim(body, Vector3(10.4, 0.6, 11.4) * s, Vector3(0, 2.6, 0) * s, SAND.darkened(0.3))
	_trim(body, Vector3(2, 2, 1) * s, Vector3(0, 1.2, -5.8) * s, GLASS, 0.2, 0.7)   # nişangah
	for x in [-3.4, 3.4]:
		_piece(turret, Models.box(Vector3(2.2, 2.6, 4) * s), Vector3(x, 2.2, -6.5) * s, Models.material(SAND.darkened(0.15), 0.7, 0.2))
		_tube(turret, Vector3(x, 2.4, -8), 17, 0.5, 0.35, Color(0.18, 0.18, 0.17), s, 2)
	_piece(root, Models.cylinder(0.5 * s, 0.6 * s, 4.0 * s, 8), Vector3(0, 14.5, 6) * s, Models.material(SAND, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 17.2, 6) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(6.5, 2.4, 0.6) * s), Vector3.ZERO, Models.material(Color(0.58, 0.6, 0.55), 0.4, 0.45))


## SUNGUR: hafif 4x4 araç, arkada dört atımlı kızılötesi füze kulesi ve ortasında nişangah.
static func _sungur(root: Node3D, s: float) -> void:
	var color := OLIVE.lightened(0.05)
	var body := _piece(root, Models.box(Vector3(11, 5, 24) * s), Vector3(0, 5.5, 1) * s, Models.material(color, 0.75, 0.15), 4)
	_trim(body, Vector3(11.4, 0.8, 24.4) * s, Vector3(0, -1.6, 0) * s, color.darkened(0.3))
	var cab := _piece(root, Models.box(Vector3(10, 4.5, 9) * s), Vector3(0, 10.2, -6) * s, Models.material(color.lightened(0.05), 0.7, 0.2), 3)
	_trim(cab, Vector3(8.6, 2.2, 0.4) * s, Vector3(0, 0.6, -4.6) * s, GLASS, 0.2, 0.6)
	for side in [-1.0, 1.0]:
		_trim(cab, Vector3(0.4, 2.0, 5) * s, Vector3(side * 5.0, 0.6, 0) * s, GLASS, 0.2, 0.6)
	_wheels(root, s, 6.0, [-8.0, 8.5], 2.9)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 8, 7) * s
	turret.set_meta("fall", 2)
	root.add_child(turret)
	_piece(turret, Models.cylinder(1.4 * s, 2.2 * s, 3.4 * s, 12), Vector3(0, 1.7, 0) * s, Models.material(STEEL, 0.6, 0.4))
	_piece(turret, Models.box(Vector3(2.8, 3.2, 3.2) * s), Vector3(0, 4.6, 0) * s, Models.material(color.darkened(0.1), 0.6, 0.3))
	_trim(turret.get_child(1), Vector3(1.6, 1.6, 0.4) * s, Vector3(0, 0.4, -1.7) * s, GLASS, 0.2, 0.8)
	for x in [-3.0, 3.0]:
		for y in [3.8, 5.6]:
			_tube(turret, Vector3(x, y, 3.5), 9, 0.7, 0.3, Color(0.62, 0.64, 0.58), s, 1 if y > 5.0 else 0)


## HİSAR A+: paletli araç, dört kanisterli fırlatıcı kulesi ve direkte dönen radar.
static func _hisar_a(root: Node3D, s: float) -> void:
	_tracked_hull(root, s, OLIVE)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 7.5, 4) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	_piece(turret, Models.cylinder(4.4 * s, 5.0 * s, 2.4 * s, 16), Vector3(0, 1.2, 0) * s, Models.material(OLIVE, 0.7, 0.2))
	_piece(turret, Models.box(Vector3(2.6, 3.4, 3.4) * s), Vector3(0, 4.2, 0) * s, Models.material(OLIVE.darkened(0.1), 0.6, 0.3))
	for x in [-3.3, 3.3]:
		for y in [3.0, 5.8]:
			_tube(turret, Vector3(x, y, 6), 15, 1.3, 0.5, Color(0.55, 0.58, 0.48), s, 2 if x < 0.0 else 4)
	_piece(root, Models.cylinder(0.6 * s, 0.8 * s, 7.0 * s, 8), Vector3(0, 11, -8) * s, Models.material(OLIVE, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 15.2, -8) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(7, 3.4, 0.7) * s), Vector3.ZERO, Models.material(Color(0.6, 0.62, 0.56), 0.4, 0.45))


## HİSAR O+: 6x6 kamyon, dikey atış kanisterleri (2x3) ve kabin arkasında dönen radar.
static func _hisar_o(root: Node3D, s: float) -> void:
	_truck(root, s, 11.0, 36.0, [-12.0, 6.0, 12.0], OLIVE)
	_piece(root, Models.box(Vector3(10, 1.6, 20) * s), Vector3(0, 6.4, 6) * s, Models.material(OLIVE.darkened(0.15), 0.7, 0.2), 4)
	var index := 0
	for x in [-2.4, 2.4]:
		for z in [0.0, 5.2, 10.4]:
			_piece(root, Models.cylinder(2.0 * s, 2.0 * s, 15.0 * s, 12), Vector3(x, 14.6, z) * s,
				Models.material(Color(0.5, 0.53, 0.44), 0.55, 0.25), 1 + index % 3)
			index += 1
	for z in [-2.6, 13.0]:   # kanister çerçevesi
		_piece(root, Models.box(Vector3(10, 0.8, 0.8) * s), Vector3(0, 21.5, z) * s, Models.material(STEEL, 0.6, 0.4), 2)
	_piece(root, Models.cylinder(0.6 * s, 0.8 * s, 7.0 * s, 8), Vector3(0, 12.5, -7.2) * s, Models.material(OLIVE, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 17.2, -7.2) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(7.5, 4.2, 0.7) * s), Vector3.ZERO, Models.material(Color(0.6, 0.62, 0.56), 0.4, 0.45))


## SİPER: 8x8 kamyon, dikilmiş dört büyük kanister ve yanında römorkta dönen büyük radar paneli.
static func _siper(root: Node3D, s: float) -> void:
	var color := SAND.darkened(0.1)
	_truck(root, s, 12.0, 44.0, [-16.0, -9.5, 9.0, 15.5], color)
	_piece(root, Models.box(Vector3(11, 2, 6) * s), Vector3(0, 6.6, 17) * s, Models.material(STEEL, 0.6, 0.4), 4)   # mafsal
	for x in [-2.6, 2.6]:
		for z in [16.0, 21.0]:
			_tube(root, Vector3(x, 7.5, z), 24, 2.3, 1.42, Color(0.66, 0.66, 0.6), s, 1 if z > 18.0 else 3)
	# Römork radar: aracın sağında
	_piece(root, Models.box(Vector3(9, 3, 12) * s), Vector3(17, 4.5, -2) * s, Models.material(color, 0.75, 0.2), 4)
	for z in [-6.0, 2.0]:
		for x in [12.2, 21.8]:
			_piece(root, Models.cylinder(2.4 * s, 2.4 * s, 2.0 * s, 14), Vector3(x, 2.4, z) * s,
				Models.material(TYRE, 0.95), 0, Vector3(0, 0, PI / 2.0))
	_piece(root, Models.cylinder(0.9 * s, 1.2 * s, 6.0 * s, 10), Vector3(17, 9, -2) * s, Models.material(STEEL, 0.6, 0.4), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(17, 15, -2) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	var panel := _piece(dish, Models.box(Vector3(12, 7.5, 1.0) * s), Vector3.ZERO, Models.material(Color(0.52, 0.55, 0.5), 0.4, 0.45))
	_trim(panel, Vector3(11, 6.5, 0.3) * s, Vector3(0, 0, -0.6) * s, Color(0.24, 0.26, 0.24), 0.5, 0.4)

## Radar: kabin, kafes kule ve dönen büyük anten ("Dish").
static func _radar(root: Node3D, s: float) -> void:
	var steel := Color(0.44, 0.48, 0.42)
	var cabin := _piece(root, Models.box(Vector3(18, 8, 14) * s), Vector3(-19, 4, 8) * s, Models.material(steel, 0.75, 0.15), 3)
	for x in [-5.0, 0.0, 5.0]:
		_trim(cabin, Vector3(3, 2, 14.4) * s, Vector3(x, 1.0, 0) * s, Color(0.1, 0.14, 0.17), 0.2, 0.6)
	_trim(cabin, Vector3(0.5, 5, 3.6) * s, Vector3(9.2, -1.4, 0) * s, Color(0.14, 0.15, 0.12))
	_trim(cabin, Vector3(19, 0.9, 15) * s, Vector3(0, 4.4, 0) * s, steel.darkened(0.35), 0.6, 0.3)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_piece(root, Models.cylinder(0.6 * s, 0.9 * s, 25.0 * s, 8), Vector3(6.0 + x * 5.5, 12.5, z * 5.5) * s,
				Models.material(steel, 0.6, 0.35), 4, Vector3(z * 0.14, 0, -x * 0.14))
	var deck := _piece(root, Models.box(Vector3(11, 2, 11) * s), Vector3(6, 25.5, 0) * s, Models.material(steel.darkened(0.3), 0.6, 0.35), 4)
	for side in [-5.2, 5.2]:   # korkuluk
		_trim(deck, Vector3(11, 0.35, 0.35) * s, Vector3(0, 3.0, side) * s, Color(0.7, 0.55, 0.1))
		_trim(deck, Vector3(0.35, 0.35, 11) * s, Vector3(side, 3.0, 0) * s, Color(0.7, 0.55, 0.1))
		for x in [-5.2, 0.0, 5.2]:
			_trim(deck, Vector3(0.35, 2.2, 0.35) * s, Vector3(x, 2.0, side) * s, Color(0.7, 0.55, 0.1))
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(6, 33, 0) * s
	dish.set_meta("fall", 3)
	root.add_child(dish)
	var panel := Color(0.74, 0.75, 0.72)
	for i in 5:
		var offset := float(i - 2)
		_piece(dish, Models.box(Vector3(5.6, 12, 0.7) * s), Vector3(offset * 5.4, 0, offset * offset * 0.8) * s,
			Models.material(panel, 0.4, 0.45), 2 if i == 4 else 0, Vector3(0, -offset * 0.22, 0))
	_piece(dish, Models.cylinder(0.45 * s, 0.45 * s, 11.0 * s, 6), Vector3(0, 0, 5.5) * s, Models.material(steel, 0.6, 0.35), 1,
		Vector3(PI / 2.0, 0, 0))
	for i in 3:
		_piece(root, Models.box(Vector3(4.5, 4, 4.5) * s), Vector3(-24.0 + i * 8.0, 2.5, -17.0) * s,
			Models.material(Color(0.2, 0.25, 0.17), 0.9), 1 + i)


## Deniz üssü: karada ambar ve vinç, denize uzanan iskele, iskelenin iki yanında bağlı iki savaş gemisi.
## İskele ve gemiler "Afloat" altındadır; görüntü bu düğümü deniz yüzeyine indirir ve +X denize döner.
static func _naval(root: Node3D, s: float) -> void:
	var wall := Color(0.5, 0.5, 0.46)
	var shed := _piece(root, Models.box(Vector3(26, 10, 22) * s), Vector3(-20, 5, -6) * s, Models.material(wall, 0.85), 4)
	for i in 4:
		_trim(shed, Vector3(4, 7, 22.4) * s, Vector3(-9.0 + i * 6.0, -1.5, 0) * s, Color(0.22, 0.25, 0.27), 0.5, 0.4)
	_trim(shed, Vector3(27, 1.2, 23) * s, Vector3(0, 5.4, 0) * s, Color(0.3, 0.33, 0.35), 0.6, 0.3)
	var yellow := Models.material(Color(0.78, 0.6, 0.12), 0.6, 0.3)
	var crane := _piece(root, Models.box(Vector3(3, 30, 3) * s), Vector3(16, 15, 14) * s, yellow, 3)
	Models.part(crane, Models.box(Vector3(34, 2.2, 2.2) * s), Vector3(12, 14, 0) * s, yellow)
	Models.part(crane, Models.box(Vector3(5, 4, 4) * s), Vector3(-2, 10, 0) * s, Models.material(Color(0.25, 0.25, 0.24), 0.7))
	Models.part(crane, Models.cylinder(0.25 * s, 0.25 * s, 12.0 * s, 4), Vector3(27, 7, 0) * s, Models.material(Color(0.1, 0.1, 0.1), 0.5))
	for i in 4:   # konteyner yığını
		_piece(root, Models.box(Vector3(12, 5, 5) * s), Vector3(-8.0 + (i % 2) * 13.0, 2.5 + (i / 2) * 5.0, 22) * s,
			Models.material([Color(0.55, 0.18, 0.12), Color(0.16, 0.3, 0.45), Color(0.3, 0.4, 0.22), Color(0.6, 0.45, 0.2)][i], 0.8), 1 + i % 3)
	var afloat := Node3D.new()
	afloat.name = "Afloat"
	root.add_child(afloat)
	var concrete := Models.material(Color(0.42, 0.41, 0.38), 0.95)
	Models.part(afloat, Models.box(Vector3(80, 2, 9) * s), Vector3(60, 3, 0) * s, concrete)   # rıhtımdan denize
	for i in 9:   # iskele ayakları
		Models.part(afloat, Models.box(Vector3(1.6, 8, 1.6) * s), Vector3(36.0 + i * 8.0, -1, 3.6 * (1 - 2 * (i % 2))) * s, concrete)
	for side in [-1.0, 1.0]:
		_ship(afloat, s, Vector3(64, 0, side * 12.5) * s, side < 0.0)


static func _ship(parent: Node3D, s: float, at: Vector3, first: bool) -> void:
	var grey := Color(0.46, 0.5, 0.53)
	var ship := Node3D.new()
	ship.position = at
	ship.set_meta("fall", 3 if first else 4)
	parent.add_child(ship)
	var hull := Models.material(grey, 0.6, 0.25)
	Models.part(ship, Models.box(Vector3(42, 5, 9) * s), Vector3(-2, 1.5, 0) * s, hull)
	Models.part(ship, Models.box(Vector3(6.4, 5, 6.4) * s), Vector3(19, 1.5, 0) * s, hull, Vector3(0, PI / 4.0, 0))   # pruva
	Models.part(ship, Models.box(Vector3(43, 1.0, 9.2) * s), Vector3(-2, -0.6, 0) * s, Models.material(Color(0.35, 0.12, 0.1), 0.8))
	Models.part(ship, Models.box(Vector3(46, 0.5, 9.4) * s), Vector3(-1, 4.1, 0) * s, Models.material(grey.darkened(0.3), 0.8))
	var house := _piece(ship, Models.box(Vector3(14, 6, 7) * s), Vector3(0, 7, 0) * s, Models.material(grey.lightened(0.08), 0.6, 0.2), 2)
	_trim(house, Vector3(5, 3, 6.6) * s, Vector3(5, 4.5, 0) * s, grey.lightened(0.08), 0.6, 0.2)
	_trim(house, Vector3(0.4, 1.2, 6.8) * s, Vector3(7.6, 5.0, 0) * s, Color(0.08, 0.1, 0.12), 0.2, 0.6)
	_trim(house, Vector3(0.8, 12, 0.8) * s, Vector3(1, 9, 0) * s, Color(0.3, 0.32, 0.34), 0.5, 0.5)
	_trim(house, Vector3(5, 0.5, 0.5) * s, Vector3(1, 12, 0) * s, Color(0.3, 0.32, 0.34), 0.5, 0.5)
	_trim(house, Vector3(3, 3, 3) * s, Vector3(-5, 4.5, 0) * s, Color(0.85, 0.85, 0.82), 0.5)   # radar kubbesi
	var gun := Models.part(ship, Models.box(Vector3(3.5, 2, 3.5) * s), Vector3(13, 5.2, 0) * s, hull)
	Models.part(gun, Models.cylinder(0.35 * s, 0.35 * s, 6.0 * s, 6), Vector3(3.5, 0.2, 0) * s, hull, Vector3(0, 0, PI / 2.0))
	Models.part(ship, Models.box(Vector3(6, 1.2, 5) * s), Vector3(-12, 4.9, 0) * s, Models.material(grey.darkened(0.15), 0.6))   # dikey atış hücreleri


## Köprü (KURALLAR §65): +X boyunca uzanan üç açıklıklı yol köprüsü; orta açıklıkta çelik kafes. Kök, kıyı
## yüksekliğine konur (görüntü `span_gap`); ayaklar ve kenar ayakları nehir yatağına iner. Açıklıklar yıkılınca çöker.
static func _bridge(root: Node3D, s: float) -> void:
	var concrete := Models.material(Color(0.52, 0.5, 0.46), 0.9)
	var asphalt := Color(0.16, 0.16, 0.17)
	var steel := Color(0.36, 0.4, 0.44)
	for i in 3:
		var x := (i - 1) * 37.0
		var span := _piece(root, Models.box(Vector3(36.8, 2.2, 12) * s), Vector3(x, 2.0, 0) * s, concrete, [3, 2, 4][i])
		_trim(span, Vector3(36.8, 0.3, 9.5) * s, Vector3(0, 1.2, 0) * s, asphalt, 0.95)
		for k in 4:   # orta şerit çizgisi
			_trim(span, Vector3(4, 0.32, 0.4) * s, Vector3(-13.5 + k * 9.0, 1.25, 0) * s, Color(0.9, 0.88, 0.8), 0.8)
		for side in [-1.0, 1.0]:   # korkuluk
			_trim(span, Vector3(36.8, 1.2, 0.5) * s, Vector3(0, 1.9, side * 5.7) * s, Color(0.62, 0.62, 0.6), 0.7, 0.3)
		if i == 1:   # orta açıklıkta kafes kiriş
			for side in [-1.0, 1.0]:
				_trim(span, Vector3(36, 0.9, 0.7) * s, Vector3(0, 8.0, side * 6.2) * s, steel, 0.5, 0.6)
				for k in 7:
					_trim(span, Vector3(0.6, 7.0, 0.6) * s, Vector3(-15.0 + k * 5.0, 4.6, side * 6.2) * s, steel, 0.5, 0.6)
					if k < 6:
						var brace := Models.part(span, Models.box(Vector3(0.5, 8.4, 0.5) * s), Vector3(-12.5 + k * 5.0, 4.6, side * 6.2) * s,
							Models.material(steel, 0.5, 0.6), Vector3(0, 0, 0.6 if k % 2 == 0 else -0.6))
						brace.name = "Brace"
	for x in [-18.5, 18.5]:   # nehir ayakları
		Models.part(root, Models.box(Vector3(4.5, 44, 9) * s), Vector3(x, -20.5, 0) * s, concrete)
		Models.part(root, Models.box(Vector3(6, 1.2, 13) * s), Vector3(x, 0.4, 0) * s, concrete)
	for x in [-57.5, 57.5]:   # kenar ayakları kıyıya gömülür
		Models.part(root, Models.box(Vector3(6, 30, 14) * s), Vector3(x, -14.0, 0) * s, concrete)


## İleri havaalanı: pist, apron ve üç savaş uçağı, kemer çatılı hangar, kule ve yakıt tankları.
static func _airfield(root: Node3D, s: float) -> void:
	var asphalt := Models.material(Color(0.14, 0.14, 0.15), 0.95)
	Models.part(root, Models.box(Vector3(70, 0.5, 11) * s), Vector3(0, 0.85, -18) * s, asphalt)
	for k in 7:
		_trim(root, Vector3(5, 0.55, 0.6) * s, Vector3(-30.0 + k * 10.0, 0.88, -18) * s, Color(0.9, 0.9, 0.85), 0.8)
	Models.part(root, Models.box(Vector3(44, 0.45, 15) * s), Vector3(-10, 0.82, 2) * s, Models.material(Color(0.33, 0.33, 0.31), 0.95))
	Models.part(root, Models.box(Vector3(8, 0.45, 8) * s), Vector3(-26, 0.82, -9) * s, Models.material(Color(0.33, 0.33, 0.31), 0.95))
	for i in 3:
		_jet(root, s, Vector3(-24.0 + i * 12.0, 1.1, 2), 1 + i)
	var wall := Color(0.46, 0.44, 0.38)
	var hangar := _piece(root, Models.box(Vector3(22, 6, 17) * s), Vector3(20, 4, 16) * s, Models.material(wall, 0.85), 4)
	_trim(hangar, Vector3(0.6, 5, 13) * s, Vector3(-11.2, -0.4, 0) * s, Color(0.2, 0.22, 0.24), 0.6, 0.4)
	var roof := _piece(root, Models.cylinder(8.7 * s, 8.7 * s, 22.4 * s, 20), Vector3(20, 7, 16) * s,
		Models.material(Color(0.32, 0.36, 0.34), 0.55, 0.35), 3, Vector3(0, 0, PI / 2.0))
	roof.scale = Vector3(0.6, 1.0, 1.0)
	var tower := _piece(root, Models.box(Vector3(4.5, 12, 4.5) * s), Vector3(28, 7, -4) * s, Models.material(wall.lightened(0.1), 0.85), 2)
	_trim(tower, Vector3(7, 3, 7) * s, Vector3(0, 7.2, 0) * s, Color(0.1, 0.17, 0.22), 0.2, 0.6)
	_trim(tower, Vector3(7.6, 0.6, 7.6) * s, Vector3(0, 9.0, 0) * s, Color(0.3, 0.32, 0.34), 0.6)
	for i in 2:
		var tank := _piece(root, Models.cylinder(3.6 * s, 3.6 * s, 7.0 * s, 16), Vector3(-30.0 + i * 8.0, 4.4, 20) * s,
			Models.material(Color(0.6, 0.6, 0.56), 0.45, 0.45), 2 + i)
		Models.part(tank, Models.cylinder(3.7 * s, 3.7 * s, 0.7 * s, 16), Vector3(0, 2.0, 0) * s, Models.material(Color(0.55, 0.13, 0.08), 0.6))


## Park etmiş savaş uçağı (burun +X).
static func _jet(root: Node3D, s: float, at: Vector3, fall: int) -> void:
	var paint := Models.material(Color(0.4, 0.44, 0.42), 0.55, 0.25)
	var jet := _piece(root, Models.box(Vector3(13, 1.8, 2.0) * s), at * s + Vector3(0, 1.4, 0) * s, paint, fall)
	Models.part(jet, Models.cylinder(0.0, 1.0 * s, 3.2 * s, 10), Vector3(8.0, 0, 0) * s, paint, Vector3(0, 0, -PI / 2.0))
	Models.part(jet, Models.box(Vector3(5.5, 0.35, 11) * s), Vector3(-1.0, -0.2, 0) * s, paint)
	Models.part(jet, Models.box(Vector3(2.6, 0.3, 4.6) * s), Vector3(-5.8, 0.1, 0) * s, paint)
	Models.part(jet, Models.box(Vector3(2.8, 3.2, 0.35) * s), Vector3(-5.4, 2.2, 0) * s, paint)
	Models.part(jet, Models.box(Vector3(2.6, 0.8, 1.2) * s), Vector3(3.6, 1.2, 0) * s, Models.material(Color(0.12, 0.2, 0.26), 0.15, 0.6))


## Konvoy: önde zırhlı araç, arkasında üç kamyon (+X yönünde gider). Her araç ayrı yıkılır.
static func _convoy(root: Node3D, s: float) -> void:
	var olive := Color(0.3, 0.33, 0.2)
	for i in 4:
		var vehicle := Node3D.new()
		vehicle.position = Vector3(18.0 - i * 14.0, 0, 0) * s
		vehicle.set_meta("fall", [3, 1, 2, 4][i])
		root.add_child(vehicle)
		var body := Models.material(olive.darkened(0.05 * i), 0.85)
		if i == 0:
			Models.part(vehicle, Models.box(Vector3(9, 2.6, 4.2) * s), Vector3(0, 2.4, 0) * s, body)
			Models.part(vehicle, Models.box(Vector3(3.6, 1.4, 3) * s), Vector3(-0.6, 4.4, 0) * s, body)
			Models.part(vehicle, Models.cylinder(0.25 * s, 0.25 * s, 5.0 * s, 6), Vector3(2.4, 4.5, 0) * s, body, Vector3(0, 0, PI / 2.0))
		else:
			Models.part(vehicle, Models.box(Vector3(12, 0.8, 3.2) * s), Vector3(0, 1.4, 0) * s, Models.material(Color(0.12, 0.12, 0.11), 0.8))
			Models.part(vehicle, Models.box(Vector3(3.6, 3.2, 3.6) * s), Vector3(4.0, 3.2, 0) * s, body)
			Models.part(vehicle, Models.box(Vector3(0.2, 1.4, 3.2) * s), Vector3(5.85, 3.8, 0) * s, Models.material(Color(0.1, 0.16, 0.2), 0.2, 0.6))
			Models.part(vehicle, Models.box(Vector3(7.8, 3.6, 3.9) * s), Vector3(-2.2, 3.6, 0) * s, Models.material(Color(0.36, 0.38, 0.25), 0.95))
		for x in [3.5, -1.0, -4.0]:
			for side in [-1.0, 1.0]:
				Models.part(vehicle, Models.cylinder(1.05 * s, 1.05 * s, 0.7 * s, 10), Vector3(x, 1.05, side * 1.9) * s,
					Models.material(Color(0.08, 0.08, 0.08), 0.9), Vector3(PI / 2.0, 0, 0))


## Hedefin çevresindeki kışla ("barracks") ve yatakhane ("dormitory"); yalnızca görüntü (KURALLAR §58).
## m: metre başına birim (model_scale). Taban ölçüleri camp_layout.gd › FOOTPRINT ile aynıdır.
## Kapı +Z yüzündedir; zemin y = 0. Hasar görmez.
static func camp_building(kind: String, m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Camp_" + kind
	var dark := Color(0.1, 0.13, 0.16)
	var door := Color(0.24, 0.17, 0.11)
	if kind == "dormitory":
		var wall := Color(0.62, 0.58, 0.5)
		Models.part(root, Models.box(Vector3(13, 6, 6) * m), Vector3(0, 3, 0) * m, Models.material(wall, 0.9))
		Models.part(root, Models.box(Vector3(13.1, 0.25, 6.1) * m), Vector3(0, 3, 0) * m, Models.material(wall.darkened(0.2), 0.9))
		Models.part(root, Models.box(Vector3(13.3, 0.5, 6.3) * m), Vector3(0, 6.2, 0) * m, Models.material(wall.darkened(0.35), 0.9))
		for row in [1.6, 4.6]:
			for i in 5:
				if row < 3.0 and i == 2:
					continue   # kapı
				Models.part(root, Models.box(Vector3(1.2, 1.1, 6.1) * m), Vector3(-5.0 + i * 2.5, row, 0) * m,
					Models.material(dark, 0.2, 0.6))
		Models.part(root, Models.box(Vector3(1.4, 2.2, 0.12) * m), Vector3(0, 1.1, 3.02) * m, Models.material(door, 0.8))
		Models.part(root, Models.box(Vector3(2.4, 0.15, 1.2) * m), Vector3(0, 2.6, 3.6) * m, Models.material(wall.darkened(0.35), 0.9))
		Models.part(root, Models.cylinder(0.65 * m, 0.65 * m, 1.3 * m, 12), Vector3(-4.0, 7.1, -1.2) * m,
			Models.material(Color(0.7, 0.71, 0.7), 0.5, 0.3))
		for x in [2.0, 4.0]:   # klima üniteleri
			Models.part(root, Models.box(Vector3(1.0, 0.6, 0.8) * m), Vector3(x, 6.75, -1.5) * m, Models.material(Color(0.78, 0.78, 0.75), 0.6))
	else:
		var wall := Color(0.5, 0.49, 0.36)
		Models.part(root, Models.box(Vector3(16, 3, 5.6) * m), Vector3(0, 1.5, 0) * m, Models.material(wall, 0.9))
		Models.part(root, Models.box(Vector3(16.1, 0.4, 5.7) * m), Vector3(0, 0.2, 0) * m, Models.material(wall.darkened(0.3), 0.95))
		var roof := PrismMesh.new()   # beşik çatı: üçgen kesit, uzun kenar boyunca
		roof.size = Vector3(6.4, 1.7, 16.6) * m
		Models.part(root, roof, Vector3(0, 3.85, 0) * m, Models.material(Color(0.42, 0.2, 0.15), 0.75), Vector3(0, PI / 2.0, 0))
		for i in 6:
			Models.part(root, Models.box(Vector3(1.1, 1.0, 5.7) * m), Vector3(-6.5 + i * 2.6, 1.8, 0) * m,
				Models.material(dark, 0.2, 0.6))
		Models.part(root, Models.box(Vector3(1.2, 2.1, 0.12) * m), Vector3(0, 1.05, 2.82) * m, Models.material(door, 0.8))
		Models.part(root, Models.box(Vector3(2.2, 0.12, 1.0) * m), Vector3(0, 2.5, 3.2) * m, Models.material(wall.darkened(0.35), 0.9))
		Models.part(root, Models.box(Vector3(2.0, 0.25, 0.8) * m), Vector3(0, 0.12, 3.2) * m, Models.material(Color(0.4, 0.39, 0.35), 0.95))
		Models.part(root, Models.box(Vector3(0.6, 1.5, 0.6) * m), Vector3(5.0, 4.3, -1.2) * m, Models.material(Color(0.36, 0.3, 0.26), 0.9))
	return root
