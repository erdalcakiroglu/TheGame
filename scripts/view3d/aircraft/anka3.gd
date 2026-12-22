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
	var root := _build_model(title) if ResourceLoader.exists(MODEL_PATH) else _build_code(title)
	_add_stations(root)
	return root


## ANKA-3'ün tek tip dış yükü. Sağ ve sol istasyon ağları ve malzemeleri paylaşır.
## Merkezler oyun modeline göre seçildi. Boş uçakta pilonlar da gizlenir.
static func _add_stations(root: Node3D) -> void:
	var left := Node3D.new()
	left.name = "StationL"
	left.position = Vector3(-2.99, -0.64, 0.93)
	left.visible = false
	left.set_meta("only_munition", "somj")
	var grey := Models.material(Color(0.245, 0.278, 0.345), 0.48, 0.14)
	var rail := Models.material(Color(0.115, 0.14, 0.18), 0.39, 0.35)
	_shell(left, grey, [[-0.52, 0.022, 0.06, 0.435], [-0.30, 0.074, 0.174, 0.349],
		[0.27, 0.077, 0.174, 0.349], [0.58, 0.029, 0.112, 0.401]]).name = "Pylon"
	Models.part(left, Models.box(Vector3(0.17, 0.056, 0.83)), Vector3(0, 0.162, 0.04), rail)
	var store := Node3D.new()
	store.name = "Store"
	store.visible = false
	store.set_meta("munition_id", "somj")
	left.add_child(store)
	var missile := Node3D.new()
	missile.name = "som"
	store.add_child(missile)
	_folded_som(missile)
	var right := left.duplicate(0) as Node3D
	right.name = "StationR"
	right.position.x = -left.position.x
	root.add_child(left)
	root.add_child(right)
	# Aynı katlı model açılan iç istasyonda da kullanılır.
	var model := root.get_node_or_null("Model")
	if model != null and model.has_node("BayHatchL"):
		root.set_meta("bays", [Bay.new(model, "L", -1.0, missile), Bay.new(model, "R", 1.0, missile)])


## İki bağımsız kapak aynı anda da hareket edebilir. Süreleri oyun saati ilerletir.
class Bay:
	var hinge: Node3D
	var axis: Vector3
	var angle: float
	var store: Node3D
	var exit_point: Marker3D
	var elapsed := -1.0
	var delay := 0.0

	func _init(model: Node3D, tag: String, side: float, folded: Node3D) -> void:
		var hatch := "BayHatch" + tag
		var a: Vector3 = model.get_node(hatch + "HingeA").position
		var b: Vector3 = model.get_node(hatch + "HingeB").position
		hinge = Kit.pivot(model, [model.get_node(hatch)], a, hatch + "Pivot")
		axis = (b - a).normalized()
		angle = side * deg_to_rad(101.0)
		var x := side * 0.4825
		var steel := Models.material(Color(0.28, 0.31, 0.36), 0.45, 0.32)
		var well: Node3D = model.get_node("BayWell" + tag)
		Models.part(well, Models.box(Vector3(0.13, 0.13, 2.85)), Vector3(x, 0.413, 0.06), steel)
		for z in [-1.49, -0.64, 0.68, 1.48]:
			Models.part(well, Models.box(Vector3(0.84, 0.05, 0.06)), Vector3(x, 0.46, z), steel)
		store = folded.duplicate(0)
		store.name = "BayStore" + tag
		store.position = Vector3(x, 0.125, 0.06)
		store.visible = false
		model.add_child(store)
		exit_point = Marker3D.new()
		exit_point.name = "BayExit" + tag
		exit_point.position = Vector3(x, -1.65, 0.06)
		model.add_child(exit_point)

	func release(seconds: float) -> Dictionary:
		elapsed = 0.0
		delay = minf(0.72, seconds * 0.35)
		store.position.y = 0.125
		store.visible = true
		return {"delay": delay, "point": exit_point}

	func advance(dt: float) -> void:
		if elapsed < 0.0 or dt <= 0.0:
			return
		elapsed += dt
		var open := smoothstep(0.0, delay * 0.55, elapsed)
		var close := smoothstep(delay + 0.09, delay + 0.57, elapsed)
		hinge.basis = Basis(axis, angle * (open - close))
		var drop := clampf((elapsed / delay - 0.55) / 0.45, 0.0, 1.0)
		store.position.y = lerpf(0.125, exit_point.position.y, drop * drop)
		store.visible = elapsed < delay
		if close >= 1.0:
			elapsed = -1.0


