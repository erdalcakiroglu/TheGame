extends Node3D
## Girit hava üsleri (KURALLAR §112): pist, taksi yolları, apronlar, sertleştirilmiş uçak sığınakları ve binalar.
## Yalnız görüntüdür: vurulamaz, kalkış/iniş yeri değildir. Yerleşim harita paketindedir (`map.json › air_bases`),
## uydu görüntüsünden ölçülmüştür. Gerçek ölçek: boyutlar metre, bir oyun birimi 10 m.
## Kaplama tek bir dokuya çizilir ve Decal ile yalnız araziye izdüşürülür (eğimli zemine birebir oturur).
## Aynı çizimden bitki/kaya dikilmeyecek alanların maskesi çıkar (`blocks`).
const Buildings := preload("res://scripts/view3d/base_buildings.gd")
const BaseKit := preload("res://scripts/view3d/base_kit.gd")
const UnitMeshes := preload("res://scripts/view3d/unit_meshes.gd")
const Models := preload("res://scripts/view3d/models.gd")
const METRE := 0.1
const GROUND_LAYER := preload("res://scripts/view3d/terrain_builder.gd").GROUND_LAYER   # kaplama yalnız araziye düşer
const PIXEL := 0.15              # kaplama dokusunda bir piksel (oyun birimi) = 1,5 m
const MAX_SIDE := 4096
const EDGE := 6.0                # çizim çerçevesinin kenar payı (birim)
const SHOULDER_M := 7.5          # pist omuzu (her yanda)
const LIGHT_SPACING := 6.0       # pist kenar ışığı aralığı (60 m)
const TAXI_LIGHT_SPACING := 8.0  # taksi yolu kenar ışığı aralığı (80 m)

const RUNWAY := Color("7e7c78")
const SHOULDER := Color("9d988c")
const TAXIWAY := Color("a39f95")
const APRON := Color("aaa69c")
const PAINT := Color("f2f1ea")
const TAXI_LINE := Color("c9b77a")
const OVERRUN_MARK := Color("d9b84a")
# Büyütülmüş hedef üs (KURALLAR §133): ana üsteki gibi koyu asfalt, derzli beton, sıkıştırılmış zemin ve çit.
const DARK_RUNWAY := Color("45464a")
const DARK_SHOULDER := Color("6f6c64")
const DARK_TAXIWAY := Color("5c5b57")
const DARK_APRON := Color("8f8c84")
const JOINT := Color("747169")
const TAXI_YELLOW := Color("c9a227")
const EARTH_TINT := Color(0.33, 0.29, 0.21, 0.45)   # 0,5 altı: "kaplamalı" sayılmaz
const FENCE_COLOR := Color("4a4f52")
const STAIN_TILE := 256          # leke deseni karosu (piksel; dikişsiz döşenir)

var sites := {}
var _size := 1.0   # üssün görsel ölçeği (`scale`, KURALLAR §132): genişlik, boyut ve işaretler; konumlar değişmez
var _factor := 1.0   # kök ölçeği; `blocks`, `paved` ve `bounds` dünya biriminde çalışır
var parts := {}   # "<üs>/<liste>/<sıra>" → Node3D: görev hedefleri bu parçalara bağlanır (KURALLAR §115)       # id → Node3D
var bounds := Rect2() # tüm çizim çerçevelerinin kapsadığı alan (yerel koordinat)
var _frames: Array = []   # [{origin, axis, side, u0, v0, pixel, paint: Image, mask: Image}]
var _mats := {}
var _lamp_points := PackedVector3Array()
var _lamp_colors := PackedColorArray()
var _halos := MultiMeshInstance3D.new()   # gece ışıkları; gündüz gizli (`set_night`)


