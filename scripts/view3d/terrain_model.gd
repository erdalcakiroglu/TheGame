extends RefCounted
## 3D görünüm: haritanın yükseklik verisi ve görüş hattı. Görselden bağımsızdır, testle sınanır.
## Adalar, dağ sırtları ve nehirler MapLayout'tan alınır; dünya birimi = metre,
## 2D (x, y) → 3D (x, yükseklik, y).

const MapLayout := preload("res://scripts/view3d/map_layout.gd")
const SitePlan := preload("res://scripts/view3d/site_plan.gd")

const BUCKET := 128.0     # yakındaki sırt ve nehir parçaları bu karelerde toplanır
const ESTUARY := 32.0    # kıyıdan içeriye doğru geçiş uzunluğu
const COAST_REACH := 360.0   # kıyı uzaklığı bundan ötesi için hesaplanmaz (arazi ve deniz bu uzaklıkta doyar)

var dem: Node3D
var size := 0                 # kenardaki örnek sayısı
var cell := 4.0
var heights := PackedFloat32Array()
var coast := PackedFloat32Array()   # kıyıya uzaklık (karada +, denizde -)
var layout: RefCounted        # MapLayout: ada çokgenleri, sırtlar, nehirler, ağaçlar
var rivers: Array = []        # nehir yatakları: [{path, bed (yükseklik), width (yarım genişlik ölçüsü), mouth: ilk deniz noktası}]
var base_position := Vector2.ZERO
var river_influence := PackedByteArray() # yatakta 255, vadinin kenarında 0


