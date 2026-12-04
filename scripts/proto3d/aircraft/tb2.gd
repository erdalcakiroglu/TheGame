extends RefCounted
## Bayraktar TB2 görünümü: kanat 12 m, boy 6,5 m; çift kuyruk kirişi, ters V kuyruk, itici pervane.

const Kit := preload("res://scripts/proto3d/aircraft/kit.gd")
const Models := preload("res://scripts/proto3d/models.gd")

const FUSELAGE := [
	[-2.90, 0.015, 0.015, 0.015, -0.04], [-2.80, 0.15, 0.12, 0.12, -0.04], [-2.55, 0.27, 0.24, 0.21, -0.02],
	[-2.05, 0.37, 0.38, 0.29, 0.01], [-1.35, 0.42, 0.46, 0.33, 0.03], [-0.55, 0.50, 0.40, 0.35, 0.03],
	[0.35, 0.50, 0.37, 0.33, 0.04], [1.15, 0.36, 0.30, 0.26, 0.05], [1.75, 0.20, 0.19, 0.18, 0.05],
	[1.95, 0.13, 0.13, 0.13, 0.05],
]
const WING := [
	[0.25, -0.72, 1.55, 0.17, 0.17], [0.55, -0.50, 1.20, 0.19, 0.15], [1.15, -0.40, 0.98, 0.21, 0.14],
	[3.40, -0.30, 0.78, 0.27, 0.13], [5.65, -0.19, 0.52, 0.34, 0.12], [5.90, -0.13, 0.40, 0.35, 0.11],
	[6.00, 0.00, 0.17, 0.355, 0.08],
]


static func build(title: String) -> Node3D:
	var root := Kit.root(1.09)
	var skin := Kit.skin(Color(0.60, 0.63, 0.66))
	var light := Kit.skin(Color(0.68, 0.70, 0.72))
	var dark := Kit.dark()
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.02, -1.3, 0.17, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, skin)
		Kit.add(root, Kit.tube([[Vector3(side * 1.15, 0.17, -0.25), 0.02], [Vector3(side * 1.15, 0.17, 0.0), 0.095],
			[Vector3(side * 1.15, 0.18, 0.9), 0.105], [Vector3(side * 1.15, 0.2, 2.6), 0.07],
			[Vector3(side * 1.15, 0.2, 3.42), 0.06], [Vector3(side * 1.15, 0.2, 3.55), 0.015]]), light)
		# Ters V kuyruk: iki kirişten yukarıda ortada birleşir.
		var foot := Vector3(side * 1.17, 0.19, 2.86)
		var apex := Vector3(0, 1.12, 3.08)
		Kit.fin(root, [[foot, 0.66, 0.09], [foot.lerp(apex, 0.5), 0.54, 0.09], [apex, 0.42, 0.09]], skin)
		for x in [1.75, 2.45]:
			Kit.munition(root, Vector3(side * x, -0.1, 0.0), 0.2, light)
		# Gövde yanı hava girişi
		Kit.add(root, Kit.tube([[Vector3(side * 0.44, -0.06, 0.22), 0.09], [Vector3(side * 0.47, -0.06, 0.55), 0.10],
			[Vector3(side * 0.34, -0.05, 1.15), 0.02]]), skin)
		Models.part(root, Kit.disc(0.075), Vector3(side * 0.44, -0.06, 0.215), dark, Vector3(PI / 2.0, 0, 0))
	Kit.lamps(root, Vector3(5.99, 0.355, 0.05))
	Kit.turret(root, Vector3(0, -0.50, -1.95), 0.23, Color(0.16, 0.17, 0.19))
	for z in [-0.9, 0.7]:
		Models.part(root, Models.box(Vector3(0.02, 0.2, 0.13)), Vector3(0, 0.5, z), dark, Vector3(-0.25, 0, 0))
	Kit.ball(root, Vector3(0, 0.45, -1.4), 0.09, light)
	var probe := Models.part(root, Models.cylinder(0.008, 0.012, 0.35, 6), Vector3(0.17, -0.02, -2.9), Kit.metal(),
		Vector3(PI / 2.0, 0, 0))
	probe.name = "Probe"
	Kit.propeller(root, Vector3(0, 0.05, 2.07), 0.78, 2, true, Kit.metal())
	Kit.gear(root, [[Vector3(0, -0.25, -1.45), Vector3(0, -0.92, -1.55)], [Vector3(-0.35, -0.18, 0.35), Vector3(-0.85, -0.92, 0.4)],
		[Vector3(0.35, -0.18, 0.35), Vector3(0.85, -0.92, 0.4)]], 0.17)
	return root
