extends Node3D
## Bitki örtüsü: ormanlar, nehir kıyısı ve çayır bitkileri. Yalnızca görünümdür; görüş hattını etkilemez.
## Ormanlar her kalitede aynıdır; kıyı ve çayır bitkileri görüntü kalitesine göre seyreltilir.

const Models := preload("res://scripts/view3d/models.gd")

const CHUNK := 384.0
const WET_CELL := 8.0

var forest_positions := PackedVector3Array()    # testler için
var scatter_positions := PackedVector3Array()

var _model: RefCounted
var _rng := RandomNumberGenerator.new()   # görsel akış: oyun zarlarından ayrı
var _clear_spots: Array = []
var _wet := {}            # su altındaki kareler
var _places := {}         # "tür|seyreltilebilir" -> [Transform3D]
var _shades := {}
var _optional: Array = [] # [MultiMesh, tam sayı]
var _base_clear := 0.0


func build(model: RefCounted, settings: Dictionary, seed_value: int, clear_spots: Array) -> void:
	_model = model
	_rng.seed = seed_value + 3
	_clear_spots = clear_spots
	_base_clear = float(settings["base_clearance"])
	_mark_water(float(settings["bank_margin"]))
	_forests(float(settings["broadleaf_share"]))
	_riversides(float(settings["riverside_spacing"]))
	_meadows(int(settings["meadow_groups"]), int(settings["bush_groups"]))
	var meshes := {"pine": Models.tree_mesh(), "broadleaf": Models.broadleaf_mesh(), "bush": Models.bush_mesh()}
	for key in _places:
		var kind: String = key.get_slice("|", 0)
		# Çalılar yakında, ağaçlar daha uzakta kesilir (KURALLAR §89): uzaktaki ağaç ekranda bir pikselden küçüktür,
		# ama çizilmesi büyük haritada kare hızını düşürür ve titreşim yapar.
		_commit(meshes[kind], _places[key], _shades[key], key.ends_with("|1"),
			float(settings["bush_draw_distance"]) if kind == "bush" else float(settings.get("tree_draw_distance", 0.0)), kind != "bush")
	_places.clear()
	_shades.clear()


## density: kıyı ve çayır bitkilerinin çizilen payı (0 … 1).
func set_density(density: float) -> void:
	for entry in _optional:
		(entry[0] as MultiMesh).visible_instance_count = ceili(entry[1] * clampf(density, 0.0, 1.0))


func is_wet(point: Vector2) -> bool:
	return _wet.has(Vector2i((point / WET_CELL).floor()))


func _mark_water(margin: float) -> void:
	for river in _model.rivers:
		var path: PackedVector2Array = river["path"]
		for i in path.size():
			var reach := float(river["width"][i]) * margin
			var first := Vector2i(((path[i] - Vector2.ONE * reach) / WET_CELL).floor())
			var last := Vector2i(((path[i] + Vector2.ONE * reach) / WET_CELL).floor())
			for x in range(first.x, last.x + 1):
				for y in range(first.y, last.y + 1):
					if ((Vector2(x, y) + Vector2(0.5, 0.5)) * WET_CELL).distance_to(path[i]) <= reach:
						_wet[Vector2i(x, y)] = true


## Uygun zeminse bitkiyi ekler: su, deniz kıyısı, yüksek ve dik yer, üs ve hedef çevresi boş kalır.
func _plant(kind: String, at: Vector2, size: float, optional: bool) -> void:
	var height: float = _model.get_height(at)
	if height < 2.5 or height > 105.0 or is_wet(at) or at.distance_to(_model.base_position) < _base_clear \
			or _clear_spots.any(func(spot): return at.distance_to(spot) < 45.0):
		return
	var slope := Vector2(_model.get_height(at + Vector2(6, 0)) - height, _model.get_height(at + Vector2(0, 6)) - height).length() / 6.0
	if optional and slope > 0.8:
		return
	var key := "%s|%d" % [kind, int(optional)]
	if not _places.has(key):
		_places[key] = []
		_shades[key] = []
	_places[key].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size, size)),
		Vector3(at.x, height - 0.3, at.y)))
	var shade := _rng.randf_range(0.7, 1.35)
	_shades[key].append(Color(shade, shade * _rng.randf_range(0.95, 1.1), shade * 0.9))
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
		var kind := "broadleaf" if _rng.randf() < broadleaf_share else "pine"
		for i in 7:
			_plant(kind, _around(tree[0], 15.0), _rng.randf_range(0.65, 1.25), false)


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
func _commit(mesh: Mesh, places: Array, shades: Array, optional: bool, draw_distance: float, shadows: bool) -> void:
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
		if draw_distance > 0.0:
			instance.visibility_range_end = draw_distance
			instance.visibility_range_end_margin = CHUNK * 0.25   # sınırda yanıp sönmesin
		if not shadows:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		if optional:
			_optional.append([multi, members.size()])
