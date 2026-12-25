extends Node3D
## Uçağın 3D görüntüsü: model, konum, yön, yatış, yunuslama, pervane, iniş takımı, jet alevi.
## Durumu yalnızca okur.

signal crashed(at: Vector3)   # düşen uçak yere çarptı

const AircraftModels := preload("res://scripts/view3d/aircraft/catalog.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const SKIN_SHADER := preload("res://scripts/view3d/aircraft/skin.gdshader")
const VaporCone := preload("res://scripts/view3d/vapor_cone.gd")
const MAX_HITS := 6   # boyadaki iz sayısı (skin.gdshader › hits)

var rest := 3.0   # yerdeyken gövde merkezinin zeminden yüksekliği
var motion := {}  # data/view3d.json › aircraft_motion; boşsa yumuşak hareket, kumanda yüzeyi ve çakar çalışmaz

var vapor_settings := {}   # data/view3d.json › jet_vapor; boşsa bulut yok
var game_speed := 1.0      # oyun saatinin hızı (sahne her karede verir)
var vapor: Node3D          # jet buhar bulutu (KURALLAR §148)
var _aircraft: Node2D
var _stations: Array[Node] = []     # kanat altı istasyonları, içten dışa
var _bays: Array = []               # bağımsız iç hazne kapakları, soldan sağa
var _store_scale: Dictionary = {}
var _store_shape: Dictionary = {}   # mühimmat kimliği -> biçim (data/view3d.json › store_shape); yoksa füze
var _released_from := Vector3.INF   # son boşalan istasyon (yerel konum)
var _slots: Array = []              # istasyon sırasıyla askıdaki mühimmat kimliği ("" boş); uçuş boyunca yerinde kalır
var _reserve := {}                  # askıda görünmeyen yedek adetler (askıdan fazla yük)
var _propellers: Array[Node] = []
var _gear: Node3D
var _exhaust: Node3D   # yalnızca jetlerde
var _last_rotation := 0.0
var _last_altitude := 0.0
var _bank := 0.0
var _flicker := 0.0
var night := false:
	set(value):
		night = value
		if has_node("Body"):
			_set_nav_lights(get_node("Body"))
var _heat: MeshInstance3D
var heat_refraction := false:
	set(value):
		heat_refraction = value
		if _exhaust:
			Kit.set_heat_quality(_exhaust, value)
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
var tow_axle := Vector3.ZERO
var nose_distance := 0.0
var _lights: Array = []            # model: node, kind
var _retract: Array = []           # katlanır takım (model: pivot, axis, angle, kind); boşsa takım havada gizlenir
var _gear_state := 0.0             # 0 açık (aşağıda), 1 tam katlı
var _fixed_gear := false           # gerçekte sabit takım (TB2): uçuşta da görünür
var _stowed_visible := false       # katlı takım yuvada yarı açık kalır (ANKA): tam katlıyken de görünür
var ground_height := Callable()    # Vector2 → zemin yüksekliği (sahne verir): rampanın üs noktasındaki yeri
var wind_to := Vector2.ZERO        # rüzgârın estiği yön: yere inen paraşüt rüzgâr altına serilir
# Rampadan kalkış ve paraşütle iniş donanımı (KURALLAR §70; catalog.gd › recovery_parts). Yalnızca görünümdür.
var _launcher: Node3D              # fırlatma römorku: uçak üstündeyken onunla gider, kalkınca üs noktasında kalır
var _launcher_placed := false
var _booster: Node3D               # gövdedeki roket güçlendirici; yanınca bırakılır
var _spent: Node3D                 # bırakılan güçlendirici (düşüyor ya da yerde)
var _spent_motion := {}            # velocity, floor, left, landed
var _parachute: Node3D
var _airbags: Node3D
var _laid_canopy: Node3D           # toplama süresince yere serili paraşüt
var _seat_lift := 0.0              # rampada gövde merkezinin yerdeki duruştan yüksekliği (dünya birimi)
var _seat_pitch := 0.0             # rampanın eğimi (radyan, burun yukarı)
var _bag_lift := 0.0               # hava yastıkları şişince gövdenin yükselmesi
var _chute_time := 0.0             # paraşüt açılalı geçen oyun süresi
var _was_collecting := false


func setup(aircraft: Node2D, type_id: String, title: String, scale_factor: float, store_scale := {}, store_shape := {}) -> void:
	_aircraft = aircraft
	_store_scale = store_scale
	_store_shape = store_shape
	_load_body(type_id, title, scale_factor)
	aircraft.ammo_changed.connect(show_stores)
	show_stores()


## Başka bir uçağa geçildi: model yenilenir, düğüm aynı kalır.
func rebuild(type_id: String, title: String, scale_factor: float) -> void:
	var old := get_node("Body")
	remove_child(old)
	old.queue_free()
	_released_from = Vector3.INF
	_slots = []
	_reserve = {}
	_falling = false
	_bank = 0.0
	_pitch = 0.0
	_load_body(type_id, title, scale_factor)
	show_stores()


func _set_nav_lights(body: Node3D) -> void:
	for halo: MeshInstance3D in body.find_children("NavHalo*", "MeshInstance3D", false, false):
		halo.scale = Vector3.ONE * (1.65 if night else 1.0)
		halo.material_override.albedo_color.a = 0.64 if night else 0.36


func _load_body(type_id: String, title: String, scale_factor: float) -> void:
	var body: Node3D = AircraftModels.build(type_id, title)
	body.name = "Body"
	body.scale = Vector3.ONE * scale_factor
	add_child(body)
	_set_nav_lights(body)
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
	_heat = _exhaust.get_node_or_null("Heat") if _exhaust else null
	if _heat:
		Kit.set_heat_quality(_exhaust, heat_refraction)
	rest = float(body.get_meta("ground_height")) * scale_factor + 0.5
	_last_rotation = _aircraft.rotation
	var bounds := _body_bounds(body)
	nose_distance = -bounds.position.z * scale_factor
	var marker := _gear.get_node_or_null("SpinNose") as Node3D
	tow_axle = Vector3.ZERO
	if marker:
		tow_axle = _to_body(body, marker).origin * scale_factor
	else:
		# Kodla üretilen iniş takımlarında tekerlekler silindir olarak kurulur.
		for part: MeshInstance3D in _gear.find_children("*", "MeshInstance3D", true, false):
			if part.mesh is CylinderMesh and absf(part.basis.y.x) > 0.99:
				var center := _to_body(body, part).origin * scale_factor
				if center.z < tow_axle.z:
					tow_axle = center
	_sensor_local = Vector3(0, bounds.position.y + bounds.size.y * 0.3, bounds.position.z + bounds.size.z * 0.1)
	var middle := bounds.get_center()
	_damage_local = Vector3(bounds.size.x * 0.2, middle.y, middle.z + bounds.size.z * 0.12)
	_body_length = bounds.size.z
	_span = bounds.size.x
	if vapor == null:
		vapor = VaporCone.new()
		add_child(vapor)
	# Yalnız jetlerde; uzun ince kanatlı (yavaş, yüksek irtifa) uçakta ve `skip` listesindeki tiplerde bulut oluşmaz.
	var slender := bounds.size.x / bounds.size.z > float(vapor_settings.get("max_span_ratio", INF))
	var skipped: bool = (vapor_settings.get("skip", []) as Array).has(type_id)
	vapor.settings = vapor_settings if _exhaust != null and not slender and not skipped else {}
	vapor.scale = Vector3.ONE * scale_factor
	vapor.shape(bounds, _wing_height(body))
	_collect_skins(body)
	_gear_state = 1.0 if not _retract.is_empty() and _gear_up_wanted() else 0.0
	_apply_gear()
	_stations = Kit.stations_of(body)
	_bays = body.get_meta("bays", [])
	_setup_recovery(type_id, body)


## Rampa, güçlendirici, paraşüt, hava yastıkları ve yere serilen paraşüt (KURALLAR §70). Römork ve serili paraşüt
## dünyada durur (top_level); paraşüt ve yastıklar gövdenin çocuğudur (sınır kutusundan sonra eklenir).
func _setup_recovery(type_id: String, body: Node3D) -> void:
	for node in [_launcher, _laid_canopy, _spent]:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_launcher = null
	_laid_canopy = null
	_spent = null
	_parachute = null
	_airbags = null
	_launcher_placed = false
	_chute_time = 0.0
	_was_collecting = false
	_booster = body.get_node_or_null("Booster")
	var parts: Dictionary = AircraftModels.recovery_parts(type_id)
	if parts.is_empty():
		_seat_lift = 0.0
		_seat_pitch = 0.0
		_bag_lift = 0.0
		return
	_launcher = parts["launcher"]
	_laid_canopy = parts["laid_canopy"]
	for node: Node3D in [_launcher, _laid_canopy]:
		node.top_level = true
		add_child(node)
	_launcher.visible = false
	_parachute = parts["parachute"]
	_airbags = parts["airbags"]
	body.add_child(_parachute)
	body.add_child(_airbags)
	_seat_lift = float(parts["seat_height"]) * _scale_factor - rest
	_seat_pitch = deg_to_rad(float(parts["seat_pitch_deg"]))
	_bag_lift = maxf(0.0, float(parts["airbag_depth"]) * _scale_factor - 0.5)


## Kalan mühimmatı askılarda göster (KURALLAR §201). Mühimmat uçuş boyunca kendi askısında kalır: atılan
## mühimmatın askısı boşalır, diğerleri yer değiştirmez. Özel askılı uçakta (ANKA-3) iç hazne kuralı geçerlidir.
func show_stores() -> void:
	var ids: Array = _aircraft.get_ammo_ids()
	var ammo := {}
	for id in ids:
		ammo[id] = _aircraft.get_ammo(id)
	if _stations.is_empty() or _stations[0].has_meta("only_munition"):
		_released_from = Kit.show_stores(_stations, Kit.rounds_of(ammo, ids, _store_scale), _store_scale, _store_shape,
			_aircraft.get_planned_loadout())
		return
	if _only_spent(ammo):
		for id in ammo:
			for i in _held(id) - int(ammo[id]):
				_release(str(id))
	else:   # ilk gösterim, ikmal ya da yük değişimi: askılar yeniden dağıtılır
		_assign(ammo, ids)
		_released_from = Vector3.INF
	for i in _stations.size():
		var store: Node3D = _stations[i].get_node("Store")
		store.visible = _slots[i] != ""
		if store.visible:
			Kit.dress_store(store, _slots[i], _store_scale, _store_shape)


func _held(id: Variant) -> int:
	return _slots.count(str(id)) + int(_reserve.get(str(id), 0))


## Askı dağılımı geçerli mi ve fark yalnızca atılan mühimmat mı?
func _only_spent(ammo: Dictionary) -> bool:
	if _slots.size() != _stations.size() or _slots.any(func(id): return id != "" and not ammo.has(id)):
		return false
	return ammo.keys().all(func(id): return int(ammo[id]) <= _held(id))


## Askıları dağıt: büyükler içte. Yük askıdan fazlaysa her tip sırayla ikişer askı alır, kalanı yedekte bekler.
func _assign(ammo: Dictionary, ids: Array) -> void:
	var order: Array = ids.filter(func(id): return int(ammo.get(id, 0)) > 0)
	order.sort_custom(func(a, b): return float(_store_scale.get(a, 1.0)) > float(_store_scale.get(b, 1.0)))
	var share := {}
	var free := _stations.size()
	var given := true
	while free > 0 and given:
		given = false
		for id in order:
			var more := mini(mini(2, free), int(ammo[id]) - int(share.get(id, 0)))   # çift çift: iki kanat dengeli dolar
			if more > 0:
				share[id] = int(share.get(id, 0)) + more
				free -= more
				given = true
	_slots = []
	_reserve = {}
	for id in order:
		for i in int(share.get(id, 0)):
			_slots.append(str(id))
		_reserve[str(id)] = int(ammo[id]) - int(share.get(id, 0))
	while _slots.size() < _stations.size():
		_slots.append("")


## Bir mühimmat atıldı: o tipi taşıyan askılar sırayla (sol, sağ; içten dışa) kullanılır. Yedek varsa askı
## aynı tiple dolu kalır, yoksa boşalır. O tip hiçbir askıda değilse yedekten düşer (gövde altından çıkar).
func _release(id: String) -> void:
	var carriers: Array = range(_slots.size()).filter(func(i): return _slots[i] == id)
	if carriers.is_empty():
		_reserve[id] = int(_reserve.get(id, 0)) - 1
		return
	var index: int = carriers[carriers.size() - 1 - (_held(id) - 1) % carriers.size()]
	if int(_reserve.get(id, 0)) > 0:
		_reserve[id] = int(_reserve[id]) - 1
	else:
		_slots[index] = ""
	_released_from = (_stations[index] as Node3D).position


## Kanat altında görünen mühimmatların biçimleri (istasyon sırasıyla).
func get_shown_shapes() -> Array:
	var shapes: Array = []
	for station in _stations:
		var store: Node3D = station.get_node("Store")
		if store.visible:
			shapes.append("+".join(store.get_children().filter(func(m): return m.visible).map(func(m): return str(m.name))))
	return shapes


## Kanat altında görünen mühimmatların kimlikleri.
func get_shown_stores() -> Array:
	return _stations.filter(func(s): return s.get_node("Store").visible) \
		.map(func(s): return str(s.get_node("Store").get_meta("munition_id")))


## Atış sinyali sayım düştükten sonra gelir. Çift yükte önce sağ, sonra sol kapak açılır.
func begin_bay_release(munition_id: String, seconds: float) -> Dictionary:
	if _bays.is_empty() or seconds <= 0.0 or munition_id != "somj" \
			or not LoadoutRules.anka3_internal_som(_aircraft.get_planned_loadout()):
		return {}
	var index := mini(_aircraft.get_ammo("somj"), _bays.size() - 1)
	return _bays[index].release(seconds)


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
		for bay in _bays:
			bay.advance(game_delta)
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
	var lift := _update_recovery(altitude, game_delta) if _launcher != null else 0.0
	position = Vector3(_aircraft.position.x, altitude + lift, _aircraft.position.y)
	if _smooth:
		_roll_wheels(moved)
		_blink(Time.get_ticks_msec() / 1000.0)
	_wobble_time += game_delta
	var sway := 0.0
	if _aircraft.is_airborne():
		sway = _wobble * (sin(_wobble_time * 2.3) * 0.7 + sin(_wobble_time * 5.1) * 0.3)
	rotation = Vector3(_pitch, -_aircraft.rotation, _bank + sway)
	if not vapor.settings.is_empty():
		var flying: bool = _aircraft.is_airborne() and not _aircraft.is_disabled and _aircraft.phase != _aircraft.Phase.DESCENT
		vapor.advance(flying and game_speed >= float(vapor.settings["min_speed"]), game_delta)
	if _retract.is_empty():
		_gear.visible = _fixed_gear or _aircraft.get_visual_lift() < 0.6
	elif game_delta > 0.0 and not _aircraft.is_disabled:
		_gear_state = move_toward(_gear_state, 1.0 if _gear_up_wanted() else 0.0, game_delta / float(motion["gear_seconds"]))
		_apply_gear()
	for propeller in _propellers:
		Kit.set_spinning(propeller, _aircraft.is_airborne())
	if _exhaust != null:
		_exhaust.visible = _aircraft.is_airborne() and _aircraft.phase != _aircraft.Phase.DESCENT   # paraşütte motor durur
		_flicker += game_delta
		if _heat:
			_heat.set_instance_shader_parameter("flow_time", _flicker)
		else:
			var pulse := 0.16 * sin(_flicker * 43.0) + 0.08 * sin(_flicker * 97.0)
			_exhaust.scale.z = 1.0 + pulse


## Rampadan kalkış ve paraşütle iniş görünümü (KURALLAR §70). Gövdenin yerdeki duruşa göre yükselmesini döndürür.
## Rampada: gövde römorkun üstünde, burnu rampa eğiminde. Kalkışta: roket alevi yanar, uçak ray eğimiyle yükselir
## (yükseklik sistemi onu geçene dek); yanma bitince güçlendirici düşer. Paraşütte: gölgelik açılıp şişer, uçak düz
## asılı iner, hava yastıkları şişer. Toplamada: uçak yastıkların üstünde yatar, paraşüt rüzgâr altına serilir.
func _update_recovery(altitude: float, dt: float) -> float:
	var collecting: bool = _aircraft.is_collecting()
	var on_launcher: bool = not _aircraft.is_airborne() and not collecting
	if on_launcher:
		_place_launcher(Vector3(_aircraft.position.x, altitude - rest, _aircraft.position.y), -_aircraft.rotation)
	elif ground_height.is_valid():
		var base: Vector2 = _aircraft.get_base_position()
		_place_launcher(Vector3(base.x, float(ground_height.call(base)), base.y), -_aircraft.get_runway_rotation())
	var boost: float = _aircraft.get_boost_ratio()
	var burning := boost >= 0.0 and boost < 1.0
	if _booster != null:
		if _booster.visible and not on_launcher and not burning and _aircraft.phase == _aircraft.Phase.TAKEOFF:
			_drop_booster()
		_booster.visible = on_launcher or burning
		var flame: Node3D = _booster.get_node("Flame")
		flame.visible = burning
		if burning:
			var pulse := 1.0 + 0.12 * sin(_flicker * 61.0) + 0.06 * sin(_flicker * 137.0)
			flame.scale = Vector3(1.0, 1.0, pulse)
	_advance_spent(dt)
	var descent: float = _aircraft.get_descent_ratio()
	_parachute.visible = descent >= 0.0
	if descent >= 0.0:
		_chute_time += dt
		var reach := clampf(_chute_time / 0.5, 0.0, 1.0)            # ipler uzanır
		var spread := smoothstep(0.15, 1.3, _chute_time)              # gölgelik şişer
		var breathe := 1.0 + 0.025 * sin(_chute_time * 3.7)
		var width := lerpf(0.06, 1.0, spread) * breathe
		_parachute.scale = Vector3(width, lerpf(0.15, 1.0, reach), width)
	else:
		_chute_time = 0.0
	var inflate := 1.0 if collecting else (smoothstep(0.25, 0.6, descent) if descent >= 0.0 else 0.0)
	_airbags.visible = inflate > 0.0
	_airbags.scale = Vector3(maxf(inflate, 0.01), maxf(inflate, 0.01), 1.0)
	if collecting and not _was_collecting:
		_lay_canopy(altitude - rest)
	_laid_canopy.visible = collecting
	_was_collecting = collecting
	if on_launcher:
		_pitch = _seat_pitch
		_bank = 0.0
		return _seat_lift
	if _aircraft.phase == _aircraft.Phase.TAKEOFF and _launcher_placed:
		var travelled: float = _aircraft.position.distance_to(_aircraft.get_base_position())
		var rail := _seat_lift + travelled * tan(_seat_pitch)
		var lift := maxf(0.0, rail - (altitude - _launcher.transform.origin.y - rest))
		if lift > 0.0:
			_pitch = maxf(_pitch, _seat_pitch)
		return lift
	if descent >= 0.0:   # düz asılı iner
		_bank = move_toward(_bank, 0.0, dt)
		_pitch = move_toward(_pitch, 0.0, dt * 0.5)
	return _bag_lift * inflate


func _place_launcher(at: Vector3, yaw: float) -> void:
	_launcher.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * _scale_factor), at)
	_launcher.visible = true
	_launcher_placed = true


