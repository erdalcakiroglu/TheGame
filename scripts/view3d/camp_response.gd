extends Node3D
## Keşfedilen askerî tesisin görsel alarmı. Araçlar görev hedefi değildir.
const Units := preload("res://scripts/view3d/unit_meshes.gd")
const EngineView := preload("res://scripts/view3d/fire_response.gd")
const Models := preload("res://scripts/view3d/models.gd")
const Guards := preload("res://scripts/view3d/soldier_group.gd")

signal alarm_started

var _terrain: RefCounted
var _origin: Vector2
var _guards: Guards
var _size: float
var vehicles: Array[Dictionary] = []
var engine: EngineView
var _beacon: MeshInstance3D
var _alarm_age := -1.0
var _fire_age := -1.0
var _severity := 0
var _routes: Array[Vector2] = []


func setup(terrain: RefCounted, guards: Guards, size: float) -> void:
	_terrain = terrain
	_guards = guards
	_origin = Vector2(global_position.x, global_position.z)
	_size = size
	# Önce müdahale aracı, sonra birbirinden ayrılan iki taşıt.
	_vehicle("tanker", 0.65, true)
	_vehicle("armored", 2.7, false)
	_vehicle("truck", 4.8, false)
	_cover()
	_beacon = Models.part(self, Models.cylinder(0.65, 0.65, 1.1, 10), Vector3.UP * 5.5, Models.material(Color("ff3012")))
	_beacon.material_override.emission = Color("ff3012")
	_beacon.material_override.emission_enabled = true
	_beacon.material_override.emission_energy_multiplier = 5
	_beacon.visible = false
	if vehicles.size() > 0:
		var post := _ground(vehicles[0].home + vehicles[0].direction.orthogonal() * 6.0)
		Models.part(self, Models.cylinder(0.15, 0.22, 5.5, 8), post + Vector3.UP * 2.75, Models.material(Color("424939")))
		_beacon.position += post


func _ground(point: Vector2) -> Vector3:
	return to_local(Vector3(point.x, _terrain.get_surface(point), point.y))


func _vehicle(kind: String, angle: float, emergency: bool) -> void:
	var mesh := Units.mesh(kind)
	if mesh == null:
		return
	for attempt in 16:
		var radial := Vector2.from_angle(angle + attempt * 0.39)
		if _routes.any(func(d): return d.dot(radial) > 0.72):
			continue
		var edge := _size / maxf(absf(radial.x), absf(radial.y) / 0.85)
		var near := _origin + radial * (edge + 10.0)
		var far := near + radial * (32.0 if emergency else 56.0)
		if not _guards.clear_path(near - radial * 6, far + radial * 6, 3.5):
			continue
		_routes.append(radial)
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.visibility_range_end = 1800
		var vehicle: Node3D = body
		if emergency:
			engine = EngineView.new()
			engine.setup(Vector3.ZERO, 1.0)
			engine.add_child(body)
			body.scale = Vector3.ONE * 0.56
			vehicle = engine
		else:
			body.scale = Vector3.ONE * 0.72
		add_child(vehicle)
		var item := {"node": vehicle, "home": far if emergency else near,
			"direction": -radial if emergency else radial, "distance": near.distance_to(far), "scale": vehicle.scale.x}
		vehicles.append(item)
		_place(item, 0.0)
		return


func _place(item: Dictionary, progress: float) -> void:
	var d: Vector2 = item.direction
	var point: Vector2 = item.home + d * item.distance * progress
	var front := _ground(point + 4 * d)
	var rear := _ground(point - 4 * d)
	var vehicle: Node3D = item.node
	vehicle.transform = Transform3D(Basis.looking_at(front - rear, Vector3.UP).scaled(Vector3.ONE * item.scale), (front + rear) * 0.5)


func _cover() -> void:
	var mesh := Units.mesh("berm")
	if mesh == null:
		return
	var radius := _size * 2.2 + 11.0
	for i in 10:
		var outward := Vector2.from_angle(i * TAU / 10 + 0.18)
		if _routes.any(func(d): return d.dot(outward) > 0.965):
			continue
		var center := _origin + outward * radius
		var side := outward.orthogonal()
		if not _guards.clear_path(center - side * 9, center + side * 9, 8):
			continue
		var berm := MeshInstance3D.new()
		berm.mesh = mesh
		berm.visibility_range_end = 1500
		add_child(berm)
		berm.position = _ground(center)
		var forward := _ground(center + outward * 7) - _ground(center - outward * 7)
		var across := _ground(center + side * 7) - _ground(center - side * 7)
		var normal := across.cross(forward).normalized()
		berm.basis = Basis.looking_at(forward, normal if normal.y > 0 else -normal)
		berm.scale = Vector3.ONE * 0.5
		for offset in [-3, 0, 3]:
			_guards.cover_slots.append(center + side * offset)


func alarm() -> void:
	if _alarm_age < 0:
		_alarm_age = 0.0
		alarm_started.emit()


func damaged(level: int) -> void:
	alarm()
	if level >= 2 and level > _severity:
		if _fire_age < 0 or _fire_age >= 20:
			_fire_age = 0.0
		elif _fire_age >= 6:
			_fire_age = 6.0 - maxf(0, _fire_age - 14.0) * 5.5 / 6.0
		_severity = level


func update(delta: float) -> void:
	if delta <= 0 or _alarm_age < 0 or (_alarm_age >= 12 and (_fire_age < 0 or _fire_age >= 20)):
		return
	var previous := _alarm_age
	_alarm_age += delta
	if _fire_age >= 0:
		_fire_age += delta
	_beacon.visible = not vehicles.is_empty() and (_alarm_age < 12 or (_fire_age >= 0 and _fire_age < 20)) and fmod(_alarm_age, 0.7) < 0.35
	for item in vehicles:
		if item.node == engine:
			if _fire_age >= 0 and _fire_age - delta < 20:
				_place(item, smoothstep(0.5, 6, _fire_age) - smoothstep(14, 20, _fire_age))
				engine.spray_at(_fire_age, Vector3.UP * 8)
		elif previous < 8:
			_place(item, smoothstep(0.4, 8, _alarm_age))
