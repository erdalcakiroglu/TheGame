extends RefCounted
## Haritanın yeryüzü düzeni: ada kıyıları, nehirler, dağ sırtları ve ağaç yerleri (data/maps.json › visual).
## Ayrıntılar harita seed'inden üretilir; aynı harita her zaman aynıdır. Arazi modeli (terrain_model.gd) okur.
## `visual.islands` her öğe {position, radius} bir adadır (ilki üs adası); `visual.coastlines` her öğe
## {points, noise} elle çizilmiş bir kıyı çokgenidir (sıklaştırılıp kıvrım eklenir). İkisi de yoksa ortada tek ada vardır.

const BEACH_WIDTH := 30.0
const RIVER_STEPS := 10              # nehir kontrol noktaları arasına eklenen ara nokta
const COAST_STEP := 24.0             # çizilmiş kıyıda noktalar arası en çok bu kadar

var _world_size := Vector2.ZERO
var _visual: Dictionary = {}
var lakes: Array = []
var _islands: Array = []     # her öğe: kıyı çokgeni (PackedVector2Array)
var _centers: Array = []     # her öğe: [merkez Vector2, yarıçap float]
var _rivers: Array = []      # her öğe: {path: PackedVector2Array, start: genişlik, end: genişlik}
var _trees: Array = []       # her öğe: [merkez Vector2, yarıçap float]
var _ridges: Array = []      # her öğe: sırt çizgisi kesitleri [{top, left, right: Vector2, width}]
var _patches: Array = []     # kullanılmaz; üretimi rastgelelik sırasını korur (ağaç ve sırt yerleri değişmesin)
var _road := PackedVector2Array()
var _pad_position := Vector2.ZERO
var _pad_radius := 0.0
var _runway_length := 0.0