## Yanması biten güçlendirici gövdeden ayrılır: uçağın hızının bir kısmıyla ilerleyip takla atarak düşer, yerde
## bir süre kalır ve kaybolur.
func _drop_booster() -> void:
	if _spent != null and is_instance_valid(_spent):
		_spent.queue_free()
	var body: Node3D = get_node("Body")
	_spent = _booster.duplicate() as Node3D
	_spent.get_node("Flame").free()
	_spent.name = "SpentBooster"
	_spent.top_level = true
	add_child(_spent)
	_spent.transform = transform * body.transform * _booster.transform
	var forward: Vector2 = _aircraft.get_forward() * _aircraft.get_airspeed() * 0.8
	_spent_motion = {"velocity": Vector3(forward.x, -2.0, forward.y), "floor": _launcher.transform.origin.y + 0.4,
		"left": 8.0, "landed": false}


func _advance_spent(dt: float) -> void:
	if _spent == null or dt <= 0.0:
		return
	_spent_motion["left"] = float(_spent_motion["left"]) - dt
	if float(_spent_motion["left"]) <= 0.0:
		_spent.queue_free()
		_spent = null
		return
	if _spent_motion["landed"]:
		return
	var velocity: Vector3 = _spent_motion["velocity"]
	velocity.y -= 30.0 * dt
	velocity.x *= exp(-0.5 * dt)
	velocity.z *= exp(-0.5 * dt)
	_spent_motion["velocity"] = velocity
	_spent.position += velocity * dt
	_spent.rotate_object_local(Vector3.RIGHT, -2.2 * dt)   # burun aşağı takla
	if _spent.position.y <= float(_spent_motion["floor"]):
		_spent.position.y = float(_spent_motion["floor"])
		_spent_motion["landed"] = true


