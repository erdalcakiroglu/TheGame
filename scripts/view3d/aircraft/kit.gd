extends RefCounted
## 3D görünüm: kodla uçak modeli kurmak için ortak parçalar. Ölçüler metre, burun -Z yönünde.
## Yalnızca görünümdür; oyun kuralı içermez.

const Models := preload("res://scripts/view3d/models.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const SKIN_SHADER := preload("res://scripts/view3d/aircraft/skin.gdshader")

const RING := 28


## Boş model kökü. ground_height: gövde merkezinden tekerlek altına uzaklık.
static func root(ground_height: float) -> Node3D:
	var node := Node3D.new()
	node.set_meta("ground_height", ground_height)
	return node


static func skin(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SKIN_SHADER
	material.set_shader_parameter("paint", color)
	return material


## Mat koyu boya (jetler): güneşte beyaz parlamaz.
static func matte(color: Color) -> ShaderMaterial:
	var material := skin(color)
	material.set_shader_parameter("roughness", 0.68)
	material.set_shader_parameter("metallic", 0.05)
	material.set_shader_parameter("specular", 0.22)
	return material


static func metal() -> StandardMaterial3D:
	return Models.material(Color(0.32, 0.33, 0.35), 0.3, 0.85)


static func dark() -> StandardMaterial3D:
	return Models.material(Color(0.045, 0.048, 0.055), 0.35, 0.5)


static func add(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	return Models.part(parent, mesh, Vector3.ZERO, material)


## Yumuşak gövde. stations: [z, yarı genişlik, üst, alt, merkez yüksekliği]
static func fuselage(stations: Array) -> ArrayMesh:
	var rings: Array = []
	for i in stations.size() - 1:
		for k in 4:
			rings.append(_round_ring(stations, i, k / 4.0))
	rings.append(_round_ring(stations, stations.size() - 2, 1.0))
	return loft(rings)


## Verilen kesitler arasını yumuşatarak (Catmull-Rom) ara kesit üretir.
static func _round_ring(stations: Array, index: int, t: float) -> PackedVector3Array:
	var values: Array = []
	for column in 5:
		var p0: float = stations[maxi(index - 1, 0)][column]
		var p1: float = stations[index][column]
		var p2: float = stations[index + 1][column]
		var p3: float = stations[mini(index + 2, stations.size() - 1)][column]
		var value := lerpf(p1, p2, t) if column == 0 else cubic_interpolate(p1, p2, p0, p3, t)
		if column > 0 and column < 4:
			value = maxf(value, 0.01)
		values.append(value)
	var ring := PackedVector3Array()
	for j in RING:
		var angle := TAU * j / RING
		var c := cos(angle)
		var s := sin(angle)
		# Köşeleri hafif dolgun elips: gövde yanları düzleşir.
		ring.append(Vector3(signf(c) * pow(absf(c), 0.85) * values[1],
			values[4] + signf(s) * pow(absf(s), 0.85) * (values[2] if s > 0 else values[3]), values[0]))
	return ring


## Köşeli (az görünürlüklü) gövde: shape, birim kesitin köşeleridir.
static func faceted(stations: Array, shape: Array) -> ArrayMesh:
	var rings: Array = []
	for s in stations:
		var ring := PackedVector3Array()
		for p in shape:
			ring.append(Vector3(p.x * s[1], s[4] + p.y * (s[2] if p.y > 0 else s[3]), s[0]))
		rings.append(ring)
	return loft(rings, true)


## Kanat profili: hücum kenarı noktasından veter boyunca; `up` kalınlık yönüdür.
static func section(leading: Vector3, chord: Vector3, up: Vector3, thickness: float, camber := 0.07) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var half := RING / 2
	for j in RING:
		var upper := j <= half
		var x := (1.0 - cos(PI * (float(j) / half if upper else float(RING - j) / half))) / 2.0
		var y := 5.0 * thickness * (0.2969 * sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * pow(x, 3) - 0.1015 * pow(x, 4))
		ring.append(leading + chord * x + up * (camber * x * (1.0 - x) + (y if upper else -y)) * chord.length())
	return ring


## Yatay kanat yarısı. sections: [x, hücum kenarı z, veter, yükseklik, kalınlık oranı]; side: -1 sol, 1 sağ.
## edge verilirse hücum kenarına koyu şerit çekilir.
static func wing(parent: Node3D, sections: Array, side: float, material: Material, edge: Material = null) -> void:
	var rings: Array = []
	for s in sections:
		rings.append(section(Vector3(side * s[0], s[3], s[1]), Vector3(0, 0, s[2]), Vector3.UP, s[4]))
	add(parent, loft(rings), material)
	if edge != null:
		var line: Array = []
		for s in sections:
			line.append([Vector3(side * s[0], s[3], s[1] + 0.035), maxf(0.02, s[2] * s[4] * 0.34)])
		add(parent, tube(line, 8), edge)


## Dik veya eğik kuyruk yüzeyi. sections: [hücum kenarı noktası, veter, kalınlık oranı]
static func fin(parent: Node3D, sections: Array, material: Material, edge: Material = null) -> void:
	var span: Vector3 = sections[sections.size() - 1][0] - sections[0][0]
	var across := span.cross(Vector3.BACK).normalized()
	var rings: Array = []
	for s in sections:
		rings.append(section(s[0], Vector3(0, 0, s[1]), across, s[2], 0.0))
	add(parent, loft(rings), material)
	if edge != null:
		var line: Array = []
		for s in sections:
			line.append([s[0] + Vector3(0, 0, 0.04), maxf(0.02, s[1] * s[2] * 0.4)])
		add(parent, tube(line, 8), edge)


## Yuvarlak kesitli çubuk: [[merkez, yarıçap], ...]
static func tube(points: Array, sides := 14) -> ArrayMesh:
	var rings: Array = []
	for i in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)][0] - points[maxi(i - 1, 0)][0]).normalized()
		var first := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var second := along.cross(first)
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU * j / sides
			ring.append(points[i][0] + (first * cos(angle) + second * sin(angle)) * points[i][1])
		rings.append(ring)
	return loft(rings)


