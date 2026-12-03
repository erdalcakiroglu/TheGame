extends Node2D
## Hava aracı: seçilebilir, hareket komutu alır, mühimmat taşır. Durum geçişlerini yalnızca bu sınıf yapar.
## Şimdilik sprite yerine kodla çizilen basit bir şekil kullanılır (sprite_id sonraki aşamalarda).

enum State { READY, MOVING, RETURNING, DISABLED, SERVICING }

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
var _low_energy_threshold := 0.0
var _service_seconds := 0.0
var _service_left := 0.0
var _base_position := Vector2.ZERO
var _base_radius := 1.0
var _world_rect := Rect2()
var _target := Vector2.ZERO
var _size := 0.0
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
	_base_position = start_position
	_base_radius = base_radius
	var visual: Dictionary = aircraft_data["visual"]
	_size = float(visual["size"])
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


## Verilen uçuş yönünde yere göre hız (birim/sn).
func get_ground_speed(direction: Vector2) -> float:
	return _move_speed * maxf(_wind_min_factor, 1.0 + _wind_effect * _wind_to.dot(direction.normalized()))


## Hareket halindeyken anlık yer hızı; dururken 0.
func get_current_speed() -> float:
	if state != State.MOVING and state != State.RETURNING:
		return 0.0
	return get_ground_speed(position.direction_to(_target))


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


func is_docked() -> bool:
	return position.distance_to(_base_position) <= _base_radius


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
	if position.distance_to(target) < 1.0:
		return false
	_target = target
	rotation = (target - position).angle() + PI / 2.0
	_set_state(State.MOVING)
	move_commanded.emit(target)
	queue_redraw()
	return true


## Oyun zamanı adımıyla ilerler (GameClock adımı; kare süresi değil).
## Araç havadayken (hareket ederken veya üs dışında beklerken) enerji zamanla sürekli azalır.
## Enerji eşiğin altına inince araç otomatik üsse döner, 0 olunca devre dışı kalır.
## Uçuş üste bitince ikmal başlar ve `service_seconds` oyun zamanı sürer (KURALLAR §17).
func tick(game_delta: float) -> void:
	if state == State.SERVICING:
		_service_left -= game_delta
		if _service_left <= 0.000001:
			_finish_service()
		return
	if is_disabled or not is_airborne():
		return
	var moving := state == State.MOVING or state == State.RETURNING
	var duration := game_delta
	var speed := get_ground_speed(position.direction_to(_target)) if moving else 0.0
	# Bu adımda üsse iniyorsa yalnızca iniş anına kadar enerji harcanır.
	if moving and _target.distance_to(_base_position) <= _base_radius:
		duration = minf(game_delta, position.distance_to(_target) / speed)
	var needed := duration * _energy_per_second
	if needed >= energy:   # enerji yetmiyor: yettiği yere kadar gider, düşer
		if moving:
			position = position.move_toward(_target, speed * energy / _energy_per_second)
		_set_energy(0.0)
		_disable("energy")
		queue_redraw()
		return
	if moving:
		position = position.move_toward(_target, speed * game_delta)
	_set_energy(energy - needed)
	if moving and position.is_equal_approx(_target):
		position = _target
		_set_state(State.READY)
		if is_docked():
			_start_service()
	_check_low_energy()
	queue_redraw()


## Üs dışında veya hareket halindeyken araç havadadır.
func is_airborne() -> bool:
	return state == State.MOVING or state == State.RETURNING or not is_docked()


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
	_ammo = _loadout.duplicate()
	ammo_changed.emit()
	serviced.emit()
	queue_redraw()


func _set_energy(value: float) -> void:
	energy = maxf(0.0, value)
	energy_changed.emit(energy, max_energy)


func _check_low_energy() -> void:
	if energy < _low_energy_threshold and state != State.RETURNING and not is_disabled and not is_docked():
		_target = _base_position
		rotation = (_base_position - position).angle() + PI / 2.0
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
	var body := PackedVector2Array([
		Vector2(0, -s), Vector2(s * 0.15, -s * 0.3), Vector2(s * 0.9, -s * 0.1),
		Vector2(s * 0.9, s * 0.1), Vector2(s * 0.15, s * 0.2), Vector2(s * 0.35, s * 0.8),
		Vector2(0, s * 0.65), Vector2(-s * 0.35, s * 0.8), Vector2(-s * 0.15, s * 0.2),
		Vector2(-s * 0.9, s * 0.1), Vector2(-s * 0.9, -s * 0.1), Vector2(-s * 0.15, -s * 0.3),
	])
	draw_colored_polygon(body, _color.lerp(Color(0.25, 0.25, 0.25), 0.7) if is_disabled else _color)
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, _outline_color, 2.0)
	if is_selected:
		draw_arc(Vector2.ZERO, get_pick_radius(), 0.0, TAU, 48, _selection_color, 3.0)


## Kamera konisi (yerel eksende ileri = yukarı) ve çevresel tarama dairesi.
func _draw_sensors() -> void:
	var half := deg_to_rad(float(sensors["camera_angle_deg"])) / 2.0
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		var angle := lerpf(-half, half, i / 16.0)
		points.append(Vector2.UP.rotated(angle) * float(sensors["camera_range"]))
	draw_colored_polygon(points, Color(_sensor_color, 0.10))
	draw_arc(Vector2.ZERO, float(sensors["scan_radius"]), 0.0, TAU, 64, Color(_sensor_color, 0.35), 1.0)