## height: harita noktası → zemin yüksekliği (oyun birimi). offset: harita noktasından yerel koordinata çıkarılır.
## unit_m: haritanın ölçeği (metre / birim, KURALLAR §117); görünüm 10 m/birimde kurulur ve kökü ölçeklenir.
func build(source: Array, ground: Callable, origin := Vector2.ZERO, unit_m := Buildings.BUILD_UNIT_M,
		clearance := 1.0) -> void:
	_factor = Buildings.factor(unit_m)
	scale = Vector3.ONE * _factor
	var by := _factor
	var list := Buildings.rescaled(source, by)
	var offset := origin / by
	var height := func(p: Vector2) -> float: return float(ground.call(p * by)) / by
	_mats = Buildings.materials()
	for site: Dictionary in list:
		var node := Node3D.new()
		node.name = str(site.id).capitalize().replace(" ", "")
		add_child(node)
		sites[str(site.id)] = node
		_size = float(site.get("scale", 1.0))
		var frame := _frame(site, offset)
		_paint(site, frame, offset, clearance)
		_decal(node, frame, height, offset)
		var shelters: Array = site.get("shelters", [])
		for i in shelters.size():
			var shelter_size: Array = (site.shelter_size_m as Array).map(func(v): return float(v) * _size)
			var shelter: Node3D = _detailed(node, "shelter", "Shelter", shelters[i], shelter_size, height, offset) if _size > 1.0 else null
			if shelter == null:
				shelter = Buildings.shelter(node, shelters[i], shelter_size, height, offset, _mats)
			parts["%s/shelters/%d" % [site.id, i]] = shelter
			_lamp(shelter.transform * Vector3(0, float(shelter_size[2]) * METRE * 0.9,
				-float(shelter_size[1]) * METRE * 0.5 - 0.1), Buildings.LAMP_WARM, 1.2)
		var buildings: Array = site.get("buildings", [])
		for i in buildings.size():
			var item := Buildings.enlarged(buildings[i], _size)
			var built: Node3D = null
			if _size > 1.0:
				built = _detailed(node, str(item.kind), str(item.kind).capitalize(), item, item.size_m, height, offset)
			if built == null:
				built = Buildings.building(node, item, height, offset, _mats, _lamp)
			parts["%s/buildings/%d" % [site.id, i]] = built
		var aircraft: Array = site.get("aircraft", [])
		for i in aircraft.size():
			var jet: Node3D = null
			if _size > 1.0:   # 15 m boyunda avcı, üssün ölçeğinde
				jet = _detailed(node, "jet", "Aircraft", aircraft[i], [15.0 * _size, 15.0 * _size, 15.0 * _size], height, offset, 2)
			if jet == null:
				jet = Buildings.fighter(node, aircraft[i], height, offset, _mats)
				jet.scale = Vector3.ONE * _size
			parts["%s/aircraft/%d" % [site.id, i]] = jet
		if _size > 1.0:
			_fence(node, site, height, offset)
			_props(node, site, height, offset)
		_lights(site, frame, height, offset)
	_build_halos()
	bounds = Rect2(bounds.position * _factor, bounds.size * _factor)


## Ayrıntılı model (`base_kit.gd`): konum, yön, taban ve gece lambaları eski yapılarla aynıdır. Model yoksa null.
func _detailed(parent: Node3D, kind: String, label: String, item: Dictionary, size_m: Array, height: Callable,
		offset: Vector2, uniform := -1) -> Node3D:
	var size := Vector3(float(size_m[0]), float(size_m[2]), float(size_m[1])) * METRE
	if kind == "tower":
		uniform = 1   # oran korunur, yükseklik belirler
	var node := BaseKit.piece(kind, size, uniform)
	if node == null:
		return null
	node.name = label
	parent.add_child(node, true)
	var at := Buildings.point(item.at)
	var heading := float(item.get("heading_deg", 0.0))
	var ground := Buildings.footing(at, heading, size.x, size.z, height)
	var local := at - offset
	node.position = Vector3(local.x, ground.y if uniform != 2 else float(height.call(at)), local.y)
	node.rotation.y = -deg_to_rad(heading)
	if kind in ["warehouse", "office", "hangar", "tower"]:
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			_lamp(node.transform * Vector3(corner.x * size.x * 0.5, minf(size.y, 6.0), corner.y * size.z * 0.5), Buildings.LAMP_WARM, 2.4)
	return node