## Kesit halkalarını birleştirip uçları kapatır; yüzeylerin dışa bakmasını kendisi sağlar.
## hard: halkanın her köşesi keskin kenar olur.
static func loft(rings: Array, hard := false) -> ArrayMesh:
	var count: int = rings[0].size()
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var groups := PackedInt32Array()
	var indices := PackedInt32Array()
	var around := PackedFloat32Array()   # kesit çevresinde biriken uzunluk (doku koordinatı, metre)
	around.resize(rings.size())
	for j in count:
		var along := 0.0
		var start := vertices.size()
		for r in rings.size():
			if r > 0:
				along += _centre(rings[r]).distance_to(_centre(rings[r - 1]))
			var next: Vector3 = rings[r][(j + 1) % count]
			var width: float = next.distance_to(rings[r][j])
			vertices.append(rings[r][j])
			uvs.append(Vector2(along, around[r]))
			vertices.append(next)
			uvs.append(Vector2(along, around[r] + width))
			around[r] += width
			for k in 2:
				groups.append(j if hard else 0)
		for r in rings.size() - 1:
			var a := start + r * 2
			indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	for end in [0, rings.size() - 1]:
		var middle := vertices.size()
		vertices.append(_centre(rings[end]))
		vertices.append_array(rings[end])
		for j in count + 1:
			uvs.append(Vector2.ZERO)
			groups.append(count + (1 if end > 0 else 0) if hard else 0)
		for j in count:
			var a := middle + 1 + j
			var b := middle + 1 + (j + 1) % count
			indices.append_array([middle, a, b] if end == 0 else [middle, b, a])
	var volume := 0.0
	for i in range(0, indices.size(), 3):
		volume += vertices[indices[i]].dot(vertices[indices[i + 1]].cross(vertices[indices[i + 2]]))
	var order: Array = [0, 2, 1] if volume > 0.0 else [0, 1, 2]   # Godot'da ön yüz saat yönündedir
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		for k in order:
			var index := indices[i + k]
			surface.set_smooth_group(groups[index])
			surface.set_uv(uvs[index])
			surface.add_vertex(vertices[index])
	surface.generate_normals()
	surface.index()
	return surface.commit()


