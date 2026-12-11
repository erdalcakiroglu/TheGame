extends RefCounted
## HONAZ görünümü (gerçek örnek: jet motorlu, gizlilik için biçimlendirilmiş, rampadan kalkıp paraşütle inen "sadık
## kanat" İHA'sı): kanat 8,2 m, boy 9,1 m. Yanları keskin kenarlı düz yüzlü gövde, sırtta tek hava girişi, ok açılı
## orta kanat, dışa yatık V kuyruk, gövde sonunda alt rafın üstünde lüle. İniş takımı yoktur: gövde rampanın üstünde
## durur (KURALLAR §70); mühimmat iç yuvadadır (kanat altı istasyon yok). Ölçü kaynakları: docs/TEKNIK_BILGILER.md › HONAZ.
## Gövde, tools/blender/honaz_model.py ile üretilen modelden gelir (2.0 HONAZ-1); model yoksa kod çizimi kullanılır.
## Seyir ışıkları, jet izi ve kuyruk yazısı koddan eklenir. Kumanda yüzeyi ve ışık hareketi yalnızca modelde vardır.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/honaz.glb"
const MODEL_GROUND := 0.44          # gövde merkezinden düz karın altına (honaz_model.py GROUND)
const MODEL_LAMP_TIP := Vector3(4.10, -0.22, 2.16)   # kanat ucunda, hücum kenarına yakın
const MODEL_NOZZLE_RADIUS := 0.14
# Kuyruk yazısı (adın ilk sözcüğü): V kuyruğun dış yüzünde (modeldeki FIN_ROOT, FIN_CANT, FIN satırlarıyla aynı yer).
const FIN_ROOT := Vector2(0.20, 0.12)
const FIN_CANT := 40.0
const FIN_TEXT := Vector3(0.45, 3.70, 0.035)   # kökten uzaklık, z (yazı ortası), yüzeyden çıkış
# Kanatçıklar yatışta, V kuyruk dümenleri hem yunuslamada hem dönüşte çalışır (aircraft_view.gd "vtail").
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"RuddervatorL": ["vtail", -1.0], "RuddervatorR": ["vtail", 1.0]}   # ad → tür, taraf
const STROBES := ["StrobeL", "StrobeR"]        # kanat ucunda beyaz çakar
const BEACONS := ["BeaconTop", "BeaconBelly"]  # sırtta ve karında kırmızı döner ışık

const GROUND := 0.50                # kod çizimi: gövde merkezinden karın altına (takım yok)
## Gövde kesitinin köşeleri: yan kenarlar (chine) keskin, sırt dar, karın düz.
const SHAPE := [Vector2(1, 0), Vector2(0.62, 0.62), Vector2(0.30, 1), Vector2(-0.30, 1), Vector2(-0.62, 0.62),
	Vector2(-1, 0), Vector2(-0.70, -0.90), Vector2(-0.40, -1), Vector2(0.40, -1), Vector2(0.70, -0.90)]
## Gövde: [z, yarı genişlik, üst, alt, merkez yüksekliği]
const BODY := [
	[-4.55, 0.02, 0.02, 0.02, -0.08], [-3.90, 0.30, 0.20, 0.18, -0.06], [-2.90, 0.52, 0.36, 0.34, -0.02],
	[-1.40, 0.62, 0.46, 0.44, 0.0], [0.60, 0.64, 0.50, 0.46, 0.0], [2.60, 0.56, 0.44, 0.42, 0.02],
	[3.90, 0.40, 0.36, 0.30, 0.06], [4.40, 0.30, 0.30, 0.22, 0.08],
]
## Kanat: [x, hücum kenarı z, veter, yükseklik, kalınlık oranı]
const WING := [[0.55, -0.70, 2.50, -0.02, 0.07], [2.20, 0.30, 1.55, 0.0, 0.06], [4.10, 1.45, 0.72, 0.03, 0.05]]
const LAMP_TIP := Vector3(4.10, 0.03, 1.60)
const NOZZLE := Vector3(0, 0.12, 4.42)
const NOZZLE_RADIUS := 0.18


