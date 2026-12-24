extends "res://scripts/view3d/vegetation.gd"
## Yükseklik ve eğime bağlı görsel dağılım. Gerçek parsel ve bitki konumu verisi içermez.
const Trees := preload("res://scripts/view3d/package_trees.gd")
const Rock := preload("res://scripts/view3d/outcrops.gd")
const ROAD_SHADER := preload("res://scripts/view3d/road.gdshader")
const ROAD_CELL := 2.0       # ağaç temizliği için yol ızgarası (birim)
const ROAD_CHUNK := 64       # bir yol ağındaki en çok parça: uzak parçalar ayrı ayrı elenir
const ShipModels := preload("res://scripts/view3d/ship_models.gd")
var counts := {}
var landmarks := {}
var _height: Callable
var _groups := {}
var _rules := {}
var _clear: Array = []   # [merkez, yarıçap]: üs ve pist çevresi boş kalır
var _clear_box := Rect2()
var _blocked := Callable()   # hava üssü kaplama/şerit maskesi (KURALLAR §112): nokta → bitki dikilmez mi
var _blocked_box := Rect2()
## Bir birimin metre karşılığı (KURALLAR §117): kuşak ve ağaç sınırı yükseklikleri metreyle karşılaştırılır.
## Bitki boyu ve aralığı birimle tanımlıdır (ağaçlar okunabilirlik için abartılıdır); ölçekle değişmez.
var _unit_m := 10.0
var _origin := Vector2.ZERO   # haritanın ortası; yer işareti hedefleri buna göre verilir
var road_paths: Array[PackedVector2Array] = []   # servis yolları (KURALLAR §147), sık örneklenmiş
var _road_cells := {}        # Vector2i → true: bu karelere bitki dikilmez

