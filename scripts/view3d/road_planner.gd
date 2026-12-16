extends RefCounted
## Yol ağı (KURALLAR §91): görevdeki tesisleri araziye göre birbirine bağlar. Yalnızca görünümdür; oyun kuralını
## etkilemez. Yol; deniz, nehir, dik yamaç, üs ve yapılardan kaçınır, nehri yalnız köprü hedeflerinden geçer.
## Rastgelelik yoktur: aynı görev her zaman aynı yolları üretir.
##
## nodes: kavşak ve uç noktaları. edges: {a, b, path (nokta dizisi), heights (yol üstü yüksekliği), along (birikmiş
## uzunluk), kind ("main" asfalt, "track" toprak), bridge (köprü hedefi ya da null), convoy (hattında gidip gelen konvoy ya da null)}.

const SitePlan := preload("res://scripts/view3d/site_plan.gd")
const TargetView := preload("res://scripts/view3d/ground_target_view.gd")

const NO_LEVEL := -1000.0
const UNLINKED := ["ship", "naval", "air_defense"]   # yolla bağlanmayanlar

var nodes: Array[Vector2] = []
var edges: Array = []

var _terrain: RefCounted
var _settings: Dictionary
var _step := 24.0
var _origin := Vector2.ZERO
var _columns := 0
var _rows := 0
var _grid: AStarGrid2D
var _paved := {}           # yol geçen kareler
var _levels: Array = []    # düğüm → zorunlu yükseklik (köprü tabliyesi, beton saha) ya da NO_LEVEL
var _rivers: Array = []    # seyreltilmiş nehir çizgileri (karşı yakada mı sınaması)


## objects: yer nesneleri. scenery: [{kind, position, facing_deg}]. pad_level: nesne → sahasının üst yüksekliği.
func plan(terrain: RefCounted, objects: Array, camp_spots: Array, scenery: Array, pad_level: Callable, view_settings: Dictionary) -> void:
	_terrain = terrain
	_settings = view_settings["roads"]
	var sites := _sites(objects, scenery, pad_level, view_settings)
	if sites.size() < 2:
		return
	_build_grid(sites, objects, camp_spots, scenery, view_settings)
	var links := _links(sites)
	for i in sites.size():
		_place_gate(sites, i, links)
	for object in objects:   # konvoyun gidip geldiği hat da yoldur
		if object.get_shape() == "convoy" and object.is_moving():
			_add_fixed(object)
	for link in links:
		_route(sites[link["a"]], sites[link["b"]])
	_finish_heights()


## Araziyi yolun altına indirir: arazi ağının yola değen bütün köşeleri yol yüzeyinin biraz altına çekilir.
func cut_terrain() -> void:
	var depth := float(_settings["bed_depth"])
	for edge in edges:
		if edge["bridge"] != null:
			continue
		var reach: float = half_width(str(edge["kind"])) + _terrain.cell * 1.1
		for i in (edge["path"] as PackedVector2Array).size():
			_terrain.cut_bed(edge["path"][i], reach, float(edge["heights"][i]) - depth)


func total_length() -> float:
	var sum := 0.0
	for edge in edges:
		sum += float(edge["along"][-1])
	return sum


## Yolun `distance` uzaklığındaki noktası: [konum, yükseklik, gidiş yönü].
static func sample(edge: Dictionary, distance: float) -> Array:
	var along: PackedFloat32Array = edge["along"]
	var path: PackedVector2Array = edge["path"]
	var heights: PackedFloat32Array = edge["heights"]
	var i := clampi(along.bsearch(distance) - 1, 0, path.size() - 2)
	var t := clampf((distance - along[i]) / maxf(along[i + 1] - along[i], 0.001), 0.0, 1.0)
	return [path[i].lerp(path[i + 1], t), lerpf(heights[i], heights[i + 1], t), path[i].direction_to(path[i + 1])]


func half_width(kind: String) -> float:
	return float(_settings["widths"][kind]) / 2.0


# --- Bağlanacak yerler ---------------------------------------------------------------------------------------------

