extends Node2D
## Hava aracı: seçilebilir, hareket komutu alır, mühimmat taşır. Durum geçişlerini yalnızca bu sınıf yapar.
## Uçuş (KURALLAR §25): pist doğrultusunda kalkış, sınırlı dönüş hızı, havada duramama (hedefte daire),
## pist doğrultusunda iniş. Basitleştirilmiş oyun hareketidir, uçuş fiziği değildir.
## Şimdilik sprite yerine kodla çizilen basit bir şekil kullanılır (sprite_id sonraki aşamalarda).

enum State { READY, MOVING, RETURNING, DISABLED, SERVICING }
## Uçuş aşaması. READY durumu yerde (PARKED) veya havada bekleme (LOITER) olabilir.
enum Phase { PARKED, TAKEOFF, ENROUTE, LOITER, APPROACH, FINAL }

const SUBSTEP_SECONDS := 1.0 / 60.0   # uçuş sabit adımla ilerler: yol kare hızından bağımsız
const ARRIVE_RADIUS := 6.0      # hedef noktaya "vardı" sayılan uzaklık
const APPROACH_RADIUS := 30.0   # yaklaşma noktasına varış payı
const LINE_LOOKAHEAD := 60.0    # son yaklaşmada pist eksenine yönelme mesafesi
const LANDING_OFFSET := 25.0    # inişte eksenden izin verilen sapma
const LANDING_ANGLE := 25.0     # inişte izin verilen yön sapması (derece)

const AircraftShapes := preload("res://scripts/entities/aircraft_shapes.gd")

signal selected_changed(is_selected: bool)
signal state_changed(new_state: State)
signal move_rejected(target: Vector2)
signal ammo_changed
signal munition_selected(munition_id: String)
signal move_commanded(target: Vector2)
signal hp_changed(hp: int, max_hp: int)
signal disabled
signal energy_changed(energy: float, max_energy: float)
signal returning_started
signal move_blocked(reason: String)
signal service_started(seconds: float)
signal serviced
signal ammo_shortage   # ikmalde kredi yetmediği için mühimmat eksik yüklendi

var aircraft_id := ""
var display_name := ""
var state: State = State.READY
var is_selected := false
var selected_munition_id := ""
var max_hp := 0
var hp := 0
var is_disabled := false
var disabled_reason := ""   # "hp" veya "energy"
var max_energy := 0.0
var energy := 0.0
var landing_energy := 0.0   # son inişte, ikmalden önce kalan enerji (puan için)

var _ammo: Dictionary = {}   # mühimmat_id -> kalan adet
var _move_speed := 0.0
var _wind_to := Vector2.ZERO   # rüzgarın estiği yön × rüzgar hızı
var _wind_effect := 0.0
var _wind_min_factor := 1.0
var _energy_per_second := 0.0
var _loadout: Dictionary = {}   # hazırlıkta seçilen yükleme; üste ikmal buna tamamlar
var _used: Dictionary = {}   # mühimmat_id -> görev boyunca harcanan adet
var _ammo_prices: Dictionary = {}   # mühimmat_id -> kredi bedeli
var _ammo_budget := -1              # görevde mühimmata harcanabilecek kredi; -1 sınırsız
var _low_energy_threshold := 0.0
var _service_seconds := 0.0
var _service_left := 0.0
var phase: Phase = Phase.PARKED
var _turn_rate := 0.0          # radyan/sn
var _loiter_speed := 0.0
var _takeoff_distance := 0.0
var _approach_distance := 0.0
var _landing_speed := 0.0
var _slowdown_distance := 0.0
var _return_reserve := 0.0
var _runway_angle := 0.0       # pist yönü (rotation değeri; 0 = kuzey)
var _landing := false          # hedef üs: inişe gidiliyor
var _flight_time := 0.0        # henüz uçulmamış oyun süresi (sabit adım biriktirici)
var _base_position := Vector2.ZERO
var _base_radius := 1.0
var _world_rect := Rect2()
var _target := Vector2.ZERO
var _size := 0.0
var _shape: Dictionary = {}   # AircraftShapes: parçalar ve pervaneler
var _color := Color.WHITE
var _outline_color := Color.BLACK
var _selection_color := Color.YELLOW
var _target_color := Color.YELLOW
var _range_color := Color.CYAN
var _sensor_color := Color.YELLOW
var sensors: Dictionary = {}   # sis açma değerleri: scan_radius, camera_range, camera_angle_deg
var _munition_ranges: Dictionary = {}   # mühimmat_id -> menzil (yalnızca çizim için)