## Vurulmayan süsler (`props`): kule, direk, radar, itfaiye ve araçlar; ana üssün ölçeğinde.
func _props(parent: Node3D, site: Dictionary, height: Callable, offset: Vector2) -> void:
	for item: Dictionary in site.get("props", []):
		var kind := str(item.kind)
		var node: Node3D = null
		if UnitMeshes.KINDS.has(kind):
			var mesh := UnitMeshes.mesh(kind)
			if mesh != null:
				var body := MeshInstance3D.new()
				body.mesh = mesh
				node = Node3D.new()
				node.add_child(body)
		else:
			node = BaseKit.piece(kind)
		if node == null:
			continue
		node.name = "Prop" + kind.capitalize()
		parent.add_child(node, true)
		var at := Buildings.point(item.at)
		var local := at - offset
		node.position = Vector3(local.x, float(height.call(at)), local.y)
		node.rotation.y = -deg_to_rad(float(item.get("heading_deg", 0.0)))
		if kind == "floodlight":
			_lamp(node.position + Vector3.UP * 28.0, Buildings.LAMP_WARM, 5.0)


## Çevre çiti (`fence`): 8 birimde bir direk ve iki sıra tel; tek MultiMesh.
func _fence(parent: Node3D, site: Dictionary, height: Callable, offset: Vector2) -> void:
	var poses: Array[Transform3D] = []
	for line: Dictionary in site.get("fence", []):
		var points: Array = line.points
		for i in points.size() - 1:
			var a := Buildings.point(points[i])
			var b := Buildings.point(points[i + 1])
			var count := maxi(1, roundi(a.distance_to(b) / 8.0))
			var turn := Basis(Vector3.UP, -(b - a).angle())
			for k in count:
				var from := a.lerp(b, float(k) / count)
				var to := a.lerp(b, float(k + 1) / count)
				var mid := (from + to) * 0.5 - offset
				var ground := float(height.call((from + to) * 0.5))
				var post := from - offset
				poses.append(Transform3D(Basis.from_scale(Vector3(0.6, 4.0, 0.6)), Vector3(post.x, float(height.call(from)) + 2.0, post.y)))
				for lift in [1.8, 3.6]:
					poses.append(Transform3D(turn * Basis.from_scale(Vector3(from.distance_to(to), 0.25, 0.25)), Vector3(mid.x, ground + lift, mid.y)))
	if poses.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = Models.box(Vector3.ONE)
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
	var fence := MultiMeshInstance3D.new()
	fence.name = "Fence"
	fence.multimesh = batch
	fence.material_override = Models.material(FENCE_COLOR, 0.6, 0.4)
	parent.add_child(fence)


## Gece aydınlatması: pist kenarı (beyaz), eşik (yeşil), taksi yolu kenarı (mavi), apron direkleri ve bina lambaları.
func set_night(enabled: bool) -> void:
	_halos.visible = enabled


func lamp_count() -> int:
	return _lamp_points.size()


## Yerel noktada kaplama, açık tutulan şerit ya da bina var mı (bitki ve kaya dikilmez).
func blocks(point: Vector2) -> bool:
	for frame: Dictionary in _frames:
		var pixel := _to_pixel(frame, point / _factor)
		var mask: Image = frame.mask
		if pixel.x >= 0 and pixel.y >= 0 and pixel.x < mask.get_width() and pixel.y < mask.get_height() \
				and mask.get_pixelv(pixel).r > 0.5:
			return true
	return false


