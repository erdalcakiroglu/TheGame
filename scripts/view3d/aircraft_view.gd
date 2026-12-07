extends Node3D
## Uçağın 3D görüntüsü: model, konum, yön, yatış, yunuslama, pervane, iniş takımı, jet alevi.
## Durumu yalnızca okur.

signal crashed(at: Vector3)   # düşen uçak yere çarptı

const AircraftModels := preload("res://scripts/view3d/aircraft/catalog.gd")
const SKIN_SHADER := preload("res://scripts/view3d/aircraft/skin.gdshader")
const MAX_HITS := 6   # boyadaki iz sayısı (skin.gdshader › hits)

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
var _damage_local := Vector3.ZERO   # isabette duman ve alevin çıktığı yer: sağ kanat kökü, gövdenin biraz gerisi
var _body_length := 1.0             # gövde boyu (gövde ölçeğinde)
var _span := 1.0                    # kanat açıklığı (gövde ölçeğinde)
var _skins: Array[ShaderMaterial] = []      # gövde ve kanat boyaları (isabet izleri bunlara çizilir)
var _skin_points := PackedVector3Array()    # izin konabileceği yüzey noktaları (üst ve yan yüzler)
var _hits: Array[Vector4] = []              # isabet izleri: xyz merkez, w yarıçap (gövde ölçeği)
var _pits := 0.0
var _burn := 0.0
var _wobble := 0.0         # ağır hasarlı uçağın yalpalaması (radyan)
var _wobble_time := 0.0
var _falling := false      # vurulan uçak yere düşüyor (KURALLAR §48)
var _fall := {}            # velocity, gravity, roll, yaw, time, settings, ground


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
	_falling = false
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
	var bounds := _body_bounds(body)
	_sensor_local = Vector3(0, bounds.position.y + bounds.size.y * 0.3, bounds.position.z + bounds.size.z * 0.1)
	var middle := bounds.get_center()
	_damage_local = Vector3(bounds.size.x * 0.2, middle.y, middle.z + bounds.size.z * 0.12)
	_body_length = bounds.size.z
	_span = bounds.size.x
	_collect_skins(body)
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


## game_delta: geçen oyun süresi (duraklatmada 0: görüntü donar). Düşen uçak durumu izlemez.
func update(altitude: float, game_delta: float) -> void:
	if _falling:
		return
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
	_wobble_time += game_delta
	var sway := 0.0
	if _aircraft.is_airborne():
		sway = _wobble * (sin(_wobble_time * 2.3) * 0.7 + sin(_wobble_time * 5.1) * 0.3)
	rotation = Vector3(_pitch, -_aircraft.rotation, _bank + sway)
	_gear.visible = _aircraft.get_visual_lift() < 0.6
	for propeller in _propellers:
		propeller.get_node("Blur").visible = _aircraft.is_airborne()
	if _exhaust != null:
		_exhaust.visible = _aircraft.is_airborne()
		_flicker += game_delta
		var pulse := 0.16 * sin(_flicker * 43.0) + 0.08 * sin(_flicker * 97.0)
		_exhaust.scale = Vector3(1.0 + pulse * 0.25, 1.0 + pulse * 0.25, 1.0 + pulse)   # alev boyu titrer, lüle sabit


## Vurulan uçak düşmeye başlar (KURALLAR §48): ileri hızının bir kısmıyla süzülür, burnu yere döner,
## kendi ekseninde yuvarlanır. Yerçekimi, yükseklik ne olursa olsun düşüş yaklaşık `fall_seconds`
## sürecek biçimde seçilir. ground: Vector2 → zemin yüksekliği. settings: view3d.json › crash.
func start_fall(speed: float, ground: Callable, settings: Dictionary) -> void:
	var height: float = position.y - float(ground.call(Vector2(position.x, position.z)))
	var seconds := float(settings["fall_seconds"])
	var forward := -global_basis.z
	forward.y = 0.0
	forward = forward.normalized() * speed * float(settings["forward_share"])
	_fall = {"velocity": forward, "gravity": maxf(float(settings["min_gravity"]), 2.0 * height / (seconds * seconds)),
		"roll": _bank, "yaw": rotation.y, "time": 0.0, "settings": settings, "ground": ground}
	_falling = true


func is_falling() -> bool:
	return _falling


## Düşüşü ilerletir (gerçek süre: görev bitip saat dursa da düşüş tamamlanır).
func advance_fall(delta: float) -> void:
	if not _falling:
		return
	var settings: Dictionary = _fall["settings"]
	var velocity: Vector3 = _fall["velocity"]
	velocity.y -= float(_fall["gravity"]) * delta
	var drag := exp(-float(settings["drag"]) * delta)
	velocity.x *= drag
	velocity.z *= drag
	_fall["velocity"] = velocity
	_fall["time"] = float(_fall["time"]) + delta
	position += velocity * delta
	_pitch = move_toward(_pitch, -float(settings["max_pitch"]), float(settings["pitch_rate"]) * delta)
	_fall["roll"] = float(_fall["roll"]) + float(settings["roll_rate"]) * delta
	rotation = Vector3(_pitch, float(_fall["yaw"]), float(_fall["roll"]))
	var floor: float = float(_fall["ground"].call(Vector2(position.x, position.z)))
	if position.y <= floor + rest * 0.5 or float(_fall["time"]) > float(settings["fall_seconds"]) * 3.0:
		position.y = maxf(position.y, floor)
		_falling = false
		crashed.emit(position)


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


