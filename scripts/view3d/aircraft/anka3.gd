extends RefCounted
## TUSAŞ ANKA-3 görünümü: kanat 13,1 m, boy 8,9 m, yükseklik 2,5 m; kuyruksuz uçan kanat, sırtta hava girişi, jet.
## Gövde, tools/blender/anka3_model.py ile üretilen modelden gelir (2.0 ANKA3); model yoksa eski kod çizimi kullanılır.
## Elevon, teker, ışık ve katlanır iniş takımı hareketi yalnızca Blender modelinde vardır.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/anka3.glb"
const MODEL_GROUND := 1.74             # gövde merkezinden tekerlek altına (anka3_model.py GROUND)
const NOZZLE_END := Vector3(0, 0.31, 4.194)
const NOZZLE_RADIUS := 0.174
# Hareket (ANKA3-3): elevonlar menteşe ekseninde, tekerler dingilde döner; takım kalkıştan sonra katlanır.
# Sahne (aircraft_view.gd) bunları gövdenin "controls", "wheels", "lights", "retract" bilgilerinden okur.
const ELEVONS := {"ElevonInL": -1.0, "ElevonInR": 1.0, "ElevonOutL": -1.0, "ElevonOutR": 1.0}   # ad → taraf
const WHEELS := ["NoseL", "NoseR", "MainL", "MainR"]
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucunda beyaz çakar (modeldeki nokta)
const BEACONS := ["BeaconTop", "BeaconBelly"]  # sırt ve karında kırmızı döner ışık
# Katlanır takım: menteşe adı ("<ad>HingeA" → "<ad>HingeB") → [parçalar, katlanma açısı (derece), tür].
# Burun bacağı geriye, ana bacaklar içe (gövdeye doğru) katlanır; 90°'yi biraz aşar ki teker gövdenin içinde
# kalsın. Kapaklar içe kapanıp karına yatar.
const RETRACT := {
	"NoseLeg": [["NoseLeg", "Steering", "NoseStrut", "NoseAxle", "NoseFork", "WheelNoseL", "WheelNoseR"], -100.0, "leg"],
	"MainLegL": [["MainLegL", "OleoL", "ScissorL", "BrakeLineL", "MainBraceL", "MainAxleL", "BrakeL", "WheelMainL"], 100.0, "leg"],
	"MainLegR": [["MainLegR", "OleoR", "ScissorR", "BrakeLineR", "MainBraceR", "MainAxleR", "BrakeR", "WheelMainR"], -100.0, "leg"],
	"NoseDoorL": [["NoseDoorL"], 103.4, "door"],
	"NoseDoorR": [["NoseDoorR"], -103.4, "door"],
	"MainDoorL": [["MainDoorL"], 101.0, "door"],
	"MainDoorR": [["MainDoorR"], -101.0, "door"],
}

## Eski kod çizimi: sağ yarının kesitleri [x, hücum kenarı z, firar kenarı z, yükseklik, kalınlık (m)]
const PLAN := [
	[0.00, -4.45, 4.45, 0.04, 1.25], [0.55, -3.87, 3.95, 0.04, 1.12], [1.20, -3.18, 3.42, 0.02, 0.72],
	[2.20, -2.13, 2.62, 0.0, 0.42], [4.00, -0.24, 3.66, 0.0, 0.27], [6.10, 1.97, 3.18, 0.0, 0.12], [6.55, 2.55, 2.95, 0.0, 0.03],
]


static func build(title: String) -> Node3D:
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.165, 0.193, 0.254))
	var materials := {
		"skin": skin,
		"skin_light": _paint(Color(0.74, 0.77, 0.80)),
		"skin_dark": _paint(Color(0.137, 0.161, 0.213)),
		"stripe": Models.material(Color(0.42, 0.46, 0.53), 0.6, 0.0),
		"strut": Models.material(Color(0.66, 0.68, 0.69), 0.47, 0.20),
		"panel": Models.material(Color(0.205, 0.255, 0.298), 0.37, 0.18),
		"panel_edge": Models.material(Color(0.105, 0.146, 0.178), 0.58, 0.09),
		"stencil": Models.material(Color(0.53, 0.61, 0.64), 0.64, 0.05),
		"dark": Kit.dark(),
		"inlet": Models.material(Color(0.085, 0.109, 0.134), 0.63, 0.24),
		"nozzle": Models.material(Color(0.112, 0.12, 0.144), 0.41, 0.58),
		"metal": Models.material(Color(0.55, 0.56, 0.58), 0.4, 0.7),
		"rubber": Models.material(Color(0.03, 0.03, 0.035), 0.85, 0.0),
		"grille": Models.material(Color(0.16, 0.14, 0.125), 0.53, 0.28),
		"glass": Models.material(Color(0.03, 0.06, 0.08), 0.05, 0.9),
		"red": Models.material(Color(0.45, 0.075, 0.09), 0.5, 0.0),
		"white": Models.material(Color(0.73, 0.76, 0.77), 0.5, 0.0),
	}
	var model: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
	model.name = "Model"
	root.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) if mesh.mesh.get_surface_count() > 0 else null
		mesh.material_override = materials.get(source.resource_name if source != null else "", skin)
	# Sahne iniş takımını gövdenin doğrudan çocuğu olarak arar (havada gizler).
	var gear := model.get_node("Gear")
	for node in [gear] + gear.find_children("*", "", true, false):
		node.owner = null
	model.remove_child(gear)
	root.add_child(gear)
	var body: MeshInstance3D = model.get_node("Body")
	Kit.surface_name(root, body.mesh, title, Vector3(3.34, 0, 2.2), Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, 0.17,
		Color(0.62, 0.65, 0.70))
	Kit.exhaust(root, NOZZLE_END, NOZZLE_RADIUS, false)   # art yakıcı yok: fotoğraflarda alev görünmez
	Kit.lamps(root, model.get_node("NavTip").position)
	root.set_meta("controls", _controls(model))
	root.set_meta("wheels", Kit.wheels(gear, WHEELS))   # önce tekerler: bacak döndürücüsü teker döndürücüsünü taşır
	root.set_meta("retract", _retract(gear))
	root.set_meta("lights", _lights(root, model))
	root.set_meta("smooth_motion", true)
	return root


