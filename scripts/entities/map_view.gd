extends Node2D
## Kurgusal adayı veya takımadayı çizer: sığ su, kıyı köpüğü, kumsal, ova, nehir, orman, sıradağ, yol, pist, ızgara.
## Arazi dekoratiftir: uçuşu ve oyun kurallarını etkilemez.
## `visual.islands` yoksa ortada tek ada vardır; varsa her öğe {position, radius} bir adadır (ilki üs adası).
## Dağ sırtları, ormanlar ve nehirler veriden gelir; ayrıntıları haritanın seed'inden üretilir.

const TerrainMesh := preload("res://scripts/entities/terrain_mesh.gd")
const LIGHT := Vector2(-0.7, -0.7)   # ışık kuzeybatıdan gelir
const BEACH_WIDTH := 30.0
const RIVER_STEPS := 10              # nehir kontrol noktaları arasına eklenen ara nokta

var _world_size := Vector2.ZERO
var _visual: Dictionary = {}
var _islands: Array = []     # her öğe: kıyı çokgeni (PackedVector2Array)
var _centers: Array = []     # her öğe: [merkez Vector2, yarıçap float]
var _rivers: Array = []      # her öğe: {path: PackedVector2Array, start: genişlik, end: genişlik}
var _trees: Array = []       # her öğe: [merkez Vector2, yarıçap float]
var _ridges: Array = []      # her öğe: sırt çizgisi kesitleri [{top, left, right: Vector2, width}]
var _patches: Array = []     # ova üstünde açık/koyu lekeler: [çokgen, koyu mu]
var _road := PackedVector2Array()
var _pad_position := Vector2.ZERO
var _pad_radius := 0.0
var _runway_angle := 0.0
var _runway_length := 0.0
var _mesh: ArrayMesh = null


