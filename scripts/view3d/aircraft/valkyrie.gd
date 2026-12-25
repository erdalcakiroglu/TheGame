extends RefCounted
## Valkyrie görünümü (gerçek örnek: jet motorlu, gizlilik için biçimlendirilmiş, rampadan kalkıp paraşütle inen "sadık
## kanat" İHA'sı): kanat 8,2 m, boy 9,1 m. Yanları keskin kenarlı düz yüzlü gövde, sırtta tek hava girişi, ok açılı
## orta kanat, dışa yatık V kuyruk, gövde sonunda alt rafın üstünde lüle. İniş takımı yoktur: gövde rampanın üstünde
## durur (KURALLAR §70); mühimmat iç yuvadadır (kanat altı istasyon yok). Ölçü kaynakları: docs/TEKNIK_BILGILER.md › Valkyrie.
## Gövde, tools/blender/valkyrie_model.py ile üretilen modelden gelir (2.0 Valkyrie-1); model yoksa kod çizimi kullanılır.
## Seyir ışıkları, jet izi ve kuyruk yazısı koddan eklenir. Kumanda yüzeyi ve ışık hareketi yalnızca modelde vardır.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/valkyrie.glb"
const MODEL_GROUND := 0.44          # gövde merkezinden düz karın altına (valkyrie_model.py GROUND)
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

## Kalkış ve iniş donanımı (2.0 Valkyrie-2..3; KURALLAR §70). Ölçüler tahmindir (docs/TEKNIK_BILGILER.md › Valkyrie).
## Roket güçlendirici: gövde arkasının altında, ekseni arkaya doğru aşağı eğik; yanınca bırakılır.
const BOOSTER_FRONT := Vector3(0, -0.62, 1.15)
const BOOSTER_BACK := Vector3(0, -0.98, 3.20)   # lüle ağzı
const BOOSTER_RADIUS := 0.17
## Fırlatma rampası: iki dingilli römork, üstünde burnu SEAT_PITCH kalkık çift ray. Uçağın merkezi römork zemin
## noktasının SEAT_HEIGHT üstündedir (römork yerel ekseninde -z kalkış yönü).
const SEAT_PITCH := 12.0
const SEAT_HEIGHT := 2.05
const RAIL_X := 0.36
const RAIL_SPAN := Vector2(-3.0, 2.6)           # rayın gövde boyunca başı ve sonu (gövde z)
const RAIL_TOP := -0.54                         # ray üstü (gövde y); kızaklar karına değer
const SHOES := [[-1.6, -0.42], [0.9, -0.44]]    # kızak: gövde z, karın y
const DECK := 0.72                              # römork şasisinin üstü (zeminden)
const FRAME_SPAN := Vector2(-3.6, 2.2)          # şasinin başı ve sonu (römork z)
const AXLES := [0.4, 1.4]
const WHEEL_RADIUS := 0.38
## Paraşüt: sırttaki kapaktan çıkar; ipler gövdenin üstündeki toplanma noktasında birleşir. Gölgelik çapı tahmin.
const CHUTE_HATCH := Vector3(0, 0.27, 2.80)
const CHUTE_CONFLUENCE := Vector3(0, 2.2, 0.9)  # iplerin birleştiği nokta (gövde ekseninde)
const CHUTE_FRONT := Vector3(0, 0.28, -0.60)    # bağlantının ön ayağı (uçak düz asılı iner)
const CANOPY_RADIUS := 8.0
const CANOPY_LIFT := 8.5                        # gölgelik ağzının toplanma noktasından yüksekliği
const CANOPY_GORES := 24
## Hava yastıkları: inişte karından açılan iki uzun yastık; uçak yere bunların üstünde iner.
const AIRBAG_X := 0.30
const AIRBAG_SPAN := Vector2(-2.4, 2.0)
const AIRBAG_RADIUS := 0.27
const AIRBAG_DEPTH := 0.52                      # şişince karnın altına uzandığı derinlik

const ORANGE := Color(0.93, 0.42, 0.08)
const CANOPY_WHITE := Color(0.92, 0.91, 0.87)
const FABRIC := Color(0.80, 0.79, 0.74)
const TRAILER := Color(0.30, 0.33, 0.25)        # zeytin yeşili römork
const RAIL := Color(0.42, 0.44, 0.45)