## Bitkileri `rules` (KURALLAR §106; `terrain_defaults.json › vegetation` + paketin `vegetation.json`) ile dağıtır.
## Tür, yükseklik kuşağından, ağaç sınırından ve nemden (gürültü + batı/kuzey eğimi) seçilir.
func populate(bounds: Rect2, sample: Callable, rules: Dictionary, clear: Array = [], blocked := Callable(), blocked_box := Rect2(),
		unit_m := 10.0) -> void:
	_unit_m = unit_m
	_height = sample
	_clear = clear
	_blocked = blocked
	_blocked_box = blocked_box
	_clear_box = Rect2()
	for disc: Array in clear:
		var box := Rect2(disc[0] - Vector2.ONE * disc[1], Vector2.ONE * disc[1] * 2.0)
		_clear_box = box if _clear_box.size == Vector2.ZERO else _clear_box.merge(box)
	_rules = rules
	lod_scale = float(rules.draw.lod_scale)
	detail_reach = float(rules.draw.detail_reach)
	_rng.seed = int(rules.seed)
	var forest := FastNoiseLite.new()
	forest.seed = int(rules.noise.seed)
	forest.frequency = float(rules.noise.frequency)
	var groves: Dictionary = rules.groves
	var wood: Dictionary = rules.woodland
	# Her iki oyun görünümünde de aynı yamaçlara aynı türler düşer.
	var origin := bounds.get_center()
	_origin = origin
	var half := bounds.size / 2.0
	_plan_service_roads(origin)
	var radius := float(rules.cluster_radius)
	for i in int(bounds.get_area() * float(rules.density) / float(rules.cluster_area)):
		var center := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		var meters: float = _height.call(center) * _unit_m
		var belt := _belt(meters)
		if meters < float(rules.min_m) or belt.is_empty() or (belt.trees.is_empty() and belt.shrubs.is_empty()):
			continue
		var slope := _gradient(center).length()
		if slope > float(rules.max_slope):
			continue
		var moisture := forest.get_noise_2dv(center - origin) + float(rules.moisture.west) * (origin.x - center.x) / half.x \
			+ float(rules.moisture.north) * (origin.y - center.y) / half.y
		if meters < float(groves.max_m) and slope < float(groves.max_slope) and _rng.randf() < float(groves.chance):
			var angle := _rng.randf_range(0, PI)
			var rows := int(groves.rows)
			var cols := int(groves.cols)
			for row in rows:
				for col in cols:
					var p := center + Vector2((col - (cols - 1) / 2.0) * float(groves.spacing[0]),
						(row - (rows - 1) / 2.0) * float(groves.spacing[1])).rotated(angle)
					var variation := sin((p - origin).dot(Vector2(13.72,7.28)))
					p += Vector2(variation, cos((p.y-origin.y)*3.73))*0.65
					_plant_at("olive", p, Vector3(1, 1+variation*0.2, 1)*_rng.randf_range(0.72,1.12), Color("ebefd1"))
			var kept := _rng.state   # kenar çalıları ana zar sırasını ilerletmez
			_grove_edge(center, angle, groves, belt)
			_rng.state = kept
			continue
		var wooded: bool = meters > float(wood.min_m) and slope < float(wood.max_slope) \
			and moisture > float(wood.min_moisture) and not belt.trees.is_empty()
		var dominant := _pick(belt.trees, moisture) if wooded else ""
		var count := int(float(wood.trees[0]) + moisture * float(wood.trees[1])) if wooded else int(wood.open)
		for j in count:
			var p := center + Vector2.from_angle(_rng.randf()*TAU) * sqrt(_rng.randf()) * radius
			var kind := dominant
			if not wooded or _rng.randf() < float(wood.understory):
				kind = _pick(belt.shrubs, moisture)
			elif _rng.randf() < float(wood.mix):
				kind = _pick(belt.trees, moisture)
			if kind == "":
				continue
			var scale_factor := _rng.randf_range(0.62, 1.25)
			var tint := Color("d2dcc8").lerp(Color("ece4c6"), _rng.randf())
			_plant_at(kind, p, Vector3(1, _rng.randf_range(0.84,1.22), 1) * scale_factor, tint)
	_forest_discs(origin)
	_palms(origin)
	_dunes(bounds)
	var bark_leaves := Trees.foliage_material()
	var silhouette := StandardMaterial3D.new()
	silhouette.vertex_color_use_as_albedo = true
	# Çizim uzaklıkları ve ayrıntılı/basit model geçişi `rules.draw` (KURALLAR §108).
	for kind in Trees.TREES:
		_flush(kind, Trees.new().build(kind, bark_leaves), float(rules.draw.tree), Trees.new().build(kind, bark_leaves, true),
			Trees.new().build(kind, bark_leaves, false, true))
	for kind in Trees.SHRUBS:
		_flush(kind, Trees.new().build(kind, bark_leaves), float(rules.draw.dune if kind == "dune" else rules.draw.shrub))
	_cliffs(bounds)
	_build_service_roads()
	_height = Callable()


## Trafik ağı için (§180): yolların sınıfları, tünelleri (dünya konumu) ve çizim ölçüleri.
func road_classes() -> Array:
	return _rules.get("service_road_classes", [])


func road_tunnels() -> Array:
	return _rules.get("road_tunnels", []).map(func(t): return [_origin + Vector2(t[0], t[1]), _origin + Vector2(t[2], t[3])])


func road_style() -> Dictionary:
	return _rules.get("service_road", {})


## Askerî servis yolları (KURALLAR §147): paketin verdiği çizgiler sık örneklenir, altlarına bitki dikilmez.
## Yalnız görüntüdür; oyun kuralını etkilemez.
func _plan_service_roads(origin: Vector2) -> void:
	road_paths.clear()
	_road_cells.clear()
	var style: Dictionary = _rules.get("service_road", {})
	var step := float(style.get("step", 3.0))
	var reach := float(style.get("width", 1.6)) / 2.0 + float(style.get("clearance", 2.5))
	var span := int(ceil(reach / ROAD_CELL))
	for road: Array in _rules.get("service_roads", []):
		var path := PackedVector2Array([origin + Vector2(road[0][0], road[0][1])])
		for i in range(1, road.size()):
			var to := origin + Vector2(road[i][0], road[i][1])
			var from := path[path.size() - 1]
			var parts := maxi(1, int(ceil(from.distance_to(to) / step)))
			for k in range(1, parts + 1):
				path.append(from.lerp(to, float(k) / parts))
		road_paths.append(path)
		for point in path:
			var cell := Vector2i((point / ROAD_CELL).floor())
			for x in range(-span, span + 1):
				for y in range(-span, span + 1):
					_road_cells[cell + Vector2i(x, y)] = true