## Her öğe: {at (yerin ortası), gates: [{inner (yolun bittiği nokta), outer (yolun başladığı nokta)}], level, kind, bank}.
func _sites(objects: Array, scenery: Array, pad_level: Callable, view_settings: Dictionary) -> Array:
	var lead := float(_settings["gate_lead"])
	var result: Array = []
	for object in objects:
		var shape: String = object.get_shape()
		var at: Vector2 = object.position
		var size: float = object.get_visual_size()
		if UNLINKED.has(shape):
			continue
		if shape == "convoy":   # gidip geldiği hattın iki ucu da ağa bağlanabilir
			if object.is_moving():
				var line: Vector2 = object._patrol_from.direction_to(object._patrol_to)
				var ends: Array = [{"inner": object._patrol_from, "outer": object._patrol_from - line * lead},
					{"inner": object._patrol_to, "outer": object._patrol_to + line * lead}]
				result.append({"at": (object._patrol_from + object._patrol_to) / 2.0, "gates": ends, "level": NO_LEVEL, "kind": "main"})
			continue
		if shape == "bridge":
			var span := TargetView.bridge_span(_terrain, at, size)
			var deck := float(span["top"]) + float(_settings["bridge_deck"])
			var ends: Array = []
			for side in [-1.0, 1.0]:
				var out: Vector2 = span["direction"] * side
				var inner := at + out * size * float(_settings["bridge_reach"])
				result.append({"at": inner, "gates": [{"inner": inner, "outer": inner + out * lead}], "level": deck, "kind": "main"})
				ends.append(result[-1])
			ends[0]["pair"] = ends[1]
			ends[0]["bridge"] = object
			continue
		if shape == "tunnel":
			var inner: Vector2 = at + object.facing * float(view_settings["site_leveling"]["tunnel_yard"]["road_end"])
			result.append({"at": at, "gates": [{"inner": inner, "outer": inner + object.facing * lead}], "level": pad_level.call(object), "kind": "track"})
			continue
		var gates: Array = []
		for out in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
			var reach := size * (0.85 if out.x == 0.0 else 1.0) if shape != "thaad" else size * 1.1
			gates.append({"inner": at + out * reach, "outer": at + out * (reach + lead)})
		result.append({"at": at, "gates": gates, "level": pad_level.call(object) if shape != "thaad" else NO_LEVEL, "kind": "main"})
	for item in scenery:
		var at := Vector2(item["position"][0], item["position"][1])
		var back := -SitePlan.facing(float(item["facing_deg"]))
		var reach := float(view_settings["scenery"][str(item["kind"])]["half"][1])
		result.append({"at": at, "gates": [{"inner": at + back * reach * 0.6, "outer": at + back * (reach + lead)}], "level": NO_LEVEL, "kind": "track"})
	return result


## Komşuların çoğunun bulunduğu yana bakan, yolu geçirilebilen kapı seçilir; kapıdan sahaya kısa bir yol iner.
func _place_gate(sites: Array, index: int, links: Array) -> void:
	var site: Dictionary = sites[index]
	var pull := Vector2.ZERO
	for link in links:
		if link["a"] == index or link["b"] == index:
			pull += (site["at"] as Vector2).direction_to(sites[link["b"] if link["a"] == index else link["a"]]["at"])
	var best: Dictionary = {}
	var best_score := -INF
	for gate in site["gates"]:
		var cell := _cell(gate["outer"])
		var score: float = (site["at"] as Vector2).direction_to(gate["outer"]).dot(pull) - (10.0 if _is_blocked(cell) else 0.0)
		if score > best_score:
			best_score = score
			best = gate
	var outer := _node(best["outer"], NO_LEVEL)
	var inner := _node(best["inner"], float(site["level"]))
	site["node"] = outer
	site["inner"] = inner
	_add_edge(inner, outer, PackedVector2Array([best["inner"], best["outer"]]), str(site["kind"]))
	if site.has("pair") and site["pair"].has("inner"):
		_join_bridge(site)
	for other in sites:
		if other.has("pair") and is_same(other["pair"], site) and other.has("inner"):
			_join_bridge(other)


