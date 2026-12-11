extends RefCounted
## HONAZ görünümü (gerçek örnek: jet motorlu, gizlilik için biçimlendirilmiş, rampadan kalkıp paraşütle inen "sadık
## kanat" İHA'sı): kanat 8,2 m, boy 9,1 m. Yanları keskin kenarlı yamuk kesitli gövde, sırtta tek hava girişi, ok açılı
## orta kanat, dışa yatık V kuyruk, gövde sonunda üstten çıkan egzoz. İniş takımı yoktur: gövde rampanın üstünde durur
## (KURALLAR §70). Ölçü kaynakları: docs/TEKNIK_BILGILER.md › HONAZ.
## 2.0 HONAZ-0: kod çizimi; Blender modeli sonraki iş paketidir.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const GROUND := 0.50                # gövde merkezinden karın altına (takım yok)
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
	return _build_code(title)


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
