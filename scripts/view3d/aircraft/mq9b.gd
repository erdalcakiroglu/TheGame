extends RefCounted
## MQ-9B görünümü (gerçek örnek: büyük, uzun kanatlı MALE sınıfı turboprop İHA): kanat 24 m, boy 11,7 m,
## yükseklik ~3,8 m; burun üstünde uydu anteni kamburu, ince uzun gövde, düz yüksek oranlı kanat ve uçta yukarı
## kıvrık kanatçık, yukarı V kuyruk ve altında dümenli karın yüzgeci (Y kuyruk), arkada dört palli itici pervane;
## karında elektro-optik küre. Kanat altında dörder istasyon. Ölçü kaynakları: docs/TEKNIK_BILGILER.md › MQ-9B.
## Gövde, tools/blender/mq9b_model.py ile üretilen modelden gelir (2.0 MQ-9B-1); model yoksa kod çizimi kullanılır.
## Pervane, mühimmat istasyonları, seyir ışıkları ve gövde yazısı koddan eklenir (yerleri modeldeki noktalardır).

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/mq9b.glb"
const MODEL_GROUND := 1.45          # gövde ekseninden tekerlek altına (mq9b_model.py GROUND)
const MODEL_LAMP_TIP := Vector3(11.90, 0.45, -0.40)   # kanat ucunda, hücum kenarına yakın
const STORE_SIZE := 1.25            # istasyon askısının ölçeği (mühimmat ölçeği yüklemeye göre değişir)
# Hareket (MQ-9B-3): kumanda yüzeyleri menteşe ekseninde, tekerler dingilde döner; takım kalkıştan sonra katlanır.
# Sahne (aircraft_view.gd) bunları gövdenin "controls", "wheels", "lights", "retract" bilgilerinden okur.
# Yukarı V kuyruk dümenleri tırmanışta ikisi birden yukarı, dönüşte dönüş yönüne açılır ("vtail"); karın
# yüzgecindeki istikamet dümeni dönüş yönüne açılır ("rudder").
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"RuddervatorL": ["vtail", -1.0], "RuddervatorR": ["vtail", 1.0], "Rudder": ["rudder", 0.0]}   # ad → tür, taraf
const WHEELS := ["Nose", "MainL", "MainR"]
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucu kıvrımının tepesinde beyaz çakar
const BEACONS := ["BeaconTop", "BeaconBelly"]  # sırttaki soğutma girişinde ve karında kırmızı döner ışık
# Katlanır takım: menteşe adı ("<ad>HingeA" → "<ad>HingeB") → [parçalar, katlanma açısı (derece), tür].
# Burun bacağı geriye, karındaki iki kapaklı yuvaya; ana bacaklar geriye ve içe, arka karına katlanır (katlı teker
# motor hava girişinin arkasında kalır, takım havada gizlenir). Açılar mq9b_model.py çıktısındaki "fold" ve "close" değerleridir.
const RETRACT := {
	"NoseLeg": [["NoseLeg", "NoseStrut", "NoseFork0", "NoseFork2", "NoseAxle", "WheelNose"], 90.4, "leg"],
	"MainLegL": [["MainLegL", "MainBraceL", "MainAxleL", "WheelMainL"], 99.8, "leg"],
	"MainLegR": [["MainLegR", "MainBraceR", "MainAxleR", "WheelMainR"], 99.8, "leg"],
	"NoseDoorL": [["NoseDoorL"], 88.4, "door"],
	"NoseDoorR": [["NoseDoorR"], -88.4, "door"],
}

const GROUND := 1.45                # gövde merkezinden tekerlek altına
## Gövde kesitleri: [z, yarı genişlik, üst, alt, merkez yüksekliği]; burnun üstü uydu anteni kamburu ile şişkin.
const FUSELAGE := [
	[-5.65, 0.02, 0.02, 0.02, -0.06], [-5.45, 0.28, 0.28, 0.24, -0.06], [-4.95, 0.46, 0.60, 0.40, -0.02],
	[-4.20, 0.54, 0.78, 0.45, 0.02], [-3.30, 0.55, 0.70, 0.48, 0.0], [-2.20, 0.52, 0.55, 0.48, 0.0],
	[-0.80, 0.50, 0.50, 0.47, 0.0], [1.00, 0.46, 0.48, 0.42, 0.03], [2.80, 0.38, 0.42, 0.34, 0.06],
	[4.20, 0.28, 0.32, 0.24, 0.10], [5.10, 0.16, 0.18, 0.15, 0.12], [5.45, 0.06, 0.07, 0.06, 0.12],
]
## Düz, uzun, hafif yukarı açılı kanat: [x, hücum kenarı z, veter, yükseklik, kalınlık oranı]
const WING := [
	[0.45, -1.00, 1.65, 0.10, 0.16], [3.00, -0.90, 1.38, 0.18, 0.15], [8.00, -0.62, 0.98, 0.36, 0.13],
	[12.00, -0.36, 0.58, 0.52, 0.11],
]
const STATIONS := [1.9, 3.4, 4.9, 6.4]   # kanat boyunca istasyon yerleri (x)
const LAMP_TIP := Vector3(12.0, 0.52, -0.30)
const PROPELLER_RADIUS := 1.15      # dört palli itici pervane
const PROPELLER_BLADES := 4


