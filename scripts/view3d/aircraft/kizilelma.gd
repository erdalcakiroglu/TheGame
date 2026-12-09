extends RefCounted
## Bayraktar Kızılelma görünümü: kanat 10 m, boy 14,5 m, yükseklik 3,5 m; kenar çizgili gövde, ön kanatçık,
## çekik kanat, dışa eğik çift dikey kuyruk, yan hava girişleri, tek jet çıkışı (art yakıcısız).
## Gövde, tools/blender/kizilelma_model.py ile üretilen modelden gelir (2.0 KIZILELMA); model yoksa eski kod
## çizimi kullanılır. Mühimmat istasyonları, seyir ışıkları, jet izi ve kuyruk yazısı koddan eklenir.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/kizilelma.glb"
const MODEL_GROUND := 1.75          # kanat düzleminden tekerlek altına (kizilelma_model.py GROUND)
const NOZZLE_RADIUS := 0.36
const LAMP_TIP := Vector3(5.02, -0.07, 3.0)   # kanat ucunda, hücum kenarına yakın
const STORE_SIZE := 1.5
# Kuyruk yazısı: dikey kuyruğun dış yüzünde (modeldeki FIN_ROOT, FIN_CANT, FIN satırlarıyla aynı yer).
const FIN_ROOT := Vector2(1.14, 0.20)
const FIN_CANT := 30.0
const FIN_TEXT := Vector3(0.80, 6.05, 0.035)   # kökten uzaklık, z, yüzeyden çıkış


static func build(title: String) -> Node3D:
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.36, 0.37, 0.39))
	var materials := {
		"skin": skin,
		"skin_dark": _paint(Color(0.27, 0.28, 0.30)),
		"dark": Kit.dark(),
		"nozzle": Models.material(Color(0.10, 0.10, 0.11), 0.5, 0.45),
		"metal": Models.material(Color(0.55, 0.56, 0.58), 0.38, 0.65),
		"rubber": Models.material(Color(0.03, 0.03, 0.035), 0.85, 0.0),
		"glass": Models.material(Color(0.03, 0.06, 0.08), 0.05, 0.9),
		"red": Models.material(Color(0.72, 0.06, 0.07), 0.5, 0.0),
		"white": Models.material(Color(0.93, 0.93, 0.92), 0.5, 0.0),
	}
	var model: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
	model.name = "Model"
	root.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) if mesh.mesh.get_surface_count() > 0 else null
		mesh.material_override = materials.get(source.resource_name if source != null else "", skin)
	# Sahne iniş takımını gövdenin doğrudan çocuğu olarak arar.
	var gear := model.get_node("Gear")
	for node in [gear] + gear.find_children("*", "", true, false):
		node.owner = null
	model.remove_child(gear)
	root.add_child(gear)
	for side in [-1.0, 1.0]:
		var up := Vector3(side * sin(deg_to_rad(FIN_CANT)), cos(deg_to_rad(FIN_CANT)), 0)
		var right := Vector3(0, 0, -side)
		var outward := right.cross(up)
		var at := Vector3(side * FIN_ROOT.x, FIN_ROOT.y, FIN_TEXT.y) + up * FIN_TEXT.x + outward * FIN_TEXT.z
		Kit.lettering(root, title.trim_prefix("BAYRAKTAR "), at, right, up, 0.2, Color(0.70, 0.72, 0.75))
	# Kanat altı istasyonları: pilon modelde; istasyonun kendi askısı gizlenir.
	var index := 0
	while model.has_node("Station%d" % index):
		var at: Vector3 = (model.get_node("Station%d" % index) as Node3D).position
		Kit.munition(root, at, 0.24, materials["skin_dark"], STORE_SIZE)
		var station: Node3D = root.get_child(root.get_child_count() - 1)
		station.get_child(0).visible = false
		index += 1
	Kit.lamps(root, LAMP_TIP)
	var nozzle: Vector3 = (model.get_node("NozzleEnd") as Node3D).position
	Kit.exhaust(root, nozzle, NOZZLE_RADIUS, false)   # art yakıcı yok: fotoğraflarda alev görünmez
	return root


## Kızılelma boyası: orta koyu gri, yarı mat (fotoğraflarda hafif parlar), seyrek panel çizgisi, ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.matte(color)
	paint.set_shader_parameter("roughness", 0.55)
	paint.set_shader_parameter("specular", 0.30)
	paint.set_shader_parameter("panel_size", Vector2(1.8, 1.2))
	paint.set_shader_parameter("line_dark", 0.14)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint

## Gövde kesitinin köşeleri (yan kenarlar keskin)
const SHAPE := [Vector2(1, 0), Vector2(0.56, 0.60), Vector2(0.26, 0.96), Vector2(-0.26, 0.96), Vector2(-0.56, 0.60),
	Vector2(-1, 0), Vector2(-0.60, -0.78), Vector2(-0.30, -1), Vector2(0.30, -1), Vector2(0.60, -0.78)]
