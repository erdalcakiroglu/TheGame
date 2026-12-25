extends RefCounted
## Global Hawk görünümü (gerçek örnek: çok yüksekten uçan, tek jet motorlu, silahsız keşif İHA'sı): kanat 39,9 m,
## boy 14,5 m, yükseklik 4,7 m; uydu antenini örten şişkin alınlı burun, alttan oturan çok uzun ince kanat, arka
## gövdenin sırtında jet kaportası, dışa yatık yukarı V kuyruk; burun altında kamera topu, karında radar kaportası.
## Mühimmat istasyonu yoktur. Ölçü kaynakları: docs/TEKNIK_BILGILER.md › Global Hawk.
## Gövde, tools/blender/global_hawk_model.py ile üretilen modelden gelir (2.0 Global Hawk-1); model yoksa kod çizimi kullanılır.
## Egzoz, seyir ışıkları ve gövde yazısı koddan eklenir (yerleri modeldeki noktalardır).

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/global_hawk.glb"
const MODEL_GROUND := 1.60          # gövde ekseninden tekerlek altına (global_hawk_model.py GROUND)
const MODEL_LAMP_TIP := Vector3(19.90, 0.26, 1.00)   # kanat ucunda, hücum kenarına yakın
const NOZZLE_RADIUS := 0.27
# Hareket (Global Hawk-3): kumanda yüzeyleri menteşe ekseninde, tekerler dingilde döner; takım kalkıştan sonra katlanır.
# Sahne (aircraft_view.gd) bunları gövdenin "controls", "wheels", "lights", "retract" bilgilerinden okur.
# Yukarı V kuyruk dümenleri tırmanışta ikisi birden yukarı, dönüşte dönüş yönüne açılır ("vtail").
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"RuddervatorL": ["vtail", -1.0], "RuddervatorR": ["vtail", 1.0]}   # ad → tür, taraf
const WHEELS := ["Nose", "MainLIn", "MainLOut", "MainRIn", "MainROut"]
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucunda beyaz çakar
const BEACONS := ["BeaconTop", "BeaconBelly"]  # motor kaportasının sırtında ve karında kırmızı döner ışık
# Katlanır takım: menteşe adı ("<ad>HingeA" → "<ad>HingeB") → [parçalar, katlanma açısı (derece), tür].
# Burun bacağı geriye, karındaki iki kapaklı yuvaya; ana bacaklar geriye ve içe, arka karına katlanır (takım
# havada gizlenir). Açılar global_hawk_model.py çıktısındaki "fold" ve "close" değerleridir.
const RETRACT := {
	"NoseLeg": [["NoseLeg", "NoseStrut", "NoseFork0", "NoseFork2", "NoseAxle", "WheelNose"], 92.4, "leg"],
	"MainLegL": [["MainLegL", "MainBraceL", "MainAxleL", "WheelMainLIn", "WheelMainLOut"], 109.1, "leg"],
	"MainLegR": [["MainLegR", "MainBraceR", "MainAxleR", "WheelMainRIn", "WheelMainROut"], 109.1, "leg"],
	"NoseDoorL": [["NoseDoorL"], 90.9, "door"],
	"NoseDoorR": [["NoseDoorR"], -90.9, "door"],
}

const GROUND := 1.60                # gövde merkezinden tekerlek altına
## Gövde kesitleri: [z, yarı genişlik, üst, alt, merkez yüksekliği]; burnun üstü uydu anteni alnıyla şişkin.
const FUSELAGE := [
	[-7.55, 0.02, 0.02, 0.02, -0.26], [-7.30, 0.40, 0.45, 0.35, -0.22], [-6.55, 0.64, 0.82, 0.65, -0.04],
	[-5.30, 0.74, 1.00, 0.76, 0.0], [-3.20, 0.72, 0.80, 0.76, 0.0], [-0.50, 0.70, 0.69, 0.73, 0.0],
	[1.20, 0.68, 0.67, 0.69, 0.0], [3.80, 0.52, 0.46, 0.46, 0.10], [5.70, 0.30, 0.18, 0.18, 0.23], [6.40, 0.06, 0.06, 0.06, 0.24],
]
## Kanat: [x, hücum kenarı z, veter, yükseklik, kalınlık oranı]
const WING := [
	[0.50, -1.32, 2.22, -0.43, 0.16], [5.00, -0.82, 1.83, -0.27, 0.15], [12.00, -0.03, 1.35, -0.03, 0.14],
	[19.95, 0.88, 0.80, 0.25, 0.11],
]
const LAMP_TIP := Vector3(19.95, 0.26, 1.00)


