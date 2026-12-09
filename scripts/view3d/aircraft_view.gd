extends Node3D
## Uçağın 3D görüntüsü: model, konum, yön, yatış, yunuslama, pervane, iniş takımı, jet alevi.
## Durumu yalnızca okur.

signal crashed(at: Vector3)   # düşen uçak yere çarptı

const AircraftModels := preload("res://scripts/view3d/aircraft/catalog.gd")
const SKIN_SHADER := preload("res://scripts/view3d/aircraft/skin.gdshader")
const MAX_HITS := 6   # boyadaki iz sayısı (skin.gdshader › hits)

var rest := 3.0   # yerdeyken gövde merkezinin zeminden yüksekliği
var motion := {}  # data/view3d.json › aircraft_motion; boşsa yumuşak hareket, kumanda yüzeyi ve çakar çalışmaz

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
# Yumuşak hareket (modeli bunu bildiren uçaklar: TB2, ANKA-3): kumanda yüzeyleri, teker, çakarlar, katlanır takım.
var _smooth := false
var _controls: Array = []          # model: pivot, axis, sign, kind, side
var _deflections := PackedFloat32Array()   # yüzeylerin şimdiki açısı (radyan, + firar kenarı "up" yönüne)
var _wheels: Array = []            # model: pivot, radius
var _wheel_turn := 0.0
var _scale_factor := 1.0
var _lights: Array = []            # model: node, kind
var _retract: Array = []           # katlanır takım (model: pivot, axis, angle, kind); boşsa takım havada gizlenir
var _gear_state := 0.0             # 0 açık (aşağıda), 1 tam katlı
var _fixed_gear := false           # gerçekte sabit takım (TB2): uçuşta da görünür
var _stowed_visible := false       # katlı takım yuvada yarı açık kalır (ANKA): tam katlıyken de görünür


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
	_fixed_gear = bool(body.get_meta("fixed_gear", false))
	_stowed_visible = bool(body.get_meta("stowed_gear_visible", false))
	_scale_factor = scale_factor
	_smooth = bool(body.get_meta("smooth_motion", false)) and not motion.is_empty()
	_controls = body.get_meta("controls", []) if _smooth else []
	_deflections = PackedFloat32Array()
	_deflections.resize(_controls.size())
	_wheels = body.get_meta("wheels", []) if _smooth else []
	_wheel_turn = 0.0
	_lights = body.get_meta("lights", []) if _smooth else []
	_retract = body.get_meta("retract", []) if _smooth else []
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
	_gear_state = 1.0 if not _retract.is_empty() and _gear_up_wanted() else 0.0
	_apply_gear()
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
		if _smooth:
			_smooth_pose(airborne, turn, climb, game_delta)
		else:
			_bank = lerpf(_bank, clampf(-turn * 1.6, -0.6, 0.6) if airborne else 0.0, blend)
			_pitch = lerpf(_pitch, clampf(climb * 0.004, -0.2, 0.2) if airborne else 0.0, blend)
		for propeller in _propellers:
			if airborne:
				propeller.rotate_z(minf(game_delta, 0.1) * 38.0)
	_last_rotation = _aircraft.rotation
	_last_altitude = altitude
	var moved := Vector2(position.x, position.z).distance_to(_aircraft.position)
	position = Vector3(_aircraft.position.x, altitude, _aircraft.position.y)
	if _smooth:
		_roll_wheels(moved)
		_blink(Time.get_ticks_msec() / 1000.0)
	_wobble_time += game_delta
	var sway := 0.0
	if _aircraft.is_airborne():
		sway = _wobble * (sin(_wobble_time * 2.3) * 0.7 + sin(_wobble_time * 5.1) * 0.3)
	rotation = Vector3(_pitch, -_aircraft.rotation, _bank + sway)
	if _retract.is_empty():
		_gear.visible = _fixed_gear or _aircraft.get_visual_lift() < 0.6
	elif game_delta > 0.0 and not _aircraft.is_disabled:
		_gear_state = move_toward(_gear_state, 1.0 if _gear_up_wanted() else 0.0, game_delta / float(motion["gear_seconds"]))
		_apply_gear()
	for propeller in _propellers:
		propeller.get_node("Blur").visible = _aircraft.is_airborne()
	if _exhaust != null:
		_exhaust.visible = _aircraft.is_airborne()
		_flicker += game_delta
		var pulse := 0.16 * sin(_flicker * 43.0) + 0.08 * sin(_flicker * 97.0)
		_exhaust.scale = Vector3(1.0 + pulse * 0.25, 1.0 + pulse * 0.25, 1.0 + pulse)   # alev boyu titrer, lüle sabit


