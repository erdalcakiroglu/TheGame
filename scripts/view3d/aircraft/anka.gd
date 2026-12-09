extends RefCounted
## TUSAŞ ANKA görünümü: kanat 17,5 m, boy 8,6 m, yükseklik 3,25 m; iri yuvarlak burun, yukarı V kuyruk, itici pervane.
## Gövde, tools/blender/anka_model.py ile üretilen modelden gelir (2.0 ANKA); model yoksa eski kod çizimi kullanılır.
## Pervane, mühimmat istasyonları, seyir ışıkları ve gövde yazısı koddan eklenir (yerleri modeldeki noktalardır).
## Boya (ANKA-2): orta-açık gri; V kuyrukta bayrak, arka gövdede kokart, kumanda yüzeylerinde koyu ek yerleri (modelde).
## Kumanda yüzeyi, teker, ışık ve katlanır iniş takımı hareketi yalnızca Blender modelinde vardır (ANKA-3).

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/anka.glb"
const MODEL_GROUND := 1.26          # gövde ekseninden tekerlek altına (anka_model.py GROUND)
const PROPELLER_RADIUS := 0.95      # üç palli itici pervane (fotoğraftan ~1,9 m çap)
const LAMP_TIP := Vector3(8.74, 0.51, -0.30)   # kanat ucunda, hücum kenarına yakın
const STORE_SIZE := 1.0             # istasyon askısının ölçeği (mühimmat ölçeği yüklemeye göre değişir)
# Hareket (ANKA-3): kumanda yüzeyleri menteşe ekseninde, tekerler dingilde döner; takım kalkıştan sonra katlanır.
# Sahne (aircraft_view.gd) bunları gövdenin "controls", "wheels", "lights", "retract" bilgilerinden okur.
# Dış kanatçıklar yatışta çalışır (iç flap sabittir). Yukarı V kuyruk dümenleri tırmanışta ikisi birden yukarı,
# dönüşte ikisi birden dönüş yönüne açılır ("vtail").
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"RuddervatorL": ["vtail", -1.0], "RuddervatorR": ["vtail", 1.0]}   # ad → tür, taraf
const WHEELS := ["Nose", "MainL", "MainR"]
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucunda beyaz çakar (modeldeki nokta)
const BEACONS := ["BeaconTop", "BeaconBelly"]  # motor kamburunda ve karında kırmızı döner ışık
# Katlanır takım: menteşe adı ("<ad>HingeA" → "<ad>HingeB") → [parçalar, katlanma açısı (derece), tür].
# Burun bacağı geriye, karındaki yuvaya; ana bacaklar geriye ve içe, kanat kökünün arkasındaki alt yan yuvaya
# katlanır (anka_model.py › MAIN_STOW notu). Açılar betiğin yazdırdığı "<ad> fold" ve "<ad> close" değerleridir.
const RETRACT := {
	"NoseLeg": [["NoseLeg", "NoseStrut", "NoseFork0", "NoseFork2", "NoseAxle", "WheelNose"], 90.1, "leg"],
	"MainLegL": [["MainLegL", "MainBraceL", "MainAxleL", "WheelMainL"], 97.9, "leg"],
	"MainLegR": [["MainLegR", "MainBraceR", "MainAxleR", "WheelMainR"], 97.9, "leg"],
	"NoseDoorL": [["NoseDoorL"], 87.9, "door"],
	"NoseDoorR": [["NoseDoorR"], -87.9, "door"],
}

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
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.56, 0.59, 0.62))   # hafif mavimsi orta-açık gri (fotoğraflar)
	var materials := {
		"skin": skin,
		"camera": Models.material(Color(0.55, 0.58, 0.60), 0.4, 0.3),
		"dark": Kit.dark(),
		"exhaust": Models.material(Color(0.20, 0.18, 0.16), 0.5, 0.6),
		"metal": Models.material(Color(0.62, 0.64, 0.67), 0.34, 0.55),
		"rubber": Models.material(Color(0.03, 0.03, 0.035), 0.85, 0.0),
		"glass": Models.material(Color(0.02, 0.05, 0.09), 0.04, 0.9),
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
	var hull: MeshInstance3D = model.get_node("Fuselage")
	Kit.side_names(root, hull.mesh, title, 0.02, -1.9, 0.2, Color(0.07, 0.08, 0.1))
	# Kanat altı istasyonları: pilon modelde (mühimmat atılınca da kalır); istasyonun kendi askısı gizlenir.
	var index := 0
	while model.has_node("Station%d" % index):
		var at: Vector3 = (model.get_node("Station%d" % index) as Node3D).position
		Kit.munition(root, at, 0.3, skin, STORE_SIZE)
		var station: Node3D = root.get_child(root.get_child_count() - 1)
		station.get_child(0).visible = false
		index += 1
	var hub: Vector3 = (model.get_node("Propeller") as Node3D).position
	Kit.propeller(root, hub, PROPELLER_RADIUS, 3, true, skin)   # siyah paller, gövde renginde göbek
	Kit.lamps(root, LAMP_TIP)
	root.set_meta("controls", _controls(model))
	root.set_meta("wheels", Kit.wheels(gear, WHEELS))   # önce tekerler: bacak döndürücüsü teker döndürücüsünü taşır
	root.set_meta("retract", _retract(gear))
	root.set_meta("lights", _lights(root, model))
	root.set_meta("smooth_motion", true)
	root.set_meta("stowed_gear_visible", true)   # ana teker katlıyken alt yan yuvada yarı açık (uçuş fotoğrafları)
	return root


## Kumanda yüzeylerini menteşe noktasındaki döndürücüye taşır. Her kayıt: pivot, axis, sign (+ açı firar
## kenarını yukarı götürür), kind, side.
static func _controls(model: Node3D) -> Array:
	var result := []
	for name: String in CONTROLS:
		var part: Node3D = model.get_node_or_null(name)
		if part == null:
			continue
		var a: Vector3 = model.get_node(name + "HingeA").position
		var b: Vector3 = model.get_node(name + "HingeB").position
		var axis := (b - a).normalized()
		result.append({"pivot": Kit.pivot(model, [part], a, name + "Pivot"), "axis": axis,
			"sign": signf(axis.cross(Vector3.BACK).dot(Vector3.UP)), "kind": CONTROLS[name][0], "side": CONTROLS[name][1]})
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
			1.1 if strobe else 0.8), "kind": "strobe" if strobe else "beacon"})
	return result


## Açık gri yarı mat boya; panel çizgisi seyrek, ortam kapanması modelden.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.skin(color)
	paint.set_shader_parameter("panel_size", Vector2(1.6, 1.1))
	paint.set_shader_parameter("line_dark", 0.16)
	paint.set_shader_parameter("roughness", 0.45)
	paint.set_shader_parameter("metallic", 0.08)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint


static func _build_code(title: String) -> Node3D:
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
