extends RefCounted
## Deniz ve hava üslerinin ortak binaları (KURALLAR §110, §112): depo, ofis, hangar, tank, helikopter pisti, kule,
## vinç. Boyutlar veride metre; bir oyun birimi 10 m. Yamaçta taban en yüksek köşeye oturur, temel en alçak köşeye iner.
const Models := preload("res://scripts/view3d/models.gd")
const METRE := 0.1
const LAMP_WARM := Color("ffc477")        # sodyum lamba


static func materials() -> Dictionary:
	return {
		"concrete": Models.material(Color("9a978f")), "rock": Models.material(Color("7d776c"), 0.95),
		"wall": Models.material(Color("c9c3b4")), "roof": Models.material(Color("6c7378"), 0.7, 0.1),
		"office": Models.material(Color("d6d1c4")), "glass": Models.material(Color("223a4a"), 0.25, 0.3),
		"steel": Models.material(Color("5d6c76"), 0.6, 0.3), "tank": Models.material(Color("e3e3dc"), 0.5, 0.1),
		"pad": Models.material(Color("4c4f52"), 0.9), "paint": Models.material(Color("efeee4")),
		"crane": Models.material(Color("d8a334"), 0.6, 0.2),
		"shelter": Models.material(Color("a8a397"), 0.95), "door": Models.material(Color("5b6066"), 0.6, 0.4),
		"jet": Models.material(Color("8b9299"), 0.55, 0.25), "canopy": Models.material(Color("1c2730"), 0.15, 0.6),
		"tyre": Models.material(Color("1d1d1f"), 0.9),
	}


## Üs görünümleri 10 m/birim ölçeğinde kurulur. Başka ölçekli haritada (KURALLAR §117) veri bu ölçeğe çevrilir ve
## görünümün kökü `factor` ile ölçeklenir. factor = BUILD_UNIT_M / haritanın `unit_m` değeri.
const BUILD_UNIT_M := 10.0


static func factor(unit_m: float) -> float:
	return BUILD_UNIT_M / unit_m if unit_m > 0.0 else 1.0


## Üs listesinin kopyası: bütün konumlar (`at`, `from`, `to`, `points`) `factor`a bölünür.
static func rescaled(list: Array, by: float) -> Array:
	if is_equal_approx(by, 1.0):
		return list
	var copy := list.duplicate(true)
	_rescale(copy, by)
	return copy


static func _rescale(value: Variant, by: float) -> void:
	if value is Array:
		for item: Variant in value:
			_rescale(item, by)
	elif value is Dictionary:
		for key: Variant in value:
			var entry: Variant = value[key]
			if key == "yards":   # beton sahası: [x0, y0, x1, y1]
				value[key] = entry.map(func(r: Array) -> Array: return r.map(func(v): return float(v) / by))
			elif key in ["at", "from", "to"]:
				value[key] = [entry[0] / by, entry[1] / by]
			elif key == "points":
				value[key] = entry.map(func(p: Array) -> Array: return [p[0] / by, p[1] / by])
			else:
				_rescale(entry, by)


## Büyütme payı verilmiş haritanın üs listesi (`map.json › visual_scale`, KURALLAR §211). Sabit boylu ayrıntılar (çit, direk,
## kamyon, saha boyası) da payla küçülsün diye görünümün kökü payla çarpılır, üslerin `scale` değeri paya bölünür.
static func shared(list: Array, share: float) -> Array:
	if is_equal_approx(share, 1.0):
		return list
	return list.map(func(site: Dictionary) -> Dictionary:
		var copy := site.duplicate()
		copy["scale"] = float(site.get("scale", 1.0)) / share
		return copy)


static func point(at: Array) -> Vector2:
	return Vector2(at[0], at[1])


static func forward(heading_deg: float) -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(heading_deg))


## Boyutları `by` katına çıkarılmış yapı kaydı (büyütülmüş üs, KURALLAR §132).
static func enlarged(item: Dictionary, by: float) -> Dictionary:
	var copy := item.duplicate()
	copy["size_m"] = (item.size_m as Array).map(func(v): return float(v) * by)
	return copy