## Yol şeridi (KURALLAR §147, §172): her noktada iki kenar ve orta araziye oturur. Sınıfa göre otoban (bölünmüş asfalt),
## asfalt kol ya da toprak yol; sınıf listesi yoksa hepsi toprak yoldur.
func _build_service_roads() -> void:
	var style: Dictionary = _rules.get("service_road", {})
	var lift := float(style.get("lift", 0.4))
	var classes: Array = _rules.get("service_road_classes", [])
	var materials := {}
	for index in road_paths.size():
		var path := road_paths[index]
		var kind := str(classes[index]) if index < classes.size() else "track"
		var half := float(style.get("road_width" if kind == "road" else "width", 1.6)) / 2.0
		if not materials.has(kind):
			var look := ShaderMaterial.new()
			look.shader = ROAD_SHADER
			look.set_shader_parameter("paved", kind != "track")
			look.set_shader_parameter("motorway", kind == "motorway")
			look.set_shader_parameter("dash_period", float(style.get("dash", 6.0)))
			look.set_shader_parameter("half_width", half)
			materials[kind] = look
		var along := 0.0
		var from := 0
		while from < path.size() - 1:
			var to := mini(from + ROAD_CHUNK, path.size() - 1)
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(from, to + 1):
				if i > from:
					along += path[i].distance_to(path[i - 1])
				var side := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).orthogonal().normalized()
				var level: float = float(_height.call(path[i])) + lift   # yol enine düzdür: kenarlar ortanın kotunda (§172)
				for across in [-1.0, 0.0, 1.0]:
					var at: Vector2 = path[i] + side * half * across
					surface.set_normal(Vector3.UP)
					surface.set_uv(Vector2(across, -1.0 if kind == "track" else along))
					surface.add_vertex(Vector3(at.x, maxf(level, float(_height.call(at)) + lift) if kind == "track" else level, at.y))
			for i in to - from:
				for lane in 2:
					var a := i * 3 + lane
					for corner in [a, a + 1, a + 3, a + 1, a + 4, a + 3]:
						surface.add_index(corner)
			var instance := MeshInstance3D.new()
			instance.mesh = surface.commit()
			instance.material_override = materials[kind]
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.visibility_range_end = float(style.get("draw", 9000.0))
			instance.visibility_range_end_margin = 200.0
			instance.add_to_group(&"service_road")
			add_child(instance)
			from = to
	_build_tunnels(style)