static func _centre(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in ring:
		sum += point
	return sum / ring.size()


## Pervane: adı "Propeller" ile başlar; sahne döndürür. pusher: göbek ucu arkaya bakar.
static func propeller(parent: Node3D, at: Vector3, radius: float, blades: int, pusher: bool, spinner: Material,
		label := "Propeller") -> void:
	var node := Node3D.new()
	node.name = label
	node.position = at
	parent.add_child(node)
	var hub := radius * 0.17
	var out := 1.0 if pusher else -1.0
	add(node, tube([[Vector3(0, 0, -out * hub * 0.9), hub], [Vector3(0, 0, out * hub * 0.6), hub * 0.85],
		[Vector3(0, 0, out * hub * 2.2), 0.015]]), spinner)
	var black := dark()
	var arms := Node3D.new()
	arms.name = "Blades"
	node.add_child(arms)
	for i in blades:
		var arm := Node3D.new()
		arm.rotation.z = TAU * i / blades
		arms.add_child(arm)
		var blade: Array = []
		for s in [[0.10, 0.12, 0.10], [0.40, 0.20, 0.09], [0.80, 0.16, 0.07], [1.0, 0.07, 0.06]]:
			var chord: float = s[1] * radius
			blade.append(section(Vector3(-chord / 2.0, s[0] * radius, 0), Vector3(chord, 0, chord * 0.35), Vector3.BACK, s[2]))
		add(arm, loft(blade), black)
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://scripts/view3d/aircraft/propeller.gdshader")
	blur.set_shader_parameter("blades", float(blades))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	var plate := Models.part(node, quad, Vector3.ZERO, blur)
	plate.name = "Blur"
	plate.visible = false
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func set_spinning(propeller: Node3D, spinning: bool) -> void:
	propeller.get_node("Blades").visible = not spinning
	propeller.get_node("Blur").visible = spinning


## Üç tekerlekli iniş takımı. legs: [üst nokta, tekerlek merkezi]; havadayken sahne gizler.
static func gear(parent: Node3D, legs: Array, wheel: float) -> void:
	var node := Node3D.new()
	node.name = "Gear"
	parent.add_child(node)
	var steel := metal()
	var rubber := dark()
	for leg in legs:
		var down: Vector3 = leg[1] - leg[0]
		var strut := Models.part(node, Models.cylinder(wheel * 0.2, wheel * 0.2, down.length(), 8), leg[0] + down / 2.0, steel)
		strut.quaternion = Quaternion(Vector3.UP, -down.normalized())
		Models.part(node, Models.cylinder(wheel, wheel, wheel * 0.65, 18), leg[1], rubber, Vector3(0, 0, PI / 2.0))
		Models.part(node, Models.cylinder(wheel * 0.42, wheel * 0.42, wheel * 0.72, 12), leg[1], steel, Vector3(0, 0, PI / 2.0))


## Ortak kanat altı askısı. Görünen mühimmatı yüklemeye göre show_stores seçer.
static func munition(parent: Node3D, at: Vector3, pylon: float, body: Material, size := 1.0) -> void:
	var black := dark()
	# İstasyon: pilon sabit durur, altındaki mühimmat ("Store") yüklemeye göre gösterilir ve ölçeklenir.
	var station := Node3D.new()
	station.name = "Station%d" % parent.get_child_count()
	station.position = at
	parent.add_child(station)
	Models.part(station, Models.box(Vector3(0.05, pylon, 0.42 * size)), Vector3(0, 0.05 * size + pylon / 2.0, 0.05), metal())
	var store := Node3D.new()
	store.name = "Store"
	store.scale = Vector3.ONE * size
	station.add_child(store)
	# Mühimmat biçimleri (KURALLAR §42, data/view3d.json › store_shape): hepsi kurulur, yüklenen mühimmatınki gösterilir.
	for shape in STORE_SHAPES:
		var model := Node3D.new()
		model.name = shape
		model.visible = shape == DEFAULT_STORE_SHAPE
		store.add_child(model)
		_store_shape(model, shape, body, black)


const STORE_SHAPES := ["missile", "rocket", "mamc", "maml", "mamt", "bomb", "teber", "glide", "som"]


## Köşeleri pahlı dikdörtgen kesit (köşeli gövdeler için): z konumu, yarı genişlik, yarı yükseklik, dikey kayma.
static func _box_ring(z: float, half_width: float, half_height: float, lift: float) -> PackedVector3Array:
	var c := minf(half_width, half_height) * 0.35
	var ring := PackedVector3Array()
	for p in [Vector2(half_width - c, half_height), Vector2(half_width, half_height - c), Vector2(half_width, -half_height + c),
			Vector2(half_width - c, -half_height), Vector2(-half_width + c, -half_height), Vector2(-half_width, -half_height + c),
			Vector2(-half_width, half_height - c), Vector2(-half_width + c, half_height)]:
		ring.append(Vector3(p.x, p.y + lift, z))
	return ring


## Gövdenin kanat altı istasyonları, içten dışa (aynı uzaklıkta önce sol).
static func stations_of(body: Node3D) -> Array[Node]:
	var stations := body.find_children("Station*", "Node3D", false, false)
	stations.sort_custom(func(a, b): return absf(a.position.x) < absf(b.position.x) - 0.01 \
		or (is_equal_approx(absf(a.position.x), absf(b.position.x)) and a.position.x < b.position.x))
	return stations


## Önizleme ve uçuş aynı yerleşimi kullanır. Özel askılarda yalnızca o mühimmatın
## modeli kurulur. Uçuşta boşalan askı, planlanan yük değiştirilene kadar kalır.
static func show_stores(stations: Array[Node], rounds: Array, scales: Dictionary, shapes: Dictionary,
		planned: Dictionary = {}) -> Vector3:
	var released := Vector3.INF
	# Önizlemede mevcut yük henüz tamdır. Uçuşta son iç yük atılsa bile plan korunur.
	if not stations.is_empty() and stations[0].has_meta("only_munition"):
		if planned.is_empty():
			planned = {}
			for id in rounds:
				planned[id] = int(planned.get(id, 0)) + 1
		if LoadoutRules.anka3_internal_som(planned):
			rounds = []
			planned = {}
	elif rounds.size() > stations.size():   # askıdan fazla yük: uçuştaki dağılım (§201)
		var loadout := {}
		for id in rounds:
			loadout[id] = int(loadout.get(id, 0)) + 1
		rounds = slots_of(stations.size(), loadout, loadout.keys(), scales)["slots"]
	for i in stations.size():
		var station := stations[i] as Node3D
		var store: Node3D = station.get_node("Store")
		var loaded := i < rounds.size() and str(rounds[i]) != ""
		if station.has_meta("only_munition"):
			# Tek tip dış yükte (ANKA-3) iç yükler istasyon sırasına girmez.
			var id := str(station.get_meta("only_munition"))
			loaded = i < rounds.count(id)
			station.visible = loaded or i < int(planned.get(id, 0))
		elif loaded:
			dress_store(store, str(rounds[i]), scales, shapes)
		if store.visible and not loaded and station.visible:
			released = station.position
		store.visible = loaded
	return released


## İstasyondaki mühimmatı verilen kimliğe göre giydirir: boy (store_scale) ve biçim (store_shape).
static func dress_store(store: Node3D, munition_id: String, scales: Dictionary, shapes: Dictionary) -> void:
	store.scale = Vector3.ONE * float(scales.get(munition_id, 1.0))
	store.set_meta("munition_id", munition_id)
	var shape := str(shapes.get(munition_id, DEFAULT_STORE_SHAPE))
	for model in store.get_children():
		model.visible = model.name == shape


## Askı dağılımı (KURALLAR §201): büyükler içte. Yük askıdan fazlaysa her tip sırayla ikişer askı alır (iki kanat
## dengeli dolar), kalanı yedekte bekler. Döner: {slots: askı başına mühimmat kimliği ("" boş), reserve: kimlik -> adet}.
static func slots_of(count: int, loadout: Dictionary, order: Array, scales: Dictionary) -> Dictionary:
	var ids: Array = order.filter(func(id): return int(loadout.get(id, 0)) > 0)
	ids.sort_custom(func(a, b): return float(scales.get(a, 1.0)) > float(scales.get(b, 1.0)))
	var share := {}
	var free := count
	var given := true
	while free > 0 and given:
		given = false
		for id in ids:
			var more := mini(mini(2, free), int(loadout[id]) - int(share.get(id, 0)))
			if more > 0:
				share[id] = int(share.get(id, 0)) + more
				free -= more
				given = true
	var slots: Array = []
	var reserve := {}
	for id in ids:
		for i in int(share.get(id, 0)):
			slots.append(str(id))
		reserve[str(id)] = int(loadout[id]) - int(share.get(id, 0))
	while slots.size() < count:
		slots.append("")
	return {"slots": slots, "reserve": reserve}


## Yüklemeyi (mühimmat_id -> adet) istasyon sırasına dizer: büyükler içte. order: mühimmatların katalog sırası.
static func rounds_of(loadout: Dictionary, order: Array, scales: Dictionary) -> Array:
	var ids: Array = order.filter(func(id): return int(loadout.get(id, 0)) > 0)
	ids.sort_custom(func(a, b): return float(scales.get(a, 1.0)) > float(scales.get(b, 1.0)))
	var rounds: Array = []
	for id in ids:
		for i in int(loadout[id]):
			rounds.append(id)
	return rounds
const DEFAULT_STORE_SHAPE := "missile"


## Burun −z yönündedir; bütün biçimler yaklaşık 1 birim boyundadır (ölçek store_scale ile verilir).
static func _store_shape(model: Node3D, shape: String, body: Material, black: Material) -> void:
	var cross := [PI / 4.0, -PI / 4.0]
	# Kendi rengi olan mühimmatlar (üretici görsellerine göre): gri gövde, sarı bant, arayıcı camı; TEBER yeşil ve beyaz.
	var grey := Models.material(Color(0.5, 0.52, 0.54), 0.45, 0.25)
	var yellow := Models.material(Color(0.86, 0.7, 0.1), 0.5, 0.1)
	var glass := Models.material(Color(0.03, 0.05, 0.08), 0.05, 0.9)
	var olive := Models.material(Color(0.27, 0.31, 0.16), 0.6, 0.1)
	var white := Models.material(Color(0.86, 0.87, 0.87), 0.5, 0.15)
	match shape:
		"rocket":   # ince güdümlü roket (Cirit): uzun ince gövde, sivri burun, küçük kuyruk kanatçıkları
			add(model, tube([[Vector3(0, 0, -0.58), 0.006], [Vector3(0, 0, -0.44), 0.04], [Vector3(0, 0, 0.52), 0.04],
				[Vector3(0, 0, 0.56), 0.03]], 10), body)
			Models.part(model, Models.cylinder(0.042, 0.042, 0.06, 10), Vector3(0, 0, -0.38), black, Vector3(PI / 2.0, 0, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.2, 0.01, 0.1)), Vector3(0, 0, 0.48), black, Vector3(0, 0, turn))
		"mamc":   # MAM-C: ince gövde, yuvarlak arayıcı burun, sarı bant, ortada dört kanat, kuyrukta dört kanatçık
			add(model, tube([[Vector3(0, 0, -0.50), 0.012], [Vector3(0, 0, -0.485), 0.03], [Vector3(0, 0, -0.455), 0.042],
				[Vector3(0, 0, 0.49), 0.042], [Vector3(0, 0, 0.50), 0.032]], 12), grey)
			ball(model, Vector3(0, 0, -0.492), 0.02, glass)
			Models.part(model, Models.cylinder(0.0455, 0.0455, 0.035, 12), Vector3(0, 0, -0.32), yellow, Vector3(PI / 2.0, 0, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.34, 0.008, 0.11)), Vector3(0, 0, 0.10), grey, Vector3(0, 0, turn))
				Models.part(model, Models.box(Vector3(0.22, 0.008, 0.08)), Vector3(0, 0, 0.44), grey, Vector3(0, 0, turn))
		"maml":   # MAM-L: kısa kalın gövde, yarım küre burun ve arayıcı camı, sarı bant, geniş kanatlar ve kuyruk kanatçıkları
			add(model, tube([[Vector3(0, 0, -0.43), 0.03], [Vector3(0, 0, -0.41), 0.06], [Vector3(0, 0, -0.37), 0.08],
				[Vector3(0, 0, -0.31), 0.088], [Vector3(0, 0, 0.41), 0.088], [Vector3(0, 0, 0.44), 0.07]], 14), grey)
			ball(model, Vector3(0, 0, -0.418), 0.038, glass)
			Models.part(model, Models.cylinder(0.0925, 0.0925, 0.03, 14), Vector3(0, 0, -0.20), yellow, Vector3(PI / 2.0, 0, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.50, 0.01, 0.15)), Vector3(0, 0, 0.10), grey, Vector3(0, 0, turn))
				Models.part(model, Models.box(Vector3(0.36, 0.01, 0.10)), Vector3(0, 0, 0.37), grey, Vector3(0, 0, turn))
		"mamt":   # MAM-T: dar arayıcı burun, geniş ön gövde, incelen arka gövde; sırtta kanat çifti, kuyrukta dört kanatçık
			add(model, tube([[Vector3(0, 0, -0.50), 0.02], [Vector3(0, 0, -0.475), 0.045], [Vector3(0, 0, -0.39), 0.048],
				[Vector3(0, 0, -0.33), 0.088], [Vector3(0, 0, -0.02), 0.088], [Vector3(0, 0, 0.10), 0.056],
				[Vector3(0, 0, 0.48), 0.056], [Vector3(0, 0, 0.50), 0.045]], 14), grey)
			ball(model, Vector3(0, 0, -0.495), 0.026, glass)
			Models.part(model, Models.box(Vector3(0.09, 0.03, 0.30)), Vector3(0, 0.095, -0.12), grey)   # kanat yuvası
			for side in [-1.0, 1.0]:
				Models.part(model, Models.box(Vector3(0.36, 0.01, 0.11)), Vector3(side * 0.20, 0.105, -0.07), grey,
					Vector3(0, -side * 0.28, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.28, 0.01, 0.09)), Vector3(0, 0, 0.44), grey, Vector3(0, 0, turn))
		"som":   # SOM-J seyir füzesi: köşeli düşük görünürlüklü gövde, keski burun, karında hava alığı, açılır kanatlar, kuyruk
			var light := Models.material(Color(0.7, 0.72, 0.73), 0.45, 0.2)
			var blue := Models.material(Color(0.12, 0.25, 0.7), 0.5, 0.1)
			var rings: Array = []
			for cut in [[-0.50, 0.035, 0.012, -0.03], [-0.44, 0.07, 0.04, -0.01], [-0.34, 0.085, 0.06, 0.0], [0.30, 0.085, 0.06, 0.0],
					[0.44, 0.06, 0.05, 0.0], [0.50, 0.045, 0.04, 0.0]]:
				rings.append(_box_ring(float(cut[0]), float(cut[1]), float(cut[2]), float(cut[3])))
			add(model, loft(rings, true), light)
			Models.part(model, Models.box(Vector3(0.06, 0.004, 0.03)), Vector3(0, -0.036, -0.495), glass)   # burun penceresi
			Models.part(model, Models.box(Vector3(0.09, 0.04, 0.2)), Vector3(0, -0.075, 0.16), light)       # hava alığı
			Models.part(model, Models.box(Vector3(0.075, 0.03, 0.01)), Vector3(0, -0.075, 0.058), glass)
			Models.part(model, Models.cylinder(0.036, 0.036, 0.02, 12), Vector3(0, 0, 0.502), glass, Vector3(PI / 2.0, 0, 0))   # lüle
			for band in [-0.22, 0.28]:
				Models.part(model, Models.box(Vector3(0.176, 0.126, 0.025)), Vector3(0, 0, band), blue)
			for side in [-1.0, 1.0]:
				Models.part(model, Models.box(Vector3(0.34, 0.01, 0.09)), Vector3(side * 0.24, 0.045, 0.06), light,
					Vector3(0, -side * 0.35, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.34, 0.01, 0.1)), Vector3(0, 0, 0.42), light, Vector3(0, 0, turn))
		"teber":   # TEBER güdüm kiti: yeşil bomba gövdesi, beyaz burun kiti (arayıcı ve kanatçıklar), beyaz kuşaklar, beyaz kuyruk
			add(model, tube([[Vector3(0, 0, -0.30), 0.07], [Vector3(0, 0, -0.20), 0.092], [Vector3(0, 0, 0.0), 0.096],
				[Vector3(0, 0, 0.18), 0.086], [Vector3(0, 0, 0.28), 0.06]], 14), olive)
			add(model, tube([[Vector3(0, 0, -0.56), 0.03], [Vector3(0, 0, -0.54), 0.046], [Vector3(0, 0, -0.44), 0.05],
				[Vector3(0, 0, -0.40), 0.062], [Vector3(0, 0, -0.30), 0.071]], 14), white)
			ball(model, Vector3(0, 0, -0.555), 0.03, glass)
			add(model, tube([[Vector3(0, 0, 0.28), 0.061], [Vector3(0, 0, 0.50), 0.036], [Vector3(0, 0, 0.57), 0.02]], 12), white)
			for band in [-0.10, 0.10]:
				Models.part(model, Models.cylinder(0.098, 0.098, 0.016, 14), Vector3(0, 0, band), white, Vector3(PI / 2.0, 0, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.17, 0.008, 0.10)), Vector3(0, 0, -0.37), white, Vector3(0, 0, turn))
				Models.part(model, Models.box(Vector3(0.36, 0.01, 0.15)), Vector3(0, 0, 0.47), white, Vector3(0, 0, turn))
		"bomb":   # güdüm kitli bomba (Paveway IV, FT-9): kalın gövde, burunda kanard, konik kuyrukta büyük kanatlar
			add(model, tube([[Vector3(0, 0, -0.54), 0.02], [Vector3(0, 0, -0.44), 0.05], [Vector3(0, 0, -0.34), 0.055],
				[Vector3(0, 0, -0.26), 0.10], [Vector3(0, 0, 0.0), 0.115], [Vector3(0, 0, 0.26), 0.10],
				[Vector3(0, 0, 0.50), 0.05]], 12), body)
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.2, 0.01, 0.07)), Vector3(0, 0, -0.38), black, Vector3(0, 0, turn))
				Models.part(model, Models.box(Vector3(0.40, 0.014, 0.2)), Vector3(0, 0, 0.42), black, Vector3(0, 0, turn))
		"glide":   # süzülme bombası (TOLUN, GBU-39, FT-7): sivri burun, sırtta arkaya açılı kanat çifti, küçük kuyruk
			add(model, tube([[Vector3(0, 0, -0.56), 0.01], [Vector3(0, 0, -0.40), 0.06], [Vector3(0, 0, 0.44), 0.07],
				[Vector3(0, 0, 0.52), 0.05]], 10), body)
			Models.part(model, Models.box(Vector3(0.1, 0.03, 0.34)), Vector3(0, 0.075, 0.0), black)   # kanat kiti
			for side in [-1.0, 1.0]:
				Models.part(model, Models.box(Vector3(0.36, 0.01, 0.07)), Vector3(side * 0.19, 0.085, 0.07), black,
					Vector3(0, -side * 0.5, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.22, 0.012, 0.09)), Vector3(0, 0, 0.46), black, Vector3(0, 0, turn))
		_:   # güdümlü füze (L-UMTAS, Hellfire, Brimstone, BA-7): eski ortak biçim
			add(model, tube([[Vector3(0, 0, -0.52), 0.01], [Vector3(0, 0, -0.42), 0.065], [Vector3(0, 0, 0.42), 0.075],
				[Vector3(0, 0, 0.50), 0.04]], 10), body)
			Models.part(model, Models.cylinder(0.078, 0.078, 0.05, 10), Vector3(0, 0, -0.30), black, Vector3(PI / 2.0, 0, 0))
			for turn in cross:
				Models.part(model, Models.box(Vector3(0.32, 0.012, 0.14)), Vector3(0, 0, 0.38), black, Vector3(0, 0, turn))