## Yere inen uçağın paraşütü rüzgâr altına (rüzgâr yoksa kuyruğun arkasına) serilir; örtünün -z yönü uçağa bakar.
func _lay_canopy(floor: float) -> void:
	var away: Vector2 = wind_to.normalized() if wind_to != Vector2.ZERO else -_aircraft.get_forward()
	var center: Vector2 = _aircraft.position + away * 12.0 * _scale_factor
	_laid_canopy.transform = Transform3D(Basis(Vector3.UP, atan2(away.x, away.y)).scaled(Vector3.ONE * _scale_factor),
		Vector3(center.x, floor, center.y))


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
	var flap := get_flap_setting()
	for i in _controls.size():
		var control: Dictionary = _controls[i]
		var side: float = control["side"]
		var amount := 0.0
		match control["kind"]:
			"aileron":
				amount = -side * roll
			"flaperon":   # iç flap: takım açıkken aşağı iner (KURALLAR §175), yatışta kanatçıkla birlikte çalışır
				var down := float(motion["flap_down_deg"]) / float(motion["flaperon_deg"])
				amount = clampf(-side * roll * lerpf(1.0, float(motion["flap_roll_share"]), flap) - flap * down, -1.0, 1.0)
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


## Flap ne kadar açık: 0 toplu, 1 tam aşağıda. Kalkış koşusunda ve inişte takımla birlikte açılır, takım
## toplanırken toplanır; parkta topludur (KURALLAR §175).
func get_flap_setting() -> float:
	if _retract.is_empty() or _aircraft == null or _aircraft.phase == _aircraft.Phase.PARKED:
		return 0.0
	return 1.0 - _gear_state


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
	if _exhaust:
		_exhaust.visible = false
	vapor.clear()
	position = at
	rotation = Vector3(0, yaw, 0)
	if _launcher != null:   # rampalı uçak römorkunun üstünde taşınır
		_place_launcher(at - Vector3(0, rest, 0), yaw)
		position.y += _seat_lift
		rotation.x = _seat_pitch
		_pitch = _seat_pitch
		if _booster != null:
			_booster.visible = true
	_gear.visible = true
	_gear_state = 0.0
	_apply_gear()