func _join_bridge(site: Dictionary) -> void:
	var a: int = site["inner"]
	var b: int = site["pair"]["inner"]
	var edge := _add_edge(a, b, PackedVector2Array([nodes[a], nodes[b]]), "main")
	edge["bridge"] = site["bridge"]


# --- Kareler --------------------------------------------------------------------------------------------------------

func _build_grid(sites: Array, objects: Array, camp_spots: Array, scenery: Array, view_settings: Dictionary) -> void:
	var stride := maxi(1, roundi(float(_settings["grid_step"]) / _terrain.cell))
	_step = stride * _terrain.cell
	var area := Rect2(sites[0]["at"], Vector2.ZERO)
	for site in sites:
		area = area.expand(site["at"])
	var limit := Rect2(Vector2.ZERO, Vector2.ONE * (_terrain.size - 1) * _terrain.cell)
	area = area.grow(float(_settings["search_margin"])).intersection(limit)
	_origin = (area.position / _step).floor() * _step
	_columns = int(area.size.x / _step)
	_rows = int(area.size.y / _step)
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, _columns, _rows)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var heights: PackedFloat32Array = _terrain.heights
	var side: int = _terrain.size
	var first := Vector2i((_origin / _terrain.cell).round())
	var steepest := float(_settings["max_slope"])
	var lowest := float(_settings["min_height"])
	var slope_cost := float(_settings["slope_cost"])
	for row in _rows:
		for column in _columns:
			var x := mini(first.x + column * stride, side - 1)
			var y := mini(first.y + row * stride, side - 1)
			var h := heights[y * side + x]
			var right := heights[y * side + mini(x + stride, side - 1)]
			var down := heights[mini(y + stride, side - 1) * side + x]
			var slope := Vector2(right - h, down - h).length() / _step
			var id := Vector2i(column, row)
			if h < lowest or slope > steepest:
				_grid.set_point_solid(id)
			else:
				_grid.set_point_weight_scale(id, 2.0 + slope * slope_cost)
	var shoulder := float(_settings["widths"]["main"])
	for river in _terrain.rivers:
		var path: PackedVector2Array = river["path"]
		var line := PackedVector2Array()
		for i in path.size():
			_block_circle(path[i], float(river["width"][i]) * 1.6 + shoulder * 0.6)
			if i % 6 == 0:
				line.append(path[i])
		line.append(path[-1])
		_rivers.append(line)
	_block_circle(_terrain.base_position, float(view_settings["camp"]["base_clearance"]))
	for object in objects:
		if object.is_moving():
			continue
		var size: float = object.get_visual_size()
		match object.get_shape():
			"bridge", "ship":
				pass
			"tunnel":
				_block_circle(object.position - object.facing * size * 0.5, size * 0.9)
				_block_circle(object.position + object.facing * size * 0.4, size * 0.7)
			_:
				_block_box(object.position, Vector2(size, size * 0.85) + Vector2.ONE * shoulder * 0.6)
	for spot in camp_spots:
		_block_circle(spot["position"], float(spot["radius"]) + shoulder * 0.6)
	for item in scenery:
		var at := Vector2(item["position"][0], item["position"][1])
		var half: Array = view_settings["scenery"][str(item["kind"])]["half"]
		var dir := SitePlan.facing(float(item["facing_deg"]))
		for k in range(-2, 3):   # dikdörtgen saha, yan yana dairelerle
			_block_circle(at + dir.orthogonal() * float(half[0]) * k * 0.4, float(half[1]))


func _cell(point: Vector2) -> Vector2i:
	return Vector2i(((point - _origin) / _step).round())


func _point(cell: Vector2i) -> Vector2:
	return _origin + Vector2(cell) * _step


func _is_blocked(cell: Vector2i) -> bool:
	return not _grid.is_in_boundsv(cell) or _grid.is_point_solid(cell)