## Elektro-optik kamera küresi.
static func turret(parent: Node3D, at: Vector3, radius: float, shell: Color) -> void:
	var glass := Models.material(Color(0.02, 0.05, 0.09), 0.04, 0.9)
	Models.part(parent, Models.cylinder(radius * 0.65, radius * 0.75, radius * 0.7), at + Vector3(0, radius * 0.8, 0), metal())
	ball(parent, at, radius, Models.material(shell, 0.28, 0.45))
	for lens in [[Vector3(-0.3, 0.0, -0.9), 0.37], [Vector3(0.4, 0.13, -0.86), 0.24], [Vector3(0.3, -0.38, -0.82), 0.15]]:
		Models.part(parent, disc(lens[1] * radius), at + lens[0] * radius, glass, Vector3(PI / 2.0, 0, 0))


## Kanat ucu seyir ışıkları (sol kırmızı, sağ yeşil).
static func lamps(parent: Node3D, tip: Vector3) -> void:
	for side in [-1.0, 1.0]:
		var lamp := Models.material(Color(1.0, 0.1, 0.08) if side < 0 else Color(0.1, 1.0, 0.25), 0.2)
		lamp.emission_enabled = true
		lamp.emission = lamp.albedo_color
		lamp.emission_energy_multiplier = 2.5
		var at := Vector3(side * tip.x, tip.y, tip.z)
		ball(parent, at, 0.04, lamp)
		var tint := lamp.albedo_color
		tint.a = 0.36
		var halo := _add_halo(parent, at, tint, 0.32)
		halo.name = "NavHaloL" if side < 0 else "NavHaloR"


