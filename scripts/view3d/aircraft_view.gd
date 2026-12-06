extends Node3D
## Uçağın 3D görüntüsü: model, konum, yön, yatış, yunuslama, pervane, iniş takımı, jet alevi.
## Durumu yalnızca okur.

const AircraftModels := preload("res://scripts/view3d/aircraft/catalog.gd")

var rest := 3.0   # yerdeyken gövde merkezinin zeminden yüksekliği

var _aircraft: Node2D
var _stations: Array[Node] = []     # kanat altı istasyonları, içten dışa
var _store_scale: Dictionary = {}
var _released_from := Vector3.INF   # son boşalan istasyon (yerel konum)
var _propellers: Array[Node] = []
var _gear: Node3D
var _exhaust: Node3D   # yalnızca jetlerde
var _last_rotation := 0.0
var _last_altitude := 0.0
var _bank := 0.0
var _flicker := 0.0
var _pitch := 0.0
var _sensor_local := Vector3.ZERO   # burnun altındaki sensör (kamera topu, radar) gövde ölçeğinde


func setup(aircraft: Node2D, type_id: String, title: String, scale_factor: float, store_scale := {}) -> void:
	_aircraft = aircraft
	_store_scale = store_scale
	_load_body(type_id, title, scale_factor)
	aircraft.ammo_changed.connect(show_stores)
	show_stores()


## Başka bir uçağa geçildi: model yenilenir, düğüm aynı kalır.
func rebuild(type_id: String, title: String, scale_factor: float) -> void:
	var old := get_node("Body")
	remove_child(old)
	old.queue_free()
	_released_from = Vector3.INF
	_bank = 0.0
	_pitch = 0.0
	_load_body(type_id, title, scale_factor)
	show_stores()


func _load_body(type_id: String, title: String, scale_factor: float) -> void:
	var body: Node3D = AircraftModels.build(type_id, title)
	body.name = "Body"
	body.scale = Vector3.ONE * scale_factor
	add_child(body)
	_propellers = body.find_children("Propeller*", "Node3D", false, false)
	_gear = body.get_node("Gear")
	_exhaust = body.get_node_or_null("Exhaust")
	rest = float(body.get_meta("ground_height")) * scale_factor + 0.5
	_last_rotation = _aircraft.rotation
	_sensor_local = _nose_sensor(body)
	_stations = body.find_children("Station*", "Node3D", false, false)
	_stations.sort_custom(func(a, b): return absf(a.position.x) < absf(b.position.x) - 0.01 \
		or (is_equal_approx(absf(a.position.x), absf(b.position.x)) and a.position.x < b.position.x))


## Kalan mühimmatı istasyonlara dizer: büyükler içte, istasyondan fazlası görünmez (gövdede iç yuvalı
## uçaklarda istasyon yoktur).
func show_stores() -> void:
	var rounds: Array = []
	var ids: Array = _aircraft.get_ammo_ids()
	ids.sort_custom(func(a, b): return float(_store_scale.get(a, 1.0)) > float(_store_scale.get(b, 1.0)))
	for id in ids:
		for i in _aircraft.get_ammo(id):
			rounds.append(id)
	for i in _stations.size():
		var store: Node3D = _stations[i].get_node("Store")
		var loaded := i < rounds.size()
		if store.visible and not loaded:
			_released_from = _stations[i].position
		store.visible = loaded
		if loaded:
			store.scale = Vector3.ONE * float(_store_scale.get(rounds[i], 1.0))
			store.set_meta("munition_id", rounds[i])


## Kanat altında görünen mühimmatların kimlikleri.
func get_shown_stores() -> Array:
	return _stations.filter(func(s): return s.get_node("Store").visible) \
		.map(func(s): return str(s.get_node("Store").get_meta("munition_id")))


## Atışın çıktığı nokta (dünya): az önce boşalan istasyon, yoksa gövdenin altı.
func get_release_point() -> Vector3:
	if _released_from == Vector3.INF:
		return position + Vector3(0, -3, 0)
	var body: Node3D = get_node("Body")
	var point := transform * (body.transform * _released_from)
	_released_from = Vector3.INF
	return point


## game_delta: geçen oyun süresi (duraklatmada 0: görüntü donar).
func update(altitude: float, game_delta: float) -> void:
	if game_delta > 0.0:
		var airborne: bool = _aircraft.is_airborne()
		var turn := wrapf(_aircraft.rotation - _last_rotation, -PI, PI) / game_delta
		var climb := (altitude - _last_altitude) / game_delta
		var blend := minf(1.0, game_delta * 4.0)
		_bank = lerpf(_bank, clampf(-turn * 1.6, -0.6, 0.6) if airborne else 0.0, blend)
		_pitch = lerpf(_pitch, clampf(climb * 0.004, -0.2, 0.2) if airborne else 0.0, blend)
		for propeller in _propellers:
			if airborne:
				propeller.rotate_z(minf(game_delta, 0.1) * 38.0)
	_last_rotation = _aircraft.rotation
	_last_altitude = altitude
	position = Vector3(_aircraft.position.x, altitude, _aircraft.position.y)
	rotation = Vector3(_pitch, -_aircraft.rotation, _bank)
	_gear.visible = _aircraft.get_visual_lift() < 0.6
	for propeller in _propellers:
		propeller.get_node("Blur").visible = _aircraft.is_airborne()
	if _exhaust != null:
		_exhaust.visible = _aircraft.is_airborne()
		_flicker += game_delta
		var pulse := 0.16 * sin(_flicker * 43.0) + 0.08 * sin(_flicker * 97.0)
		_exhaust.scale = Vector3(1.0 + pulse * 0.25, 1.0 + pulse * 0.25, 1.0 + pulse)   # alev boyu titrer, lüle sabit


## Yerde, mantık konumundan bağımsız yerleştirir (hangara giriş çıkış). update() sonrasında çağrılır.
func set_ground_pose(at: Vector3, yaw: float) -> void:
	position = at
	rotation = Vector3(0, yaw, 0)
	_gear.visible = true


## İçeriden görünümde gövde çizilmez.
func set_body_visible(on: bool) -> void:
	get_node("Body").visible = on


func is_jet() -> bool:
	return _exhaust != null


## Sensörün yeri: gövdenin en önündeki onda birlik dilimin altı (burun altı; burun -Z yönündedir).
func _nose_sensor(body: Node3D) -> Vector3:
	var bounds := AABB()
	var first := true
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent().name.begins_with("Station") or mesh.name.begins_with("Propeller"):
			continue
		var local := Transform3D()   # ağaçta olmasa da çalışır: gövdeye kadar yerel dönüşümler çarpılır
		var node: Node3D = mesh
		while node != body:
			local = node.transform * local
			node = node.get_parent()
		var box: AABB = local * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var nose := bounds.position.z + bounds.size.z * 0.1
	return Vector3(0, bounds.position.y + bounds.size.y * 0.3, nose)


## Sensörün dünyadaki yeri (ışınların çıktığı nokta).
func get_sensor_point() -> Vector3:
	var body: Node3D = get_node("Body")
	return body.global_transform * _sensor_local


## Jet alevinin dünyadaki yeri.
func get_exhaust_point() -> Vector3:
	return _exhaust.global_position if _exhaust != null else global_position