## Gövde boyalarını ve izlerin konabileceği yüzey noktalarını toplar. Gövdeyle aynı koordinatta
## olmayan boyalı parçalar (mühimmat, dönen parçalar) boyanın kopyasını alır: üzerlerinde iz çıkmaz.
func _collect_skins(body: Node3D) -> void:
	_skins.clear()
	_skin_points = PackedVector3Array()
	_hits.clear()
	_pits = 0.0
	_burn = 0.0
	_wobble = 0.0
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.material_override as ShaderMaterial
		if material == null or material.shader != SKIN_SHADER or mesh.mesh == null:
			continue
		if not _to_body(body, mesh).is_equal_approx(Transform3D()):
			mesh.material_override = material.duplicate()
			continue
		if not _skins.has(material):
			_skins.append(material)
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in range(0, vertices.size(), 3):
			if normals.size() != vertices.size() or normals[i].y > -0.1:
				_skin_points.append(vertices[i])


## İsabet izi ekler (KURALLAR §48). severity: canın bu isabetle düşen payı; radius: iz yarıçapının
## kanat açıklığına oranı. İlk iz duman ve alevin çıktığı yere konur; sonrakiler sırayla dağılır.
func add_hit(severity: float, radius: float) -> void:
	if _skin_points.is_empty():
		return
	var size := _span * radius * clampf(0.8 + severity * 1.5, 0.8, 1.4)
	if _hits.size() >= MAX_HITS:   # yer kalmadı: en yeni iz büyür
		var last := _hits[_hits.size() - 1]
		last.w = minf(last.w * 1.1, _span * radius * 1.6)
		_hits[_hits.size() - 1] = last
	else:
		var spot := _hit_spot(size)
		_hits.append(Vector4(spot.x, spot.y, spot.z, size))
	_apply_damage()


func _hit_spot(size: float) -> Vector3:
	if _hits.is_empty():
		var nearest := _skin_points[0]
		for point in _skin_points:
			if point.distance_to(_damage_local) < nearest.distance_to(_damage_local):
				nearest = point
		return nearest
	var spot := Vector3.ZERO
	for attempt in 12:
		var step := float(_hits.size() * 5 + attempt)
		spot = _skin_points[int(fposmod(step * 0.6180339, 1.0) * _skin_points.size())]
		if _hits.all(func(h): return spot.distance_to(Vector3(h.x, h.y, h.z)) > (h.w + size) * 0.8):
			break
	return spot


## Gösterilen cana göre şarapnel delikleri, kor ve yalpalama (settings: view3d.json › aircraft_damage). Can
## dolunca izler silinir.
func show_damage(health: float, settings: Dictionary) -> void:
	if health >= 0.999:
		if not _hits.is_empty():
			_hits.clear()
			_apply_damage()
	elif _hits.is_empty():   # isabet görüntüsü olmadan düşen can (ör. yedek uçak)
		add_hit(1.0 - health, float(settings["hit_radius"]))
	var pit_below := float(settings["pit_below"])
	var pits := clampf((pit_below - health) / (pit_below * 0.5), 0.0, 1.0)
	var burn := 1.0 if health < float(settings["fire_below"]) else 0.0
	_wobble = float(settings["wobble"]) * burn
	if pits != _pits or burn != _burn:
		_pits = pits
		_burn = burn
		_apply_damage()


func get_damage_hits() -> Array[Vector4]:
	return _hits


func _apply_damage() -> void:
	var packed := PackedVector4Array()
	for i in MAX_HITS:
		packed.append(_hits[i] if i < _hits.size() else Vector4.ZERO)
	for material in _skins:
		material.set_shader_parameter("hits", packed)
		material.set_shader_parameter("hit_count", _hits.size())
		material.set_shader_parameter("pits", _pits)
		material.set_shader_parameter("burn", _burn)


## Parçanın gövdeye göre dönüşümü (ağaçta olmasa da çalışır: gövdeye kadar yerel dönüşümler çarpılır).
func _to_body(body: Node3D, node: Node3D) -> Transform3D:
	var local := Transform3D()
	while node != body:
		local = node.transform * local
		node = node.get_parent()
	return local


## Gövdenin (istasyon ve pervane hariç) gövde ölçeğindeki sınır kutusu. Sensör burnun en önündeki onda
## birlik dilimin altındadır (burun -Z yönündedir).
func _body_bounds(body: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent().name.begins_with("Station") or mesh.name.begins_with("Propeller"):
			continue
		var box: AABB = _to_body(body, mesh) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


## Sensörün dünyadaki yeri (ışınların çıktığı nokta).
func get_sensor_point() -> Vector3:
	var body: Node3D = get_node("Body")
	return body.global_transform * _sensor_local


## İsabet almış uçakta duman ve alevin çıktığı yer (dünya). back: o kadar gövde boyu geride.
func get_damage_point(back := 0.0) -> Vector3:
	var body: Node3D = get_node("Body")
	return body.global_transform * (_damage_local + Vector3(0, 0, _body_length * back))


## Jet alevinin dünyadaki yeri.
func get_exhaust_point() -> Vector3:
	return _exhaust.global_position if _exhaust != null else global_position