## Jet çıkışı: akkor lüle (beyaz çekirdek, turuncu halka) ve arkaya uzanan art yakıcı alevi. Alev, lülede
## beyaz-sarıdan turuncuya, sonra mor-pembeye döner ve uca doğru söner. Sahne yalnızca havadayken gösterir.
## afterburner false: art yakıcısız turbofan (ANKA-3): lüle içi koyu kızıl kor, kısa ve soluk sıcak gaz izi.
static func exhaust(parent: Node3D, at: Vector3, radius: float, afterburner := true) -> void:
	var root := Node3D.new()
	root.name = "Exhaust"
	root.visible = false
	root.position = at
	parent.add_child(root)
	if not afterburner:
		Models.part(root, disc(radius), Vector3(0, 0, -0.05), _glow_material(Color(1.3, 0.42, 0.16)), Vector3(PI / 2.0, 0, 0))
		Models.part(root, disc(radius * 0.4), Vector3(0, 0, -0.046), _glow_material(Color(1.8, 1.0, 0.55)), Vector3(PI / 2.0, 0, 0))
		var plume := SphereMesh.new()
		plume.radius = radius * 1.12
		plume.height = radius * 7.0
		plume.radial_segments = 16
		plume.rings = 10
		var gas := Models.part(root, plume, Vector3(0, 0, radius * 2.8), ShaderMaterial.new(), Vector3(PI / 2.0, 0, 0))
		gas.name = "Heat"
		gas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		set_heat_quality(root, false)
		return
	var ring := _glow_material(Color(3.4, 1.3, 0.35))   # 1'in üstü: parlama (glow) yakalar
	Models.part(root, disc(radius), Vector3.ZERO, ring, Vector3(PI / 2.0, 0, 0))
	Models.part(root, disc(radius * 0.45), Vector3(0, 0, 0.004), _glow_material(Color(3.2, 2.9, 2.4)), Vector3(PI / 2.0, 0, 0))
	# İç içe üç alev: kısa sıcak çekirdek, turuncu-pembe gövde, uzun mor kuyruk.
	# Dış katmanlar normal karışımla çizilir: açık zeminde (çöl, bulut) de seçilir.
	_flame(root, radius * 1.0, radius * 16.0, [Color(1.0, 0.62, 0.9, 0.5), Color(0.78, 0.45, 1.0, 0.32), Color(0.5, 0.3, 0.95, 0.0)], false)
	_flame(root, radius * 0.9, radius * 8.5, [Color(1.4, 0.75, 0.4, 0.85), Color(1.2, 0.5, 0.95, 0.6), Color(0.7, 0.35, 1.0, 0.0)], false)
	_flame(root, radius * 0.68, radius * 3.4, [Color(2.4, 2.2, 1.9, 1.0), Color(1.9, 1.0, 0.5, 0.75), Color(1.0, 0.4, 0.6, 0.0)], true)