## Tünel ağızları (KURALLAR §172): tünelin iki ucunda beton portal; içerisi çizilmez, yol portalda biter.
## Yalnız görüntüdür.
func _build_tunnels(style: Dictionary) -> void:
	var portal: Dictionary = style.get("portal", {})
	var width := float(style.get("width", 5.0))
	var tall := float(portal.get("height", 4.2))
	var opening := float(portal.get("opening", 3.0))
	var wing := float(portal.get("wing", 5.0))
	var concrete := ShipModels._shared(Color("9a968c"), 0.9)
	var trim := ShipModels._shared(Color("c4c0b4"), 0.85)
	var dark := ShipModels._shared(Color("050607"), 1.0)
	for tunnel: Array in _rules.get("road_tunnels", []):
		var ends := [_origin + Vector2(tunnel[0], tunnel[1]), _origin + Vector2(tunnel[2], tunnel[3])]
		for k in 2:
			var at: Vector2 = ends[k]
			var out: Vector2 = (at - ends[1 - k]).normalized()   # tünelden dışarı
			var node := Node3D.new()
			node.name = "TunnelPortal"
			add_child(node)
			node.position = Vector3(at.x, float(_height.call(at)), at.y)
			node.basis = Basis.looking_at(Vector3(out.x, 0, out.y), Vector3.UP)   # −z dışarı
			Models.part(node, Models.box(Vector3(width + 5.0, tall + 2.0, 1.2)), Vector3(0, tall * 0.5 - 1.0, 0.7), concrete)
			Models.part(node, Models.box(Vector3(width + 0.8, opening, 0.3)), Vector3(0, opening * 0.5, 0.0), dark)
			Models.part(node, Models.box(Vector3(width + 1.8, 0.45, 0.4)), Vector3(0, opening + 0.22, -0.05), trim)
			Models.part(node, Models.box(Vector3(width + 5.4, 0.4, 1.5)), Vector3(0, tall + 0.1, 0.6), trim)
			Models.part(node, Models.box(Vector3(0.3, opening, 0.34)), Vector3(0, opening * 0.5, -0.03), concrete)   # iki tüp arası
			for side in [-1.0, 1.0]:
				Models.part(node, Models.box(Vector3(0.5, opening + 0.45, 0.4)), Vector3(side * (width * 0.5 + 0.65), (opening + 0.45) * 0.5, -0.05), trim)
				Models.part(node, Models.box(Vector3(0.7, tall, wing)), Vector3(side * (width * 0.5 + 2.4), tall * 0.5 - 1.0, -wing * 0.5 + 0.2),
					concrete, Vector3(0, -side * 0.28, 0))
			ShipModels._merge(node)
			for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				mesh.visibility_range_end = float(style.get("draw", 9000.0))
			node.add_to_group(&"tunnel_portal")


## Orman kümeleri (KURALLAR §140): paketin verdiği daireler sık ağaçla dolar; tür yükseklik kuşağından gelir.
func _forest_discs(origin: Vector2) -> void:
	var area := pow(float(_rules.get("forest_spacing", 11.0)), 2.0)
	for disc: Array in _rules.get("forests", []):
		var center := origin + Vector2(disc[0], disc[1])
		var radius := float(disc[2])
		for i in int(PI * radius * radius / area):
			var p := center + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * radius
			var belt := _belt(_height.call(p) * _unit_m)
			if belt.is_empty() or belt.trees.is_empty():
				continue
			var kind := _pick(belt.trees, 0.0)
			_plant_at(kind, p, Vector3(1, _rng.randf_range(0.9, 1.3), 1) * _rng.randf_range(0.8, 1.3),
				Color("8aa07e").lerp(Color("a8b088"), _rng.randf()))


## Hurmalıklar (Phoenix theophrasti): verideki gerçek yerlerinde, kıyı düzlüğünde ve vadi tabanında.
func _palms(origin: Vector2) -> void:
	for grove: Dictionary in _rules.palm_groves:
		var center := origin + Vector2(grove.at[0], grove.at[1])
		landmarks[grove.id] = center
		for i in int(grove.count):
			var p := center + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(grove.radius)
			var h: float = _height.call(p)
			if h * _unit_m < 0.5 or h * _unit_m > float(grove.max_m) or _gradient(p).length() > 0.35:
				continue
			var axes := Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(1, _rng.randf_range(0.7, 1.25), 1) * _rng.randf_range(0.75, 1.1))
			_store("palm", Transform3D(axes, Vector3(p.x, h - 0.2, p.y)), Color("dfe8cf").lerp(Color("fff0c0"), _rng.randf()))


## Kumul bitkileri (kum zambağı): kumsal yüksekliğinde ve düz kıyıda küçük öbekler.
func _dunes(bounds: Rect2) -> void:
	var rule: Dictionary = _rules.dunes
	var top := float(rule.max_m) / _unit_m
	for i in int(bounds.get_area() / float(rule.sample_area)):
		var p := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		var h: float = _height.call(p)
		if h < 0.03 or h > top or _gradient(p).length() > float(rule.max_slope):
			continue
		for j in int(rule.patch):
			var q := p + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(rule.radius)
			var y: float = _height.call(q)
			if y < 0.03 or y > top:
				continue
			var axes := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.1))
			_store("dune", Transform3D(axes, Vector3(q.x, y - 0.05, q.y)), Color.WHITE)