static func build(title: String) -> Node3D:
	var root := _build_model(title) if ResourceLoader.exists(MODEL_PATH) else _build_code(title)
	# Sahne iniş takımını "Gear" adlı çocukta arar; HONAZ'da takım yoktur, düğüm boş kalır.
	var gear := Node3D.new()
	gear.name = "Gear"
	root.add_child(gear)
	return root


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.46, 0.49, 0.52))
	var materials := {
		"skin": skin,
		"skin_dark": _paint(Color(0.36, 0.38, 0.41)),
		"dark": Kit.dark(),
		"nozzle": Models.material(Color(0.10, 0.10, 0.11), 0.5, 0.45),
		"metal": Models.material(Color(0.55, 0.56, 0.58), 0.38, 0.65),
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
	for side in [-1.0, 1.0]:
		var up := Vector3(side * sin(deg_to_rad(FIN_CANT)), cos(deg_to_rad(FIN_CANT)), 0)
		var right := Vector3(0, 0, -side)
		var outward := right.cross(up)
		var at := Vector3(side * FIN_ROOT.x, FIN_ROOT.y, FIN_TEXT.y) + up * FIN_TEXT.x + outward * FIN_TEXT.z
		Kit.lettering(root, title.get_slice(" ", 0), at, right, up, 0.12, Color(0.20, 0.21, 0.23))   # yalnız kısa ad
	Kit.lamps(root, MODEL_LAMP_TIP)
	var nozzle: Vector3 = (model.get_node("NozzleEnd") as Node3D).position
	Kit.exhaust(root, nozzle, MODEL_NOZZLE_RADIUS, false)   # art yakıcı yok
	root.set_meta("controls", _controls(model))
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


## HONAZ boyası: orta açık gri, yarı mat, seyrek panel çizgisi, ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.matte(color)
	paint.set_shader_parameter("roughness", 0.60)
	paint.set_shader_parameter("specular", 0.28)
	paint.set_shader_parameter("panel_size", Vector2(1.4, 1.0))
	paint.set_shader_parameter("line_dark", 0.12)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint


## Blender modeli bulunamazsa kullanılan kod çizimi (HONAZ-0).
static func _build_code(title: String) -> Node3D:
	var root := Kit.root(GROUND)
	var skin := Kit.matte(Color(0.42, 0.45, 0.48))   # orta gri, mat
	var panel := Kit.matte(Color(0.38, 0.41, 0.44))
	var dark := Kit.dark()
	var metal := Kit.metal()
	var hull := Kit.faceted(BODY, SHAPE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.05, -2.2, 0.18, Color(0.12, 0.13, 0.15))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, panel)
		# Dışa yatık V kuyruk
		var foot := Vector3(side * 0.40, 0.40, 2.70)
		var tip := Vector3(side * 1.70, 1.62, 3.95)
		Kit.fin(root, [[foot, 1.55, 0.05], [foot.lerp(tip, 0.5), 1.05, 0.05], [tip, 0.62, 0.05]], panel)
	# Sırttaki hava girişi: kanat hizasının önünde, gövdeye gömülü ağız
	var intake: Array = []
	for s in [[-1.55, 0.40, 0.44, 0.58], [-1.00, 0.44, 0.48, 0.66], [0.40, 0.40, 0.46, 0.60], [1.60, 0.18, 0.44, 0.48]]:
		intake.append(PackedVector3Array([Vector3(s[1], s[2], s[0]), Vector3(s[1] * 0.6, s[3], s[0]),
			Vector3(-s[1] * 0.6, s[3], s[0]), Vector3(-s[1], s[2], s[0])]))
	Kit.add(root, Kit.loft(intake, true), skin)
	var mouth: Array = []
	for z in [-1.56, -1.52]:
		mouth.append(PackedVector3Array([Vector3(0.36, 0.45, z), Vector3(0.22, 0.56, z), Vector3(-0.22, 0.56, z),
			Vector3(-0.36, 0.45, z)]))
	Kit.add(root, Kit.loft(mouth, true), dark)
	# Jet çıkışı: gövde sonunda, art yakıcısız
	Kit.add(root, Kit.tube([[Vector3(0, 0.12, 3.95), 0.24], [NOZZLE, 0.20]], 16), metal)
	Models.part(root, Kit.disc(NOZZLE_RADIUS), NOZZLE + Vector3(0, 0, 0.005), dark, Vector3(PI / 2.0, 0, 0))
	Kit.exhaust(root, NOZZLE + Vector3(0, 0, 0.01), NOZZLE_RADIUS * 0.8, false)
	Kit.lamps(root, LAMP_TIP)
	return root