## Yerel noktada kaplama (pist, taksi yolu, apron) var mı.
func paved(point: Vector2) -> bool:
	for frame: Dictionary in _frames:
		var pixel := _to_pixel(frame, point / _factor)
		var paint: Image = frame.paint
		if pixel.x >= 0 and pixel.y >= 0 and pixel.x < paint.get_width() and pixel.y < paint.get_height() \
				and paint.get_pixelv(pixel).a > 0.5:
			return true
	return false


func _to_pixel(frame: Dictionary, point: Vector2) -> Vector2i:
	var rel: Vector2 = point - frame.origin
	return Vector2i(floori((rel.dot(frame.axis) - frame.u0) / frame.pixel), floori((rel.dot(frame.side) - frame.v0) / frame.pixel))


## Çizim çerçevesi ilk pistin yönündedir; bütün öğeleri kenar payıyla kapsar.
func _frame(site: Dictionary, offset: Vector2) -> Dictionary:
	var runway: Dictionary = site.runways[0]
	var origin := Buildings.point(runway.from) - offset
	var axis := (Buildings.point(runway.to) - Buildings.point(runway.from)).normalized()
	var side := Vector2(-axis.y, axis.x)
	var points: Array[Vector2] = []
	for item: Dictionary in site.runways:
		var a := Buildings.point(item.from)
		var b := Buildings.point(item.to)
		var dir := (b - a).normalized()
		var over: Array = item.get("overrun_m", [0, 0])
		points.append_array([a - dir * float(over[0]) * METRE * _size, b + dir * float(over[1]) * METRE * _size])
	for key in ["taxiways", "aprons", "clear"]:
		for item: Dictionary in site.get(key, []):
			for p: Array in item.points:
				points.append(Buildings.point(p))
	for key in ["shelters", "buildings", "aircraft"]:
		for item: Dictionary in site.get(key, []):
			points.append(Buildings.point(item.at))
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p in points:
		var rel := p - offset - origin
		var f := Vector2(rel.dot(axis), rel.dot(side))
		lo = lo.min(f)
		hi = hi.max(f)
	lo -= Vector2.ONE * EDGE
	hi += Vector2.ONE * EDGE
	var pixel := maxf(PIXEL, maxf(hi.x - lo.x, hi.y - lo.y) / MAX_SIDE)
	var size := Vector2i(ceili((hi.x - lo.x) / pixel), ceili((hi.y - lo.y) / pixel))
	var frame := {"origin": origin, "axis": axis, "side": side, "u0": lo.x, "v0": lo.y, "u1": hi.x, "v1": hi.y, "pixel": pixel,
		"paint": Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8),
		"mask": Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)}
	_frames.append(frame)
	for corner in [Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(lo.x, hi.y)]:
		var p: Vector2 = origin + axis * corner.x + side * corner.y
		bounds = Rect2(p, Vector2.ZERO) if bounds.size == Vector2.ZERO and bounds.position == Vector2.ZERO else bounds.expand(p)
	return frame