static func set_heat_quality(root: Node3D, refract_background: bool) -> void:
	var gas := root.get_node_or_null("Heat") as MeshInstance3D
	if gas:
		var mat := gas.material_override as ShaderMaterial
		mat.shader = preload("res://scripts/view3d/aircraft/heat_refraction.gdshader") if refract_background else preload("res://scripts/view3d/aircraft/heat.gdshader")
		mat.set_shader_parameter("extent", gas.get_aabb().size)


static func _glow_material(color: Color) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color
	return glow


## +Z yönünde daralan saydam alev konisi; renk ve saydamlık lüleden uca colors boyunca geçer.
static func _flame(parent: Node3D, radius: float, length: float, colors: Array, additive: bool) -> void:
	const SIDES := 16
	const RINGS := 8
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS:
		for side in SIDES:
			for corner in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var t := float(ring + corner[0]) / RINGS
				var angle := TAU * float(side + corner[1]) / SIDES
				var width := radius * lerpf(1.0, 0.18, pow(t, 0.8)) * (1.0 + 0.12 * sin(t * PI))   # hafif şişip incelir
				var span := t * (colors.size() - 1)
				var index := mini(int(span), colors.size() - 2)
				surface.set_color((colors[index] as Color).lerp(colors[index + 1], span - index))
				surface.add_vertex(Vector3(cos(angle) * width, sin(angle) * width, t * length))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.render_priority = 1 if additive else 0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.mesh = surface.commit()
	flame.material_override = mat
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flame)


