extends RefCounted
## Bayraktar Akıncı görünümü: kanat 20 m, boy 12,2 m, yükseklik 4,1 m; iki turboprop, tek dik kuyruk, alçak yatay kuyruk.
## Gövde, tools/blender/akinci_model.py ile üretilen modelden gelir (2.0 AKINCI); model yoksa eski kod çizimi kullanılır.
## Pervaneler, mühimmat istasyonları, seyir ışıkları ve gövde yazısı koddan eklenir (yerleri modeldeki noktalardır).
## Kumanda yüzeyi, teker, ışık ve katlanır iniş takımı hareketi yalnızca Blender modelinde vardır (AKINCI-3).

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/akinci.glb"
const MODEL_GROUND := 1.55          # gövde merkezinden tekerlek altına (akinci_model.py GROUND)
const PROPELLER_RADIUS := 1.05      # beş palli çekici pervane
const LAMP_TIP := Vector3(10.0, 0.48, -1.72)   # kıvrık kanat ucunun dibinde, hücum kenarında
const STORE_SIZE := 1.3             # istasyon askısının ölçeği (mühimmat ölçeği yüklemeye göre değişir)
# Hareket (AKINCI-3): kumanda yüzeyleri menteşe ekseninde, tekerler dingilde döner; takım kalkıştan sonra katlanır.
# Sahne (aircraft_view.gd) bunları gövdenin "controls", "wheels", "lights", "retract" bilgilerinden okur.
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"ElevatorL": ["elevator", -1.0], "ElevatorR": ["elevator", 1.0], "Rudder": ["rudder", 0.0]}   # ad → tür, taraf
const WHEELS := ["Nose", "MainL", "MainR"]
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucunda beyaz çakar (modeldeki nokta)
const BEACONS := ["BeaconTop", "BeaconBelly"]  # dikey kuyruk tepesinde ve karında kırmızı döner ışık
# Katlanır takım: menteşe adı ("<ad>HingeA" → "<ad>HingeB") → [parçalar, katlanma açısı (derece), tür].
# Burun bacağı öne, ana bacaklar geriye-içe (kanat kökü hizasında) karındaki yuvalara katlanır
# (açı akinci_model.py çıktısındaki "MainLeg fold" değeridir). Kapaklar karında, menteşeleri ortaya yakın: burun kapakları içe, ana kapaklar dışa kapanır.
const RETRACT := {
	"NoseLeg": [["NoseLeg", "NoseStrut", "NoseFork0", "NoseFork2", "NoseAxle", "WheelNose"], 100.0, "leg"],
	"MainLegL": [["MainLegL", "MainBraceL", "MainAxleL", "BrakeL", "WheelMainL"], 102.1, "leg"],
	"MainLegR": [["MainLegR", "MainBraceR", "MainAxleR", "BrakeR", "WheelMainR"], 102.1, "leg"],
	"NoseDoorL": [["NoseDoorL"], 101.3, "door"],
	"NoseDoorR": [["NoseDoorR"], -101.3, "door"],
	"MainDoorL": [["MainDoorL"], -110.6, "door"],
	"MainDoorR": [["MainDoorR"], 110.6, "door"],
}


static func build(title: String) -> Node3D:
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.60, 0.62, 0.64))
	var materials := {
		"skin": skin,
		"skin_light": _paint(Color(0.68, 0.70, 0.72)),
		"camera": Models.material(Color(0.55, 0.56, 0.58), 0.4, 0.3),
		"dark": Kit.dark(),
		"exhaust": Models.material(Color(0.40, 0.29, 0.19), 0.42, 0.75),   # ısıdan bronzlaşmış egzoz (fotoğraf)
		"metal": Models.material(Color(0.62, 0.64, 0.67), 0.34, 0.55),
		"rubber": Models.material(Color(0.03, 0.03, 0.035), 0.85, 0.0),
		"glass": Models.material(Color(0.02, 0.05, 0.09), 0.04, 0.9),
		"red": Models.material(Color(0.72, 0.06, 0.07), 0.5, 0.0),
		"white": Models.material(Color(0.93, 0.93, 0.92), 0.5, 0.0),
	}
	var chrome := Models.material(Color(0.82, 0.83, 0.85), 0.14, 0.95)   # parlak pervane göbeği (fotoğraf)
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
	Kit.side_names(root, hull.mesh, title, 0.10, -3.6, 0.24, Color(0.07, 0.08, 0.1))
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
		Kit.propeller(root, hub, PROPELLER_RADIUS, 5, false, chrome, "Propeller" if tag == "L" else "Propeller2")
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


## Akıncı boyası: açık gri, seyrek panel çizgisi, pişmiş ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.skin(color)
	paint.set_shader_parameter("panel_size", Vector2(1.6, 1.1))
	paint.set_shader_parameter("line_dark", 0.18)
	paint.set_shader_parameter("roughness", 0.40)
	paint.set_shader_parameter("metallic", 0.10)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint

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


## Blender modeli bulunamazsa kullanılan eski kod çizimi.
static func _build_code(title: String) -> Node3D:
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