func _block_circle(center: Vector2, radius: float) -> void:
	_block_box(center, Vector2.ONE * radius, radius)


func _block_box(center: Vector2, half: Vector2, radius := INF) -> void:
	var first := Vector2i(((center - half - _origin) / _step).ceil())
	var last := Vector2i(((center + half - _origin) / _step).floor())
	for x in range(maxi(first.x, 0), mini(last.x, _columns - 1) + 1):
		for y in range(maxi(first.y, 0), mini(last.y, _rows - 1) + 1):
			if _point(Vector2i(x, y)).distance_to(center) <= radius:
				_grid.set_point_solid(Vector2i(x, y))


func _nearest_open(point: Vector2) -> Vector2i:
	var cell := _cell(point)
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			var id := cell + Vector2i(dx, dy)
			var distance := _point(id).distance_to(point)
			if distance < best_distance and not _is_blocked(id):
				best_distance = distance
				best = id
	return best


# --- Bağlantılar ----------------------------------------------------------------------------------------------------

## Aynı yakadaki yerleri en kısa toplam uzunlukla bağlayan ağaç (Kruskal). Önce tesisler asfaltla birbirine bağlanır;
## batarya ve dağ deposu sonra en yakın tesise toprak bir kolla eklenir (anayol bataryanın içinden geçmez). Köprünün iki ucu ayrı yakalardadır;
## iki yaka böylece bütün köprülerden bağlanır.
func _links(sites: Array) -> Array:
	var pairs: Array = []
	var longest := float(_settings["max_link"])
	for i in sites.size():
		for j in range(i + 1, sites.size()):
			var a: Vector2 = sites[i]["at"]
			var b: Vector2 = sites[j]["at"]
			if a.distance_to(b) <= longest and not _across_river(a, b):
				var tracks := int(sites[i]["kind"] == "track") + int(sites[j]["kind"] == "track")
				pairs.append({"a": i, "b": j, "length": a.distance_to(b), "tier": tracks})
	pairs.sort_custom(func(a, b): return a["length"] < b["length"] if a["tier"] == b["tier"] else a["tier"] < b["tier"])
	var group := range(sites.size())
	var result: Array = []
	for pair in pairs:
		var from: int = group[pair["a"]]
		var to: int = group[pair["b"]]
		if from == to:
			continue
		for i in group.size():
			if group[i] == to:
				group[i] = from
		result.append(pair)
	return result


func _across_river(a: Vector2, b: Vector2) -> bool:
	for line in _rivers:
		var count := 0
		for i in line.size() - 1:
			if Geometry2D.segment_intersects_segment(a, b, line[i], line[i + 1]) != null:
				count += 1
		if count % 2 == 1:
			return true
	return false


func _node(at: Vector2, level := NO_LEVEL) -> int:
	for i in nodes.size():   # aynı yerdeki uç tek düğümdür (konvoy hattının ucu ve kapısı)
		if nodes[i].distance_to(at) < 1.0:
			return i
	nodes.append(at)
	_levels.append(level)
	return nodes.size() - 1


func _add_edge(a: int, b: int, path: PackedVector2Array, kind: String, convoy: Node2D = null) -> Dictionary:
	var edge := {"a": a, "b": b, "path": _resampled(path), "kind": kind, "bridge": null, "convoy": convoy}
	edges.append(edge)
	return edge


## Konvoyun düz hattı: olduğu gibi yol olur; öbür yollar ona bağlanabilir.
func _add_fixed(convoy: Node2D) -> void:
	var line := PackedVector2Array([convoy._patrol_from, convoy._patrol_to])
	_add_edge(_node(line[0]), _node(line[1]), line, "main", convoy)
	for point in _resampled(line):
		var cell := _cell(point)
		if not _is_blocked(cell):
			_pave(cell)


func _pave(cell: Vector2i) -> void:
	_paved[cell] = true
	_grid.set_point_weight_scale(cell, 1.0)   # sonraki yollar var olan yola katılır