static func build(title: String) -> Node3D:
	var root := _build_model(title) if ResourceLoader.exists(MODEL_PATH) else _build_code(title)
	# Sahne iniş takımını "Gear" adlı çocukta arar; Valkyrie'de takım yoktur, düğüm boş kalır.
	var gear := Node3D.new()
	gear.name = "Gear"
	root.add_child(gear)
	_booster(root)
	return root


## Kalkış ve iniş donanımı (aircraft_view.gd bunları sahnede yönetir). seat_height ve airbag_depth metre.
static func recovery_parts() -> Dictionary:
	return {"launcher": launcher(), "parachute": parachute(), "airbags": airbags(), "laid_canopy": laid_canopy(),
		"seat_height": SEAT_HEIGHT, "seat_pitch_deg": SEAT_PITCH, "airbag_depth": AIRBAG_DEPTH}


## Römork zemininden gövde noktasına: uçak rampada burnu kalkık oturur.
static func seat_point(point: Vector3) -> Vector3:
	return Vector3(0, SEAT_HEIGHT, 0) + Basis(Vector3.RIGHT, deg_to_rad(SEAT_PITCH)) * point


## Roket güçlendirici ("Booster"): gövdeye iki ayakla bağlı silindir, koni burun, koyu lüle; "Flame" ateşte görünür.
static func _booster(root: Node3D) -> void:
	var node := Node3D.new()
	node.name = "Booster"
	root.add_child(node)
	var axis := (BOOSTER_BACK - BOOSTER_FRONT).normalized()
	var body := Models.material(Color(0.78, 0.77, 0.71), 0.6, 0.1)
	var dark := Kit.dark()
	Kit.add(node, Kit.tube([[BOOSTER_FRONT - axis * 0.24, 0.02], [BOOSTER_FRONT - axis * 0.14, 0.11],
		[BOOSTER_FRONT, BOOSTER_RADIUS], [BOOSTER_BACK - axis * 0.32, BOOSTER_RADIUS], [BOOSTER_BACK - axis * 0.16, 0.15]], 16), body)
	Kit.add(node, Kit.tube([[BOOSTER_BACK - axis * 0.18, 0.10], [BOOSTER_BACK, 0.135]], 16), dark)
	for band in [0.25, 0.72]:   # bağlantı kuşakları
		var at := BOOSTER_FRONT.lerp(BOOSTER_BACK, band)
		Kit.add(node, Kit.tube([[at - axis * 0.04, BOOSTER_RADIUS + 0.012], [at + axis * 0.04, BOOSTER_RADIUS + 0.012]], 16), dark)
		var top := Vector3(0, lerpf(-0.44, -0.40, band), at.z)
		var height := top.y - (at.y + BOOSTER_RADIUS) + 0.02
		Models.part(node, Models.box(Vector3(0.05, height, 0.10)), Vector3(0, top.y - height / 2.0 + 0.01, at.z), dark)
	var flame := Node3D.new()
	flame.name = "Flame"
	flame.position = BOOSTER_BACK + axis * 0.01
	flame.basis = Basis.looking_at(-axis, Vector3.UP)   # alev +z yönünde uzar
	flame.visible = false
	node.add_child(flame)
	Models.part(flame, Kit.disc(0.12), Vector3.ZERO, Kit._glow_material(Color(3.0, 2.6, 1.9)), Vector3(PI / 2.0, 0, 0))
	# Katı yakıtlı roket: uzun turuncu alev, parlak sarı-beyaz çekirdek (art yakıcıdan daha sarı ve kalın)
	Kit._flame(flame, 0.26, 4.2, [Color(1.6, 0.9, 0.3, 0.7), Color(1.3, 0.55, 0.18, 0.45), Color(0.8, 0.35, 0.12, 0.0)], false)
	Kit._flame(flame, 0.20, 2.8, [Color(2.6, 2.3, 1.6, 1.0), Color(2.0, 1.1, 0.35, 0.8), Color(1.2, 0.45, 0.15, 0.0)], true)
	Kit._flame(flame, 0.15, 1.4, [Color(3.0, 2.8, 2.4, 1.0), Color(2.2, 1.6, 0.8, 0.6), Color(1.4, 0.6, 0.2, 0.0)], true)