## Araç üssün (başlangıç noktasının) üzerinde başlar; üs yarıçapı içindeyken "üste" sayılır.
func setup(aircraft_data: Dictionary, start_position: Vector2, world_size: Vector2, base_radius := 1.0) -> void:
	aircraft_id = str(aircraft_data["id"])
	display_name = str(aircraft_data["display_name"])
	_move_speed = float(aircraft_data["game_stats"]["move_speed"])
	max_hp = int(aircraft_data["game_stats"]["hp"])
	hp = max_hp
	max_energy = float(aircraft_data["game_stats"]["energy"])
	energy = max_energy
	landing_energy = max_energy
	_energy_per_second = float(aircraft_data["game_stats"]["energy_per_second"])
	_low_energy_threshold = float(aircraft_data["game_stats"]["low_energy_threshold"])
	_service_seconds = float(aircraft_data["game_stats"]["service_seconds"])
	var flight: Dictionary = aircraft_data["flight"]
	_turn_rate = deg_to_rad(float(flight["turn_rate_deg"]))
	_loiter_speed = float(flight["loiter_speed"])
	_takeoff_distance = float(flight["takeoff_distance"])
	_approach_distance = float(flight["approach_distance"])
	_landing_speed = float(flight["landing_speed"])
	_slowdown_distance = float(flight["slowdown_distance"])
	_return_reserve = float(flight["return_reserve_energy"])
	_base_position = start_position
	phase = Phase.PARKED
	rotation = _runway_angle
	_base_radius = base_radius
	var visual: Dictionary = aircraft_data["visual"]
	_size = float(visual["size"])
	_shape = AircraftShapes.get_shape(str(visual["shape"]))
	_color = Color.html(visual["color"])
	_outline_color = Color.html(visual["outline_color"])
	_selection_color = Color.html(visual["selection_color"])
	_target_color = Color.html(visual["target_color"])
	_range_color = Color.html(visual["range_color"])
	_sensor_color = Color.html(visual["sensor_color"])
	sensors = aircraft_data["sensors"]
	_world_rect = Rect2(Vector2.ZERO, world_size)
	position = start_position
	queue_redraw()


## Görev başında hazırlıkta seçilen yüklemeyi alır: {mühimmat_id: adet}.
func set_loadout(loadout: Dictionary) -> void:
	_ammo = {}
	for munition_id in loadout:
		if int(loadout[munition_id]) > 0:
			_ammo[str(munition_id)] = int(loadout[munition_id])
	_loadout = _ammo.duplicate()
	_used = {}
	selected_munition_id = ""
	ammo_changed.emit()
	munition_selected.emit("")


func get_ammo(munition_id: String) -> int:
	return int(_ammo.get(munition_id, 0))


func get_ammo_ids() -> Array:
	return _ammo.keys()


## Mühimmat seçer (hedefe atış için). Mühimmat yoksa false döner; aynı mühimmatı tekrar seçmek seçimi kaldırmaz.
func select_munition(munition_id: String) -> bool:
	if get_ammo(munition_id) <= 0:
		return false
	selected_munition_id = munition_id
	munition_selected.emit(munition_id)
	queue_redraw()
	return true


## Bir mühimmat harcar. Seçili mühimmat biterse seçim kalkar.
func consume_ammo(munition_id: String) -> bool:
	if get_ammo(munition_id) <= 0:
		return false
	_ammo[munition_id] = get_ammo(munition_id) - 1
	_used[munition_id] = int(_used.get(munition_id, 0)) + 1
	if _ammo[munition_id] == 0 and selected_munition_id == munition_id:
		selected_munition_id = ""
		munition_selected.emit("")
	ammo_changed.emit()
	queue_redraw()
	return true


func get_move_speed() -> float:
	return _move_speed