func _paint(site: Dictionary, frame: Dictionary, offset: Vector2, clearance: float) -> void:
	var paint: Image = frame.paint
	var mask: Image = frame.mask
	var px := func(p: Array) -> Vector2: return _pixel_point(frame, Buildings.point(p) - offset)
	var scale := 1.0 / float(frame.pixel)
	for item: Dictionary in site.get("clear", []):
		_fill(mask, _poly(item.points, px), Color.WHITE)
	var big := _size > 1.0
	if big:   # çitin içi sıkıştırılmış toprak
		for item: Dictionary in site.get("clear", []):
			_fill(paint, _poly(item.points, px), EARTH_TINT)
	for item: Dictionary in site.get("aprons", []):
		var poly := _poly(item.points, px)
		_fill(paint, poly, DARK_APRON if big else APRON)
		_fill(mask, poly, Color.WHITE)
		if big:
			_joints(paint, poly, 12.0 * scale)
	for item: Dictionary in site.get("taxiways", []):
		var line := _poly(item.points, px)
		var width := float(item.width_m) * METRE * _size * scale
		for i in line.size() - 1:
			_stroke(paint, line[i], line[i + 1], width, DARK_TAXIWAY if big else TAXIWAY)
			_stroke(mask, line[i], line[i + 1], width, Color.WHITE)
	# Sığınak önü dönüş alanı: kapının önünde sığınak genişliğinin iki katı çapında beton.
	for item: Dictionary in site.get("shelters", []):
		var size: Array = site.shelter_size_m
		var front := Buildings.point(item.at) - offset + Buildings.forward(float(item.heading_deg)) * float(size[1]) * METRE * _size * 0.75
		var circle := PackedVector2Array()
		for i in 20:
			circle.append(_pixel_point(frame, front) + Vector2.from_angle(TAU * i / 20.0) * float(size[0]) * METRE * _size * scale)
		_fill(paint, circle, DARK_TAXIWAY if big else TAXIWAY)
		_fill(mask, circle, Color.WHITE)
	for item: Dictionary in site.get("taxiways", []):   # orta çizgi kaplamaların üstünde kalır
		var line := _poly(item.points, px)
		for i in line.size() - 1:
			_stroke(paint, line[i], line[i + 1], 0.8 * scale if big else 1.0, TAXI_YELLOW if big else TAXI_LINE, false)
	for item: Dictionary in site.runways:
		_runway(paint, mask, item, px, scale)
	_stain(paint)
	# Bina ve sığınak ayak izleri bitkisiz kalır (5 m pay; `clearance` görsel büyütme payıdır, §124).
	for key in ["shelters", "buildings"]:
		for item: Dictionary in site.get(key, []):
			var size: Array = item.get("size_m", site.get("shelter_size_m", [20, 20, 0]))
			var at := _pixel_point(frame, Buildings.point(item.at) - offset)
			var ahead := _rotate(frame, Buildings.forward(float(item.get("heading_deg", 0.0))))
			var right := Vector2(-ahead.y, ahead.x)
			var hw := (float(size[0]) * _size * 0.5 * clearance + 5.0) * METRE * scale
			var hd := (float(size[1]) * _size * 0.5 * clearance + 5.0) * METRE * scale
			_fill(mask, PackedVector2Array([at - right * hw - ahead * hd, at + right * hw - ahead * hd,
				at + right * hw + ahead * hd, at - right * hw + ahead * hd]), Color.WHITE)


## Beton plak derzleri: çokgenin içinde `step` piksel aralıklı ızgara.
func _joints(image: Image, poly: PackedVector2Array, step: float) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var pixel := Vector2i.ZERO
	for y in range(maxi(0, int(box.position.y)), mini(image.get_height(), int(box.end.y))):
		for x in range(maxi(0, int(box.position.x)), mini(image.get_width(), int(box.end.x))):
			pixel = Vector2i(x, y)
			if (fposmod(x, step) < 1.5 or fposmod(y, step) < 1.5) and image.get_pixelv(pixel).is_equal_approx(DARK_APRON):
				image.set_pixelv(pixel, JOINT)


