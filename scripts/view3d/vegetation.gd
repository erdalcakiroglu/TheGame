extends Node3D
## Bitki örtüsü: ormanlar, nehir kıyısı ve çayır bitkileri. Yalnızca görünümdür; görüş hattını etkilemez.
## Ormanlar her kalitede aynıdır; kıyı ve çayır bitkileri görüntü kalitesine göre seyreltilir.

const Models := preload("res://scripts/view3d/models.gd")

const CHUNK := 384.0
const WET_CELL := 8.0
const TREE_LOD_DISTANCE := 1250.0
const LOD_MARGIN := 85.0

class TreeChunk:
	var multi: MultiMesh
	var instance: MultiMeshInstance3D
	var shadows := true
	var center: Vector3
	var detailed: Mesh
	var middle: Mesh   # isteğe bağlı ara model; yoksa geçiş uzağa kadar ayrıntılı kalır
	var distant: Mesh

var _tree_chunks: Array[TreeChunk] = []
var _last_eye := Vector3.INF
var lod_distance := TREE_LOD_DISTANCE:
	set(value):
		lod_distance = value
		_last_eye = Vector3.INF
## Haritaya göre geçiş uzaklığı çarpanı: büyük haritada (Girit) ağaç sayısı çok, ayrıntılı model daha yakında biter.
var lod_scale := 1.0:
	set(value):
		lod_scale = value
		_last_eye = Vector3.INF
## Ara modeli olan bölgelerde ayrıntılı model yalnız kameraya bu uzaklıktan yakın bölgelerde çizilir
## (bölgenin en yakın kenarından ölçülür: içinde bulunulan bölge hep ayrıntılıdır).
var detail_reach := 0.0:
	set(value):
		detail_reach = value
		_last_eye = Vector3.INF

var forest_positions := PackedVector3Array()    # testler için
var scatter_positions := PackedVector3Array()

var _model: RefCounted
var _rng := RandomNumberGenerator.new()   # görsel akış: oyun zarlarından ayrı
var _clear_spots: Array = []
var _wet := {}            # su altındaki kareler
var _cleared := {}        # yol ve batarya sahası: ağaç dikilmeyen kareler
var _places := {}         # "tür|seyreltilebilir" -> [Transform3D]
var _shades := {}
var _optional: Array = [] # [MultiMesh, tam sayı]
var _base_clear := 0.0


func build(model: RefCounted, settings: Dictionary, seed_value: int, clear_spots: Array, clear_discs: Array = []) -> void:
	_model = model
	_rng.seed = seed_value + 3
	_clear_spots = clear_spots
	_base_clear = float(settings["base_clearance"])
	_mark_water(float(settings["bank_margin"]))
	for disc in clear_discs:
		_mark(_cleared, disc[0], disc[1])
	_forests(float(settings["broadleaf_share"]))
	_riversides(float(settings["riverside_spacing"]))
	_meadows(int(settings["meadow_groups"]), int(settings["bush_groups"]))
	_outcrops(float(settings.get("tree_draw_distance", 2600.0)))
	var meshes := {"pine": Models.tree_mesh(), "broadleaf": Models.broadleaf_mesh(), "bush": Models.bush_mesh()}
	var silhouettes := {"pine": _silhouette(true), "broadleaf": _silhouette(false)}
	for key in _places:
		var kind: String = key.get_slice("|", 0)
		# Çalılar yakında, ağaçlar daha uzakta kesilir (KURALLAR §89): uzaktaki ağaç ekranda bir pikselden küçüktür,
		# ama çizilmesi büyük haritada kare hızını düşürür ve titreşim yapar.
		_commit(meshes[kind], _places[key], _shades[key], key.ends_with("|1"),
			float(settings["bush_draw_distance"]) if kind == "bush" else float(settings.get("tree_draw_distance", 0.0)), kind != "bush", silhouettes.get(kind))
	_places.clear()
	_shades.clear()