## Rüzgar: from_deg rüzgarın geldiği pusula yönü. Arkadan esen rüzgar hızlandırır, karşıdan esen yavaşlatır.
func set_wind(wind_speed: float, from_deg: float, effect_per_unit: float, min_factor: float) -> void:
	_wind_to = -Vector2.UP.rotated(deg_to_rad(from_deg)) * wind_speed
	_wind_effect = effect_per_unit
	_wind_min_factor = min_factor


## Verilen uçuş yönünde yere göre hız (birim/sn). airspeed verilmezse seyir hızı.
func get_ground_speed(direction: Vector2, airspeed := -1.0) -> float:
	return (_move_speed if airspeed < 0.0 else airspeed) * maxf(_wind_min_factor, 1.0 + _wind_effect * _wind_to.dot(direction.normalized()))


## Rüzgarsız uçuş hızı: beklemede bekleme hızı; inişte son `slowdown_distance` birimde
## kalan yola orantılı olarak seyir hızından iniş hızına düşer; diğer hallerde seyir hızı.
func get_airspeed() -> float:
	if phase == Phase.LOITER:
		return _loiter_speed
	var remaining := get_landing_distance()
	if remaining < 0.0:
		return _move_speed
	return lerpf(_landing_speed, _move_speed, clampf(remaining / _slowdown_distance, 0.0, 1.0))


## Anlık yer hızı; yerde veya devre dışıyken 0. Beklemede en düşük (bekleme) hızı.
func get_current_speed() -> float:
	if is_disabled or not is_airborne():
		return 0.0
	return get_ground_speed(get_forward(), get_airspeed())


## Mevcut enerjiyle havada kalınabilecek oyun süresi (sn).
func get_endurance_seconds() -> float:
	return energy / _energy_per_second


## Burnun (kameranın) baktığı yön, dünya koordinatında.
func get_forward() -> Vector2:
	return Vector2.UP.rotated(rotation)


## Menzil halkaları için mühimmat menzillerini alır. Atış kuralı menzili katalogdan okur.
func set_munition_ranges(ranges: Dictionary) -> void:
	_munition_ranges = ranges
	queue_redraw()


## Çizilecek halkalar: araç seçiliyken eldeki her mühimmat için bir menzil; seçili mühimmatınki vurgulu.
func get_range_rings() -> Array:
	var rings: Array = []
	if not is_selected or is_disabled:
		return rings
	for munition_id in _ammo:
		if get_ammo(munition_id) > 0 and _munition_ranges.has(munition_id):
			rings.append({"id": munition_id, "radius": float(_munition_ranges[munition_id]),
				"active": munition_id == selected_munition_id})
	return rings


## Hangardan uçulan görevde mühimmat bütçesi: ikmal, ödenemeyecek mühimmatı yüklemez.
func set_ammo_budget(prices: Dictionary, budget: int) -> void:
	_ammo_prices = prices.duplicate()
	_ammo_budget = budget


## Görev boyunca harcanan mühimmat (ikmallerden bağımsız toplam).
func get_used_ammo() -> Dictionary:
	return _used.duplicate()


## Tıklamanın "araca isabet" sayılacağı dünya yarıçapı.
func get_pick_radius() -> float:
	return _size * 1.3


func select() -> void:
	if is_selected:
		return
	is_selected = true
	selected_changed.emit(true)
	queue_redraw()


func deselect() -> void:
	if not is_selected:
		return
	is_selected = false
	selected_changed.emit(false)
	queue_redraw()


## Hasar uygular (komut). Can 0 olunca araç devre dışı kalır, hareket durur.
func apply_damage(amount: int) -> void:
	if amount <= 0 or is_disabled:
		return
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		_disable("hp")
	queue_redraw()


## Pist yönü (pusula derecesi). Araç yerdeyken pist doğrultusunda durur.
func set_runway(heading_deg: float) -> void:
	_runway_angle = deg_to_rad(heading_deg)
	if phase == Phase.PARKED:
		rotation = _runway_angle


## Üste, yerde.
func is_docked() -> bool:
	return phase == Phase.PARKED


func get_base_position() -> Vector2:
	return _base_position