func _gradient(at: Vector2) -> Vector2:
	var x: float = _height.call(at+Vector2(6,0)) - _height.call(at-Vector2(6,0))
	var z: float = _height.call(at+Vector2(0,6)) - _height.call(at-Vector2(0,6))
	return Vector2(x,z)/12.0

## Yüksekliğin kuşağı (`to_m` ile sıralı); kuşak yoksa boş.
func _belt(meters: float) -> Dictionary:
	for belt: Dictionary in _rules.belts:
		if meters < float(belt.to_m):
			return belt
	return {}


## Ağırlıklı tür seçimi; ağaçların ağırlığı nemle değişir (kurakta çam, nemde selvi ve meşe).
func _pick(weights: Dictionary, moisture: float) -> String:
	var total := 0.0
	var scaled := {}
	for kind: String in weights:
		var w := float(weights[kind])
		if _rules.moisture_response.has(kind):
			w *= maxf(float(_rules.response_floor), 1.0 + float(_rules.moisture_response[kind]) * moisture)
		scaled[kind] = w
		total += w
	if total <= 0.0:
		return ""
	var roll := _rng.randf() * total
	for kind: String in scaled:
		roll -= scaled[kind]
		if roll <= 0.0:
			return kind
	return scaled.keys().back()


## Zeytinliğin kenarı (KURALLAR §153): dizinin çevresine seyrek çalılar dikilir; kenardan uzaklaştıkça seyrelir,
## zeytinlik çıplak yamaca birden kesilmez. Kendi zarını kullanır: öbür bitkilerin dizilişi değişmez.
func _grove_edge(center: Vector2, angle: float, groves: Dictionary, belt: Dictionary) -> void:
	var edge: Dictionary = groves.get("edge", {})
	var shrubs: Dictionary = belt.get("shrubs", {})
	if edge.is_empty() or shrubs.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(center) ^ int(_rules.seed)
	var total := 0.0
	for kind: String in shrubs:
		total += float(shrubs[kind])
	var half := Vector2(int(groves.cols) * float(groves.spacing[0]), int(groves.rows) * float(groves.spacing[1])) * 0.5
	var spacing := maxf(float(groves.spacing[0]), float(groves.spacing[1]))
	for i in int(edge.count):
		# Dikdörtgenin çevresinde rastgele bir nokta, dışarı doğru itilir (yakında sık, uzakta seyrek).
		var along := dice.randf() * (half.x + half.y) * 4.0
		var out := float(edge.reach[0]) + (float(edge.reach[1]) - float(edge.reach[0])) * dice.randf() * dice.randf()
		var p: Vector2
		if along < half.x * 4.0:
			p = Vector2(fmod(along, half.x * 2.0) - half.x, (half.y + out * spacing) * (1.0 if along < half.x * 2.0 else -1.0))
		else:
			along -= half.x * 4.0
			p = Vector2((half.x + out * spacing) * (1.0 if along < half.y * 2.0 else -1.0), fmod(along, half.y * 2.0) - half.y)
		var roll := dice.randf() * total
		var kind := ""
		for name: String in shrubs:
			kind = name
			roll -= float(shrubs[name])
			if roll <= 0.0:
				break
		var size := dice.randf_range(float(edge.scale[0]), float(edge.scale[1]))
		_plant_at(kind, center + p.rotated(angle), Vector3(1, dice.randf_range(0.85, 1.15), 1) * size,
			Color("d2dcc8").lerp(Color("ece4c6"), dice.randf()))


