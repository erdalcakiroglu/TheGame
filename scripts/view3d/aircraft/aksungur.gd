extends RefCounted
## TUSAŞ AKSUNGUR görünümü: kanat 24,2 m, boy 12,5 m, yükseklik 3,1 m; iki PD-170 motor kanat üstündeki motor
## yuvalarında, çekici üç palli pervaneler; motor yuvalarından arkaya uzanan iki kuyruk kirişi, uçlarında dik
## kuyruklar ve aralarında yatay kuyruk; burun altında elektro-optik küre. Kaynak: TUSAŞ ürün sayfası ve broşürü,
## kullanıcının fotoğrafları (yalnızca ölçü ve biçim).
## Gövde, tools/blender/aksungur_model.py ile üretilen modelden gelir (2.0 AKSUNGUR-1); model yoksa kod çizimi kullanılır.
## Pervaneler, mühimmat istasyonları, seyir ışıkları ve gövde yazısı koddan eklenir (yerleri modeldeki noktalardır).

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/aksungur.glb"
const MODEL_GROUND := 1.40          # gövde merkezinden tekerlek altına (aksungur_model.py GROUND)
const PROPELLER_RADIUS := 0.95      # üç palli çekici pervane
const LAMP_TIP := Vector3(12.08, 0.83, -1.85)   # kanat ucunda, hücum kenarına yakın
const STORE_SIZE := 1.3             # istasyon askısının ölçeği (mühimmat ölçeği yüklemeye göre değişir)
# Hareket (AKSUNGUR-3): kumanda yüzeyleri menteşe ekseninde, tekerler dingilde döner; takım kalkıştan sonra katlanır.
# Sahne (aircraft_view.gd) bunları gövdenin "controls", "wheels", "lights", "retract" bilgilerinden okur.
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"ElevatorL": ["elevator", -1.0], "ElevatorR": ["elevator", 1.0],
	"RudderL": ["rudder", 0.0], "RudderR": ["rudder", 0.0]}   # ad → tür, taraf
const WHEELS := ["Nose", "MainL", "MainR"]
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucunda beyaz çakar (modeldeki nokta)
const BEACONS := ["BeaconTop", "BeaconBelly"]  # sırttaki anten direğinin tepesinde ve karında kırmızı döner ışık
# Katlanır takım: menteşe adı ("<ad>HingeA" → "<ad>HingeB") → [parçalar, katlanma açısı (derece), tür].
# Burun bacağı gövdeye, ana bacaklar motor yuvalarına geriye katlanır; kapaklar yuvanın iki kenarında menteşeli,
# içe kapanır (açılar aksungur_model.py çıktısındaki "fold" değerleridir).
const RETRACT := {
	"NoseLeg": [["NoseLeg", "NoseStrut", "NoseFork0", "NoseFork2", "NoseAxle", "WheelNose"], -95.0, "leg"],
	"MainLegL": [["MainLegL", "MainBraceL", "MainForkL0", "MainForkL2", "MainAxleL", "BrakeL", "WheelMainL"], -97.0, "leg"],
	"MainLegR": [["MainLegR", "MainBraceR", "MainForkR0", "MainForkR2", "MainAxleR", "BrakeR", "WheelMainR"], -97.0, "leg"],
	"NoseDoorL": [["NoseDoorL"], 103.5, "door"],
	"NoseDoorR": [["NoseDoorR"], -103.5, "door"],
	"MainDoorLL": [["MainDoorLL"], 100.3, "door"],
	"MainDoorLR": [["MainDoorLR"], -100.3, "door"],
	"MainDoorRL": [["MainDoorRL"], 100.3, "door"],
	"MainDoorRR": [["MainDoorRR"], -100.3, "door"],
}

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
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.62, 0.65, 0.68))   # açık mavimsi gri (fotoğraflar)
	var white := Models.material(Color(0.93, 0.93, 0.92), 0.5, 0.0)
	var materials := {
		"skin": skin,
		"skin_light": _paint(Color(0.70, 0.72, 0.74)),
		"camera": Models.material(Color(0.55, 0.56, 0.58), 0.4, 0.3),
		"dark": Kit.dark(),
		"exhaust": Models.material(Color(0.40, 0.29, 0.19), 0.42, 0.75),
		"metal": Models.material(Color(0.62, 0.64, 0.67), 0.34, 0.55),
		"rubber": Models.material(Color(0.03, 0.03, 0.035), 0.85, 0.0),
		"glass": Models.material(Color(0.02, 0.05, 0.09), 0.04, 0.9),
		"red": Models.material(Color(0.72, 0.06, 0.07), 0.5, 0.0),
		"white": white,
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
	Kit.side_names(root, hull.mesh, title, 0.05, -3.4, 0.26, Color(0.07, 0.08, 0.1))
	# Kanat altı istasyonları: pilon modelde (mühimmat atılınca da kalır); istasyonun kendi askısı gizlenir.
	var index := 0
	while model.has_node("Station%d" % index):
		var at: Vector3 = (model.get_node("Station%d" % index) as Node3D).position
		Kit.munition(root, at, 0.3, materials["skin_light"], STORE_SIZE)
		var station: Node3D = root.get_child(root.get_child_count() - 1)
		station.get_child(0).visible = false
		index += 1
	for tag in ["L", "R"]:
		var hub: Vector3 = (model.get_node("Propeller" + tag) as Node3D).position
		Kit.propeller(root, hub, PROPELLER_RADIUS, 3, false, white, "Propeller" if tag == "L" else "Propeller2")   # beyaz göbek
	Kit.lamps(root, LAMP_TIP)
	root.set_meta("controls", _controls(model))
	root.set_meta("wheels", Kit.wheels(gear, WHEELS))   # önce tekerler: bacak döndürücüsü teker döndürücüsünü taşır
	root.set_meta("retract", _retract(gear))
	root.set_meta("lights", _lights(root, model))
	root.set_meta("smooth_motion", true)
	return root


## Kumanda yüzeylerini menteşe noktasındaki döndürücüye taşır. Her kayıt: pivot, axis, sign (+ açı firar
## kenarını "up" yönüne götürür; istikamet dümeninde "up" sağdır), kind, side.
static func _controls(model: Node3D) -> Array:
	var result := []
	for name: String in CONTROLS:
		var part: Node3D = model.get_node_or_null(name)
		if part == null:
			continue
		var a: Vector3 = model.get_node(name + "HingeA").position
		var b: Vector3 = model.get_node(name + "HingeB").position
		var axis := (b - a).normalized()
		var up := Vector3.RIGHT if CONTROLS[name][0] == "rudder" else Vector3.UP
		result.append({"pivot": Kit.pivot(model, [part], a, name + "Pivot"), "axis": axis,
			"sign": signf(axis.cross(Vector3.BACK).dot(up)), "kind": CONTROLS[name][0], "side": CONTROLS[name][1]})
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


## AKSUNGUR boyası: açık mavimsi gri, seyrek panel çizgisi, pişmiş ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.skin(color)
	paint.set_shader_parameter("panel_size", Vector2(1.6, 1.1))
	paint.set_shader_parameter("line_dark", 0.18)
	paint.set_shader_parameter("roughness", 0.40)
	paint.set_shader_parameter("metallic", 0.10)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint


## Blender modeli bulunamazsa kullanılan kod çizimi.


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