## Hedef harita içindeyse hareketi başlatır. Geçersiz hedefte, devre dışı veya üsse dönen araçta false döner.
func command_move(target: Vector2) -> bool:
	if is_disabled:
		move_blocked.emit("disabled")
		return false
	if state == State.RETURNING:
		move_blocked.emit("returning")
		return false
	if state == State.SERVICING:
		move_blocked.emit("servicing")
		return false
	if not _world_rect.has_point(target):
		move_rejected.emit(target)
		return false
	var to_base := target.distance_to(_base_position) <= _base_radius
	if phase == Phase.PARKED:
		if to_base:
			return false
		rotation = _runway_angle
		_flight_time = 0.0
		phase = Phase.TAKEOFF
	elif phase != Phase.TAKEOFF:
		phase = Phase.APPROACH if to_base else Phase.ENROUTE
	_landing = to_base
	_target = _base_position if to_base else target
	_set_state(State.MOVING)
	move_commanded.emit(_target)
	queue_redraw()
	return true


## Oyun zamanı adımıyla ilerler (GameClock adımı; kare süresi değil).
## Araç havadayken enerji zamanla sürekli azalır; dönüşe yetecek kadar kalınca otomatik üsse döner,
## 0 olunca devre dışı kalır. Üse inince ikmal `service_seconds` oyun zamanı sürer (KURALLAR §17).
func tick(game_delta: float) -> void:
	if state == State.SERVICING:
		_service_left -= game_delta
		if _service_left <= 0.000001:
			_finish_service()
		return
	if is_disabled or not is_airborne():
		return
	_flight_time += game_delta
	while _flight_time >= SUBSTEP_SECONDS - 0.000001 and not is_disabled and is_airborne():
		_flight_time -= SUBSTEP_SECONDS
		_fly(SUBSTEP_SECONDS)
	queue_redraw()


func is_airborne() -> bool:
	return phase != Phase.PARKED


## Görsel yükseklik payı (0 yerde, 1 seyirde): gölge için. Oyun kurallarında kullanılmaz.
func get_visual_lift() -> float:
	if is_disabled or not is_airborne():
		return 0.0
	if phase == Phase.TAKEOFF:
		return clampf(position.distance_to(_base_position) / _takeoff_distance, 0.0, 1.0)
	var remaining := get_landing_distance()
	return 1.0 if remaining < 0.0 else clampf(remaining / _slowdown_distance, 0.0, 1.0)


## Siluet parçaları, araç ölçeğinde ve yerel eksende.
func get_silhouette() -> Array:
	var scaled := Transform2D.IDENTITY.scaled(Vector2(_size, _size))
	return _shape["parts"].map(func(part): return scaled * part)


func _fly(dt: float) -> void:
	var speed := get_ground_speed(get_forward(), get_airspeed())
	var needed := dt * _energy_per_second
	if needed >= energy - 0.000001:   # enerji yetmiyor: yettiği yere kadar gider, düşer
		position += get_forward() * speed * (energy / _energy_per_second)
		_set_energy(0.0)
		_disable("energy")
		return
	match phase:
		Phase.ENROUTE:
			_steer(_target, speed, dt)
		Phase.LOITER:
			rotation = wrapf(rotation + _turn_rate * dt, -PI, PI)
		Phase.APPROACH:
			if _is_lined_up():
				phase = Phase.FINAL
			else:
				_steer(get_approach_point(), speed, dt)
		Phase.FINAL:
			# Pist ekseni üzerinde, biraz ilerideki noktaya yönelir: eksene yumuşakça oturur.
			var along := (position - _base_position).dot(_runway_direction())
			_steer(_base_position + _runway_direction() * (along + LINE_LOOKAHEAD), speed, dt)
	position += get_forward() * speed * dt
	_set_energy(energy - needed)
	match phase:
		Phase.TAKEOFF:
			if position.distance_to(_base_position) >= _takeoff_distance:
				phase = Phase.APPROACH if _landing else Phase.ENROUTE
		Phase.ENROUTE:
			if position.distance_to(_target) <= ARRIVE_RADIUS:
				phase = Phase.LOITER
				_set_state(State.READY)
		Phase.APPROACH:
			if position.distance_to(get_approach_point()) <= APPROACH_RADIUS:
				phase = Phase.FINAL
		Phase.FINAL:
			_try_land()
	if is_airborne():
		_check_low_energy()