## Bitki kendi noktasındaki kuşakta bulunabiliyorsa dikilir: zeytin zeytinlik sınırının, ağaç kendi ağaç sınırının altında.
func _plant_at(kind: String, point: Vector2, stretch: Vector3, tint: Color) -> void:
	var h: float = _height.call(point)
	var meters := h * _unit_m
	var belt := _belt(meters)
	if meters < float(_rules.min_m) or belt.is_empty():
		return
	if kind == "olive":
		if meters >= float(_rules.groves.max_m):
			return
	elif not (belt.trees.has(kind) or belt.shrubs.has(kind)) or meters >= float(_rules.tree_line.get(kind, INF)):
		return
	if kind in Trees.TREES:
		stretch *= float(_rules.get("tree_scale", 1.0))   # küçük ve sık ağaç: orman doku gibi okunur (KURALLAR §150)
	var axes := Basis(Vector3.UP,_rng.randf()*TAU).scaled_local(stretch)
	_store(kind,Transform3D(axes,Vector3(point.x,h-0.24,point.y)),tint)

func _store(kind: String, pose: Transform3D, tint: Color) -> void:
	if not _groups.has(kind):
		_groups[kind] = [[],[]]
	# Rastgele sayı her durumda çekilir: boşaltılan alan başka yerdeki bitkilerin dizilişini değiştirmez.
	var shade := tint.lerp(Color.WHITE,_rng.randf_range(0,0.24))
	var point := Vector2(pose.origin.x, pose.origin.z)
	for disc: Array in (_clear if _clear_box.has_point(point) else []):
		if point.distance_squared_to(disc[0]) < disc[1] * disc[1]:
			return
	if _road_cells.has(Vector2i((point / ROAD_CELL).floor())):
		return
	if _blocked_box.has_point(point) and _blocked.call(point):
		return
	_groups[kind][0].append(pose)
	_groups[kind][1].append(shade)

func _flush(kind: String, mesh: Mesh, reach: float, distant: Mesh = null, middle: Mesh = null) -> void:
	if not _groups.has(kind):
		return
	var group: Array = _groups[kind]
	counts[kind] = group[0].size()
	# Yer işareti (inceleme sahnesinin bakışları): türün, paketin verdiği noktaya en yakın örneği; verilmezse harita ortasına.
	if kind in ["shore","olive","pine","oak"]:
		var offset: Array = _rules.get("landmarks", {}).get(kind, [0, 0])
		var aim := _origin + Vector2(offset[0], offset[1])
		var best := INF
		for pose: Transform3D in group[0]:
			var point := Vector2(pose.origin.x,pose.origin.z)
			if point.distance_squared_to(aim) < best:
				best = point.distance_squared_to(aim)
				landmarks[kind] = point
	_commit(mesh,group[0],group[1],true,reach,true,distant,middle)
	_groups.erase(kind)

## Kireçtaşı çıkıntıları ve kıyı kayalıkları (KURALLAR §106, `rules.rocks`): dik yamaçta yamaca enine sıralanır.
func _cliffs(bounds: Rect2) -> void:
	var rule: Dictionary = _rules.rocks
	_rng.seed = int(rule.seed)
	for i in int(bounds.get_area() / float(rule.sample_area)):
		var p := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		var h: float = _height.call(p)
		if h * _unit_m < float(rule.min_m):
			continue
		var slope := _gradient(p)
		var shore := h * _unit_m < float(rule.shore_m)
		if slope.length() < float(rule.shore_slope if shore else rule.cliff_slope):
			continue
		var across := slope.normalized().orthogonal()
		var spread := float(rule.spread)
		for j in int(rule.count):
			var q := p + across * _rng.randf_range(-spread, spread)
			var y: float = _height.call(q)
			if y < 0.1:
				continue
			var r := _rng.randf_range(float(rule.radius[0]), float(rule.radius[1])) * (1.0 if shore else float(rule.inland_scale))
			var tall := r * clampf(slope.length()*1.6,0.55,1.75)
			var axis := Basis(Vector3.UP,-across.angle()+_rng.randf_range(-0.35,0.35))
			var pose := Transform3D(axis.scaled_local(Vector3(r,tall,r*0.68)),Vector3(q.x,y-tall*0.43,q.y))
			_store("shore" if shore else "limestone",pose,Color("777972") if shore else Color("998977"))
	var rock := Rock.mesh()
	_flush("shore", rock, float(rule.draw.shore))
	_flush("limestone", rock, float(rule.draw.limestone))