func build(map_data: Dictionary, settings: Dictionary) -> void:
	if map_data.has("terrain_path"):
		cell = float(preload("res://scripts/data/content_packages.gd").STEP)
		size = int(map_data.world_size[0] / cell)
		var entry: Array = map_data.spawn_points[0].position
		base_position = Vector2(entry[0], entry[1])
		return
	layout = MapLayout.new()
	layout.setup(map_data)
	var world: float = float(map_data["world_size"][0])
	# Büyütülmüş haritada örnek aralığı açılır: yükleme süresi ve bellek aynı kalır.
	cell = float((settings.get("maps", {}) as Dictionary).get(str(map_data["id"]), {}).get("cell_size", settings["cell_size"]))
	# Harita başına arazi dalgası (KURALLAR §90): 1 varsayılan; büyük haritada ovalar düz görünmesin diye büyütülür.
	var relief := float((settings.get("maps", {}) as Dictionary).get(str(map_data["id"]), {}).get("relief", 1.0))
	cell *= float(map_data.get("scale", 1.0))   # ölçeklenen haritada (KURALLAR §62) örnek sayısı aynı kalır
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
	var flat_height := float(settings["base_flat_height"])
	var flat_radius := float(settings["base_flat_radius"])
	var flat_core := float(settings["base_flat_core"])   # üs yapılarının altı tam düz
	# Pist boyunca da düz (pist üs noktasının 0,35 boyu gerisinden 0,65 boyu ilerisine uzanır).
	var runway_flat: Dictionary = settings["runway_flat"]
	var runway_dir := Vector2.UP.rotated(deg_to_rad(float(map_data["runway_heading_deg"])))
	var runway_length := float(map_data["runway_length"])
	var runway_from := -runway_length * 0.35 - float(runway_flat["margin"])
	var runway_to := runway_length * 0.65 + float(runway_flat["margin"])
	# Doğal yükseklik: ada, tepeler ve sıradağlar.
	var natural := func(point: Vector2, d: float) -> float:
		var h: float
		if d <= 0.0:
			h = lerpf(d * 0.15, maxf(-35.0, d * 0.3) - 1.0, smoothstep(0.0, 22.0, -d))
		else:
			h = lerpf(d * 0.15, smoothstep(0.0, 35.0, d) * 5.0, smoothstep(0.0, 22.0, d)) + smoothstep(30.0, 320.0, d) * 12.0 \
				+ (rolling.get_noise_2dv(point) + 0.4) * 14.0 * relief * smoothstep(40.0, 220.0, d)
		var mountain := 0.0
		var cliff := 0.0
		var shoulder := 0.0
		for s in near_ridges.get(Vector2i(point / BUCKET), []):
			if not (s["bounds"] as Rect2).has_point(point):
				continue
			var near := Geometry2D.get_closest_point_to_segment(point, s["a"], s["b"])
			var t: float = 1.0 - near.distance_to(point) / float(s["radius"])
			if t <= 0.0:
				continue
			if s.has("wall"):
				# Eski tepe katsayısı 0,96^1,5. Taban sınırı ve tepe kotu sabit.
				var profile := smoothstep(0.0, 1.0, t)
				cliff = maxf(cliff, float(s["height"]) * 0.940604 * profile)
				continue
			# Sırt ve etek boyunca eğim sıfıra yaklaşır. Geçit, komşu
			# parçalar üst üste geldiğinde de aynı dünya konumunda kalır.
			var rise := smoothstep(0.0, 1.0, t)
			var peak: float = s["height"] * rise
			if s.has("pass"):
				var along := absf((point - Vector2(s["pass"])).dot(s["axis"]))
				peak *= lerpf(0.62, 1.0, smoothstep(0.0, s["span"], along))
			if peak > mountain:
				mountain = peak
				shoulder = 4.0 * rise * (1.0 - rise)
		if mountain > 0.0 or cliff > 0.0:
			var detail := rugged.get_noise_2dv(point)
			var erosion := (detail - 0.45) * (0.07 + 0.24 * shoulder)
			h += maxf(mountain * (0.95 + erosion), cliff * (0.9 + 0.2 * detail)) * smoothstep(-5.0, 45.0, d)
		return h
	# Tesis yerleri tesviye edilir (KURALLAR §90): saha, ortasındaki doğal yüksekliğe getirilir.
	var sites: Array = map_data.get("level_sites", [])
	for site in sites:
		var center: Vector2 = site["center"]
		var level_at: Vector2 = site.get("level_at", center)
		site["level"] = natural.call(level_at, _sample(coarse, coarse_size, level_at / coast_step))
		site["bounds"] = Rect2(center, Vector2.ZERO).grow((site["half"] as Vector2).length() + float(site["blend"]))
	var near_sites := _bucketed(sites)
	# Nehirsiz yükseklik: doğal arazi, tesis sahaları ve üs düzlüğü.
	var land := func(point: Vector2, d: float) -> float:
		var h: float = natural.call(point, d)
		for site in near_sites.get(Vector2i(point / BUCKET), []):
			if (site["bounds"] as Rect2).has_point(point):
				h = lerpf(h, float(site["level"]), SitePlan.weight(site, point))
		var from_base := point.distance_to(base_position)
		if from_base < flat_radius:
			h = lerpf(flat_height, h, smoothstep(flat_core, flat_radius, from_base))
		var rel := point - base_position
		var along := rel.dot(runway_dir)
		var to_runway := Vector2(along - clampf(along, runway_from, runway_to), rel.dot(runway_dir.orthogonal())).length()
		if to_runway < float(runway_flat["radius"]):
			h = lerpf(flat_height, h, smoothstep(float(runway_flat["core"]), float(runway_flat["radius"]), to_runway))
		return h
	_trace_rivers(settings["river"], func(point: Vector2) -> Vector2:
		var d := _sample(coarse, coarse_size, point / coast_step)
		return Vector2(land.call(point, d), d))
	var rim_height := float(settings["river"]["depth"]) + float(settings["river"]["bank"])
	var river_parts: Array = []
	for river_index in rivers.size():
		var path: PackedVector2Array = rivers[river_index]["path"]
		for i in path.size() - 1:
			river_parts.append({"a": path[i], "b": path[i + 1], "river": river_index, "index": i,
				"bounds": Rect2(path[i], Vector2.ZERO).expand(path[i + 1]).grow(float(rivers[river_index]["width"][i + 1]) * 2.5)})
	var near_rivers := _bucketed(river_parts)
	heights.resize(size * size)
	coast.resize(size * size)
	river_influence.resize(0 if rivers.is_empty() else size * size)
	river_influence.fill(0)
	for row in size:
		for column in size:
			var point := Vector2(column, row) * cell
			var d := _sample(coarse, coarse_size, point / coast_step)
			var h: float = land.call(point, d)
			var closest := {}   # nehir -> [en yakın uzaklık, yatak yüksekliği, genişlik]
			for part in near_rivers.get(Vector2i(point / BUCKET), []):
				if (part["bounds"] as Rect2).has_point(point):
					var near := Geometry2D.get_closest_point_to_segment(point, part["a"], part["b"])
					var gap := near.distance_to(point)
					var river: Dictionary = rivers[part["river"]]
					var i: int = part["index"]
					var along := (near.distance_to(part["a"]) / maxf(0.001, (part["a"] as Vector2).distance_to(part["b"])))
					if not closest.has(part["river"]) or gap < closest[part["river"]][0]:
						closest[part["river"]] = [gap, lerpf(river["bed"][i], river["bed"][i + 1], along), river["width"][i]]
			for entry in closest.values():
				var width: float = entry[2]
				if entry[0] < width * 2.5 and d > 0.0:
					var index := row * size + column
					var bank := 1.0 - smoothstep(0.65, 2.5, entry[0] / width)
					river_influence[index] = maxi(river_influence[index], roundi(bank * 255.0))
					# Düz yatak, su seviyesinden yüksek kıyı, sonra doğal araziye geçiş (su taşmaz).
					var inland := smoothstep(0.0, ESTUARY, d)
					var floor_y := lerpf(-float(settings["river"]["depth"]), entry[1], inland)
					var rim := maxf(h, floor_y + rim_height * inland)
					var shaped := lerpf(floor_y, rim, smoothstep(width * 0.6, width * 1.5, entry[0]))
					h = lerpf(shaped, h, smoothstep(width * 1.5, width * 2.5, entry[0]))
			heights[row * size + column] = h
			coast[row * size + column] = d