## Fırlatma rampası: zeytin yeşili iki dingilli römork, çeki demiri, kriko ayağı, şasiden kalkan ayaklar ve eğik
## çift ray. Zemin y = 0; uçak `seat_point` ile yerleşir.
static func launcher() -> Node3D:
	var root := Node3D.new()
	root.name = "Launcher"
	var paint := Models.material(TRAILER, 0.75, 0.15)
	var steel := Models.material(RAIL, 0.45, 0.6)
	var dark := Kit.dark()
	var tyre := Models.material(Color(0.05, 0.05, 0.05), 0.9)
	var length := FRAME_SPAN.y - FRAME_SPAN.x
	var middle := (FRAME_SPAN.x + FRAME_SPAN.y) / 2.0
	for side in [-1.0, 1.0]:   # şasi boyunca iki kiriş
		Models.part(root, Models.box(Vector3(0.14, 0.20, length)), Vector3(side * 0.55, DECK - 0.10, middle), paint)
	for z in [FRAME_SPAN.x + 0.1, -1.6, 0.2, FRAME_SPAN.y - 0.1]:   # traversler (güçlendirici arkada araya girmez)
		if z > 0.6 and z < FRAME_SPAN.y - 0.2:
			continue
		Models.part(root, Models.box(Vector3(1.24, 0.14, 0.14)), Vector3(0, DECK - 0.10, z), paint)
	for z in AXLES:
		Models.part(root, Models.box(Vector3(2.0, 0.10, 0.10)), Vector3(0, WHEEL_RADIUS, z), dark)
		for side in [-1.0, 1.0]:
			Models.part(root, Models.cylinder(WHEEL_RADIUS, WHEEL_RADIUS, 0.26, 20), Vector3(side * 0.95, WHEEL_RADIUS, z),
				tyre, Vector3(0, 0, PI / 2.0))
			Models.part(root, Models.cylinder(0.18, 0.18, 0.28, 12), Vector3(side * 0.95, WHEEL_RADIUS, z), steel,
				Vector3(0, 0, PI / 2.0))
			Models.part(root, Models.box(Vector3(0.10, 0.20, 0.30)), Vector3(side * 0.62, (DECK + WHEEL_RADIUS) / 2.0, z), paint)
	for side in [-1.0, 1.0]:   # çamurluklar: iki tekerin üstünde tek parça
		Models.part(root, Models.box(Vector3(0.34, 0.04, 1.9)), Vector3(side * 0.95, WHEEL_RADIUS * 2.0 + 0.10, 0.9), paint)
	# Çeki demiri: şasinin önünden ortadaki kancaya üçgen
	var hitch := Vector3(0, 0.55, FRAME_SPAN.x - 1.3)
	for side in [-1.0, 1.0]:
		var from := Vector3(side * 0.55, DECK - 0.12, FRAME_SPAN.x)
		_strut(root, from, hitch, 0.09, paint)
	Models.part(root, Models.cylinder(0.08, 0.08, 0.10, 12), hitch + Vector3(0, 0, -0.08), dark, Vector3(PI / 2.0, 0, 0))
	var jack := Vector3(0, 0, FRAME_SPAN.x - 0.6)
	_strut(root, jack + Vector3(0, 0.12, 0), jack + Vector3(0, 0.62, 0), 0.05, steel)
	Models.part(root, Models.cylinder(0.08, 0.08, 0.06, 12), jack + Vector3(0, 0.06, 0), tyre, Vector3(0, 0, PI / 2.0))
	# Eğik çift ray, kızaklar ve rayı şasiye bağlayan ayaklar
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(SEAT_PITCH))
	var rail_length := RAIL_SPAN.y - RAIL_SPAN.x
	for side in [-1.0, 1.0]:
		var center := seat_point(Vector3(side * RAIL_X, RAIL_TOP - 0.11, (RAIL_SPAN.x + RAIL_SPAN.y) / 2.0))
		var rail := Models.part(root, Models.box(Vector3(0.12, 0.22, rail_length)), center, steel)
		rail.basis = tilt
		for shoe: Array in SHOES:
			var height: float = shoe[1] - RAIL_TOP
			var part := Models.part(root, Models.box(Vector3(0.10, height, 0.22)),
				seat_point(Vector3(side * RAIL_X, RAIL_TOP + height / 2.0, shoe[0])), dark)
			part.basis = tilt
		for z in [-2.6, -0.6, 1.6]:
			var top := seat_point(Vector3(side * RAIL_X, RAIL_TOP - 0.22, z))
			var foot := Vector3(side * 0.55, DECK, top.z)
			_strut(root, foot, top, 0.07, paint)
			_strut(root, Vector3(side * 0.55, DECK, top.z + 0.5), top, 0.05, paint)   # çapraz destek
	for z in [-2.2, -0.2]:   # raylar arası bağ (güçlendiricinin önünde)
		var tie := Models.part(root, Models.box(Vector3(RAIL_X * 2.0, 0.08, 0.10)), seat_point(Vector3(0, RAIL_TOP - 0.18, z)), steel)
		tie.basis = tilt
	return root


