extends Node3D
## 3D görsel efektler: uçan mühimmat, patlama, isabet, ıska, kıvılcım ve süren duman.
## Yalnızca gösterimdir; oyun durumunu değiştirmez. Gerçek süreyle oynar, oyun duraklatılınca donar.
## Rastgelelik görsel akıştır (oyun zarlarından ayrı).

const Models := preload("res://scripts/view3d/models.gd")

const SMOKE_INTERVAL := 0.28

var run_while_paused := false
var drift := Vector3(4.5, 0, 0)   # dumanın rüzgarla sürüklenme hızı

var _clock: RefCounted
var _rng := RandomNumberGenerator.new()
var _puffs: Array = []       # {node, age, life, velocity, gravity, from, to, color, kind}
var _munitions: Array = []   # {node, from, to, age, duration, on_arrive, trail}
var _smokes := {}            # anahtar -> {position, level, wait}
var _lights: Array = []      # {node, age, life, energy}
var _soft: GradientTexture2D
var _quad := QuadMesh.new()


func setup(clock: RefCounted, visual_seed: int) -> void:
	_clock = clock
	_rng.seed = visual_seed
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	_soft = GradientTexture2D.new()
	_soft.gradient = gradient
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	_quad.size = Vector2.ONE


## Mühimmat `from`dan `to`ya `duration` saniyede uçar; varınca on_arrive çağrılır.
## `follow` verilirse hareketli hedefe doğru gider (her adımda hedef noktası sorulur).
func launch(from: Vector3, to: Vector3, duration: float, on_arrive: Callable, follow := Callable()) -> void:
	var missile := Node3D.new()
	var body := Models.material(Color(0.82, 0.84, 0.86), 0.5, 0.3)
	Models.part(missile, Models.cylinder(0.55, 0.55, 7.0, 10), Vector3.ZERO, body, Vector3(PI / 2.0, 0, 0))
	Models.part(missile, Models.cylinder(0.0, 0.55, 1.8, 10), Vector3(0, 0, -4.4), body, Vector3(-PI / 2.0, 0, 0))
	for angle in [0.0, PI / 2.0]:
		Models.part(missile, Models.box(Vector3(3.0, 0.12, 1.4)), Vector3(0, 0, 2.8), body, Vector3(0, 0, angle))
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.7, 0.25)
	Models.part(missile, Models.cylinder(0.45, 0.0, 3.0, 8), Vector3(0, 0, 5.0), flame, Vector3(PI / 2.0, 0, 0))
	add_child(missile)
	missile.position = from
	_munitions.append({"node": missile, "from": from, "to": to, "age": 0.0, "duration": duration,
		"on_arrive": on_arrive, "trail": from, "follow": follow})


## Hedef yıkılırken büyük patlama.
func explosion(at: Vector3) -> void:
	_flash(at + Vector3(0, 8, 0), 60.0, 9.0)
	for i in 14:
		_puff("fire", at + _jitter(14.0) + Vector3(0, 8, 0), _jitter(16.0) + Vector3(0, 14, 0),
			_rng.randf_range(0.5, 1.0), 10.0, 30.0, Color(1.0, _rng.randf_range(0.35, 0.75), 0.1, 0.95))
	for i in 16:
		_puff("smoke", at + _jitter(18.0) + Vector3(0, 8, 0), _jitter(10.0) + Vector3(0, _rng.randf_range(8, 22), 0),
			_rng.randf_range(2.0, 4.0), 12.0, 42.0, Color(0.1, 0.09, 0.085, 0.75))
	_sparks(at + Vector3(0, 6, 0), 26, 60.0)


## İsabet: kısa alev ve kıvılcım.
func impact(at: Vector3) -> void:
	_flash(at + Vector3(0, 6, 0), 40.0, 5.0)
	for i in 7:
		_puff("fire", at + _jitter(6.0) + Vector3(0, 5, 0), _jitter(10.0) + Vector3(0, 9, 0),
			_rng.randf_range(0.3, 0.6), 6.0, 18.0, Color(1.0, _rng.randf_range(0.45, 0.8), 0.15, 0.95))
	for i in 6:
		_puff("smoke", at + _jitter(8.0) + Vector3(0, 5, 0), _jitter(7.0) + Vector3(0, 10, 0),
			_rng.randf_range(1.2, 2.2), 7.0, 22.0, Color(0.2, 0.18, 0.16, 0.65))
	_sparks(at + Vector3(0, 4, 0), 12, 42.0)


## Iska: toprak sütunu, alev yok.
func miss(at: Vector3) -> void:
	for i in 10:
		_puff("dust", at + _jitter(5.0) + Vector3(0, 2, 0), _jitter(8.0) + Vector3(0, _rng.randf_range(10, 28), 0),
			_rng.randf_range(0.8, 1.6), 5.0, 18.0, Color(0.5, 0.42, 0.3, 0.75), 22.0)


## Havada patlama (ıskalayan savunma mühimmatı).
func airburst(at: Vector3) -> void:
	_flash(at, 18.0, 2.5)
	for i in 8:
		_puff("smoke", at + _jitter(5.0), _jitter(9.0), _rng.randf_range(0.9, 1.8), 5.0, 17.0, Color(0.28, 0.27, 0.26, 0.7))
	_sparks(at, 10, 34.0)