## Pist: omuz, kaplama (eşikler arası + uç uzatmaları), eşik çizgileri, orta çizgi, nişan ve temas bölgesi işaretleri,
## kenar çizgileri, uzatmada sarı oklar (ICAO Ek 14 ölçüleri).
func _runway(paint: Image, mask: Image, item: Dictionary, px: Callable, scale: float) -> void:
	var a: Vector2 = px.call(item.from)
	var b: Vector2 = px.call(item.to)
	var dir := (b - a).normalized()
	var across := Vector2(-dir.y, dir.x)
	var m := METRE * _size * scale   # piksel / metre (enine ölçüler ve uzatma)
	var width := float(item.width_m) * m
	var over: Array = item.get("overrun_m", [0, 0])
	var start := a - dir * float(over[0]) * m
	var finish := b + dir * float(over[1]) * m
	_stroke(paint, start, finish, width + SHOULDER_M * 2.0 * m, DARK_SHOULDER if _size > 1.0 else SHOULDER, false)
	_stroke(mask, start, finish, width + SHOULDER_M * 2.0 * m, Color.WHITE, false)
	_stroke(paint, start, finish, width, DARK_RUNWAY if _size > 1.0 else RUNWAY, false)
	var length := a.distance_to(b)
	# Büyütülmüş üste pist kısadır: boyuna işaretler pisti 1200 m sayan ölçüyle dizilir.
	var l := minf(m, length / 1200.0) if _size > 1.0 else m
	# Kenar çizgileri (0,9 m) ve orta çizgi kesikleri (30 m çizgi, 20 m boşluk).
	for edge in [-1.0, 1.0]:
		var off: Vector2 = across * edge * (width * 0.5 - 0.6 * m)
		_stroke(paint, a + off, b + off, maxf(0.9 * m, 1.0), PAINT, false)
	var along := 60.0 * l
	while along + 30.0 * l < length - 60.0 * l:
		_stroke(paint, a + dir * along, a + dir * (along + 30.0 * l), maxf(0.9 * m, 1.0), PAINT, false)
		along += 50.0 * l
	for end: Array in [[a, dir, float(over[0])], [b, -dir, float(over[1])]]:
		var t: Vector2 = end[0]
		var d: Vector2 = end[1]
		# Eşik: 45 m pistte 12 şerit (1,8 m geniş, 30 m uzun), orta çizgide 3 m boşluk.
		for side in [-1.0, 1.0]:
			for i in 6:
				var off: Vector2 = across * side * (2.4 + i * 3.4) * m
				_stroke(paint, t + d * 6.0 * l + off, t + d * 36.0 * l + off, 1.8 * m, PAINT, false)
		# Nişan noktası (300 m'de 45x9 m çift blok) ve temas bölgesi (150, 450, 600 m'de üçlü/ikili şerit).
		for side in [-1.0, 1.0]:
			var lane: Vector2 = across * side * 11.0 * m
			_stroke(paint, t + d * 300.0 * l + lane, t + d * 345.0 * l + lane, 9.0 * m, PAINT, false)
			for mark: Array in [[150.0, 3], [450.0, 2], [600.0, 2]]:
				for k in int(mark[1]):
					var stripe: Vector2 = across * side * (6.5 + k * 3.0) * m
					_stroke(paint, t + d * float(mark[0]) * l + stripe, t + d * (float(mark[0]) + 22.5) * l + stripe, 1.8 * m, PAINT, false)
		# Uzatma (kalkışa açık değil): sarı ok başları.
		var beyond: float = end[2]
		var step := 30.0
		while step < beyond - 10.0:
			var tip: Vector2 = t - d * step * m
			for side in [-1.0, 1.0]:
				_stroke(paint, tip, tip - d * 20.0 * m + across * side * width * 0.42, 1.8 * m, OVERRUN_MARK, false)
			step += 60.0


## Yıpranma: beton ve boyanın üstüne koyu lekeler (yalnız kaplamalı piksellere; sabit tohumlu görüntü gürültüsü).
func _stain(paint: Image) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 115
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var gray := noise.get_seamless_image(STAIN_TILE, STAIN_TILE).get_data()
	var bytes := PackedByteArray()
	bytes.resize(STAIN_TILE * STAIN_TILE * 4)
	for i in STAIN_TILE * STAIN_TILE:
		bytes[i * 4] = 52
		bytes[i * 4 + 1] = 49
		bytes[i * 4 + 2] = 44
		bytes[i * 4 + 3] = clampi((gray[i] - 120) / 2, 0, 36)
	var stain := Image.create_from_data(STAIN_TILE, STAIN_TILE, false, Image.FORMAT_RGBA8, bytes)
	for x in range(0, paint.get_width(), STAIN_TILE):
		for y in range(0, paint.get_height(), STAIN_TILE):
			var w := mini(STAIN_TILE, paint.get_width() - x)
			var h := mini(STAIN_TILE, paint.get_height() - y)
			var mask := paint.get_region(Rect2i(x, y, w, h))
			var source := stain if w == STAIN_TILE and h == STAIN_TILE else stain.get_region(Rect2i(0, 0, w, h))
			paint.blend_rect_mask(source, mask, Rect2i(0, 0, w, h), Vector2i(x, y))