## Ayak izinin köşelerinde en alçak ve en yüksek zemin: [alçak, yüksek].
static func footing(at: Vector2, heading_deg: float, w: float, d: float, height: Callable) -> Vector2:
	var ahead := forward(heading_deg)
	var right := Vector2(-ahead.y, ahead.x)
	var low := INF
	var high := -INF
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
		var g: float = height.call(at + right * corner.x * w * 0.5 + ahead * corner.y * d * 0.5)
		low = minf(low, g)
		high = maxf(high, g)
	return Vector2(low, high)


## lamp: func(nokta: Vector3, renk: Color, boy: float) — gece ışığı ekler. floor: taban en az bu yükseklikte (vinç iskele üstünde).
static func building(parent: Node3D, item: Dictionary, height: Callable, offset: Vector2, mats: Dictionary, lamp: Callable,
		floor := -INF) -> Node3D:
	var size: Array = item.size_m
	var w := float(size[0]) * METRE
	var d := float(size[1]) * METRE
	var h := float(size[2]) * METRE
	var at := point(item.at)
	var heading := float(item.get("heading_deg", 0.0))
	var ground := footing(at, heading, w, d, height)
	var high := ground.y
	var node := Node3D.new()
	node.name = str(item.kind).capitalize()
	parent.add_child(node, true)
	var local := at - offset
	node.position = Vector3(local.x, high, local.y)
	node.rotation.y = -deg_to_rad(heading)
	high = maxf(high, floor)
	var base := high - ground.x + 0.3
	# Bina köşelerinde duvar lambaları (tank ve helikopter pisti hariç; pistte kenar ışıkları).
	if str(item.kind) in ["warehouse", "office", "hangar", "tower"]:
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			lamp.call(node.transform * Vector3(corner.x * w * 0.5, minf(h, 0.9), corner.y * d * 0.5), LAMP_WARM, 1.8)
	elif str(item.kind) == "helipad":
		for i in 8:
			var a := TAU * i / 8.0
			lamp.call(node.transform * Vector3(cos(a) * w * 0.45, 0.12, sin(a) * w * 0.45), Color("ffd36a"), 1.0)
	match str(item.kind):
		"warehouse":
			Models.part(node, Models.box(Vector3(w, h + base, d)), Vector3(0, (h - base) * 0.5, 0), mats.wall)
			Models.part(node, Models.box(Vector3(w * 1.02, h * 0.12, d * 1.02)), Vector3(0, h, 0), mats.roof)
		"office":
			Models.part(node, Models.box(Vector3(w, h + base, d)), Vector3(0, (h - base) * 0.5, 0), mats.office)
			var floors := clampi(int(h / 0.35), 1, 5)   # büyütülmüş binada ince çizgiler titremesin
			for f in floors:
				Models.part(node, Models.box(Vector3(w * 1.01, maxf(0.09, h / floors * 0.25), d * 1.01)), Vector3(0, (f + 0.55) * h / floors, 0), mats.glass)
			Models.part(node, Models.box(Vector3(w * 0.96, 0.05, d * 0.96)), Vector3(0, h + 0.02, 0), mats.roof)
		"hangar":
			Models.part(node, Models.box(Vector3(w, h * 0.55 + base, d)), Vector3(0, (h * 0.55 - base) * 0.5, 0), mats.wall)
			var roof := Models.cylinder(w * 0.5, w * 0.5, d, 20)
			var vault := Models.part(node, roof, Vector3(0, h * 0.55, 0), mats.roof, Vector3(PI / 2, 0, 0))
			vault.scale = Vector3(1, 1, h * 0.9 / w)
		"tank":
			Models.part(node, Models.cylinder(w * 0.5, w * 0.5, h + base, 20), Vector3(0, (h - base) * 0.5, 0), mats.tank)
			Models.part(node, Models.cylinder(w * 0.12, w * 0.5, h * 0.12, 20), Vector3(0, h + h * 0.06, 0), mats.tank)
		"helipad":
			Models.part(node, Models.cylinder(w * 0.5, w * 0.5, 0.06 + base, 24), Vector3(0, 0.03 - base * 0.5, 0), mats.pad)
			var ring := TorusMesh.new()
			ring.inner_radius = w * 0.36
			ring.outer_radius = w * 0.39
			var mark := Models.part(node, ring, Vector3(0, 0.07, 0), mats.paint)
			mark.scale = Vector3(1, 0.05, 1)
			for x in [-1, 1]:
				Models.part(node, Models.box(Vector3(w * 0.05, 0.02, w * 0.3)), Vector3(x * w * 0.09, 0.07, 0), mats.paint)
			Models.part(node, Models.box(Vector3(w * 0.18, 0.02, w * 0.05)), Vector3(0, 0.07, 0), mats.paint)
		"tower":
			Models.part(node, Models.box(Vector3(w, h * 0.8 + base, d)), Vector3(0, (h * 0.8 - base) * 0.5, 0), mats.office)
			Models.part(node, Models.box(Vector3(w * 1.3, h * 0.15, d * 1.3)), Vector3(0, h * 0.875, 0), mats.glass)
			Models.part(node, Models.box(Vector3(w * 1.4, h * 0.05, d * 1.4)), Vector3(0, h * 0.975, 0), mats.roof)
		"crane":
			# Rıhtım vinci: dört bacak, makine dairesi, denize uzanan bom (bom +forward yönünde).
			for x in [-1, 1]:
				for z in [-1, 1]:
					Models.part(node, Models.box(Vector3(w * 0.08, h * 0.6 + base, w * 0.08)), Vector3(x * w * 0.4, (h * 0.6 - base) * 0.5, z * w * 0.4), mats.crane)
			Models.part(node, Models.box(Vector3(w * 0.9, h * 0.15, w * 0.9)), Vector3(0, h * 0.67, 0), mats.crane)
			Models.part(node, Models.box(Vector3(w * 0.1, w * 0.1, d)), Vector3(0, h * 0.8, -d * 0.4), mats.crane, Vector3(-0.25, 0, 0))
	return node


