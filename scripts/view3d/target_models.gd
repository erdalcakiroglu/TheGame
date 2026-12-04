extends RefCounted
## Yer hedeflerinin kodla üretilen 3D modelleri (depo, komuta tesisi, radar) ve hasar görünümü.
## Hasar renk dışında biçimle de anlaşılır: parçalar yıkılır, moloz ve yanık izi çıkar (KURALLAR §42).

const Models := preload("res://scripts/view3d/models.gd")

const CHAR := Color(0.09, 0.07, 0.055)


## size: katalogdaki görsel boyut (yarı genişlik). Yıkılacak parçalar "fall" etiketi taşır (hasar sırası 1–4).
static func build(shape: String, size: float) -> Node3D:
	var root := Node3D.new()
	var s := size / 36.0
	var concrete := Models.material(Color(0.27, 0.26, 0.22), 0.95)
	# Temel zemine gömülür: eğimli arazide havada kalmaz.
	if shape != "air_defense":   # savunma bir araçtır: devriye gezer, beton zemini yoktur
		Models.part(root, Models.box(Vector3(size * 2.0, 16, size * 1.7)), Vector3(0, -7.2, 0), concrete)
	match shape:
		"air_defense":
			_air_defense(root, s)
		"command":
			_command(root, s)
		"radar":
			_radar(root, s)
		_:
			_depot(root, s)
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
	for node in root.find_children("*", "Node3D", true, false):
		node.set_meta("rest", node.transform)
		if node is MeshInstance3D:
			node.set_meta("color", node.material_override.albedo_color)
	apply_state(root, 0)
	return root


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
	root.get_node("Scorch").visible = index >= 1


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