## Sırt boyunca kırıklı çıkıntılar, aşağı doğru giderek ufalanan taşlar.
func _outcrops(distance: float) -> void:
	var side: float = (_model.size - 1) * _model.cell
	var places := []
	var shades := []
	for i in clampi(int(side * side / 18000.0), 80, 12000):
		var center := Vector2(_rng.randf(), _rng.randf()) * side
		var h: float = _model.get_height(center)
		if h < 1.2:
			continue
		var slope := Vector2(_model.get_height(center + Vector2(8, 0)) - _model.get_height(center - Vector2(8, 0)),
			_model.get_height(center + Vector2(0, 8)) - _model.get_height(center - Vector2(0, 8))) / 16.0
		var coast := h < 6.0
		if slope.length() < (0.09 if coast else 0.32) or slope.length() > 1.25:
			continue
		var across := slope.normalized().orthogonal()
		var scale := _rng.randf_range(2.0, 4.5) if coast else _rng.randf_range(5.0, 11.0)
		if not coast:
			scale *= lerpf(0.25, 1.0, smoothstep(25.0, 110.0, h))
		var tint := Color("555a59") if coast else Color("81786b").lerp(Color("686b70"), _rng.randf())
		for j in 12:
			var offset := _rng.randf_range(-3.4, 3.4)
			var drop := _rng.randf_range(0.0, 0.55 if j < 5 else 2.8)
			var at := center + (across * offset - slope.normalized() * drop) * scale
			var radius := scale * _rng.randf_range(0.65, 1.15) / (1.0 + drop)
			var y: float = _model.get_height(at)
			if y < 0.8 or at.distance_to(_model.base_position) < _base_clear + radius:
				continue
			if _clear_spots.any(func(p): return at.distance_to(p) < 45.0 + radius):
				continue
			var blocked := false
			for dir in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var point: Vector2 = at + dir * radius
				if is_wet(point) or _cleared.has(Vector2i((point / WET_CELL).floor())):
					blocked = true
					break
			if blocked:
				continue
			var tall := radius * _rng.randf_range(0.52, 0.95) * (0.54 if coast else 1.0)
			var yaw := -across.angle() + _rng.randf_range(-0.45, 0.45)
			var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(radius, tall, radius * 0.67))
			var embed := 0.25 if coast else 0.42
			places.append(Transform3D(basis, Vector3(at.x, y - tall * embed, at.y)))
			var shade := _rng.randf_range(0.78, 1.16)
			shades.append(Color(tint.r * shade, tint.g * shade, tint.b * shade))
	if not places.is_empty():
		_commit(preload("res://scripts/view3d/outcrops.gd").mesh(), places, shades, true, distance, true, null)


## density: kıyı, çayır ve kaya ayrıntılarının çizilen payı (0 … 1).
func set_density(density: float) -> void:
	for entry in _optional:
		(entry[0] as MultiMesh).visible_instance_count = ceili(entry[1] * clampf(density, 0.0, 1.0))


func is_wet(point: Vector2) -> bool:
	return _wet.has(Vector2i((point / WET_CELL).floor()))


func _mark_water(margin: float) -> void:
	for river in _model.rivers:
		var path: PackedVector2Array = river["path"]
		for i in path.size():
			_mark(_wet, path[i], float(river["width"][i]) * margin)


## Dairenin içindeki kareleri işaretler.
func _mark(cells: Dictionary, center: Vector2, reach: float) -> void:
	var first := Vector2i(((center - Vector2.ONE * reach) / WET_CELL).floor())
	var last := Vector2i(((center + Vector2.ONE * reach) / WET_CELL).floor())
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			if ((Vector2(x, y) + Vector2(0.5, 0.5)) * WET_CELL).distance_to(center) <= reach:
				cells[Vector2i(x, y)] = true