static func build(title: String) -> Node3D:
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.64, 0.66, 0.68))   # açık gri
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
	Kit.side_names(root, hull.mesh, title, 0.02, -2.4, 0.24, Color(0.07, 0.08, 0.1))
	# Kanat altı istasyonları: pilon modelde (mühimmat atılınca da kalır); istasyonun kendi askısı gizlenir.
	var index := 0
	while model.has_node("Station%d" % index):
		var at: Vector3 = (model.get_node("Station%d" % index) as Node3D).position
		Kit.munition(root, at, 0.3, skin, STORE_SIZE)
		var station: Node3D = root.get_child(root.get_child_count() - 1)
		station.get_child(0).visible = false
		index += 1
	var hub: Vector3 = (model.get_node("Propeller") as Node3D).position
	Kit.propeller(root, hub, PROPELLER_RADIUS, PROPELLER_BLADES, true, skin)   # siyah paller, gövde renginde göbek
	Kit.lamps(root, MODEL_LAMP_TIP)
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
	var root := Kit.root(GROUND)
	var skin := Kit.skin(Color(0.66, 0.68, 0.70))   # açık gri
	var dark := Kit.dark()
	var metal := Kit.metal()
	var edge := Kit.skin(Color(0.05, 0.055, 0.065))
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.10, -2.6, 0.24, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, skin, edge)
		# Yukarı V kuyruk yüzeyleri (dümen-irtifa)
		var foot := Vector3(side * 0.20, 0.26, 4.00)
		var tip := Vector3(side * 2.05, 2.30, 4.75)
		Kit.fin(root, [[foot, 1.15, 0.09], [foot.lerp(tip, 0.5), 0.86, 0.09], [tip, 0.56, 0.08]], skin, edge)
		for x in STATIONS:
			Kit.munition(root, Vector3(side * x, _wing_height(x) - 0.30, -0.40), 0.22, skin, 1.15)
		# Turboprop egzozu: arka gövdenin iki yanında kısa borular
		Kit.add(root, Kit.tube([[Vector3(side * 0.30, 0.10, 2.70), 0.07], [Vector3(side * 0.42, 0.08, 3.10), 0.06]]), metal)
	# Karın yüzgeci: V kuyruğun altında, ucu yere değmesin diye kısa
	Kit.fin(root, [[Vector3(0, -0.18, 4.15), 1.05, 0.09], [Vector3(0, -0.65, 4.45), 0.80, 0.09], [Vector3(0, -1.05, 4.75), 0.55, 0.08]],
		skin, edge)
	Kit.lamps(root, LAMP_TIP)
	Kit.turret(root, Vector3(0, -0.60, -3.55), 0.28, Color(0.50, 0.52, 0.55))
	# Sırttaki motor hava girişi
	Kit.add(root, Kit.tube([[Vector3(0, 0.40, 0.70), 0.03], [Vector3(0, 0.46, 1.00), 0.15], [Vector3(0, 0.44, 1.80), 0.13],
		[Vector3(0, 0.36, 2.40), 0.03]]), skin)
	Models.part(root, Kit.disc(0.11), Vector3(0, 0.46, 0.98), dark, Vector3(PI / 2.0, 0, 0))
	# Sırtta görüş hattı anteni
	Models.part(root, Models.box(Vector3(0.025, 0.26, 0.18)), Vector3(0, 0.64, -1.6), dark, Vector3(-0.25, 0, 0))
	Kit.propeller(root, Vector3(0, 0.12, 5.60), PROPELLER_RADIUS, PROPELLER_BLADES, true, dark)
	Kit.gear(root, [[Vector3(0, -0.40, -4.30), Vector3(0, -1.22, -4.40)],
		[Vector3(-0.40, -0.35, 0.50), Vector3(-1.45, -1.22, 0.60)], [Vector3(0.40, -0.35, 0.50), Vector3(1.45, -1.22, 0.60)]], 0.23)
	return root


## Kanadın x açıklığındaki orta yüksekliği (askı kanadın içinde bitsin diye).
static func _wing_height(x: float) -> float:
	for i in WING.size() - 1:
		var a: Array = WING[i]
		var b: Array = WING[i + 1]
		if x <= float(b[0]):
			return lerpf(float(a[3]), float(b[3]), inverse_lerp(float(a[0]), float(b[0]), x))
	return float(WING[WING.size() - 1][3])