## İki yeri bağlar. Yolun var olan yola bindiği kısımlar yeniden çizilmez; ayrıldığı ve katıldığı yerler kavşak olur.
func _route(from: Dictionary, to: Dictionary) -> void:
	var start := _nearest_open(nodes[from["node"]])
	var goal := _nearest_open(nodes[to["node"]])
	if start.x < 0 or goal.x < 0:
		return
	var cells: Array[Vector2i] = _grid.get_id_path(start, goal)
	if cells.is_empty():
		return
	var kind := "track" if from["kind"] == "track" or to["kind"] == "track" else "main"
	var run := PackedVector2Array()
	var run_from := int(from["node"])
	var connected := not _paved.has(cells[0])   # ilk kare zaten yolsa kapı o yola kısa bir parçayla bağlanır
	if not connected:
		_connect(run_from, _snap(_point(cells[0])), PackedVector2Array(), kind)
	for i in cells.size():
		if _paved.has(cells[i]):
			if not run.is_empty():
				_connect(run_from, _snap(_point(cells[i])), run, kind)
				run = PackedVector2Array()
			run_from = -1
			continue
		if run.is_empty() and run_from < 0:
			run_from = _snap(_point(cells[i - 1]))
		run.append(_point(cells[i]))
	if not run.is_empty():
		_connect(run_from, int(to["node"]), run, kind)
	else:
		_connect(_snap(_point(cells[-1])), int(to["node"]), run, kind)
	for cell in cells:
		_pave(cell)


func _connect(a: int, b: int, middle: PackedVector2Array, kind: String) -> void:
	if a == b:
		return
	var path := PackedVector2Array([nodes[a]])
	for point in middle:
		if point.distance_to(nodes[a]) > _step * 0.6 and point.distance_to(nodes[b]) > _step * 0.6:
			path.append(point)
	path.append(nodes[b])
	_add_edge(a, b, _smoothed(path), kind)