func setup(map_data: Dictionary) -> void:
	_world_size = Vector2(map_data["world_size"][0], map_data["world_size"][1])
	_visual = map_data["visual"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(map_data["seed"])
	_centers.clear()
	if _visual.has("islands"):
		for island in _visual["islands"]:
			_centers.append([Vector2(island["position"][0], island["position"][1]), float(island["radius"]),
				Vector2(island["stretch"][0], island["stretch"][1]) if island.has("stretch") else Vector2.ONE])
	elif not _visual.has("coastlines"):
		_centers.append([_world_size / 2.0, _base_radius()])
	_islands.clear()
	for entry in _centers:
		_islands.append(_island_polygon(rng, entry[0], entry[1], entry[2] if entry.size() > 2 else Vector2.ONE))
	for coast in _visual.get("coastlines", []):
		var polygon := _coast_polygon(rng, coast["points"], float(coast["noise"]))
		_islands.append(polygon)
		var area := absf(_area(polygon))
		_centers.append([_centroid(polygon), sqrt(area / PI)])
	for lake in _visual.get("lakes", []):
		lakes.append(_coast_polygon(rng, lake["points"], float(lake["noise"])))
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_road = PackedVector2Array([Vector2(spawn[0], spawn[1]), _centers[0][0]])
	_pad_position = Vector2(spawn[0], spawn[1])
	_pad_radius = float(map_data["base_radius"])
	_runway_length = float(map_data["runway_length"])
	_generate_patches(rng)
	_generate_rivers(rng)
	_generate_ridges(rng)
	_generate_trees(rng)


func can_deploy(point: Vector2, clearance: float) -> bool:
	if not Rect2(Vector2.ZERO, _world_size).grow(-clearance).has_point(point) or _near_base(point, clearance):
		return false
	for direction in [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		if not is_on_land(point + direction * clearance):
			return false
	return not _rivers.any(func(r): return _near_path(point, r.path, maxf(r.start, r.end) + clearance))


func is_on_land(point: Vector2) -> bool:
	return not lakes.any(func(lake): return Geometry2D.is_point_in_polygon(point, lake)) and _islands.any(func(island): return Geometry2D.is_point_in_polygon(point, island))


func _base_radius() -> float:
	return minf(_world_size.x, _world_size.y) * float(_visual["island_radius_ratio"])


## stretch: adayı eksenler boyunca uzatır (ör. [2, 1] doğu-batı yönünde iki kat); rastgele sayı tüketimi değişmez.
func _island_polygon(rng: RandomNumberGenerator, center: Vector2, radius: float, stretch := Vector2.ONE) -> PackedVector2Array:
	var count := int(_visual["island_point_count"])
	var noise := float(_visual["island_noise"])
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var p4 := rng.randf() * TAU
	var points := PackedVector2Array()
	for i in count:
		var angle := TAU * float(i) / float(count)
		var wobble := 0.5 * sin(2.0 * angle + p1) + 0.3 * sin(3.0 * angle + p2) + 0.2 * sin(5.0 * angle + p3)
		wobble += 0.12 * sin(11.0 * angle + p4)   # küçük koylar
		var r := radius * (1.0 + noise * wobble)
		points.append(center + Vector2.from_angle(angle) * r * stretch)
	return points


## Elle çizilmiş kıyı: kenarlar sıklaştırılır, kıyı boyunca dalgalı girinti ve çıkıntı eklenir.
func _coast_polygon(rng: RandomNumberGenerator, source: Array, noise: float) -> PackedVector2Array:
	var corners: Array = source.map(func(p): return Vector2(p[0], p[1]))
	var dense := PackedVector2Array()
	for i in corners.size():
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		var count := maxi(1, ceili(a.distance_to(b) / COAST_STEP))
		for k in count:
			dense.append(a.lerp(b, float(k) / count))
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var result := PackedVector2Array()
	var along := 0.0
	for i in dense.size():
		var before := dense[(i - 1 + dense.size()) % dense.size()]
		var after := dense[(i + 1) % dense.size()]
		if i > 0:
			along += dense[i].distance_to(before)
		var wobble := 0.55 * sin(along / 90.0 + p1) + 0.3 * sin(along / 37.0 + p2) + 0.15 * sin(along / 17.0 + p3)
		result.append(dense[i] + (after - before).orthogonal().normalized() * wobble * noise)
	return result


func _area(polygon: PackedVector2Array) -> float:
	var total := 0.0
	for i in polygon.size():
		total += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return total / 2.0


func _centroid(polygon: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for point in polygon:
		sum += point
	return sum / polygon.size()


func _generate_patches(rng: RandomNumberGenerator) -> void:
	_patches.clear()
	for entry in _centers:
		var center: Vector2 = entry[0]
		var radius: float = entry[1]
		for i in int(radius / 11.0):
			var at := center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * radius * 0.7
			var blob := _blob(rng, at, rng.randf_range(20.0, 60.0), 20, 0.3)
			_patches.append([blob, rng.randf() < 0.5])


## Düzensiz kenarlı, rastgele döndürülmüş leke.
func _blob(rng: RandomNumberGenerator, center: Vector2, radius: float, corners: int, roughness: float) -> PackedVector2Array:
	var turn := rng.randf() * TAU
	var stretch := rng.randf_range(1.0, 1.7)
	var points := PackedVector2Array()
	for c in corners:
		var offset := Vector2.from_angle(TAU * c / corners) * radius * rng.randf_range(1.0 - roughness, 1.0)
		points.append(center + Vector2(offset.x * stretch, offset.y).rotated(turn))
	return points


## Kontrol noktalarından yumuşak, hafif kıvrımlı yol; denize ulaşınca biter.
func _generate_rivers(rng: RandomNumberGenerator) -> void:
	_rivers.clear()
	for river in _visual["rivers"]:
		var controls: Array = river["points"].map(func(p): return Vector2(p[0], p[1]))
		var path := PackedVector2Array()
		var phase := rng.randf() * TAU
		for i in controls.size() - 1:
			var before: Vector2 = controls[maxi(0, i - 1)]
			var after: Vector2 = controls[mini(controls.size() - 1, i + 2)]
			for step in RIVER_STEPS:
				var t := float(step) / RIVER_STEPS
				var point: Vector2 = controls[i].cubic_interpolate(controls[i + 1], before, after, t)
				var side: Vector2 = (controls[i + 1] - controls[i]).orthogonal().normalized()
				path.append(point + side * sin(phase + path.size() * 0.75) * 9.0 * sin(PI * t))
		path.append(controls.back())
		var end := path.size()
		for i in path.size():
			if not is_on_land(path[i]):
				end = i + 1   # kıyıdan bir adım taşar, ağız kapanır
				break
		_rivers.append({"path": path.slice(0, end), "start": float(river["width"][0]), "end": float(river["width"][1])})


## Her sıradağ, sırt çizgisi boyunca kesitlerden oluşur: tepe noktası ve iki yamacın etek noktaları.
## Etek noktaları sırayla uzak/yakın olduğu için yamaçlarda sırtlar ve vadiler oluşur; uçlar incelir.
## Denize veya üsse denk gelen yerde sıradağ kesilir.
func _generate_ridges(rng: RandomNumberGenerator) -> void:
	_ridges.clear()
	for ridge in _visual["ridges"]:
		var points: Array = ridge["points"].map(func(p): return Vector2(p[0], p[1]))
		var sizes: Array = ridge["size_range"]
		var spine := PackedVector2Array()
		for i in points.size() - 1:
			var count := maxi(1, int(points[i].distance_to(points[i + 1]) / (float(sizes[0]) * 0.65)))
			for k in count:
				spine.append(points[i].lerp(points[i + 1], float(k) / count))
		spine.append(points.back())
		var run: Array = []
		for i in spine.size():
			var along := float(i) / (spine.size() - 1)
			var size := rng.randf_range(float(sizes[0]), float(sizes[1])) * lerpf(0.35, 1.0, sqrt(sin(PI * along)))
			var side := (spine[mini(i + 1, spine.size() - 1)] - spine[maxi(i - 1, 0)]).orthogonal().normalized()
			var top := spine[i] + side * rng.randf_range(-0.28, 0.28) * size
			if not is_on_land(top) or _near_base(top, size):
				_keep_ridge(run)
				run = []
				continue
			var reach := 1.15 if i % 2 == 0 else 0.7
			run.append({"top": top, "width": size,
				"left": _on_land_toward(top, top + side.rotated(rng.randf_range(-0.3, 0.3)) * size * reach * rng.randf_range(0.85, 1.15)),
				"right": _on_land_toward(top, top - side.rotated(rng.randf_range(-0.3, 0.3)) * size * reach * rng.randf_range(0.85, 1.15))})
		_keep_ridge(run)


func _keep_ridge(run: Array) -> void:
	if run.size() >= 2:
		_ridges.append(run)


## Noktayı, karada kalana kadar başlangıca doğru çeker.
func _on_land_toward(from: Vector2, to: Vector2) -> Vector2:
	for i in 5:
		if is_on_land(to):
			break
		to = from.lerp(to, 0.7)
	return to


## Orman alanlarını sık, hafif düzensiz ağaç örtüsüyle doldurur; nehir, yol ve üs boş kalır.
func _generate_trees(rng: RandomNumberGenerator) -> void:
	_trees.clear()
	var spacing := float(_visual["tree_spacing"])
	for forest in _visual["forests"]:
		var center := Vector2(forest["position"][0], forest["position"][1])
		var radius := float(forest["radius"])
		var phase := rng.randf() * TAU
		var y := -radius
		while y <= radius:
			var x := -radius
			while x <= radius:
				var offset := Vector2(x, y) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)) * spacing
				var edge := radius * (0.82 + 0.18 * sin(3.0 * offset.angle() + phase))
				var at := center + offset
				if offset.length() <= edge and is_on_land(at) and not _near_base(at, spacing) \
						and not _near_path(at, _road, spacing) and not _rivers.any(func(r): return _near_path(at, r["path"], r["end"])):
					_trees.append([at, spacing * rng.randf_range(0.5, 0.75)])
				x += spacing
			y += spacing * 0.87
	_trees.sort_custom(func(a, b): return a[0].y < b[0].y)


func _near_base(point: Vector2, margin: float) -> bool:
	return point.distance_to(_pad_position) < maxf(_pad_radius, _runway_length * 0.7) + margin


func _near_path(point: Vector2, path: PackedVector2Array, margin: float) -> bool:
	for i in path.size() - 1:
		if Geometry2D.get_closest_point_to_segment(point, path[i], path[i + 1]).distance_to(point) < margin:
			return true
	return false
