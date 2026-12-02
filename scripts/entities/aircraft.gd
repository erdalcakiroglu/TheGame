extends Node2D
## Hava aracı: seçilebilir, hareket komutu alır, mühimmat taşır. Durum geçişlerini yalnızca bu sınıf yapar.
## Şimdilik sprite yerine kodla çizilen basit bir şekil kullanılır (sprite_id sonraki aşamalarda).

enum State { READY, MOVING, DISABLED }

signal selected_changed(is_selected: bool)
signal state_changed(new_state: State)
signal move_rejected(target: Vector2)
signal ammo_changed
signal munition_selected(munition_id: String)
signal move_commanded(target: Vector2)
signal hp_changed(hp: int, max_hp: int)
signal disabled

var aircraft_id := ""
var display_name := ""
var state: State = State.READY
var is_selected := false
var weapon_range := 0.0
var selected_munition_id := ""
var max_hp := 0
var hp := 0
var is_disabled := false

var _ammo: Dictionary = {}   # mühimmat_id -> kalan adet
var _move_speed := 0.0
var _world_rect := Rect2()
var _target := Vector2.ZERO
var _size := 0.0
var _color := Color.WHITE
var _outline_color := Color.BLACK
var _selection_color := Color.YELLOW
var _target_color := Color.YELLOW


func setup(aircraft_data: Dictionary, start_position: Vector2, world_size: Vector2) -> void:
	aircraft_id = str(aircraft_data["id"])
	display_name = str(aircraft_data["display_name"])
	_move_speed = float(aircraft_data["game_stats"]["move_speed"])
	weapon_range = float(aircraft_data["game_stats"]["weapon_range"])
	max_hp = int(aircraft_data["game_stats"]["hp"])
	hp = max_hp
	var visual: Dictionary = aircraft_data["visual"]
	_size = float(visual["size"])
	_color = Color.html(visual["color"])
	_outline_color = Color.html(visual["outline_color"])
	_selection_color = Color.html(visual["selection_color"])
	_target_color = Color.html(visual["target_color"])
	_world_rect = Rect2(Vector2.ZERO, world_size)
	position = start_position
	queue_redraw()


## Görev başında hazırlıkta seçilen yüklemeyi alır: {mühimmat_id: adet}.
func set_loadout(loadout: Dictionary) -> void:
	_ammo = {}
	for munition_id in loadout:
		if int(loadout[munition_id]) > 0:
			_ammo[str(munition_id)] = int(loadout[munition_id])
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
	return true


## Bir mühimmat harcar. Seçili mühimmat biterse seçim kalkar.
func consume_ammo(munition_id: String) -> bool:
	if get_ammo(munition_id) <= 0:
		return false
	_ammo[munition_id] = get_ammo(munition_id) - 1
	if _ammo[munition_id] == 0 and selected_munition_id == munition_id:
		selected_munition_id = ""
		munition_selected.emit("")
	ammo_changed.emit()
	return true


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
		is_disabled = true
		_set_state(State.DISABLED)
		disabled.emit()
	queue_redraw()


## Hedef harita içindeyse hareketi başlatır. Geçersiz hedefte veya devre dışı araçta false döner.
func command_move(target: Vector2) -> bool:
	if is_disabled:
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
func tick(game_delta: float) -> void:
	if state != State.MOVING:
		return
	var step := _move_speed * game_delta
	var distance := position.distance_to(_target)
	if distance <= step:
		position = _target
		_set_state(State.READY)
	else:
		position += position.direction_to(_target) * step
	queue_redraw()


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(new_state)


func _draw() -> void:
	var s := _size
	if state == State.MOVING:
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
