extends RefCounted
## AĞRI görünümü (gerçek örnek: büyük, uzun kanatlı MALE sınıfı turboprop İHA): kanat 24 m, boy 11,7 m,
## yükseklik ~3,8 m; burun üstünde uydu anteni kamburu, ince uzun gövde, düz yüksek oranlı kanat, yukarı V kuyruk ve
## altında karın yüzgeci (Y kuyruk), arkada üç palli itici pervane; burun altında elektro-optik küre.
## Kanat altında dörder istasyon. Ölçü kaynakları: docs/TEKNIK_BILGILER.md › AĞRI.
## Şimdilik kod çizimidir; Blender modeli (2.0 AĞRI-1) gelince gövde modelden kurulacak.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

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
const PROPELLER_RADIUS := 1.05


static func build(title: String) -> Node3D:
	return _build_code(title)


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
	Kit.propeller(root, Vector3(0, 0.12, 5.60), PROPELLER_RADIUS, 3, true, dark)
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