## Yumuşak hareket (KURALLAR §39): yatış dönüş hızına bağlı ama en çok `bank_rate_deg` hızla değişir; kalkışta
## burun `rotate_pitch_deg` kalkar, inişte son `flare_height` metrede `flare_pitch_deg` yukarıda süzülür, yere
## değince yavaşça iner. Kumanda yüzeyleri istenen yatış ve yunuslamaya göre döner.
func _smooth_pose(airborne: bool, turn: float, climb: float, dt: float) -> void:
	var max_bank := deg_to_rad(float(motion["max_bank_deg"]))
	var max_pitch := deg_to_rad(float(motion["max_pitch_deg"]))
	var bank_target := clampf(-turn * float(motion["bank_per_turn"]), -max_bank, max_bank) if airborne else 0.0
	var pitch_target := clampf(climb * float(motion["pitch_per_climb"]), -max_pitch, max_pitch) if airborne else 0.0
	var height: float = _aircraft.runway_height
	var blend := minf(1.0, dt * 4.0)
	if airborne and _aircraft.phase == _aircraft.Phase.TAKEOFF and height < float(motion["rotate_height"]):
		pitch_target = maxf(pitch_target, deg_to_rad(float(motion["rotate_pitch_deg"])))
	elif airborne and _aircraft.get_glide_distance() >= 0.0 and height < float(motion["flare_height"]):
		pitch_target = deg_to_rad(float(motion["flare_pitch_deg"]))
	if not airborne or _aircraft.phase == _aircraft.Phase.ROLLOUT:
		blend = minf(1.0, dt * float(motion["settle_rate"]))   # burun tekeri yere yavaş iner
	_bank = move_toward(_bank, lerpf(_bank, bank_target, blend), deg_to_rad(float(motion["bank_rate_deg"])) * dt)
	_pitch = lerpf(_pitch, pitch_target, blend)
	_steer_surfaces(bank_target, pitch_target, airborne, dt)


## Kanatçıklar yatışa geçerken ters yönde açılır (sola yatış: sol kanatçık yukarı), dönüşte biraz açık kalır.
## Ters V dümenler tırmanışta ikisi birden dışa-yukarı, dönüşte zıt yönde açılır (KURALLAR §39). Yukarı V'de
## (ANKA) dönüş payının işareti terstir: firar kenarları ikisi birden dönüş yönüne gider. Klasik kuyrukta
## irtifa dümeni tırmanışta yukarı, istikamet dümeni dönüş yönüne açılır; ön kanatçık tırmanışta hücum kenarını kaldırır.
func _steer_surfaces(bank_target: float, pitch_target: float, airborne: bool, dt: float) -> void:
	if _controls.is_empty():
		return
	var max_bank := deg_to_rad(float(motion["max_bank_deg"]))
	var max_pitch := deg_to_rad(float(motion["max_pitch_deg"]))
	var roll := 0.0
	var pitch := 0.0
	var yaw := 0.0
	if airborne and _aircraft.phase != _aircraft.Phase.ROLLOUT:
		roll = clampf(((bank_target - _bank) * float(motion["roll_gain"]) + bank_target * float(motion["steady_roll"])) / max_bank, -1.0, 1.0)
		pitch = clampf(((pitch_target - _pitch) * float(motion["pitch_gain"]) + pitch_target * float(motion["steady_pitch"])) / max_pitch, -1.0, 1.0)
		yaw = clampf(-bank_target / max_bank * float(motion["yaw_share"]), -1.0, 1.0)   # + sağa dönüş
	var rate := deg_to_rad(float(motion["surface_rate_deg"])) * dt
	for i in _controls.size():
		var control: Dictionary = _controls[i]
		var side: float = control["side"]
		var amount := 0.0
		match control["kind"]:
			"aileron":
				amount = -side * roll
			"elevon":   # kuyruksuz kanat: yatış ve yunuslama aynı yüzeyde
				amount = clampf(pitch - side * roll, -1.0, 1.0)
			"elevator":   # klasik kuyruk: irtifa dümeni yalnız yunuslar
				amount = pitch
			"vtail":   # yukarı V: sağ yüzeyin firar kenarı "yukarı" giderken içe (sola) kayar
				amount = clampf(pitch - side * yaw, -1.0, 1.0)
			"rudder":   # istikamet dümeni dönüş yönüne açılır (sağa dönüşte firar kenarı sağa)
				amount = yaw
			"canard":   # tümü dönen ön kanatçık: burun kalkarken hücum kenarı yukarı (firar kenarı aşağı)
				amount = -pitch
			_:
				amount = clampf(pitch + side * yaw, -1.0, 1.0)
		var limit := deg_to_rad(float(motion[str(control["kind"]) + "_deg"]))
		_deflections[i] = move_toward(_deflections[i], amount * limit, rate)
		(control["pivot"] as Node3D).basis = Basis(control["axis"], _deflections[i] * float(control["sign"]))