## Yüzeye yazı: center yazının ortası, right okuma yönü, up harflerin üstü; height büyük harf boyu (m).
static func lettering(parent: Node3D, text: String, center: Vector3, right: Vector3, up: Vector3, height: float,
		color: Color) -> Label3D:
	var label := Label3D.new()
	label.name = "Lettering"
	label.text = text
	label.font_size = 128
	label.pixel_size = height / (128.0 * 0.72)
	label.outline_size = 0
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	var x := right.normalized()
	var z := x.cross(up).normalized()
	label.transform = Transform3D(Basis(x, z.cross(x), z), center)
	parent.add_child(label, true)
	return label


## Yazıyı bir gövde ya da kanat ağının yüzeyine yatırır: iki ucu yüzeye değecek şekilde eğilir.
## outward: yüzeyden dışarı yön (yan için ±X, kanat üstü için +Y); center bu yöndeki bileşeni yok sayılır.
static func surface_name(parent: Node3D, mesh: Mesh, text: String, center: Vector3, outward: Vector3, right: Vector3,
		up: Vector3, height: float, color: Color) -> void:
	var half := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x * height / (128.0 * 0.72) / 2.0
	var faces := mesh.get_faces()
	var left_end := _surface_point(faces, center - right * half, outward)
	var right_end := _surface_point(faces, center + right * half, outward)
	var middle := _surface_point(faces, center, outward)
	var bottom := _surface_point(faces, center - up * height / 2.0, outward)
	var top := _surface_point(faces, center + up * height / 2.0, outward)
	var at := (left_end + right_end) / 2.0
	at += outward * (maxf(0.0, (middle - at).dot(outward)) + 0.012)
	lettering(parent, text, at, right_end - left_end, top - bottom, height, color)