## Uygun zeminse bitkiyi ekler: su, deniz kıyısı, yüksek ve dik yer, üs ve hedef çevresi boş kalır.
func _plant(kind: String, at: Vector2, size: float, optional: bool) -> void:
	var height: float = _model.get_height(at)
	if height < 2.5 or height > 105.0 or is_wet(at) or _cleared.has(Vector2i((at / WET_CELL).floor())) or at.distance_to(_model.base_position) < _base_clear \
			or _clear_spots.any(func(spot): return at.distance_to(spot) < 45.0):
		return
	var slope := Vector2(_model.get_height(at + Vector2(6, 0)) - height, _model.get_height(at + Vector2(0, 6)) - height).length() / 6.0
	if optional and slope > 0.8:
		return
	var key := "%s|%d" % [kind, int(optional)]
	if not _places.has(key):
		_places[key] = []
		_shades[key] = []
	var crown := 1.0 + 0.15 * sin(at.x * 0.17 + at.y * 0.31)
	_places[key].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size * crown, size, size * crown)),
		Vector3(at.x, height - 0.3, at.y)))
	var shade := _rng.randf_range(0.7, 1.35)
	var tone := Color(shade, shade * _rng.randf_range(0.95, 1.1), shade * 0.9)
	var grove := 0.5 + 0.5 * sin(at.x * 0.035 + sin(at.y * 0.024) * 2.0)
	if kind == "broadleaf":
		tone *= Color(0.84, 1.06, 0.88).lerp(Color(1.52, 1.12, 0.61), grove)
	elif kind == "pine":
		tone *= Color(0.74, 0.86, 0.99).lerp(Color(1.14, 1.0, 0.79), grove)
	_shades[key].append(tone)
	if optional:
		scatter_positions.append(Vector3(at.x, height, at.y))
	else:
		forest_positions.append(Vector3(at.x, height, at.y))


func _around(center: Vector2, spread: float) -> Vector2:
	return center + Vector2(_rng.randf_range(-spread, spread), _rng.randf_range(-spread, spread))


## Orman alanları haritadaki yerlerdedir; her noktanın çevresine birkaç ağaç dikilir.
## Yapraklılar rastgele serpilmez, küme küme gelir.
func _forests(broadleaf_share: float) -> void:
	for tree in _model.layout._trees:
		var altitude := smoothstep(12.0, 86.0, _model.get_height(tree[0]))
		var share := clampf(broadleaf_share * lerpf(1.9, 0.22, altitude), 0.0, 1.0)
		var kind := "broadleaf" if _rng.randf() < share else "pine"
		var growth := lerpf(1.13, 0.76, altitude)
		for i in 7:
			_plant(kind, _around(tree[0], 15.0), growth * _rng.randf_range(0.52, 1.37), false)


func _riversides(spacing: float) -> void:
	for river in _model.rivers:
		var path: PackedVector2Array = river["path"]
		var travelled := 0.0
		for i in range(1, mini(path.size(), int(river["mouth"]))):
			travelled += path[i].distance_to(path[i - 1])
			if travelled < spacing:
				continue
			travelled = 0.0
			var side := (path[i] - path[i - 1]).orthogonal().normalized()
			for direction in [-1.0, 1.0]:
				var width: float = river["width"][i]
				var at: Vector2 = path[i] + side * direction * _rng.randf_range(width * 1.7, width * 3.2)
				if _rng.randf() < 0.55:
					_plant("broadleaf", at, _rng.randf_range(0.55, 1.0), true)
				for n in _rng.randi_range(0, 3):
					_plant("bush", _around(at, 14.0), _rng.randf_range(0.7, 1.4), true)


## Çayırlarda seyrek ağaç ve çalı kümeleri.
func _meadows(tree_groups: int, bush_groups: int) -> void:
	var side: float = (_model.size - 1) * _model.cell
	for i in tree_groups:
		var center := Vector2(_rng.randf() * side, _rng.randf() * side)
		var kind := "broadleaf" if _rng.randf() < 0.65 else "pine"
		for n in _rng.randi_range(1, 5):
			_plant(kind, _around(center, 24.0), _rng.randf_range(0.5, 1.15), true)
	for i in bush_groups:
		var center := Vector2(_rng.randf() * side, _rng.randf() * side)
		for n in _rng.randi_range(2, 7):
			_plant("bush", _around(center, 20.0), _rng.randf_range(0.6, 1.5), true)