## İki nokta arasında kare kesitli çubuk.
static func _strut(parent: Node3D, a: Vector3, b: Vector3, width: float, material: Material) -> void:
	var part := Models.part(parent, Models.box(Vector3(width, width, a.distance_to(b))), (a + b) / 2.0, material)
	part.basis = Basis.looking_at(b - a, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.BACK)


## Paraşüt ("Parachute"): kökü sırttaki kapakta. Turuncu-beyaz dilimli kubbe, ağzından toplanma noktasına ipler,
## oradan gövdeye iki ayaklı bağlantı. Açılırken sahne kökten büyütür.
static func parachute() -> Node3D:
	var root := Node3D.new()
	root.name = "Parachute"
	root.position = CHUTE_HATCH
	root.visible = false
	var confluence := CHUTE_CONFLUENCE - CHUTE_HATCH
	var rim_center := confluence + Vector3(0, CANOPY_LIFT, 0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 7
	var profile: Array[Vector2] = []   # (yarıçap, yükseklik): tepeden ağza
	for i in RINGS + 1:
		var u := float(i) / RINGS
		profile.append(Vector2(CANOPY_RADIUS * sin(u * PI / 2.0), CANOPY_RADIUS * 0.5 * cos(u * PI / 2.0)))
	profile.append(Vector2(CANOPY_RADIUS * 0.94, -CANOPY_RADIUS * 0.08))   # içe kıvrılan etek
	profile[0].x = CANOPY_RADIUS * 0.05   # tepe deliği
	for gore in CANOPY_GORES:
		surface.set_color(ORANGE if gore % 2 == 0 else CANOPY_WHITE)
		var a0 := TAU * gore / CANOPY_GORES
		var a1 := TAU * (gore + 1) / CANOPY_GORES
		for i in profile.size() - 1:
			var p := profile[i]
			var q := profile[i + 1]
			var billow := 1.0 + 0.04 * sin(float(i + 1) / profile.size() * PI)   # dilim ortası hafif şişkin
			var corners := [
				Vector3(cos(a0) * p.x, p.y, sin(a0) * p.x), Vector3(cos(a1) * p.x, p.y, sin(a1) * p.x),
				Vector3(cos(a1) * q.x, q.y, sin(a1) * q.x), Vector3(cos(a0) * q.x, q.y, sin(a0) * q.x)]
			var mid := (a0 + a1) / 2.0
			var bulge := Vector3(cos(mid) * (p.x + q.x) / 2.0 * billow, (p.y + q.y) / 2.0 + 0.05, sin(mid) * (p.x + q.x) / 2.0 * billow)
			for k in 4:
				surface.add_vertex(rim_center + corners[k])
				surface.add_vertex(rim_center + corners[(k + 1) % 4])
				surface.add_vertex(rim_center + bulge)
	surface.generate_normals()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.9
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var canopy := MeshInstance3D.new()
	canopy.name = "Canopy"
	canopy.mesh = surface.commit()
	canopy.material_override = cloth
	root.add_child(canopy)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	var skirt := profile[profile.size() - 1]
	for gore in CANOPY_GORES:
		var angle := TAU * gore / CANOPY_GORES
		lines.add_vertex(rim_center + Vector3(cos(angle) * skirt.x, skirt.y, sin(angle) * skirt.x))
		lines.add_vertex(confluence)
	for end in [Vector3.ZERO, CHUTE_FRONT - CHUTE_HATCH]:
		lines.add_vertex(confluence)
		lines.add_vertex(end)
	var cord := StandardMaterial3D.new()
	cord.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cord.albedo_color = Color(0.22, 0.22, 0.2)
	var rigging := MeshInstance3D.new()
	rigging.name = "Lines"
	rigging.mesh = lines.commit()
	rigging.material_override = cord
	rigging.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rigging)
	_strut(root, confluence, Vector3.ZERO, 0.03, cord)   # sırttaki kapaktan çıkan ana kayış
	_strut(root, confluence, CHUTE_FRONT - CHUTE_HATCH, 0.03, cord)
	return root