## Noktanın hizasında, dışarıdan içeri bakınca yüzeye ilk değen yer.
static func _surface_point(faces: PackedVector3Array, point: Vector3, outward: Vector3) -> Vector3:
	var flat := point - outward * point.dot(outward)
	var from := flat + outward * 30.0
	var best := flat
	var nearest := INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, -outward, faces[i], faces[i + 1], faces[i + 2])
		if hit != null and from.distance_to(hit) < nearest:
			nearest = from.distance_to(hit)
			best = hit
	return best


## Gövdenin iki yanına isim.
static func side_names(parent: Node3D, mesh: Mesh, text: String, y: float, z: float, height: float, color: Color) -> void:
	for side in [-1.0, 1.0]:
		surface_name(parent, mesh, text, Vector3(0, y, z), Vector3(side, 0, 0), Vector3(0, 0, -side), Vector3.UP, height, color)


static func ball(parent: Node3D, at: Vector3, radius: float, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	Models.part(parent, mesh, at, material)


static func disc(radius: float) -> CylinderMesh:
	return Models.cylinder(radius, radius, 0.012, 24)


## Parçaları `at` noktasındaki döndürücüye taşır. Parça yerinde kalır (döndürücü × parça = eski konum):
## boya ve isabet izi gövdeyle aynı koordinatta çalışmaya devam eder.
static func pivot(parent: Node3D, parts: Array, at: Vector3, name: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = name
	holder.position = at
	parent.add_child(holder)
	for part: Node3D in parts:
		for node in [part] + part.find_children("*", "", true, false):
			node.owner = null
		part.get_parent().remove_child(part)
		holder.add_child(part)
		part.position -= at
	return holder


## Teker parçalarını ("<ad>Tire/Hub/BoltsA/BoltsB") dingil merkezindeki ("Spin<ad>") döndürücüye taşır.
## Her kayıt: pivot, radius (m, gövde ölçeği).
static func wheels(gear: Node3D, names: Array) -> Array:
	var result := []
	for part: MeshInstance3D in gear.find_children("*Leg*", "MeshInstance3D", false, false):
		if part.name.begins_with("MainLeg") or part.name.begins_with("NoseLeg"):
			_wheel_finish(part, false, true)
	for name: String in names:
		var marker: Node3D = gear.get_node_or_null("Spin" + name)
		if marker == null:
			continue
		var parts: Array = []
		for suffix in ["Tire", "Hub", "BoltsA", "BoltsB"]:
			var part := gear.get_node_or_null(name + suffix)
			if part != null:
				parts.append(part)
		var tire: MeshInstance3D = gear.get_node(name + "Tire")
		_wheel_finish(tire, true)
		_wheel_finish(gear.get_node(name + "Hub"), false)
		result.append({"pivot": pivot(gear, parts, marker.position, "Wheel" + name),
			"radius": tire.get_aabb().size.y / 2.0})
	return result


static func _wheel_finish(part: MeshInstance3D, rubber: bool, leg := false) -> void:
	var source := part.get_active_material(0) as StandardMaterial3D
	if source == null:
		return
	var bounds := part.get_aabb()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://scripts/view3d/aircraft/wheel.gdshader")
	finish.set_shader_parameter("center", bounds.get_center())
	finish.set_shader_parameter("half_size", Vector2(bounds.size.x, bounds.size.y) * 0.5)
	finish.set_shader_parameter("rubber", rubber)
	finish.set_shader_parameter("leg", leg)
	finish.set_shader_parameter("paint", source.albedo_color)
	finish.set_shader_parameter("metallic", source.metallic)
	finish.set_shader_parameter("roughness", source.roughness)
	part.material_override = finish


## Parlayan nokta ve hale (çakar, döner ışık): kendi ışığı yok. Başlangıçta sönüktür; sahne yakıp söndürür.
static func flash(parent: Node3D, at: Vector3, color: Color, size: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Flash%d" % parent.get_child_count()
	node.position = at
	node.visible = false
	parent.add_child(node)
	var core := Models.material(color, 0.3)
	core.emission_enabled = true
	core.emission = color
	core.emission_energy_multiplier = 6.0
	ball(node, Vector3.ZERO, 0.035, core)
	_add_halo(node, Vector3.ZERO, color, size)
	return node


static func _add_halo(node: Node3D, at: Vector3, color: Color, size: float) -> MeshInstance3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.albedo_texture = texture
	halo.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var glow := Models.part(node, quad, at, halo)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glow