## Sertleştirilmiş uçak sığınağı (HAS, TAB-VEE): beton kemer, kapı `heading_deg` yönünde, arkada egzoz bloğu.
## size = [genişlik, uzunluk, yükseklik] metre.
static func shelter(parent: Node3D, item: Dictionary, size: Array, height: Callable, offset: Vector2, mats: Dictionary) -> Node3D:
	var w := float(size[0]) * METRE
	var d := float(size[1]) * METRE
	var h := float(size[2]) * METRE
	var at := point(item.at)
	var heading := float(item.heading_deg)
	var ground := footing(at, heading, w, d, height)
	var node := Node3D.new()
	node.name = "Shelter"
	parent.add_child(node, true)
	var local := at - offset
	node.position = Vector3(local.x, ground.y, local.y)
	node.rotation.y = -deg_to_rad(heading)
	var base := ground.y - ground.x + 0.2
	# Kemer: yatay yarım silindir (eksen boyuna), alt kenar zemine gömülü temel.
	var arch := Models.part(node, Models.cylinder(w * 0.5, w * 0.5, d, 18), Vector3(0, 0, 0), mats.shelter, Vector3(PI / 2, 0, 0))
	arch.scale = Vector3(1, 1, h / (w * 0.5))
	Models.part(node, Models.box(Vector3(w, base, d)), Vector3(0, -base * 0.5, 0), mats.shelter)
	# Ön kapı (−Z ileri): koyu çelik kapı paneli; arkada beton egzoz bloğu.
	var door := Models.part(node, Models.box(Vector3(w * 0.86, h * 0.82, 0.08)), Vector3(0, h * 0.41, -d * 0.5 - 0.02), mats.door)
	door.name = "Door"
	Models.part(node, Models.box(Vector3(w * 0.4, h * 0.55, 0.3)), Vector3(0, h * 0.27, d * 0.5 + 0.1), mats.shelter)
	return node


