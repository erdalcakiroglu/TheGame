extends RefCounted
## TUSAŞ AKSUNGUR görünümü: kanat 24,2 m, boy 12,5 m, yükseklik 3,1 m; iki PD-170 motor kanat üstündeki motor
## yuvalarında, çekici üç palli pervaneler; motor yuvalarından arkaya uzanan iki kuyruk kirişi, uçlarında dik
## kuyruklar ve aralarında yatay kuyruk; burun altında elektro-optik küre. Kaynak: TUSAŞ ürün sayfası ve broşürü,
## kullanıcının fotoğrafları (yalnızca ölçü ve biçim).
## Şimdilik kod çizimidir; Blender modeli (2.0 AKSUNGUR-1) gelince gövde modelden kurulacak.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const GROUND := 1.50                # gövde merkezinden tekerlek altına
const ENGINE_X := 2.10              # motor yuvası ve kuyruk kirişi ekseni
const BOOM_END := 5.70
## Gövde kesitleri: [z, yarı genişlik, üst, alt, merkez yüksekliği]; burnun üstü SATCOM kamburu ile şişkin.
const FUSELAGE := [
	[-6.20, 0.02, 0.02, 0.02, -0.05], [-6.00, 0.30, 0.30, 0.25, -0.04], [-5.40, 0.52, 0.62, 0.42, 0.0],
	[-4.40, 0.60, 0.80, 0.50, 0.02], [-3.00, 0.62, 0.70, 0.55, 0.0], [-1.00, 0.60, 0.62, 0.55, 0.0],
	[1.00, 0.50, 0.50, 0.46, 0.05], [2.40, 0.30, 0.32, 0.28, 0.15], [3.10, 0.05, 0.06, 0.05, 0.22],
]
## Düz, uzun kanat: [x, hücum kenarı z, veter, yükseklik, kalınlık oranı]
const WING := [
	[0.50, -1.20, 1.75, 0.45, 0.15], [2.10, -1.15, 1.65, 0.47, 0.15], [6.00, -0.95, 1.25, 0.52, 0.13],
	[12.10, -0.55, 0.62, 0.62, 0.11],
]
## Kirişler arasındaki yatay kuyruk (ortadan kiriş eksenine)
const TAILPLANE := [[0.0, 4.95, 0.85, 0.42, 0.09], [ENGINE_X + 0.10, 4.95, 0.80, 0.42, 0.09]]


static func build(title: String) -> Node3D:
	return _build_code(title)


static func _build_code(title: String) -> Node3D:
	var root := Kit.root(GROUND)
	var skin := Kit.skin(Color(0.62, 0.65, 0.68))   # açık gri (fotoğraflar)
	var dark := Kit.dark()
	var metal := Kit.metal()
	var edge := Kit.skin(Color(0.05, 0.055, 0.065))
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.08, -3.4, 0.26, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, skin, edge)
		Kit.wing(root, TAILPLANE, side, skin, edge)
		var x: float = side * ENGINE_X
		# Motor yuvası: önde çekici pervane, arkası kuyruk kirişine incelir
		Kit.add(root, Kit.tube([[Vector3(x, 0.30, -2.30), 0.20], [Vector3(x, 0.30, -2.05), 0.34], [Vector3(x, 0.32, -1.00), 0.38],
			[Vector3(x, 0.36, 0.40), 0.26], [Vector3(x, 0.40, 1.20), 0.17]], 18), skin)
		Kit.add(root, Kit.tube([[Vector3(x, 0.40, 1.10), 0.17], [Vector3(x, 0.42, 3.50), 0.14], [Vector3(x, 0.44, BOOM_END), 0.10]], 12), skin)
		Kit.add(root, Kit.tube([[Vector3(x + side * 0.28, 0.12, -0.80), 0.08], [Vector3(x + side * 0.34, 0.10, -0.30), 0.07]]), metal)
		Kit.propeller(root, Vector3(x, 0.30, -2.42), 1.0, 3, false, metal, "Propeller" if side < 0 else "Propeller2")
		# Dik kuyruk kirişin ucunda
		Kit.fin(root, [[Vector3(x, 0.48, 4.60), 1.20, 0.09], [Vector3(x, 1.25, 4.95), 0.95, 0.09], [Vector3(x, 2.05, 5.30), 0.70, 0.08]],
			skin, edge)
		for spot in [3.4, 4.7, 6.0]:   # kanat altında üçer istasyon
			Kit.munition(root, Vector3(side * spot, 0.30, -0.45), 0.40, skin, 1.2)
	Kit.lamps(root, Vector3(12.1, 0.62, -0.40))
	Kit.turret(root, Vector3(0, -0.62, -4.60), 0.27, Color(0.48, 0.50, 0.53))
	Kit.ball(root, Vector3(0, 0.80, -2.6), 0.14, skin)   # sırttaki anten kubbesi
	Models.part(root, Models.box(Vector3(0.025, 0.26, 0.18)), Vector3(0, 0.64, -0.6), dark, Vector3(-0.25, 0, 0))
	Kit.gear(root, [[Vector3(0, -0.40, -4.20), Vector3(0, -1.20, -4.30)],
		[Vector3(-ENGINE_X, 0.0, 0.10), Vector3(-ENGINE_X, -1.20, 0.20)], [Vector3(ENGINE_X, 0.0, 0.10), Vector3(ENGINE_X, -1.20, 0.20)]], 0.30)
	return root
