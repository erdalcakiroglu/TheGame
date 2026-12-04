extends RefCounted
## 3D denemesi: haritanın yükseklik verisi ve görüş hattı. Görselden bağımsızdır, testle sınanır.
## Adalar, dağ sırtları ve nehirler 2D haritanın (MapView) verisinden alınır; dünya birimi = metre,
## 2D (x, y) → 3D (x, yükseklik, y).

const MapView := preload("res://scripts/entities/map_view.gd")

const COAST_STEP := 8.0   # kıyı uzaklığı bu aralıkla hesaplanıp ara değerlenir

var size := 0                 # kenardaki örnek sayısı
var cell := 4.0
var heights := PackedFloat32Array()
var coast := PackedFloat32Array()   # kıyıya uzaklık (karada +, denizde -)
var map_view: Node2D          # ada çokgenleri, sırtlar, nehirler, ağaçlar
var base_position := Vector2.ZERO


func build(map_data: Dictionary, settings: Dictionary) -> void:
	map_view = MapView.new()
	map_view.setup(map_data)
	var world: float = float(map_data["world_size"][0])
	cell = float(settings["cell_size"])
	size = int(world / cell)
	var spawn: Array = map_data["spawn_points"][0]["position"]
	base_position = Vector2(spawn[0], spawn[1])
	var coarse := _coast_grid(world)
	var coarse_size := int(world / COAST_STEP) + 1
	var rolling := FastNoiseLite.new()
	rolling.seed = int(map_data["seed"])
	rolling.frequency = 0.006
	var rugged := FastNoiseLite.new()
	rugged.seed = int(map_data["seed"]) + 1
	rugged.frequency = 0.011
	rugged.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rugged.fractal_octaves = 3
	var segments := _ridge_segments(settings)
	var flat_height := float(settings["base_flat_height"])
	var flat_radius := float(settings["base_flat_radius"])
	heights.resize(size * size)
	coast.resize(size * size)
	for row in size:
		for column in size:
			var point := Vector2(column, row) * cell
			var d := _sample(coarse, coarse_size, point / COAST_STEP)
			var h: float
			if d <= 0.0:
				h = maxf(-35.0, d * 0.3) - 1.0
			else:
				h = smoothstep(0.0, 35.0, d) * 5.0 + smoothstep(30.0, 320.0, d) * 12.0 \
					+ (rolling.get_noise_2dv(point) + 0.4) * 14.0 * smoothstep(40.0, 220.0, d)
			var mountain := 0.0
			for s in segments:
				if not (s["bounds"] as Rect2).has_point(point):
					continue
				var near := Geometry2D.get_closest_point_to_segment(point, s["a"], s["b"])
				var t: float = 1.0 - near.distance_to(point) / float(s["radius"])
				if t > 0.0:
					mountain = maxf(mountain, float(s["height"]) * pow(t, 1.5))
			if mountain > 0.0:
				var detail := rugged.get_noise_2dv(point)
				h += mountain * (0.9 + 0.2 * detail) * smoothstep(-5.0, 45.0, d)
			var from_base := point.distance_to(base_position)
			if from_base < flat_radius:
				h = lerpf(flat_height, h, smoothstep(flat_radius * 0.55, flat_radius, from_base))
			for river in map_view._rivers:
				var width: float = river["end"]
				var distance := _distance_to_path(point, river["path"], width * 2.5)
				if distance < width * 2.5 and d > 0.0:
					h -= 4.0 * (1.0 - smoothstep(width * 0.6, width * 2.5, distance))
					h = maxf(h, 0.6)
			heights[row * size + column] = h
			coast[row * size + column] = d


## Yükseklik (metre), komşu örnekler arasında ara değerli. Harita dışı deniz tabanıdır.
func get_height(point: Vector2) -> float:
	if point.x < 0.0 or point.y < 0.0 or point.x > (size - 1) * cell or point.y > (size - 1) * cell:
		return -35.0
	return _sample(heights, size, point / cell)


## Zemin veya deniz yüzeyi (uçak ve nesneler için).
func get_surface(point: Vector2) -> float:
	return maxf(0.0, get_height(point))


## İki nokta arasında arazi görüşü kesmiyorsa true. Noktalar (x, yükseklik, y) biçimindedir.
func has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var steps := maxi(2, int(Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z)) / (cell * 2.0)))
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / steps)
		if get_height(Vector2(p.x, p.z)) > p.y:
			return false
	return true


func _ridge_segments(settings: Dictionary) -> Array:
	var segments: Array = []
	for ridge in map_view._ridges:
		for i in ridge.size() - 1:
			var width: float = (ridge[i]["width"] + ridge[i + 1]["width"]) / 2.0
			var radius := width * float(settings["mountain_radius_per_width"])
			var a: Vector2 = ridge[i]["top"]
			var b: Vector2 = ridge[i + 1]["top"]
			segments.append({"a": a, "b": b, "radius": radius, "height": width * float(settings["mountain_height_per_width"]),
				"bounds": Rect2(a, Vector2.ZERO).expand(b).grow(radius)})
	return segments


func _coast_grid(world: float) -> PackedFloat32Array:
	var count := int(world / COAST_STEP) + 1
	var grid := PackedFloat32Array()
	grid.resize(count * count)
	for row in count:
		for column in count:
			var point := Vector2(column, row) * COAST_STEP
			var best := -1e9
			for island in map_view._islands:
				var nearest := 1e9
				for i in island.size():
					var q := Geometry2D.get_closest_point_to_segment(point, island[i], island[(i + 1) % island.size()])
					nearest = minf(nearest, q.distance_squared_to(point))
				var distance := sqrt(nearest)
				best = maxf(best, distance if Geometry2D.is_point_in_polygon(point, island) else -distance)
			grid[row * count + column] = best
	return grid


func _distance_to_path(point: Vector2, path: PackedVector2Array, limit: float) -> float:
	var best := limit
	for i in path.size() - 1:
		if absf(path[i].x - point.x) > limit + 40.0 or absf(path[i].y - point.y) > limit + 40.0:
			continue
		best = minf(best, Geometry2D.get_closest_point_to_segment(point, path[i], path[i + 1]).distance_to(point))
	return best


func _sample(grid: PackedFloat32Array, side: int, at: Vector2) -> float:
	var x := clampi(int(at.x), 0, side - 2)
	var y := clampi(int(at.y), 0, side - 2)
	var fx := clampf(at.x - x, 0.0, 1.0)
	var fy := clampf(at.y - y, 0.0, 1.0)
	var top := lerpf(grid[y * side + x], grid[y * side + x + 1], fx)
	var bottom := lerpf(grid[(y + 1) * side + x], grid[(y + 1) * side + x + 1], fx)
	return lerpf(top, bottom, fy)


func free_view() -> void:
	if map_view != null:
		map_view.free()
		map_view = null
