extends RefCounted
## 3D görünüm: haritanın yükseklik verisi ve görüş hattı. Görselden bağımsızdır, testle sınanır.
## Adalar, dağ sırtları ve nehirler MapLayout'tan alınır; dünya birimi = metre,
## 2D (x, y) → 3D (x, yükseklik, y).

const MapLayout := preload("res://scripts/view3d/map_layout.gd")

const BUCKET := 128.0     # yakındaki sırt ve nehir parçaları bu karelerde toplanır

var size := 0                 # kenardaki örnek sayısı
var cell := 4.0
var heights := PackedFloat32Array()
var coast := PackedFloat32Array()   # kıyıya uzaklık (karada +, denizde -)
var layout: RefCounted        # MapLayout: ada çokgenleri, sırtlar, nehirler, ağaçlar
var base_position := Vector2.ZERO


func build(map_data: Dictionary, settings: Dictionary) -> void:
	layout = MapLayout.new()
	layout.setup(map_data)
	var world: float = float(map_data["world_size"][0])
	# Büyütülmüş haritada örnek aralığı açılır: yükleme süresi ve bellek aynı kalır.
	cell = float((settings.get("maps", {}) as Dictionary).get(str(map_data["id"]), {}).get("cell_size", settings["cell_size"]))
	size = int(world / cell)
	var spawn: Array = map_data["spawn_points"][0]["position"]
	base_position = Vector2(spawn[0], spawn[1])
	var coast_step := cell * 2.0   # kıyı uzaklığı bu aralıkla hesaplanıp ara değerlenir
	var coarse := _coast_grid(world, coast_step)
	var coarse_size := int(world / coast_step) + 1
	var rolling := FastNoiseLite.new()
	rolling.seed = int(map_data["seed"])
	rolling.frequency = 0.006
	var rugged := FastNoiseLite.new()
	rugged.seed = int(map_data["seed"]) + 1
	rugged.frequency = 0.011
	rugged.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rugged.fractal_octaves = 3
	var segments := _ridge_segments(settings)
	segments.append_array(_wall_segments(settings, str(map_data["id"])))
	var near_ridges := _bucketed(segments)
	var river_parts: Array = []
	for river_index in layout._rivers.size():
		var river: Dictionary = layout._rivers[river_index]
		var path: PackedVector2Array = river["path"]
		for i in path.size() - 1:
			river_parts.append({"a": path[i], "b": path[i + 1], "river": river_index,
				"bounds": Rect2(path[i], Vector2.ZERO).expand(path[i + 1]).grow(float(river["end"]) * 2.5)})
	var near_rivers := _bucketed(river_parts)
	var flat_height := float(settings["base_flat_height"])
	var flat_radius := float(settings["base_flat_radius"])
	var flat_core := float(settings["base_flat_core"])   # üs yapılarının altı tam düz
	heights.resize(size * size)
	coast.resize(size * size)
	for row in size:
		for column in size:
			var point := Vector2(column, row) * cell
			var d := _sample(coarse, coarse_size, point / coast_step)
			var bucket := Vector2i(point / BUCKET)
			var h: float
			if d <= 0.0:
				h = maxf(-35.0, d * 0.3) - 1.0
			else:
				h = smoothstep(0.0, 35.0, d) * 5.0 + smoothstep(30.0, 320.0, d) * 12.0 \
					+ (rolling.get_noise_2dv(point) + 0.4) * 14.0 * smoothstep(40.0, 220.0, d)
			var mountain := 0.0
			for s in near_ridges.get(bucket, []):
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
				h = lerpf(flat_height, h, smoothstep(flat_core, flat_radius, from_base))
			var closest := {}   # nehir -> en yakın uzaklık
			for part in near_rivers.get(bucket, []):
				if (part["bounds"] as Rect2).has_point(point):
					var gap := Geometry2D.get_closest_point_to_segment(point, part["a"], part["b"]).distance_to(point)
					closest[part["river"]] = minf(gap, closest.get(part["river"], 1e9))
			for river_index in closest:
				var width: float = layout._rivers[river_index]["end"]
				var distance: float = closest[river_index]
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
	for ridge in layout._ridges:
		for i in ridge.size() - 1:
			var width: float = (ridge[i]["width"] + ridge[i + 1]["width"]) / 2.0
			var radius := width * float(settings["mountain_radius_per_width"])
			var a: Vector2 = ridge[i]["top"]
			var b: Vector2 = ridge[i + 1]["top"]
			segments.append({"a": a, "b": b, "radius": radius, "height": width * float(settings["mountain_height_per_width"]),
				"bounds": Rect2(a, Vector2.ZERO).expand(b).grow(radius)})
	return segments


## Büyütülmüş haritanın dik kaya sırtları (data/view3d.json › maps › walls): savunmadan gizlenme siperi.
func _wall_segments(settings: Dictionary, map_id: String) -> Array:
	var extra: Dictionary = (settings.get("maps", {}) as Dictionary).get(map_id, {})
	var shift := Vector2.ONE * float(extra.get("margin", 0.0))
	var segments: Array = []
	for wall in extra.get("walls", []):
		var points: Array = wall["points"]
		var radius := float(wall["radius"])
		for i in points.size() - 1:
			var a := Vector2(points[i][0], points[i][1]) + shift
			var b := Vector2(points[i + 1][0], points[i + 1][1]) + shift
			segments.append({"a": a, "b": b, "radius": radius, "height": float(wall["height"]),
				"bounds": Rect2(a, Vector2.ZERO).expand(b).grow(radius)})
	return segments


## "bounds" alanı olan parçaları değdikleri karelere dağıtır.
func _bucketed(parts: Array) -> Dictionary:
	var buckets := {}
	for part in parts:
		var bounds: Rect2 = part["bounds"]
		var first := Vector2i((bounds.position / BUCKET).floor())
		var last := Vector2i((bounds.end / BUCKET).floor())
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				var key := Vector2i(x, y)
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(part)
	return buckets


func _coast_grid(world: float, step: float) -> PackedFloat32Array:
	var count := int(world / step) + 1
	var grid := PackedFloat32Array()
	grid.resize(count * count)
	for row in count:
		for column in count:
			var point := Vector2(column, row) * step
			var best := -1e9
			for island in layout._islands:
				var nearest := 1e9
				for i in island.size():
					var q := Geometry2D.get_closest_point_to_segment(point, island[i], island[(i + 1) % island.size()])
					nearest = minf(nearest, q.distance_squared_to(point))
				var distance := sqrt(nearest)
				best = maxf(best, distance if Geometry2D.is_point_in_polygon(point, island) else -distance)
			grid[row * count + column] = best
	return grid


func _sample(grid: PackedFloat32Array, side: int, at: Vector2) -> float:
	var x := clampi(int(at.x), 0, side - 2)
	var y := clampi(int(at.y), 0, side - 2)
	var fx := clampf(at.x - x, 0.0, 1.0)
	var fy := clampf(at.y - y, 0.0, 1.0)
	var top := lerpf(grid[y * side + x], grid[y * side + x + 1], fx)
	var bottom := lerpf(grid[(y + 1) * side + x], grid[(y + 1) * side + x + 1], fx)
	return lerpf(top, bottom, fy)


## Arazi kurulduktan sonra düzen verisi bırakılır.
func free_layout() -> void:
	layout = null