func _decal(parent: Node3D, frame: Dictionary, height: Callable, offset: Vector2) -> void:
	var lo := INF
	var hi := -INF
	var u: float = frame.u0
	while u <= frame.u1:
		var v: float = frame.v0
		while v <= frame.v1:
			var g: float = height.call(frame.origin + frame.axis * u + frame.side * v + offset)
			lo = minf(lo, g)
			hi = maxf(hi, g)
			v += 3.0
		u += 3.0
	var paint: Image = frame.paint
	paint.generate_mipmaps()
	var decal := Decal.new()
	decal.name = "Pavement"
	decal.texture_albedo = ImageTexture.create_from_image(paint)
	# Beton düz ve mattır: arazinin kum/kaya normali ve parlaklığı kaplamanın altından geçmez (renk saydamlığıyla maskelenir).
	var flat := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	flat.fill(Color(0.5, 0.5, 1.0))
	decal.texture_normal = ImageTexture.create_from_image(flat)
	var matte := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	matte.fill(Color(1.0, 0.88, 0.0))   # ortam gölgesi, pürüzlülük, metalik
	decal.texture_orm = ImageTexture.create_from_image(matte)
	decal.size = Vector3(frame.u1 - frame.u0, hi - lo + 6.0, frame.v1 - frame.v0)
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	decal.normal_fade = 0.0
	decal.cull_mask = 1 << (GROUND_LAYER - 1)
	var axis := Vector3(frame.axis.x, 0, frame.axis.y)
	var side := Vector3(frame.side.x, 0, frame.side.y)
	var center: Vector2 = frame.origin + frame.axis * (frame.u0 + frame.u1) * 0.5 + frame.side * (frame.v0 + frame.v1) * 0.5
	decal.transform = Transform3D(Basis(axis, Vector3.UP, side), Vector3(center.x, (lo + hi) * 0.5, center.y))
	parent.add_child(decal)


## Pist kenarı (60 m'de bir beyaz), eşik (yeşil), taksi yolu kenarı (80 m'de bir mavi; kavşak içinde yok),
## apron köşelerinde ışık direkleri.
func _lights(site: Dictionary, frame: Dictionary, height: Callable, offset: Vector2) -> void:
	var at := func(p: Vector2, lift: float) -> Vector3: return Vector3(p.x, float(height.call(p + offset)) + lift, p.y)
	for item: Dictionary in site.runways:
		var a := Buildings.point(item.from) - offset
		var b := Buildings.point(item.to) - offset
		var dir := (b - a).normalized()
		var across := Vector2(-dir.y, dir.x) * (float(item.width_m) * METRE * _size * 0.5 + 0.1)
		var along := 0.0
		while along <= a.distance_to(b):
			for s in [-1.0, 1.0]:
				_lamp(at.call(a + dir * along + across * s, 0.15), Color("fff6e0"), 1.6)
			along += LIGHT_SPACING
		for t in [a, b]:
			for k in 9:
				_lamp(at.call(t + across * (k / 4.0 - 1.0), 0.15), Color("6dff8a"), 1.4)
	for item: Dictionary in site.get("taxiways", []):
		var line: Array = item.points
		var half := float(item.width_m) * METRE * _size * 0.5 + 0.1
		for i in line.size() - 1:
			var a := Buildings.point(line[i]) - offset
			var b := Buildings.point(line[i + 1]) - offset
			var dir := (b - a).normalized()
			var across := Vector2(-dir.y, dir.x)
			var along := TAXI_LIGHT_SPACING * 0.5
			while along < a.distance_to(b):
				for s in [-1.0, 1.0]:
					var p: Vector2 = a + dir * along + across * s * half
					if not paved(p + across * s * 0.6):   # kavşakta ve apron kenarında ışık kaplama ortasında kalmaz
						_lamp(at.call(p, 0.1), Color("4a7dff"), 1.2)
				along += TAXI_LIGHT_SPACING
	for item: Dictionary in site.get("aprons", []):
		for p: Array in item.points:
			_lamp(at.call(Buildings.point(p) - offset, 2.0), Buildings.LAMP_WARM, 2.6)