## İçeriden görünümde gövde çizilmez.
func set_body_visible(on: bool) -> void:
	get_node("Body").visible = on


## Kanat açıklığı (dünya birimi); takip kamerası kadrajı buna göre ayarlar.
func get_span() -> float:
	return _span * _scale_factor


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


## Kanatların yüksekliği: gövdenin en sağdaki köşesinin y değeri (mühimmat istasyonları ve ışık haleleri sayılmaz).
func _wing_height(body: Node3D) -> float:
	var tip := Vector3.ZERO
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.get_parent().name.begins_with("Station") or mesh.name.begins_with("Propeller") \
				or mesh.name.begins_with("NavHalo"):
			continue
		var pose := _to_body(body, mesh)
		for corner in mesh.mesh.get_faces():
			var point: Vector3 = pose * corner
			if point.x > tip.x:
				tip = point
	return tip.y


## Sensörün dünyadaki yeri (ışınların çıktığı nokta).
func get_sensor_point() -> Vector3:
	var body: Node3D = get_node("Body")
	return body.global_transform * _sensor_local


## İsabet almış uçakta duman ve alevin çıktığı yer (dünya). back: o kadar gövde boyu geride.
func get_damage_point(back := 0.0) -> Vector3:
	var body: Node3D = get_node("Body")
	return body.global_transform * (_damage_local + Vector3(0, 0, _body_length * back))


## Roket alevi yanıyor mu (kalkışta güçlendirici ateşte).
func is_boosting() -> bool:
	return _booster != null and _booster.visible and _booster.get_node("Flame").visible


## Güçlendirici lülesinin dünyadaki yeri (duman buradan çıkar).
func get_booster_point() -> Vector3:
	var body: Node3D = get_node("Body")
	return body.global_transform * (_booster.transform * (_booster.get_node("Flame") as Node3D).position)


## Römorkun dünyadaki yeri; rampasız uçakta ya da henüz yerleşmediyse INF.
func get_launcher_point() -> Vector3:
	return _launcher.transform.origin if _launcher != null and _launcher_placed else Vector3.INF


## Jet alevinin dünyadaki yeri.
func get_exhaust_point() -> Vector3:
	return _exhaust.global_position if _exhaust != null else global_position