## Sınırlı dönüş hızıyla noktaya yönelir. Nokta dönüş dairesinin içinde kalıyorsa önce düz uzaklaşır.
func _steer(point: Vector2, speed: float, dt: float) -> void:
	var difference := wrapf((point - position).angle() + PI / 2.0 - rotation, -PI, PI)
	var radius := speed / _turn_rate
	var turn_center := position + get_forward().rotated(signf(difference) * PI / 2.0) * radius
	if point.distance_to(turn_center) < radius * 0.98:
		return
	rotation = wrapf(rotation + clampf(difference, -_turn_rate * dt, _turn_rate * dt), -PI, PI)


func _runway_direction() -> Vector2:
	return Vector2.UP.rotated(_runway_angle)


## Son yaklaşmanın başladığı nokta: pist ekseni üzerinde, üsten geride.
func get_approach_point() -> Vector2:
	return _base_position - _runway_direction() * _approach_distance


func _heading_error() -> float:
	return absf(rad_to_deg(wrapf(rotation - _runway_angle, -PI, PI)))


## Zaten pist ekseninde ve doğru yöndeyse yaklaşma noktasına gitmeye gerek yoktur.
func _is_lined_up() -> bool:
	var offset := position - _base_position
	var along := offset.dot(_runway_direction())
	return along <= -_approach_distance * 0.5 and along >= -_approach_distance * 1.5 \
		and absf(offset.dot(_runway_direction().orthogonal())) <= LANDING_OFFSET and _heading_error() <= LANDING_ANGLE


## Üs hizasına gelince eksende ve doğru yöndeyse iner; değilse pas geçip yeniden dener.
func _try_land() -> void:
	var offset := position - _base_position
	if offset.dot(_runway_direction()) < 0.0:
		return
	if absf(offset.dot(_runway_direction().orthogonal())) > LANDING_OFFSET or _heading_error() > LANDING_ANGLE:
		phase = Phase.APPROACH
		return
	position = _base_position
	rotation = _runway_angle
	phase = Phase.PARKED
	_landing = false
	_set_state(State.READY)
	_start_service()


## İniş rotasında teker koymaya kalan tahmini yol (yaklaşma + dönüş payı); inişte değilse -1.
func get_landing_distance() -> float:
	var turn_radius := _move_speed / _turn_rate
	if phase == Phase.APPROACH:
		return position.distance_to(get_approach_point()) + _approach_distance + PI * turn_radius
	if phase == Phase.FINAL:
		return position.distance_to(_base_position) + deg_to_rad(_heading_error()) * turn_radius
	return -1.0


## İkmalin kalan süresi (oyun saniyesi); ikmal yoksa 0.
func get_service_remaining() -> float:
	return maxf(0.0, _service_left) if state == State.SERVICING else 0.0


## İkmal süresince araç hareket edemez ve atış yapamaz.
func _start_service() -> void:
	landing_energy = energy
	_service_left = _service_seconds
	_set_state(State.SERVICING)
	service_started.emit(_service_seconds)
	if _service_seconds <= 0.0:
		_finish_service()


## İkmal sonu: enerji dolar, mühimmat hazırlıkta seçilen yüklemeye tamamlanır. Can onarılmaz.
func _finish_service() -> void:
	_set_state(State.READY)
	_set_energy(max_energy)
	var short := _reload_ammo()
	ammo_changed.emit()
	serviced.emit()
	if short:
		ammo_shortage.emit()
	queue_redraw()


## Mühimmatı hazırlıktaki yüklemeye tamamlar. Bütçe, harcananlar düşüldükten sonra yetmiyorsa eksik yükler
## (bedelsiz mühimmat her zaman tam yüklenir). Eksik kaldıysa true döner.
func _reload_ammo() -> bool:
	_ammo = _loadout.duplicate()
	if _ammo_budget < 0:
		return false
	var left := _ammo_budget
	for munition_id in _used:
		left -= int(_used[munition_id]) * int(_ammo_prices.get(munition_id, 0))
	var short := false
	for munition_id in _ammo:
		var price := int(_ammo_prices.get(munition_id, 0))
		if price <= 0:
			continue
		var count := mini(int(_ammo[munition_id]), maxi(0, left) / price)
		short = short or count < int(_ammo[munition_id])
		_ammo[munition_id] = count
		left -= count * price
	if selected_munition_id != "" and get_ammo(selected_munition_id) <= 0:
		selected_munition_id = ""
		munition_selected.emit("")
	return short


