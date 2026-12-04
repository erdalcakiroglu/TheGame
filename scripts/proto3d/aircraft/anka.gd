extends RefCounted
## TUSAŞ ANKA görünümü: kanat 17,5 m, boy 8,6 m; iri kubbeli burun, yukarı V kuyruk, itici pervane.

const Kit := preload("res://scripts/proto3d/aircraft/kit.gd")
const Models := preload("res://scripts/proto3d/models.gd")

const FUSELAGE := [
	[-4.30, 0.02, 0.02, 0.02, -0.10], [-4.18, 0.22, 0.20, 0.17, -0.09], [-3.85, 0.38, 0.52, 0.28, -0.06],
	[-3.25, 0.46, 0.86, 0.34, -0.03], [-2.55, 0.47, 0.82, 0.37, 0.0], [-1.80, 0.43, 0.52, 0.38, 0.0],
	[-1.00, 0.41, 0.42, 0.38, 0.0], [1.00, 0.40, 0.40, 0.38, 0.0], [2.50, 0.37, 0.40, 0.34, 0.02],
	[3.40, 0.33, 0.36, 0.30, 0.04], [3.82, 0.20, 0.22, 0.20, 0.05],
]
const WING := [
	[0.30, -0.55, 1.40, 0.17, 0.17], [1.30, -0.35, 1.08, 0.30, 0.14], [3.90, -0.18, 0.88, 0.18, 0.13],
	[8.50, 0.12, 0.48, 0.05, 0.12], [8.75, 0.22, 0.30, 0.04, 0.09],
]


static func build(title: String) -> Node3D:
	var root := Kit.root(1.32)
	var skin := Kit.skin(Color(0.46, 0.52, 0.57))
	var dark := Kit.dark()
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.02, -2.0, 0.2, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, skin)
		var foot := Vector3(side * 0.22, 0.28, 2.25)
		var tip := Vector3(side * 1.75, 1.92, 3.05)
		Kit.fin(root, [[foot, 1.05, 0.09], [foot.lerp(tip, 0.5), 0.84, 0.09], [tip, 0.62, 0.09]], skin)
		for x in [2.1, 3.0]:
			Kit.munition(root, Vector3(side * x, -0.14, 0.05), 0.3, skin)
	Kit.lamps(root, Vector3(8.74, 0.04, 0.3))
	Kit.turret(root, Vector3(0, -0.52, -3.6), 0.27, Color(0.42, 0.47, 0.51))
	# Arka alttaki radar kubbesi, soğutma girişi ve sırt çıkıntısı
	Models.part(root, Models.box(Vector3(0.12, 0.34, 0.4)), Vector3(0, -0.45, 2.2), skin)
	Kit.add(root, Kit.tube([[Vector3(0, -0.72, 1.72), 0.03], [Vector3(0, -0.72, 1.95), 0.17], [Vector3(0, -0.72, 2.5), 0.19],
		[Vector3(0, -0.70, 2.9), 0.04]]), skin)
	Kit.add(root, Kit.tube([[Vector3(0, -0.30, 2.75), 0.10], [Vector3(0, -0.33, 3.3), 0.17], [Vector3(0, -0.22, 3.75), 0.06]]), skin)
	Kit.add(root, Kit.tube([[Vector3(0, 0.46, 1.85), 0.03], [Vector3(0, 0.48, 2.1), 0.15], [Vector3(0, 0.44, 3.0), 0.12],
		[Vector3(0, 0.34, 3.5), 0.03]]), skin)
	Models.part(root, Models.cylinder(0.09, 0.11, 0.24), Vector3(0, 0.52, -1.35), skin)
	for z in [-0.9, 0.9]:
		Models.part(root, Models.box(Vector3(0.025, 0.28, 0.16)), Vector3(0, -0.5, z), dark, Vector3(0.25, 0, 0))
	var probe := Models.part(root, Models.cylinder(0.012, 0.02, 0.85, 8), Vector3(0.12, -0.12, -4.55), Kit.metal(),
		Vector3(PI / 2.0, 0, 0))
	probe.name = "Probe"
	Kit.propeller(root, Vector3(0, 0.05, 3.96), 0.95, 3, true, dark)
	Kit.gear(root, [[Vector3(0, -0.3, -2.9), Vector3(0, -1.12, -3.0)], [Vector3(-0.3, -0.25, 0.3), Vector3(-1.2, -1.12, 0.4)],
		[Vector3(0.3, -0.25, 0.3), Vector3(1.2, -1.12, 0.4)]], 0.2)
	return root