func _lamp(at: Vector3, color: Color, size: float) -> void:
	_lamp_points.append(at)
	var tint := color.srgb_to_linear()
	tint.a = size
	_lamp_colors.append(tint)


func _build_halos() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = _lamp_points.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, _lamp_points[i]))
		batch.set_instance_custom_data(i, _lamp_colors[i])
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/airfield_halo.gdshader")
	_halos.name = "NightLights"
	_halos.multimesh = batch
	_halos.material_override = material
	_halos.extra_cull_margin = 8.0
	_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halos.visible = false
	add_child(_halos)


func _pixel_point(frame: Dictionary, local: Vector2) -> Vector2:
	var rel: Vector2 = local - frame.origin
	return Vector2((rel.dot(frame.axis) - frame.u0) / frame.pixel, (rel.dot(frame.side) - frame.v0) / frame.pixel)


## Harita yönünü çizim çerçevesine çevirir.
func _rotate(frame: Dictionary, direction: Vector2) -> Vector2:
	return Vector2(direction.dot(frame.axis), direction.dot(frame.side))


func _poly(points: Array, px: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(px.call(p))
	return out


## Kalın çizgi: dörtgen + (round) uçlarda daire; kavşaklar ve kıvrımlar boşluksuz birleşir.
func _stroke(image: Image, a: Vector2, b: Vector2, width: float, color: Color, round := true) -> void:
	var dir := (b - a).normalized()
	var n := Vector2(-dir.y, dir.x) * width * 0.5
	_fill(image, PackedVector2Array([a - n, b - n, b + n, a + n]), color)
	if round:
		for c in [a, b]:
			var circle := PackedVector2Array()
			for i in 16:
				circle.append(c + Vector2.from_angle(TAU * i / 16.0) * width * 0.5)
			_fill(image, circle, color)


## Tarama çizgisiyle çokgen doldurma (tek-çift kuralı); her satır aralığı tek `fill_rect`.
func _fill(image: Image, poly: PackedVector2Array, color: Color) -> void:
	var top := INF
	var bottom := -INF
	for p in poly:
		top = minf(top, p.y)
		bottom = maxf(bottom, p.y)
	var y0 := maxi(0, floori(top))
	var y1 := mini(image.get_height() - 1, ceili(bottom))
	var count := poly.size()
	for y in range(y0, y1 + 1):
		var sy := y + 0.5
		var cuts: Array[float] = []
		for i in count:
			var p := poly[i]
			var q := poly[(i + 1) % count]
			if (p.y <= sy and q.y > sy) or (q.y <= sy and p.y > sy):
				cuts.append(p.x + (sy - p.y) / (q.y - p.y) * (q.x - p.x))
		cuts.sort()
		for k in range(0, cuts.size() - 1, 2):
			var x0 := maxi(0, roundi(cuts[k]))
			var x1 := mini(image.get_width(), roundi(cuts[k + 1]))
			if x1 > x0:
				image.fill_rect(Rect2i(x0, y, x1 - x0, 1), color)