## Yol yatağı (KURALLAR §91): noktanın çevresindeki (`reach`) örnekler `height`'in üstünde kalamaz; arazi yolun üstüne
## taşmaz. Yalnız indirir, yükseltmez.
func cut_bed(at: Vector2, reach: float, height: float) -> void:
	var first := Vector2i(((at - Vector2.ONE * reach) / cell).ceil())
	var last := Vector2i(((at + Vector2.ONE * reach) / cell).floor())
	for x in range(maxi(first.x, 0), mini(last.x, size - 1) + 1):
		for y in range(maxi(first.y, 0), mini(last.y, size - 1) + 1):
			if Vector2(x, y).distance_to(at / cell) * cell <= reach and heights[y * size + x] > height:
				heights[y * size + x] = height


## Nehir yataklarını çıkarır. `sample` noktadaki (nehirsiz yükseklik, kıyı uzaklığı) çiftini verir.
## Yatak kaynaktan denize doğru yükselmez; arazi en çok `max_cut` kadar yarılır.
func _trace_rivers(settings: Dictionary, sample: Callable) -> void:
	rivers.clear()
	var spacing := cell
	for river in layout._rivers:
		var control: PackedVector2Array = river["path"]
		var path := PackedVector2Array([control[0]])
		for i in control.size() - 1:
			var count := maxi(1, ceili(control[i].distance_to(control[i + 1]) / spacing))
			for k in count:
				path.append(control[i].lerp(control[i + 1], float(k + 1) / count))
		var bed := PackedFloat32Array()
		var inland := PackedFloat32Array()
		var width := PackedFloat32Array()
		var mouth := path.size()
		var level := 1e9
		for i in path.size():
			var at: Vector2 = sample.call(path[i])
			level = maxf(minf(level, at.x - float(settings["carve"])), at.x - float(settings["max_cut"]))
			level = maxf(level, 0.6)
			bed.append(level)
			inland.append(smoothstep(0.0, ESTUARY, at.y))
			width.append(maxf(float(settings["min_width"]),
				lerpf(float(river["start"]), float(river["end"]), float(i) / (path.size() - 1))))
			if at.y <= 0.0 and mouth == path.size():
				mouth = i
		rivers.append({"path": path, "bed": bed, "width": width, "mouth": mouth, "inland": inland})


## Yükseklik (metre), komşu örnekler arasında ara değerli. Harita dışı deniz tabanıdır.
func get_height(point: Vector2) -> float:
	if dem != null:
		var h: float = dem.data.get_height(Vector3(point.x, 0, point.y))
		return h if is_finite(h) else -35.0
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
		var first: Vector2 = ridge.front()["top"]
		var last: Vector2 = ridge.back()["top"]
		var length := first.distance_to(last)
		var axis := first.direction_to(last)
		var saddle: Vector2 = ridge[int(ridge.size() * 0.42)]["top"]
		for i in ridge.size() - 1:
			# Komşu genişlikleri de hesaba katarak tekil sivri çıkıntıları bastır.
			var width: float = (ridge[maxi(i - 1, 0)]["width"] + 3.0 * ridge[i]["width"]
				+ 3.0 * ridge[i + 1]["width"] + ridge[mini(i + 2, ridge.size() - 1)]["width"]) / 8.0
			var radius := width * float(settings["mountain_radius_per_width"]) * 1.18
			var a: Vector2 = ridge[i]["top"]
			var b: Vector2 = ridge[i + 1]["top"]
			var segment := {"a": a, "b": b, "radius": radius, "height": width * float(settings["mountain_height_per_width"]),
				"bounds": Rect2(a, Vector2.ZERO).expand(b).grow(radius)}
			if length > 480.0:
				segment.merge({"pass": saddle, "axis": axis, "span": clampf(length * 0.18, 100.0, 320.0)})
			segments.append(segment)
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
			segments.append({"wall": true, "a": a, "b": b, "radius": radius, "height": float(wall["height"]),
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
	# Kıyı parçaları kovalara dağıtılır: her nokta yalnız COAST_REACH içindeki parçalara bakar.
	var parts: Array = []
	for island in layout._islands + layout.lakes:
		for i in island.size():
			var a: Vector2 = island[i]
			var b: Vector2 = island[(i + 1) % island.size()]
			parts.append({"a": a, "b": b, "bounds": Rect2(a, Vector2.ZERO).expand(b).grow(COAST_REACH)})
	var near := _bucketed(parts)
	var count := int(world / step) + 1
	var grid := PackedFloat32Array()
	grid.resize(count * count)
	for row in count:
		for column in count:
			var point := Vector2(column, row) * step
			var nearest := COAST_REACH * COAST_REACH
			for part in near.get(Vector2i((point / BUCKET).floor()), []):
				if (part["bounds"] as Rect2).has_point(point):
					var q := Geometry2D.get_closest_point_to_segment(point, part["a"], part["b"])
					nearest = minf(nearest, q.distance_squared_to(point))
			var distance := sqrt(nearest)
			grid[row * count + column] = distance if layout.is_on_land(point) else -distance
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
	river_influence.clear()