## Yol ağında noktaya en yakın yer: yakındaki kavşak ya da en yakın yolun bölünmesiyle oluşan yeni kavşak.
func _snap(point: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for i in nodes.size():
		var distance := nodes[i].distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = i
	if best_distance <= _step * 0.75:
		return best
	var split: Dictionary = {}
	var split_at := -1
	for edge in edges:
		if edge["bridge"] != null:
			continue
		var path: PackedVector2Array = edge["path"]
		for i in range(1, path.size() - 1):
			var distance := path[i].distance_to(point)
			if distance < best_distance:
				best_distance = distance
				split = edge
				split_at = i
	if split.is_empty():
		return best
	var middle := _node(split["path"][split_at])
	var tail := {"a": middle, "b": split["b"], "path": (split["path"] as PackedVector2Array).slice(split_at), "kind": split["kind"],
		"bridge": null, "convoy": split["convoy"]}
	split["b"] = middle
	split["path"] = (split["path"] as PackedVector2Array).slice(0, split_at + 1)
	edges.append(tail)
	return middle


## Kare adımlarından oluşan kırık çizgi yumuşatılır; uçlar yerinde kalır.
func _smoothed(path: PackedVector2Array) -> PackedVector2Array:
	var result := path
	for pass_index in int(_settings["smooth_passes"]):
		var next := result.duplicate()
		for i in range(1, result.size() - 1):
			next[i] = result[i] * 0.5 + (result[i - 1] + result[i + 1]) * 0.25
		result = next
	if result.size() < 3:
		return result
	var curve := PackedVector2Array()
	for i in result.size() - 1:
		var before := result[maxi(i - 1, 0)]
		var after := result[mini(i + 2, result.size() - 1)]
		for k in 4:
			curve.append(result[i].cubic_interpolate(result[i + 1], before, after, k / 4.0))
	curve.append(result[-1])
	return curve


## Noktalar arası en çok `sample_step` olur.
func _resampled(path: PackedVector2Array) -> PackedVector2Array:
	var spacing := float(_settings["sample_step"])
	var result := PackedVector2Array([path[0]])
	for i in path.size() - 1:
		var length := path[i].distance_to(path[i + 1])
		if length < 0.5:
			continue
		var count := maxi(1, ceili(length / spacing))
		for k in count:
			result.append(path[i].lerp(path[i + 1], float(k + 1) / count))
	return result


# --- Yükseklik ------------------------------------------------------------------------------------------------------

## Yol, enine düz bir şerittir: kesitteki en yüksek zeminin üstüne oturur (alçak yanı dolgudur). Kavşakta birleşen
## yollar aynı yüksekliktedir; köprüye ve beton sahaya dolguyla, en çok `max_grade` eğimle çıkılır.
func _finish_heights() -> void:
	var lift := float(_settings["lift"])
	var node_heights := PackedFloat32Array()
	node_heights.resize(nodes.size())
	for i in nodes.size():
		node_heights[i] = float(_levels[i])
	for edge in edges:
		var path: PackedVector2Array = edge["path"]
		var along := PackedFloat32Array([0.0])
		for i in range(1, path.size()):
			along.append(along[-1] + path[i].distance_to(path[i - 1]))
		edge["along"] = along
		var heights := PackedFloat32Array()
		heights.resize(path.size())
		if edge["bridge"] != null:
			heights.fill(float(_levels[edge["a"]]))
		else:
			var half := half_width(str(edge["kind"]))
			for i in path.size():
				var side := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).orthogonal().normalized() * half
				heights[i] = maxf(_terrain.get_surface(path[i]),
					maxf(_terrain.get_surface(path[i] - side), _terrain.get_surface(path[i] + side))) + lift
		edge["heights"] = heights
		for end in [["a", 0], ["b", path.size() - 1]]:
			var id: int = edge[end[0]]
			if float(_levels[id]) == NO_LEVEL:
				node_heights[id] = maxf(node_heights[id], heights[end[1]])
	var grade := float(_settings["max_grade"])
	# Dolgu komşu yola da taşar: kavşak yükseklikleri değişmeyene dek yinelenir.
	for round_index in 8:
		var changed := false
		for edge in edges:
			if edge["bridge"] != null:
				continue
			var heights: PackedFloat32Array = edge["heights"]
			var along: PackedFloat32Array = edge["along"]
			var last := heights.size() - 1
			heights[0] = node_heights[edge["a"]]
			heights[last] = node_heights[edge["b"]]
			for i in range(1, last + 1):
				heights[i] = maxf(heights[i], heights[i - 1] - grade * (along[i] - along[i - 1]))
			for i in range(last - 1, -1, -1):
				heights[i] = maxf(heights[i], heights[i + 1] - grade * (along[i + 1] - along[i]))
			edge["heights"] = heights
			for end in [["a", 0], ["b", last]]:
				var id: int = edge[end[0]]
				if float(_levels[id]) == NO_LEVEL and heights[end[1]] > node_heights[id] + 0.01:
					node_heights[id] = heights[end[1]]
					changed = true
		if not changed:
			break
	# Zorunlu yükseklikli uç (köprü, saha) tam o yükseklikte biter; daha yüksek araziden oraya yarma ile inilir.
	for edge in edges:
		if edge["bridge"] != null:
			continue
		var heights: PackedFloat32Array = edge["heights"]
		var along: PackedFloat32Array = edge["along"]
		var last := heights.size() - 1
		for end in [["a", 0], ["b", last]]:
			var level: float = node_heights[edge[end[0]]]
			if float(_levels[edge[end[0]]]) != NO_LEVEL:
				var slope := maxf(grade, (node_heights[edge["b" if end[0] == "a" else "a"]] - level) / along[last])
				for i in last + 1:
					heights[i] = minf(heights[i], level + slope * absf(along[i] - along[end[1]]))
			heights[end[1]] = level
		edge["heights"] = heights


func node_height(id: int) -> float:
	for edge in edges:
		if edge["a"] == id:
			return edge["heights"][0]
		if edge["b"] == id:
			return edge["heights"][-1]
	return 0.0