func setup(map_data: Dictionary) -> void:
	_world_size = Vector2(map_data["world_size"][0], map_data["world_size"][1])
	_visual = map_data["visual"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(map_data["seed"])
	_centers.clear()
	if _visual.has("islands"):
		for island in _visual["islands"]:
			_centers.append([Vector2(island["position"][0], island["position"][1]), float(island["radius"])])
	else:
		_centers.append([_world_size / 2.0, _base_radius()])
	_islands.clear()
	for entry in _centers:
		_islands.append(_island_polygon(rng, entry[0], entry[1]))
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_road = PackedVector2Array([Vector2(spawn[0], spawn[1]), _centers[0][0]])
	_pad_position = Vector2(spawn[0], spawn[1])
	_pad_radius = float(map_data["base_radius"])
	_runway_angle = deg_to_rad(float(map_data["runway_heading_deg"]))
	_runway_length = float(map_data["runway_length"])
	_generate_patches(rng)
	_generate_rivers(rng)
	_generate_ridges(rng)
	_generate_trees(rng)
	_mesh = _build_mesh().build()
	queue_redraw()


func is_on_land(point: Vector2) -> bool:
	return _islands.any(func(island): return Geometry2D.is_point_in_polygon(point, island))


func _base_radius() -> float:
	return minf(_world_size.x, _world_size.y) * float(_visual["island_radius_ratio"])


func _island_polygon(rng: RandomNumberGenerator, center: Vector2, radius: float) -> PackedVector2Array:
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
		points.append(center + Vector2.from_angle(angle) * r)
	return points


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


func _color(key: String, alpha := 1.0) -> Color:
	var color := Color.html(_visual[key])
	color.a *= alpha
	return color


## Kıyı çokgenini dışa (+) veya içe (−) kaydırır; birden çok parça çıkarsa en büyüğü alınır.
func _offset(island: PackedVector2Array, amount: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for polygon in Geometry2D.offset_polygon(island, amount, Geometry2D.JOIN_ROUND):
		if polygon.size() > result.size():
			result = polygon
	return result


func _build_mesh() -> RefCounted:
	var mesh := TerrainMesh.new()
	mesh.polygon(PackedVector2Array([Vector2.ZERO, Vector2(_world_size.x, 0), _world_size, Vector2(0, _world_size.y)]),
		_color("sea_color"))
	# Sığ su basamakları ve köpük (tüm adalarda önce, kara sonra çizilir)
	for step in [[70.0, 0.22], [44.0, 0.35], [22.0, 0.65]]:
		for island in _islands:
			mesh.polygon(_offset(island, step[0]), _color("shallow_color", step[1]))
	for island in _islands:
		mesh.polygon(_offset(island, 7.0), _color("foam_color", 0.75))
	for island in _islands:
		mesh.polygon(island, _color("sand_color"))
		mesh.polygon(_offset(island, -BEACH_WIDTH), _color("land_color"))
	for patch in _patches:
		mesh.polygon(patch[0], _color("land_dark_color" if patch[1] else "land_light_color", 0.16))
	_add_foothills(mesh)
	for river in _rivers:
		mesh.strip(river["path"], river["start"] + 10.0, river["end"] + 12.0, _color("sand_color", 0.9))
		mesh.strip(river["path"], river["start"], river["end"], _color("river_color"))
	_add_trees(mesh)
	_add_mountains(mesh)
	return mesh


## Dağ eteği: ova ile kaya arasında geçiş tonu.
func _add_foothills(mesh: RefCounted) -> void:
	var color := _color("land_color").lerp(_color("mountain_color"), 0.4)
	for ridge in _ridges:
		for i in ridge.size():
			var cut: Dictionary = ridge[i]
			mesh.circle(cut["top"], cut["width"] * 0.9, color, 12)
			for side in ["left", "right"]:
				if i + 1 < ridge.size():
					var next: Dictionary = ridge[i + 1]
					var a: Vector2 = cut["top"].lerp(cut[side], 1.2)
					var b: Vector2 = next["top"].lerp(next[side], 1.2)
					mesh.triangle(cut["top"], a, b, color)
					mesh.triangle(cut["top"], b, next["top"], color)


func _add_trees(mesh: RefCounted) -> void:
	for tree in _trees:
		mesh.circle(tree[0] + Vector2(5, 6), tree[1], Color(0, 0.08, 0.02, 0.3), 8)
	for tree in _trees:
		mesh.circle(tree[0], tree[1], _color("forest_color"), 9)
		mesh.circle(tree[0] + LIGHT * tree[1] * 0.35, tree[1] * 0.5, _color("forest_light_color"), 7)


## Sırt çizgisinden eteğe inen yüzler: ışığa (kuzeybatı) bakan yamaç açık, öbürü koyu; ardışık yüzlerin
## tonu hafifçe değişir. Yeterince yüksek tepelerde kar vardır.
func _add_mountains(mesh: RefCounted) -> void:
	var shadow_offset := Vector2(18, 22)
	for ridge in _ridges:
		for i in ridge.size() - 1:
			for side in ["left", "right"]:
				var a: Dictionary = ridge[i]
				var b: Dictionary = ridge[i + 1]
				mesh.triangle(a["top"] + shadow_offset, a[side] + shadow_offset, b[side] + shadow_offset, Color(0.06, 0.07, 0.03, 0.12))
	for ridge in _ridges:
		for i in ridge.size() - 1:
			var a: Dictionary = ridge[i]
			var b: Dictionary = ridge[i + 1]
			for side in ["left", "right"]:
				_add_face(mesh, a["top"], a[side], b[side], a["width"])
				_add_face(mesh, a["top"], b[side], b["top"], b["width"])
		# uçlar kapanır
		for end in [[ridge[0], ridge[1]], [ridge[-1], ridge[-2]]]:
			var cap: Dictionary = end[0]
			var tip: Vector2 = cap["top"] + (cap["top"] - end[1]["top"]).normalized() * cap["width"]
			_add_face(mesh, cap["top"], cap["left"], tip, 0.0)
			_add_face(mesh, cap["top"], tip, cap["right"], 0.0)
	for ridge in _ridges:
		for i in ridge.size():
			var cut: Dictionary = ridge[i]
			if cut["width"] >= float(_visual["snow_min_size"]):
				_add_snow(mesh, ridge, i)


## `a` sırt üstündeki noktadır; `b`-`c` yüzün öbür kenarı.
func _add_face(mesh: RefCounted, a: Vector2, b: Vector2, c: Vector2, width: float) -> void:
	var outward := (c - b).orthogonal().normalized()
	if outward.dot((b + c) / 2.0 - a) < 0.0:
		outward = -outward
	var light := clampf(outward.dot(LIGHT.normalized()) * 0.5 + 0.5, 0.0, 1.0)
	var color := _color("mountain_shadow_color").lerp(_color("mountain_light_color"), light)
	color = color.lerp(_color("mountain_color"), 0.25)
	if width > 0.0:
		color = color.darkened(0.06 * fmod(absf(b.x + c.y) * 0.13, 1.0))
	mesh.triangle(a, b, c, color)


## Tepe noktasının çevresinde, yamaçlara doğru uzanan düzensiz kar örtüsü.
func _add_snow(mesh: RefCounted, ridge: Array, i: int) -> void:
	var cut: Dictionary = ridge[i]
	var top: Vector2 = cut["top"]
	var before: Vector2 = top.lerp(ridge[maxi(i - 1, 0)]["top"], 0.55)
	var after: Vector2 = top.lerp(ridge[mini(i + 1, ridge.size() - 1)]["top"], 0.55)
	var left: Vector2 = top.lerp(cut["left"], 0.4)
	var right: Vector2 = top.lerp(cut["right"], 0.4)
	for edge in [[before, left], [left, after], [after, right], [right, before]]:
		var middle: Vector2 = (edge[0] + edge[1]) / 2.0
		var light := clampf((middle - top).normalized().dot(LIGHT.normalized()) * 0.5 + 0.5, 0.0, 1.0)
		mesh.triangle(top, edge[0], edge[1], _color("snow_color").lerp(_color("mountain_light_color"), 0.55 * (1.0 - light)))


func _draw() -> void:
	if _mesh == null:
		return
	draw_mesh(_mesh, null)
	draw_polyline(_road, _color("road_color"), 8.0)
	var base_color := _color("base_color")
	draw_circle(_pad_position, _pad_radius, base_color)
	draw_arc(_pad_position, _pad_radius, 0.0, TAU, 48, Color.WHITE, 3.0)
	draw_line(_pad_position + Vector2(-_pad_radius * 0.5, 0), _pad_position + Vector2(_pad_radius * 0.5, 0), Color.WHITE, 4.0)
	draw_line(_pad_position + Vector2(0, -_pad_radius * 0.5), _pad_position + Vector2(0, _pad_radius * 0.5), Color.WHITE, 4.0)
	_draw_runway()
	var step := float(_visual["grid_step"])
	var grid_color := _color("grid_color")
	var x := step
	while x < _world_size.x:
		draw_line(Vector2(x, 0), Vector2(x, _world_size.y), grid_color, 2.0)
		x += step
	var y := step
	while y < _world_size.y:
		draw_line(Vector2(0, y), Vector2(_world_size.x, y), grid_color, 2.0)
		y += step
	draw_rect(Rect2(Vector2.ZERO, _world_size), _color("border_color"), false, 6.0)


## Pist: üssün ortasından kalkış/iniş doğrultusunda, kesik orta çizgili şerit.
func _draw_runway() -> void:
	var direction := Vector2.UP.rotated(_runway_angle)
	var start := _pad_position - direction * (_runway_length * 0.35)
	var finish := _pad_position + direction * (_runway_length * 0.65)
	draw_line(start, finish, _color("runway_color"), 22.0)
	draw_dashed_line(start, finish, Color.WHITE, 2.0, 12.0)