## Park halindeki F-16 (KURALLAR §115): yalnız görüntü, işaret ve bayrak taşımaz. Burun `heading_deg` yönünde (−Z).
## Ölçüler metre: boy 15, kanat açıklığı 10, dikey kuyruk ucu 5.
static func fighter(parent: Node3D, item: Dictionary, height: Callable, offset: Vector2, mats: Dictionary) -> Node3D:
	var at := point(item.at)
	var node := Node3D.new()
	node.name = "Aircraft"
	parent.add_child(node, true)
	var local := at - offset
	node.position = Vector3(local.x, height.call(at), local.y)
	node.rotation.y = -deg_to_rad(float(item.heading_deg))
	var m := METRE
	var axis := 1.85 * m   # gövde ekseni yerden yüksekliği
	Models.part(node, Models.cylinder(0.7 * m, 0.75 * m, 9.5 * m, 12), Vector3(0, axis, 1.2 * m), mats.jet, Vector3(PI / 2, 0, 0))
	Models.part(node, Models.cylinder(0.08 * m, 0.7 * m, 3.6 * m, 12), Vector3(0, axis, -5.35 * m), mats.jet, Vector3(-PI / 2, 0, 0))
	Models.part(node, Models.cylinder(0.5 * m, 0.62 * m, 1.2 * m, 12), Vector3(0, axis, 6.5 * m), mats.door, Vector3(PI / 2, 0, 0))
	var canopy := SphereMesh.new()
	canopy.radius = 0.55 * m
	canopy.height = 1.1 * m
	canopy.radial_segments = 10
	canopy.rings = 5
	Models.part(node, canopy, Vector3(0, axis + 0.55 * m, -2.9 * m), mats.canopy).scale = Vector3(0.9, 0.9, 2.6)
	Models.part(node, Models.box(Vector3(1.3 * m, 0.8 * m, 4.0 * m)), Vector3(0, axis - 0.75 * m, -0.6 * m), mats.jet)   # hava alığı
	var wing := PackedVector2Array([Vector2(0.6, -1.6), Vector2(5.0, 2.3), Vector2(5.0, 3.4), Vector2(0.6, 3.6)])
	var tail := PackedVector2Array([Vector2(0.6, 4.6), Vector2(2.8, 6.3), Vector2(2.8, 7.2), Vector2(0.6, 6.9)])
	for side in [-1.0, 1.0]:
		Models.part(node, _plate(wing, side, 0.12), Vector3(0, axis, 0), mats.jet)
		Models.part(node, _plate(tail, side, 0.1), Vector3(0, axis, 0), mats.jet)
	# Dikey kuyruk: aynı levha yan yatırılır (x → yukarı).
	var fin := PackedVector2Array([Vector2(0.5, 3.4), Vector2(3.1, 6.2), Vector2(3.1, 7.2), Vector2(0.5, 7.0)])
	Models.part(node, _plate(fin, 1.0, 0.12), Vector3(0, axis, 0), mats.jet, Vector3(0, 0, PI / 2))
	for leg in [Vector3(0, 0, -3.2), Vector3(-1.2, 0, 1.4), Vector3(1.2, 0, 1.4)]:
		Models.part(node, Models.box(Vector3(0.12 * m, axis - 0.6 * m, 0.12 * m)), Vector3(leg.x * m, (axis - 0.6 * m) * 0.5 + 0.3 * m, leg.z * m), mats.steel)
		Models.part(node, Models.cylinder(0.35 * m, 0.35 * m, 0.22 * m, 10), Vector3(leg.x * m, 0.35 * m, leg.z * m), mats.tyre, Vector3(0, 0, PI / 2))
	return node


## İnce levha (kanat, kuyruk): metre cinsinden çokgen (x: yana, y: geriye), `side` ile aynalanır.
static func _plate(shape: PackedVector2Array, side: float, thickness_m: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := thickness_m * METRE * 0.5
	var ring: Array[Vector3] = []
	for p in shape:
		ring.append(Vector3(p.x * side * METRE, 0, p.y * METRE))
	var count := ring.size()
	for i in range(1, count - 1):
		for y: float in [half, -half]:
			var tri := [ring[0], ring[i], ring[i + 1]]
			if (y > 0.0) == (side > 0.0):
				tri.reverse()
			for v: Vector3 in tri:
				tool.add_vertex(v + Vector3(0, y, 0))
	for i in count:
		var a := ring[i]
		var b := ring[(i + 1) % count]
		var quad := [a + Vector3(0, half, 0), b + Vector3(0, half, 0), b - Vector3(0, half, 0), a - Vector3(0, half, 0)]
		var order := [0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]
		for index: int in order:
			tool.add_vertex(quad[index])
	tool.generate_normals()
	return tool.commit()