## Pahlı kesitler, sırasıyla z, yarı genişlik, yarı yükseklik ve merkez yüksekliği.
static func _shell(parent: Node3D, mat: Material, cuts: Array) -> MeshInstance3D:
	var rings: Array = []
	for cut in cuts:
		rings.append(Kit._box_ring(cut[0], cut[1], cut[2], cut[3]))
	return Kit.add(parent, Kit.loft(rings, true), mat)


## Taşıma görünümü. Uçuş efektinde Kit'in açık kanatlı ortak modeli kullanılır.
static func _folded_som(missile: Node3D) -> void:
	var coat := Models.material(Color(0.59, 0.63, 0.68), 0.48, 0.17)
	var edge := Models.material(Color(0.42, 0.46, 0.52), 0.38, 0.32)
	var blue := Models.material(Color(0.085, 0.20, 0.52), 0.52, 0.09)
	var black := Kit.dark()
	var glass := Models.material(Color(0.035, 0.061, 0.085), 0.14, 0.5)
	_shell(missile, coat, [[-1.86, 0.07, 0.03, -0.056], [-1.69, 0.14, 0.083, -0.024],
		[-1.29, 0.184, 0.131, 0.0], [-1.04, 0.19, 0.14, 0.0], [1.12, 0.19, 0.14, 0.0],
		[1.57, 0.139, 0.119, 0.0], [1.82, 0.098, 0.095, 0.0]]).name = "Casing"
	_shell(missile, glass, [[-1.896, 0.053, 0.018, -0.057], [-1.86, 0.07, 0.03, -0.056]])
	for z in [-0.87, 0.97]:
		_shell(missile, blue, [[z, 0.192, 0.142, 0], [z + 0.065, 0.192, 0.142, 0]])
	_shell(missile, edge, [[0.15, 0.096, 0.05, -0.168], [0.29, 0.11, 0.053, -0.169],
		[0.92, 0.097, 0.032, -0.145], [1.08, 0.055, 0.012, -0.137]])
	Models.part(missile, Models.box(Vector3(0.15, 0.058, 0.012)), Vector3(0, -0.174, 0.147), black)
	Models.part(missile, Models.cylinder(0.096, 0.09, 0.08), Vector3(0, 0, 1.85), edge, Vector3(PI/2, 0, 0))
	Models.part(missile, Kit.disc(0.074), Vector3(0, 0, 1.89), black, Vector3(PI/2, 0, 0))
	for side in [-1.0, 1.0]:
		Kit.lettering(missile, "SOM-J", Vector3(side * 0.194, -0.019, -0.46),
			Vector3.FORWARD * side, Vector3.UP, 0.068, Color(0.08, 0.12, 0.18))
		var blade := _shell(missile, edge, [[-1.03, 0.012, 0.012, 0.059], [-0.75, 0.04, 0.019, 0.059],
			[0.9, 0.04, 0.019, 0.059], [1.04, 0.02, 0.012, 0.059]])
		blade.position.x = side * 0.194
		Models.part(missile, Models.cylinder(0.039, 0.039, 0.023, 12), Vector3(side*0.196, 0.071, 0.75), coat)
	var fin := Kit.loft([Kit.section(Vector3(0.11, 0, 1.22), Vector3(0, 0, 0.51), Vector3.UP, 0.06, 0),
		Kit.section(Vector3(0.362, 0, 1.48), Vector3(0, 0, 0.33), Vector3.UP, 0.045, 0)], true)
	for i in 4:
		Kit.add(missile, fin, coat).rotation.z = PI/4 + i*PI/2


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