static func build(title: String) -> Node3D:
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.50, 0.52, 0.55))   # gövde ve kuyruk orta gri
	var materials := {
		"skin": skin,
		"wing": _paint(Color(0.86, 0.87, 0.88)),   # kanat beyaz
		"radome": _paint(Color(0.60, 0.62, 0.64)),
		"camera": Models.material(Color(0.40, 0.42, 0.45), 0.4, 0.3),
		"dark": Kit.dark(),
		"nozzle": Models.material(Color(0.07, 0.07, 0.08), 0.55, 0.35),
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
	Kit.side_names(root, hull.mesh, title, 0.10, -2.6, 0.30, Color(0.07, 0.08, 0.1))   # uzun ad burnun kıvrımına girmesin
	var nozzle: Vector3 = (model.get_node("Nozzle") as Node3D).position
	Kit.exhaust(root, nozzle, NOZZLE_RADIUS, false)   # art yakıcı yok
	Kit.lamps(root, MODEL_LAMP_TIP)
	root.set_meta("controls", _controls(model))
	root.set_meta("wheels", Kit.wheels(gear, WHEELS))   # önce tekerler: bacak döndürücüsü teker döndürücüsünü taşır
	root.set_meta("retract", _retract(gear))
	root.set_meta("lights", _lights(root, model))
	root.set_meta("smooth_motion", true)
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


## Yarı mat boya; panel çizgisi seyrek, ortam kapanması modelden.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.skin(color)
	paint.set_shader_parameter("panel_size", Vector2(1.6, 1.1))
	paint.set_shader_parameter("line_dark", 0.16)
	paint.set_shader_parameter("roughness", 0.45)
	paint.set_shader_parameter("metallic", 0.08)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint


static func _build_code(title: String) -> Node3D:
	var root := Kit.root(GROUND)
	var skin := Kit.skin(Color(0.50, 0.52, 0.55))   # gövde orta gri
	var pale := Kit.skin(Color(0.86, 0.87, 0.88))   # kanat beyaz
	var dark := Kit.dark()
	var edge := Kit.skin(Color(0.05, 0.055, 0.065))
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.10, -2.6, 0.30, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, pale, edge)
		# Yukarı V kuyruk yüzeyleri (dümen-irtifa)
		var foot := Vector3(side * 0.30, 0.35, 4.30)
		var tip := Vector3(side * 2.58, 3.07, 5.98)
		Kit.fin(root, [[foot, 1.80, 0.10], [foot.lerp(tip, 0.5), 1.38, 0.10], [tip, 0.95, 0.09]], skin, edge)
	# Sırttaki motor kaportası: önde hava girişi, arkada egzoz
	Kit.add(root, Kit.tube([[Vector3(0, 1.02, 0.0), 0.50], [Vector3(0, 1.02, 0.9), 0.62], [Vector3(0, 1.00, 3.0), 0.60],
		[Vector3(0, 0.92, 4.4), 0.46], [Vector3(0, 0.88, 5.4), 0.34]]), skin)
	Models.part(root, Kit.disc(0.42), Vector3(0, 1.02, -0.01), dark, Vector3(PI / 2.0, 0, 0))
	Kit.exhaust(root, Vector3(0, 0.88, 5.46), NOZZLE_RADIUS, false)
	Kit.lamps(root, LAMP_TIP)
	Kit.turret(root, Vector3(0, -0.78, -6.10), 0.28, Color(0.40, 0.42, 0.45))
	Kit.gear(root, [[Vector3(0, -0.60, -4.45), Vector3(0, -1.35, -4.55)],
		[Vector3(-0.50, -0.50, 0.85), Vector3(-1.55, -1.33, 0.95)], [Vector3(0.50, -0.50, 0.85), Vector3(1.55, -1.33, 0.95)]], 0.27)
	return root