const BODY := [
	[-7.25, 0.02, 0.02, 0.02, -0.05], [-6.20, 0.40, 0.34, 0.30, -0.03], [-4.80, 0.74, 0.62, 0.50, 0.02],
	[-3.60, 0.92, 0.74, 0.60, 0.03], [-2.00, 1.12, 0.72, 0.64, 0.0], [0.50, 1.32, 0.64, 0.62, 0.0],
	[3.50, 1.14, 0.56, 0.55, 0.0], [5.50, 0.78, 0.50, 0.46, 0.0], [6.60, 0.52, 0.42, 0.40, 0.0],
]
const CANARD := [[0.95, -2.85, 1.35, 0.14, 0.05], [2.55, -1.70, 0.38, 0.20, 0.04]]
const WING := [[1.05, -0.90, 4.90, 0.0, 0.06], [2.60, 0.62, 3.38, -0.03, 0.05], [5.00, 2.75, 1.20, -0.07, 0.04]]


## Blender modeli bulunamazsa kullanılan eski kod çizimi.
static func _build_code(title: String) -> Node3D:
	var root := Kit.root(1.50)
	var skin := Kit.matte(Color(0.13, 0.14, 0.16))
	var panel := Kit.matte(Color(0.17, 0.18, 0.20))
	var dark := Kit.dark()
	var metal := Kit.metal()
	Kit.add(root, Kit.faceted(BODY, SHAPE), skin)
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, panel)
		Kit.wing(root, CANARD, side, panel)
		Kit.fin(root, [[Vector3(side * 0.72, 0.40, 3.35), 2.65, 0.05], [Vector3(side * 1.55, 2.02, 5.30), 1.05, 0.05]], panel)
		# Kuyruğun dış yüzüne isim
		var up := Vector3(side * 0.83, 1.62, 0).normalized()
		var right := Vector3(0, 0, -side)
		var outward := right.cross(up)
		var lead := Vector3(side * 0.72, 0.40, 3.35).lerp(Vector3(side * 1.55, 2.02, 5.30), 0.38)
		Kit.lettering(root, title.trim_prefix("BAYRAKTAR "), lead + Vector3(0, 0, 1.12) + outward * 0.065, right, up, 0.2,
			Color(0.66, 0.68, 0.72))
		# Yan hava girişi
		var intake: Array = []
		for s in [[-3.15, 0.86, 1.34, 0.34, -0.42], [-1.6, 0.86, 1.46, 0.36, -0.46], [0.6, 0.80, 1.36, 0.28, -0.40]]:
			intake.append(PackedVector3Array([Vector3(side * s[1], s[3], s[0]), Vector3(side * s[2], s[3] - 0.16, s[0] + 0.25),
				Vector3(side * (s[2] - 0.22), s[4], s[0]), Vector3(side * s[1], s[4], s[0])]))
		Kit.add(root, Kit.loft(intake, true), skin)
		var mouth: Array = []
		for z in [-3.17, -3.14]:
			mouth.append(PackedVector3Array([Vector3(side * 0.92, 0.26, z), Vector3(side * 1.25, 0.13, z + 0.22),
				Vector3(side * 1.08, -0.35, z), Vector3(side * 0.92, -0.35, z)]))
		Kit.add(root, Kit.loft(mouth, true), dark)
		for spot in [[2.5, 1.9], [3.6, 2.5]]:
			Kit.munition(root, Vector3(side * spot[0], -0.38, spot[1]), 0.24, panel, 1.5)
	Kit.lamps(root, Vector3(4.98, -0.07, 3.2))
	# Jet çıkışı
	Kit.add(root, Kit.tube([[Vector3(0, 0, 6.45), 0.46], [Vector3(0, 0, 6.9), 0.44], [Vector3(0, 0, 7.25), 0.36]], 20), metal)
	Models.part(root, Kit.disc(0.33), Vector3(0, 0, 7.255), dark, Vector3(PI / 2.0, 0, 0))
	Kit.exhaust(root, Vector3(0, 0, 7.265), 0.23)
	# Sırt kubbesi ve burun altı sensör
	Kit.add(root, Kit.tube([[Vector3(0, 0.66, -4.6), 0.02], [Vector3(0, 0.70, -3.9), 0.22], [Vector3(0, 0.64, -2.4), 0.18],
		[Vector3(0, 0.56, -1.2), 0.03]]), skin)
	Kit.ball(root, Vector3(0, -0.52, -4.6), 0.19, Models.material(Color(0.05, 0.08, 0.1), 0.08, 0.8))
	var probe := Models.part(root, Models.cylinder(0.015, 0.025, 0.9, 8), Vector3(0, -0.05, -7.6), metal, Vector3(PI / 2.0, 0, 0))
	probe.name = "Probe"
	Kit.gear(root, [[Vector3(0, -0.45, -4.2), Vector3(0, -1.28, -4.3)], [Vector3(-0.8, -0.45, 1.0), Vector3(-1.35, -1.28, 1.05)],
		[Vector3(0.8, -0.45, 1.0), Vector3(1.35, -1.28, 1.05)]], 0.22)
	return root
