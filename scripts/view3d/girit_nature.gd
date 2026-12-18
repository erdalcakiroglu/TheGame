extends "res://scripts/view3d/vegetation.gd"
## Yükseklik ve eğime bağlı görsel dağılım. Gerçek parsel ve bitki konumu verisi içermez.
const Trees := preload("res://scripts/view3d/girit_trees.gd")
const Rock := preload("res://scripts/view3d/outcrops.gd")
var counts := {}
var landmarks := {}
var _height: Callable
var _groups := {}

func populate(bounds: Rect2, sample: Callable, options: Dictionary = {}) -> void:
	_height = sample
	_rng.seed = int(options.get("seed", 34817))
	var forest := FastNoiseLite.new()
	forest.seed = 12047
	forest.frequency = 0.0027
	# Her iki oyun görünümünde de aynı yamaçlara aynı türler düşer.
	var origin := bounds.get_center()
	for i in int(bounds.get_area() * float(options.get("density", 1.0)) / 12200.0):
		var center := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		var h: float = _height.call(center)
		if h < 0.6 or h >= 202:
			continue
		var slope := _gradient(center).length()
		if slope > 0.74:
			continue
		var moisture := forest.get_noise_2dv(center - origin)
		if h < 55 and slope < 0.18 and _rng.randf() < 0.48:
			var angle := _rng.randf_range(0, PI)
			for row in 6:
				for col in 8:
					var p := center + Vector2((col-3.5)*6.3, (row-2.5)*7.2).rotated(angle)
					var variation := sin((p - origin).dot(Vector2(13.72,7.28)))
					p += Vector2(variation, cos((p.y-origin.y)*3.73))*0.65
					_plant_at("olive", p, Vector3(1, 1+variation*0.2, 1)*_rng.randf_range(0.72,1.12), Color("ebefd1"))
			continue
		var wooded := h > 6 and h < 178 and slope < 0.56 and moisture > -0.19
		var dominant := "pine" if h > 90 or moisture < 0.08 else "oak"
		if _rng.randf() < 0.24:
			dominant = "cypress"
		var count := int(66 + moisture * 50) if wooded else 24
		for j in count:
			var p := center + Vector2.from_angle(_rng.randf()*TAU) * sqrt(_rng.randf()) * 64
			var kind := dominant
			if not wooded or _rng.randf() < 0.24:
				kind = "heather" if _rng.randf() < 0.24 else "maquis"
			elif _rng.randf() < 0.22:
				kind = "cypress" if _rng.randf() < 0.5 else "pine"
			var scale_factor := _rng.randf_range(0.62, 1.25)
			var tint := Color("cee6c9").lerp(Color("ffecae"), _rng.randf())
			_plant_at(kind, p, Vector3(1, _rng.randf_range(0.84,1.22), 1) * scale_factor, tint)
	var bark_leaves := Trees.foliage_material()
	var silhouette := StandardMaterial3D.new()
	silhouette.vertex_color_use_as_albedo = true
	for kind in ["olive","cypress","pine","oak"]:
		_flush(kind, Trees.new().build(kind, bark_leaves), 2350, Trees.new().build(kind, silhouette, true))
	for kind in ["maquis","heather"]:
		_flush(kind, Trees.new().build(kind, bark_leaves), 820)
	_cliffs(bounds)
	_height = Callable()


func _gradient(at: Vector2) -> Vector2:
	var x: float = _height.call(at+Vector2(6,0)) - _height.call(at-Vector2(6,0))
	var z: float = _height.call(at+Vector2(0,6)) - _height.call(at-Vector2(0,6))
	return Vector2(x,z)/12.0

func _plant_at(kind: String, point: Vector2, stretch: Vector3, tint: Color) -> void:
	var h: float = _height.call(point)
	if h < 0.45 or h > 220 or (kind == "cypress" and h >= 180):
		return
	var axes := Basis(Vector3.UP,_rng.randf()*TAU).scaled_local(stretch)
	_store(kind,Transform3D(axes,Vector3(point.x,h-0.24,point.y)),tint)

func _store(kind: String, pose: Transform3D, tint: Color) -> void:
	if not _groups.has(kind):
		_groups[kind] = [[],[]]
	_groups[kind][0].append(pose)
	_groups[kind][1].append(tint.lerp(Color.WHITE,_rng.randf_range(0,0.24)))

func _flush(kind: String, mesh: Mesh, reach: float, distant: Mesh = null) -> void:
	if not _groups.has(kind):
		return
	var group: Array = _groups[kind]
	counts[kind] = group[0].size()
	if kind in ["shore","olive","pine","oak"]:
		var aim := Vector2(-8600,460) if kind == "shore" else Vector2(-10400,-1800)
		var best := INF
		for pose: Transform3D in group[0]:
			var point := Vector2(pose.origin.x,pose.origin.z)
			if point.distance_squared_to(aim) < best:
				best = point.distance_squared_to(aim)
				landmarks[kind] = point
	_commit(mesh,group[0],group[1],true,reach,true,distant)
	_groups.erase(kind)

func _cliffs(bounds: Rect2) -> void:
	_rng.seed = 37112
	for i in int(bounds.get_area()/9600.0):
		var p := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		var h: float = _height.call(p)
		if h < 0.3:
			continue
		var slope := _gradient(p)
		var shore := h < 7.5
		if slope.length() < (0.08 if shore else 0.56):
			continue
		var across := slope.normalized().orthogonal()
		for j in 9:
			var q := p + across * _rng.randf_range(-19,19)
			var y: float = _height.call(q)
			if y < 0.1:
				continue
			var r := _rng.randf_range(1.0,4.5) * (1.0 if shore else 1.8)
			var tall := r * clampf(slope.length()*1.6,0.55,1.75)
			var axis := Basis(Vector3.UP,-across.angle()+_rng.randf_range(-0.35,0.35))
			var pose := Transform3D(axis.scaled_local(Vector3(r,tall,r*0.68)),Vector3(q.x,y-tall*0.43,q.y))
			_store("shore" if shore else "limestone",pose,Color("777972") if shore else Color("998977"))
	var rock := Rock.mesh()
	_flush("shore",rock,1500)
	_flush("limestone",rock,2300)
