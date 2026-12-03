extends Node2D
## Kurgusal adayı veya takımadayı çizer (deniz, kara, orman, dağ, yol, ızgara, sınır). Arazi dekoratiftir.
## `visual.islands` yoksa ortada tek ada vardır; varsa her öğe {position, radius} bir adadır (ilki üs adası).
## Şekil, haritanın seed'inden üretilir; aynı seed her zaman aynı adayı verir.

var _world_size := Vector2.ZERO
var _visual: Dictionary = {}
var _islands: Array = []     # her öğe: kıyı çokgeni (PackedVector2Array)
var _centers: Array = []     # her öğe: [merkez Vector2, yarıçap float]
var _forests: Array = []     # her öğe: [merkez Vector2, yarıçap float]
var _mountains: Array = []   # her öğe: [merkez Vector2, boyut float]
var _road := PackedVector2Array()
var _pad_position := Vector2.ZERO
var _pad_radius := 0.0
var _runway_angle := 0.0
var _runway_length := 0.0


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
	_generate_forests(rng)
	_generate_mountains(rng)
	var spawn: Array = map_data["spawn_points"][0]["position"]
	_road = PackedVector2Array([Vector2(spawn[0], spawn[1]), _centers[0][0]])
	_pad_position = Vector2(spawn[0], spawn[1])
	_pad_radius = float(map_data["base_radius"])
	_runway_angle = deg_to_rad(float(map_data["runway_heading_deg"]))
	_runway_length = float(map_data["runway_length"])
	queue_redraw()


func _base_radius() -> float:
	return minf(_world_size.x, _world_size.y) * float(_visual["island_radius_ratio"])


func _island_polygon(rng: RandomNumberGenerator, center: Vector2, radius: float) -> PackedVector2Array:
	var count := int(_visual["island_point_count"])
	var noise := float(_visual["island_noise"])
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var points := PackedVector2Array()
	for i in count:
		var angle := TAU * float(i) / float(count)
		var wobble := 0.5 * sin(2.0 * angle + p1) + 0.3 * sin(3.0 * angle + p2) + 0.2 * sin(5.0 * angle + p3)
		var r := radius * (1.0 + noise * wobble)
		points.append(center + Vector2.from_angle(angle) * r)
	return points


## `index` sırayla adalara dağıtır; nokta adanın iç kısmındadır.
func _random_land_point(rng: RandomNumberGenerator, index: int) -> Vector2:
	var island: Array = _centers[index % _centers.size()]
	var angle := rng.randf() * TAU
	var dist: float = sqrt(rng.randf()) * island[1] * 0.6
	return island[0] + Vector2.from_angle(angle) * dist


func _generate_forests(rng: RandomNumberGenerator) -> void:
	var range_: Array = _visual["forest_radius_range"]
	_forests.clear()
	for i in int(_visual["forest_count"]):
		_forests.append([_random_land_point(rng, i), rng.randf_range(range_[0], range_[1])])


func _generate_mountains(rng: RandomNumberGenerator) -> void:
	var range_: Array = _visual["mountain_size_range"]
	_mountains.clear()
	for i in int(_visual["mountain_count"]):
		_mountains.append([_random_land_point(rng, i), rng.randf_range(range_[0], range_[1])])


func _draw() -> void:
	if _visual.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, _world_size), Color.html(_visual["sea_color"]))
	for island in _islands:
		draw_colored_polygon(island, Color.html(_visual["land_color"]))
	for f in _forests:
		draw_circle(f[0], f[1], Color.html(_visual["forest_color"]))
	for m in _mountains:
		var c: Vector2 = m[0]
		var s: float = m[1]
		draw_colored_polygon(
			PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, s * 0.7), c + Vector2(-s, s * 0.7)]),
			Color.html(_visual["mountain_color"]))
	draw_polyline(_road, Color.html(_visual["road_color"]), 8.0)
	var base_color := Color.html(_visual["base_color"])
	draw_circle(_pad_position, _pad_radius, base_color)
	draw_arc(_pad_position, _pad_radius, 0.0, TAU, 48, Color.WHITE, 3.0)
	draw_line(_pad_position + Vector2(-_pad_radius * 0.5, 0), _pad_position + Vector2(_pad_radius * 0.5, 0), Color.WHITE, 4.0)
	draw_line(_pad_position + Vector2(0, -_pad_radius * 0.5), _pad_position + Vector2(0, _pad_radius * 0.5), Color.WHITE, 4.0)
	_draw_runway()
	var step := float(_visual["grid_step"])
	var grid_color := Color.html(_visual["grid_color"])
	var x := step
	while x < _world_size.x:
		draw_line(Vector2(x, 0), Vector2(x, _world_size.y), grid_color, 2.0)
		x += step
	var y := step
	while y < _world_size.y:
		draw_line(Vector2(0, y), Vector2(_world_size.x, y), grid_color, 2.0)
		y += step
	draw_rect(Rect2(Vector2.ZERO, _world_size), Color.html(_visual["border_color"]), false, 6.0)


## Pist: üssün ortasından kalkış/iniş doğrultusunda, kesik orta çizgili şerit.
func _draw_runway() -> void:
	var direction := Vector2.UP.rotated(_runway_angle)
	var start := _pad_position - direction * (_runway_length * 0.35)
	var finish := _pad_position + direction * (_runway_length * 0.65)
	draw_line(start, finish, Color.html(_visual["runway_color"]), 22.0)
	draw_dashed_line(start, finish, Color.WHITE, 2.0, 12.0)