## Elevonları menteşe noktasındaki döndürücüye taşır. Her kayıt: pivot, axis, sign (+ açı firar kenarını
## yukarı götürür), kind "elevon", side.
static func _controls(model: Node3D) -> Array:
	var result := []
	for name: String in ELEVONS:
		var part: Node3D = model.get_node_or_null(name)
		if part == null:
			continue
		var a: Vector3 = model.get_node(name + "HingeA").position
		var b: Vector3 = model.get_node(name + "HingeB").position
		var axis := (b - a).normalized()
		result.append({"pivot": Kit.pivot(model, [part], a, name + "Pivot"), "axis": axis,
			"sign": signf(axis.cross(Vector3.BACK).dot(Vector3.UP)), "kind": "elevon", "side": ELEVONS[name]})
	return result


## Bacak ve kapakları menteşedeki döndürücüye taşır. Her kayıt: pivot, axis, angle (radyan, tam katlı), kind.
static func _retract(gear: Node3D) -> Array:
	var result := []
	for name: String in RETRACT:
		var a := gear.get_node_or_null(name + "HingeA") as Node3D
		if a == null:
			continue
		var b: Vector3 = gear.get_node(name + "HingeB").position
		var parts: Array = []
		for part_name: String in RETRACT[name][0]:
			var part := gear.get_node_or_null(part_name)
			if part != null:
				parts.append(part)
		result.append({"pivot": Kit.pivot(gear, parts, a.position, name + "Fold"), "axis": (b - a.position).normalized(),
			"angle": deg_to_rad(float(RETRACT[name][1])), "kind": RETRACT[name][2]})
	return result


## Çakar ve döner ışıklar modeldeki noktalarda. Her kayıt: node, kind ("strobe" | "beacon").
static func _lights(root: Node3D, model: Node3D) -> Array:
	var result := []
	for name: String in STROBES + BEACONS:
		var marker := model.get_node_or_null(name) as Node3D
		if marker == null:
			continue
		var strobe := STROBES.has(name)
		result.append({"node": Kit.flash(root, marker.position, Color(1.0, 0.97, 0.9) if strobe else Color(1.0, 0.12, 0.08),
			0.65 if strobe else 0.8), "kind": "strobe" if strobe else "beacon"})
	return result


## ANKA-3 boyası: mavi alt tonlu yarı mat füme, panel çizgileri ve pişmiş ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.skin(color)
	paint.set_shader_parameter("roughness", 0.39)
	paint.set_shader_parameter("metallic", 0.09)
	paint.set_shader_parameter("specular", 0.35)
	paint.set_shader_parameter("panel_size", Vector2(1.58, 1.50))
	paint.set_shader_parameter("line_dark", 0.12)
	paint.set_shader_parameter("ao_strength", 0.55)
	return paint


## Blender modeli bulunamazsa kullanılan eski kod çizimi.
static func _build_code(title: String) -> Node3D:
	var root := Kit.root(1.32)
	var skin := Kit.matte(Color(0.15, 0.16, 0.175))
	var dark := Kit.dark()
	var rings: Array = []
	for i in range(PLAN.size() - 1, 0, -1):
		rings.append(_ring(PLAN[i], -1.0))
	for s in PLAN:
		rings.append(_ring(s, 1.0))
	var hull := Kit.loft(rings)
	Kit.add(root, hull, skin)
	Kit.surface_name(root, hull, title, Vector3(2.55, 0, 1.0), Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, 0.27,
		Color(0.58, 0.6, 0.65))
	# Sırttaki hava girişi
	Kit.add(root, Kit.tube([[Vector3(0, 0.52, -2.0), 0.36], [Vector3(0, 0.60, -1.4), 0.46], [Vector3(0, 0.50, 0.4), 0.42],
		[Vector3(0, 0.30, 1.9), 0.20], [Vector3(0, 0.12, 2.7), 0.04]], 12), skin)
	Models.part(root, Kit.disc(0.30), Vector3(0, 0.52, -2.01), dark, Vector3(PI / 2.0, 0, 0))
	# Yassı jet çıkışı
	Models.part(root, Models.box(Vector3(0.9, 0.22, 0.5)), Vector3(0, 0.12, 3.75), Kit.metal())
	Models.part(root, Models.box(Vector3(0.76, 0.13, 0.02)), Vector3(0, 0.12, 4.005), dark)
	Kit.exhaust(root, Vector3(0, 0.12, 4.02), 0.065)
	Kit.lamps(root, Vector3(6.55, 0.0, 2.75))
	Kit.ball(root, Vector3(0, -0.46, -2.9), 0.2, Models.material(Color(0.05, 0.08, 0.1), 0.08, 0.8))
	Kit.gear(root, [[Vector3(0, -0.4, -2.35), Vector3(0, -1.10, -2.45)], [Vector3(-1.2, -0.15, 1.1), Vector3(-1.6, -1.10, 1.2)],
		[Vector3(1.2, -0.15, 1.1), Vector3(1.6, -1.10, 1.2)]], 0.22)
	return root


static func _ring(s: Array, side: float) -> PackedVector3Array:
	var chord: float = s[2] - s[1]
	return Kit.section(Vector3(side * s[0], s[3], s[1]), Vector3(0, 0, chord), Vector3.UP, s[4] / chord, 0.015)