## Katlanır takım (KURALLAR §39): kalkışta pistten `gear_up_height` yükselince toplanır; inişte yavaşlama
## alanına girince ya da son yaklaşmada açılır. Yerde ve pistte yavaşlarken hep açıktır.
func _gear_up_wanted() -> bool:
	if not _aircraft.is_airborne() or _aircraft.phase == _aircraft.Phase.ROLLOUT:
		return false
	if _aircraft.phase == _aircraft.Phase.TAKEOFF:
		return _aircraft.runway_height > float(motion["gear_up_height"])
	return _aircraft.get_visual_lift() >= 1.0 and _aircraft.get_glide_distance() < 0.0


## Toplanırken önce bacaklar katlanır, kapaklar sonda kapanır; açılırken tersi. Tam katlıyken takım gizlenir
## (kapaklar karnın içinde kalır); teker yuvada yarı açık kalan uçakta ("stowed_gear_visible") görünür kalır.
func _apply_gear() -> void:
	if _retract.is_empty():
		return
	var leg_share := float(motion["gear_leg_share"])
	var door_share := float(motion["gear_door_share"])
	var legs := smoothstep(0.0, 1.0, clampf(_gear_state / leg_share, 0.0, 1.0))
	var doors := smoothstep(0.0, 1.0, clampf((_gear_state - (1.0 - door_share)) / door_share, 0.0, 1.0))
	for part: Dictionary in _retract:
		var amount := legs if part["kind"] == "leg" else doors
		(part["pivot"] as Node3D).basis = Basis(part["axis"], float(part["angle"]) * amount)
	_gear.visible = _gear_state < 1.0 or _stowed_visible


## Takım ne kadar toplandı: 0 açık, 1 tam katlı (test ve hata ayıklama için).
func get_gear_state() -> float:
	return _gear_state


## Yerde giderken tekerler yol boyunca döner (havada durur).
func _roll_wheels(moved: float) -> void:
	if _wheels.is_empty() or (_aircraft.is_airborne() and _aircraft.get_visual_lift() > 0.0):
		return
	if moved > 50.0:   # yer değiştirme (hangar, yeniden kurulum): dönme sayılmaz
		return
	for wheel: Dictionary in _wheels:
		var turn: float = moved / (float(wheel["radius"]) * _scale_factor)
		(wheel["pivot"] as Node3D).rotate_x(-turn)


## Kanat ucu beyaz çakarlar uçuşta çift çakar; kırmızı döner ışıklar her zaman yanıp söner. Gerçek saatle
## çalışır (oyun hızı 5x olsa da göz yormasın); oyun kuralı değildir.
func _blink(seconds: float) -> void:
	var airborne: bool = _aircraft.is_airborne() and not _aircraft.is_disabled
	for light: Dictionary in _lights:
		var node: Node3D = light["node"]
		if light["kind"] == "strobe":
			var t := fmod(seconds, float(motion["strobe_period"]))
			var flash := float(motion["strobe_flash"])
			var gap := float(motion["strobe_gap"])
			node.visible = airborne and (t < flash or (t > gap and t < gap + flash))
		else:
			var t := fmod(seconds + 0.37, float(motion["beacon_period"]))
			node.visible = not _aircraft.is_disabled and t < float(motion["beacon_flash"])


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
	_gear_state = 0.0
	_apply_gear()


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
		if not _to_body(body, mesh).is_equal_approx(Transform3D()) or _gear.is_ancestor_of(mesh):   # takım: iz çıkmaz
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