func _set_energy(value: float) -> void:
	energy = maxf(0.0, value)
	energy_changed.emit(energy, max_energy)


## Üsse inişle dönmek için gereken enerji tahmini: yaklaşma yolu + dönüş payı, karşı rüzgarla.
func get_return_energy() -> float:
	var path := position.distance_to(get_approach_point()) + _approach_distance + TAU * _move_speed / _turn_rate
	var wind_factor := maxf(_wind_min_factor, 1.0 - _wind_effect * _wind_to.length())
	# İnişteki yavaşlama bölümü daha uzun sürer (ortalama hız kadar).
	var slow_part := minf(path, _slowdown_distance)
	var seconds := (path - slow_part) / _move_speed + slow_part / ((_move_speed + _landing_speed) / 2.0)
	return seconds / wind_factor * _energy_per_second


## Otomatik dönüş eşiği: sabit alt sınır veya dönüş için gereken enerji + yedek (büyük olanı).
func get_return_threshold() -> float:
	return maxf(_low_energy_threshold, get_return_energy() + _return_reserve)


func _check_low_energy() -> void:
	if is_disabled or state == State.RETURNING or energy >= get_return_threshold():
		return
	_target = _base_position
	if not _landing and phase != Phase.TAKEOFF:
		phase = Phase.APPROACH
	_landing = true
	_set_state(State.RETURNING)
	returning_started.emit()


func _disable(reason: String) -> void:
	if is_disabled:
		return
	is_disabled = true
	disabled_reason = reason
	_set_state(State.DISABLED)
	disabled.emit()


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(new_state)


func _draw() -> void:
	var s := _size
	if is_selected and not is_disabled:
		_draw_sensors()
	for ring in get_range_rings():
		var alpha := 0.9 if ring["active"] else 0.3
		draw_arc(Vector2.ZERO, ring["radius"], 0.0, TAU, 96, Color(_range_color, alpha), 3.0 if ring["active"] else 1.5)
	if state == State.MOVING or state == State.RETURNING:
		var local_target := to_local(_target)
		draw_line(Vector2.ZERO, local_target, _target_color, 2.0)
		draw_arc(local_target, s * 0.4, 0.0, TAU, 24, _target_color, 3.0)
	_draw_body(s)
	if is_selected:
		draw_arc(Vector2.ZERO, get_pick_radius(), 0.0, TAU, 48, _selection_color, 3.0)


## Siluet: önce tüm parçaların dış çizgisi, sonra dolgular çizilir; parçalar tek gövde gibi görünür.
func _draw_body(s: float) -> void:
	var parts := get_silhouette()
	for part in parts:
		var outline: PackedVector2Array = part.duplicate()
		outline.append(part[0])
		draw_polyline(outline, _outline_color, 3.5)
	var fill := _color.lerp(Color(0.25, 0.25, 0.25), 0.7) if is_disabled else _color
	for part in parts:
		draw_colored_polygon(part, fill)
	for prop in _shape["props"]:
		var at: Vector2 = prop * s
		draw_line(at - Vector2(s * 0.22, 0), at + Vector2(s * 0.22, 0), _outline_color, 2.0)


## Kamera konisi (yerel eksende ileri = yukarı) ve çevresel tarama dairesi.
func _draw_sensors() -> void:
	var half := deg_to_rad(float(sensors["camera_angle_deg"])) / 2.0
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		var angle := lerpf(-half, half, i / 16.0)
		points.append(Vector2.UP.rotated(angle) * float(sensors["camera_range"]))
	draw_colored_polygon(points, Color(_sensor_color, 0.10))
	draw_arc(Vector2.ZERO, float(sensors["scan_radius"]), 0.0, TAU, 64, Color(_sensor_color, 0.35), 1.0)