## Bölgelere ayrılır: kameranın görmediği ya da `draw_distance` ötesindeki bölge ve gölgesi çizilmez. Çalılar gölge düşürmez.
func _silhouette(pine: bool) -> ArrayMesh:
	var crown := Models.cylinder(0.0 if pine else 2.6, 3.45 if pine else 4.1, 10.2 if pine else 8.8, 5)
	crown.rings = 0
	crown.cap_bottom = false
	var surface := SurfaceTool.new()
	surface.append_from(crown, 0, Transform3D(Basis.IDENTITY, Vector3.UP * 5.4))
	var material := Models.material(Color(0.065, 0.18, 0.07) if pine else Color(0.105, 0.225, 0.06), 0.95)
	material.vertex_color_use_as_albedo = true
	surface.set_material(material)
	return surface.commit()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		update_lod(to_local(camera.global_position))


func update_lod(eye: Vector3) -> void:
	if eye.distance_squared_to(_last_eye) < 24.0 * 24.0:
		return
	_last_eye = eye
	var reach := lod_distance * lod_scale
	for chunk in _tree_chunks:
		var level := 0 if chunk.multi.mesh == chunk.detailed else (1 if chunk.multi.mesh == chunk.middle else 2)
		var threshold := reach + (LOD_MARGIN if level < 2 else -LOD_MARGIN)
		var want := 2 if eye.distance_squared_to(chunk.center) >= threshold * threshold else 0
		if want == 0 and chunk.middle != null:
			var corner := Vector2(chunk.center.x, chunk.center.z)
			var gap := Vector2(eye.x, eye.z).clamp(corner - Vector2.ONE * CHUNK * 0.5, corner + Vector2.ONE * CHUNK * 0.5) \
				.distance_to(Vector2(eye.x, eye.z))
			if gap >= detail_reach + (LOD_MARGIN * 0.5 if level == 0 else -LOD_MARGIN * 0.5):
				want = 1
		if want != level:
			chunk.multi.mesh = [chunk.detailed, chunk.middle, chunk.distant][want]
			# Uzaktaki basit taçların gölgesi ekranda bir pikselden küçüktür; gölge haritasına çizilmez.
			chunk.instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want < 2 and chunk.shadows \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _commit(mesh: Mesh, places: Array, shades: Array, optional: bool, draw_distance: float, shadows: bool, distant: Mesh,
		middle_mesh: Mesh = null) -> void:
	var chunks := {}
	for i in places.size():
		var key := Vector2i(floori(places[i].origin.x / CHUNK), floori(places[i].origin.z / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(i)
	for key in chunks:
		var members: Array = chunks[key]
		var middle := Vector3((key.x + 0.5) * CHUNK, 0, (key.y + 0.5) * CHUNK)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mesh
		multi.instance_count = members.size()
		for i in members.size():
			var place: Transform3D = places[members[i]]
			place.origin -= middle   # görünme uzaklığı bölgenin ortasından ölçülür
			multi.set_instance_transform(i, place)
			multi.set_instance_color(i, shades[members[i]])
		var instance := MultiMeshInstance3D.new()
		instance.position = middle
		instance.multimesh = multi
		if distant != null and (draw_distance <= 0.0 or draw_distance > TREE_LOD_DISTANCE):
			var chunk := TreeChunk.new()
			chunk.multi = multi
			chunk.instance = instance
			chunk.shadows = shadows
			chunk.center = middle
			chunk.detailed = mesh
			chunk.middle = middle_mesh
			chunk.distant = distant
			_tree_chunks.append(chunk)
		if draw_distance > 0.0:
			instance.visibility_range_end = draw_distance
			instance.visibility_range_end_margin = CHUNK * 0.25   # sınırda yanıp sönmesin
		if not shadows:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		if optional:
			_optional.append([multi, members.size()])