## Süren duman: level 1 ince, 2 kalın ve alevli, 3 yoğun kara. Aynı anahtar yeniden verilirse güncellenir.
func set_smoke(key: String, at: Vector3, level: int) -> void:
	var wait: float = _smokes[key]["wait"] if _smokes.has(key) else 0.0
	_smokes[key] = {"position": at, "level": level, "wait": wait}


func smoke_level(key: String) -> int:
	return int(_smokes[key]["level"]) if _smokes.has(key) else 0


func munitions_in_flight() -> int:
	return _munitions.size()


func count(kind: String) -> int:
	return _puffs.filter(func(p): return p["kind"] == kind).size()


func _process(delta: float) -> void:
	if _clock == null or (_clock.multiplier == 0.0 and not run_while_paused):
		return
	advance(delta)


func advance(delta: float) -> void:
	_advance_munitions(delta)
	for smoke in _smokes.values():
		smoke["wait"] -= delta
		if smoke["wait"] > 0.0:
			continue
		smoke["wait"] += SMOKE_INTERVAL
		var level: int = smoke["level"]
		var shade := 0.36 - 0.1 * level
		_puff("smoke", smoke["position"] + _jitter(5.0), drift + Vector3(_jitter(2.5).x, _rng.randf_range(9, 15), _jitter(3.0).z),
			_rng.randf_range(3.5, 5.0), 4.0 + 2.0 * level, 12.0 + 8.0 * level, Color(shade, shade, shade, 0.35 + 0.12 * level))
		if level >= 2:
			for i in level - 1:
				_puff("fire", smoke["position"] + _jitter(14.0) + Vector3(0, 6, 0), Vector3(0, 9, 0), 0.6, 8.0 + 2.0 * level, 3.0,
					Color(1.0, _rng.randf_range(0.35, 0.65), 0.08, 1.0))
	for puff in _puffs:
		puff["age"] += delta
		var node: MeshInstance3D = puff["node"]
		puff["velocity"].y -= puff["gravity"] * delta
		node.position += puff["velocity"] * delta
		var t: float = clampf(puff["age"] / puff["life"], 0.0, 1.0)
		var size: float = lerpf(puff["from"], puff["to"], t)
		node.scale = Vector3(size, size, size)
		var color: Color = puff["color"]
		node.material_override.albedo_color = Color(color.r, color.g, color.b, color.a * (1.0 - t * t))
		if puff["age"] >= puff["life"]:
			node.queue_free()
	_puffs = _puffs.filter(func(p): return p["age"] < p["life"])
	for light in _lights:
		light["age"] += delta
		light["node"].light_energy = light["energy"] * maxf(0.0, 1.0 - light["age"] / light["life"])
		if light["age"] >= light["life"]:
			light["node"].queue_free()
	_lights = _lights.filter(func(l): return l["age"] < l["life"])


func _advance_munitions(delta: float) -> void:
	var arrived: Array = []
	for munition in _munitions:
		munition["age"] += delta
		var t: float = clampf(munition["age"] / munition["duration"], 0.0, 1.0)
		var node: Node3D = munition["node"]
		var from: Vector3 = munition["from"]
		if (munition["follow"] as Callable).is_valid():
			munition["to"] = (munition["follow"] as Callable).call()
		var to: Vector3 = munition["to"]
		var next := from.lerp(to, t)
		next.y = lerpf(from.y, to.y, t * t * 0.45 + t * 0.55)   # hafif dalış eğrisi
		var ahead := next - node.position
		if ahead.length() > 0.5 and absf(ahead.normalized().y) < 0.99:
			node.look_at_from_position(next, next + ahead)
		else:
			node.position = next
		var travelled: float = (next - munition["trail"]).length()
		for i in int(travelled / 6.0):
			_puff("trail", (munition["trail"] as Vector3).lerp(next, float(i) / maxf(1.0, travelled / 6.0)),
				_jitter(0.6), 1.1, 4.5, 8.0, Color(0.86, 0.86, 0.84, 0.35))
		if travelled >= 6.0:
			munition["trail"] = next
		if t >= 1.0:
			arrived.append(munition)
	for munition in arrived:
		_munitions.erase(munition)
		munition["node"].queue_free()
		(munition["on_arrive"] as Callable).call()


func _sparks(at: Vector3, amount: int, speed: float) -> void:
	for i in amount:
		var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.3, 1.4), _rng.randf_range(-1, 1)).normalized()
		_puff("spark", at, direction * speed * _rng.randf_range(0.5, 1.2), _rng.randf_range(0.5, 1.1), 2.2, 0.6,
			Color(1.0, 0.82, 0.35, 1.0), 55.0)


func _jitter(reach: float) -> Vector3:
	return Vector3(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach) * 0.4, _rng.randf_range(-reach, reach))


func _puff(kind: String, at: Vector3, velocity: Vector3, life: float, from_size: float, to_size: float, color: Color,
		gravity := 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_texture = _soft
	material.albedo_color = color
	if kind == "fire" or kind == "spark":
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var node := MeshInstance3D.new()
	node.mesh = _quad
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3(from_size, from_size, from_size)
	add_child(node)
	_puffs.append({"node": node, "age": 0.0, "life": life, "velocity": velocity, "gravity": gravity,
		"from": from_size, "to": to_size, "color": color, "kind": kind})


func _flash(at: Vector3, radius: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = radius * 2.0
	light.light_color = Color(1.0, 0.66, 0.3)
	light.light_energy = energy
	add_child(light)
	_lights.append({"node": light, "age": 0.0, "life": 0.45, "energy": energy})