## Hava yastıkları ("Airbags"): kökü karın hizasında; sahne y ve x ölçeğini şişme payıyla büyütür.
static func airbags() -> Node3D:
	var root := Node3D.new()
	root.name = "Airbags"
	root.position = Vector3(0, -MODEL_GROUND, 0)
	root.visible = false
	var fabric := Models.material(FABRIC, 0.85)
	var center_y := -(AIRBAG_DEPTH - AIRBAG_RADIUS)
	for side in [-1.0, 1.0]:
		var points := []
		for z: float in [AIRBAG_SPAN.x - 0.15, AIRBAG_SPAN.x, AIRBAG_SPAN.x + 0.3, AIRBAG_SPAN.y - 0.3, AIRBAG_SPAN.y, AIRBAG_SPAN.y + 0.15]:
			var end: bool = z < AIRBAG_SPAN.x + 0.01 or z > AIRBAG_SPAN.y - 0.01
			var radius: float = AIRBAG_RADIUS * (0.25 if z < AIRBAG_SPAN.x or z > AIRBAG_SPAN.y else (0.8 if end else 1.0))
			points.append([Vector3(side * AIRBAG_X, center_y, z), radius])
		Kit.add(root, Kit.tube(points, 14), fabric)
	return root


## Yere inmiş paraşüt ("LaidCanopy"): rüzgâr altında yere serilmiş, buruşuk turuncu-beyaz örtü. Zemin y = 0;
## -z yönü uçağa bakar.
static func laid_canopy() -> Node3D:
	var root := Node3D.new()
	root.name = "LaidCanopy"
	root.visible = false
	var orange := Models.material(ORANGE, 0.95)
	var white := Models.material(CANOPY_WHITE, 0.95)
	var folds := [[Vector3(0, 0.12, 0), Vector3(3.2, 0.25, 4.2), orange], [Vector3(0.9, 0.18, 1.2), Vector3(2.0, 0.3, 2.6), white],
		[Vector3(-1.1, 0.16, -0.8), Vector3(1.8, 0.28, 2.2), white], [Vector3(0.4, 0.22, 2.6), Vector3(1.6, 0.3, 1.6), orange]]
	for fold: Array in folds:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 16
		mesh.rings = 8
		var part := Models.part(root, mesh, fold[0], fold[2])
		part.scale = fold[1] * Vector3(1, 1, 1)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	for x in [-1.6, -0.6, 0.6, 1.6]:
		lines.add_vertex(Vector3(x, 0.08, -3.6))
		lines.add_vertex(Vector3(0, 0.08, -9.0))
	var cord := StandardMaterial3D.new()
	cord.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cord.albedo_color = Color(0.22, 0.22, 0.2)
	var rigging := MeshInstance3D.new()
	rigging.mesh = lines.commit()
	rigging.material_override = cord
	root.add_child(rigging)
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


## Valkyrie boyası: orta açık gri, yarı mat, seyrek panel çizgisi, ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.matte(color)
	paint.set_shader_parameter("roughness", 0.60)
	paint.set_shader_parameter("specular", 0.28)
	paint.set_shader_parameter("panel_size", Vector2(1.4, 1.0))
	paint.set_shader_parameter("line_dark", 0.12)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint


## Blender modeli bulunamazsa kullanılan kod çizimi (Valkyrie-0).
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
