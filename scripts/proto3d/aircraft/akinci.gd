extends RefCounted
## Bayraktar Akıncı görünümü: kanat 20 m, boy 12,2 m; iki turboprop, tek dik kuyruk, alçak yatay kuyruk.

const Kit := preload("res://scripts/proto3d/aircraft/kit.gd")
const Models := preload("res://scripts/proto3d/models.gd")

const FUSELAGE := [
	[-6.10, 0.02, 0.02, 0.02, -0.05], [-5.90, 0.28, 0.23, 0.22, -0.04], [-5.30, 0.52, 0.45, 0.40, -0.02],
	[-4.20, 0.66, 0.66, 0.52, 0.0], [-2.50, 0.70, 0.76, 0.58, 0.02], [-0.50, 0.68, 0.66, 0.60, 0.02],
	[1.50, 0.53, 0.50, 0.48, 0.07], [3.20, 0.32, 0.34, 0.30, 0.22], [4.50, 0.22, 0.28, 0.22, 0.38],
	[5.40, 0.14, 0.22, 0.14, 0.52], [5.90, 0.03, 0.06, 0.04, 0.58],
]
## Martı biçimli kanat, yukarı kıvrık uç
const WING := [
	[0.45, -1.15, 2.15, 0.50, 0.15], [2.40, -0.90, 1.65, 0.68, 0.13], [5.00, -0.66, 1.28, 0.52, 0.12],
	[9.10, -0.18, 0.74, 0.55, 0.11], [9.65, 0.02, 0.55, 0.70, 0.10], [10.0, 0.36, 0.24, 1.06, 0.08],
]
const TAILPLANE := [[0.15, 4.45, 1.20, 0.38, 0.10], [1.60, 4.95, 0.86, 0.28, 0.09], [2.95, 5.45, 0.55, 0.17, 0.08]]


static func build(title: String) -> Node3D:
	var root := Kit.root(1.61)
	var skin := Kit.skin(Color(0.55, 0.57, 0.59))
	var dark := Kit.dark()
	var metal := Kit.metal()
	var edge := Kit.skin(Color(0.05, 0.055, 0.065))
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.08, -3.5, 0.24, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, skin, edge)
		Kit.wing(root, TAILPLANE, side, skin, edge)
		# Motor yuvası, hava girişi, egzoz ve beş palli çekici pervane
		var x: float = side * 2.4
		Kit.add(root, Kit.tube([[Vector3(x, 0.40, -2.18), 0.24], [Vector3(x, 0.40, -1.95), 0.37], [Vector3(x, 0.40, -1.1), 0.40],
			[Vector3(x, 0.45, 0.2), 0.32], [Vector3(x, 0.55, 1.15), 0.05]], 20), skin)
		Kit.add(root, Kit.tube([[Vector3(x, 0.07, -1.9), 0.13], [Vector3(x, 0.05, -1.4), 0.16], [Vector3(x, 0.20, -0.6), 0.04]]), skin)
		Models.part(root, Kit.disc(0.11), Vector3(x, 0.07, -1.91), dark, Vector3(PI / 2.0, 0, 0))
		Kit.add(root, Kit.tube([[Vector3(x + side * 0.3, 0.30, -0.75), 0.12], [Vector3(x + side * 0.42, 0.24, -0.25), 0.11]]), metal)
		Kit.propeller(root, Vector3(x, 0.40, -2.36), 1.15, 5, false, metal, "Propeller" if side < 0 else "Propeller2")
		for spot in [[1.35, 1.35], [3.7, 1.5], [5.0, 1.35]]:   # [kanat boyunca yer, büyüklük]
			Kit.munition(root, Vector3(side * spot[0], -0.02, -0.15), 0.46, skin, spot[1])
	Kit.lamps(root, Vector3(10.0, 1.06, 0.5))
	# Dik kuyruk: gövdeden yukarı süzülür
	Kit.fin(root, [[Vector3(0, 0.55, 3.55), 2.25, 0.08], [Vector3(0, 1.05, 4.40), 1.45, 0.09], [Vector3(0, 2.52, 5.08), 0.95, 0.09]],
		skin, edge)
	for y in [1.25, 1.75, 2.28]:   # kuyruktaki küçük kaplamalar
		var z: float = 4.95 + (y - 1.05) * 0.46
		for side in [-1.0, 1.0]:
			Kit.add(root, Kit.tube([[Vector3(side * 0.09, y, z - 0.24), 0.01], [Vector3(side * 0.1, y, z), 0.05],
				[Vector3(side * 0.09, y, z + 0.27), 0.01]], 8), skin)
	# Arka alttaki radar kubbesi
	Models.part(root, Models.box(Vector3(0.14, 0.4, 0.5)), Vector3(0, -0.02, 3.75), skin)
	Kit.add(root, Kit.tube([[Vector3(0, -0.32, 3.25), 0.04], [Vector3(0, -0.32, 3.5), 0.23], [Vector3(0, -0.32, 4.0), 0.21],
		[Vector3(0, -0.28, 4.45), 0.05]]), skin)
	Kit.turret(root, Vector3(0, -0.86, 0.75), 0.30, Color(0.45, 0.47, 0.50))
	Kit.ball(root, Vector3(0, 0.78, -3.4), 0.13, skin)
	for z in [-1.8, 2.2]:
		Models.part(root, Models.box(Vector3(0.025, 0.28, 0.18)), Vector3(0, 0.82 if z < 0 else 0.66, z), dark, Vector3(-0.25, 0, 0))
	var probe := Models.part(root, Models.cylinder(0.012, 0.018, 0.5, 8), Vector3(0, 2.62, 4.85), metal, Vector3(PI / 2.0, 0, 0))
	probe.name = "Probe"
	Kit.gear(root, [[Vector3(0, -0.4, -4.25), Vector3(0, -1.35, -4.35)], [Vector3(-0.55, -0.35, 0.0), Vector3(-1.5, -1.35, 0.1)],
		[Vector3(0.55, -0.35, 0.0), Vector3(1.5, -1.35, 0.1)]], 0.26)
	return root
