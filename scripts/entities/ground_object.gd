extends Node2D
## Yer nesnesi (depo, komuta tesisi, radar): can ve hasar durumu tutar.
## Hasar durumu tam can yüzdesinden hesaplanır; eşikler ground_targets.json'dadır.
## Durumlar renk dışında da ayırt edilir: çatlak çizgisi sayısı artar, devre dışı iken çarpı çizilir.

signal hp_changed(hp: int, max_hp: int)
signal state_changed(state_id: String)
signal disabled

## Harita yazıları yakınlaştırmadan bağımsız, ekranda hep bu boyutta çizilir.
const LABEL_FONT_SIZE := 15
const LABEL_OUTLINE_SIZE := 4

var instance_id := ""
var target_id := ""
var display_name := ""
var max_hp := 0
var hp := 0
var state_id := ""
var is_disabled := false

var _label_zoom := 1.0   # yazılar son çizildiğinde kameranın yakınlaştırması
var _states: Array = []
var _state_index := 0
var _shape := ""
var _size := 0.0
var _color := Color.WHITE
var _outline_color := Color.BLACK


func setup(spawn_id: String, target_data: Dictionary, world_position: Vector2) -> void:
	instance_id = spawn_id
	target_id = str(target_data["id"])
	display_name = str(target_data["display_name"])
	max_hp = int(target_data["max_hp"])
	hp = max_hp
	_states = target_data["visual_states"]
	var visual: Dictionary = target_data["visual"]
	_shape = str(visual["shape"])
	_size = float(visual["size"])
	_color = Color.html(visual["color"])
	_outline_color = Color.html(visual["outline_color"])
	position = world_position
	_state_index = _compute_state_index()
	state_id = str(_states[_state_index]["id"])
	queue_redraw()


## Yakınlaştırma değişince yazılar yeniden ölçeklensin diye tekrar çizilir.
func _process(_delta: float) -> void:
	if not is_equal_approx(get_view_zoom(), _label_zoom):
		queue_redraw()


func get_view_zoom() -> float:
	return get_viewport().get_canvas_transform().get_scale().x


## 0 sağlam … 4 devre dışı.
func get_state_index() -> int:
	return _state_index


func get_shape() -> String:
	return _shape


func get_visual_size() -> float:
	return _size


func get_pick_radius() -> float:
	return _size * 1.2


func get_hp_percent() -> float:
	return 100.0 * float(hp) / float(max_hp)


## Hasar uygular (komut). Devre dışı nesne hasar almaz.
func apply_damage(amount: int) -> void:
	if amount <= 0 or is_disabled:
		return
	_set_hp(maxi(0, hp - amount))


## Can yeniler. Yalnızca test aracı kullanır; oyun kuralında onarım yoktur.
func repair(amount: int) -> void:
	if amount <= 0:
		return
	_set_hp(mini(max_hp, hp + amount))


func _set_hp(new_hp: int) -> void:
	if new_hp == hp:
		return
	hp = new_hp
	hp_changed.emit(hp, max_hp)
	var was_disabled := is_disabled
	is_disabled = hp <= 0
	var new_index := _compute_state_index()
	if new_index != _state_index:
		_state_index = new_index
		state_id = str(_states[_state_index]["id"])
		state_changed.emit(state_id)
	if is_disabled and not was_disabled:
		disabled.emit()
	queue_redraw()


func _compute_state_index() -> int:
	if hp <= 0:
		return _states.size() - 1
	# Can > 0 iken son durum (devre dışı) seçilemez; eşiğin altındaki en düşük durum "ağır hasarlı"dır.
	var percent := get_hp_percent()
	for i in _states.size() - 1:
		if percent >= float(_states[i]["min_hp_percent"]):
			return i
	return _states.size() - 2


func _draw() -> void:
	var s := _size
	var wear := float(_state_index) / float(_states.size() - 1)
	var fill := _color.lerp(Color(0.2, 0.2, 0.2), wear * 0.7)
	match _shape:
		"depot":
			var rect := Rect2(-s, -s * 0.7, s * 2.0, s * 1.4)
			draw_rect(rect, fill)
			draw_rect(rect, _outline_color, false, 2.0)
			draw_line(Vector2(-s, -s * 0.2), Vector2(s, -s * 0.2), _outline_color, 2.0)
		"command":
			var rect := Rect2(-s * 0.8, -s * 0.8, s * 1.6, s * 1.6)
			draw_rect(rect, fill)
			draw_rect(rect, _outline_color, false, 2.0)
			draw_line(Vector2(-s * 0.4, 0), Vector2(s * 0.4, 0), _outline_color, 4.0)
			draw_line(Vector2(0, -s * 0.4), Vector2(0, s * 0.4), _outline_color, 4.0)
		"air_defense":
			var base := Rect2(-s * 0.9, -s * 0.3, s * 1.8, s * 1.2)
			draw_rect(base, fill)
			draw_rect(base, _outline_color, false, 2.0)
			for i in 3:
				var x := -s * 0.55 + s * 0.55 * float(i)
				draw_line(Vector2(x, -s * 0.3), Vector2(x + s * 0.25, -s * 0.95), _outline_color, 5.0)
		"radar":
			draw_circle(Vector2.ZERO, s * 0.9, fill)
			draw_arc(Vector2.ZERO, s * 0.9, 0.0, TAU, 32, _outline_color, 2.0)
			draw_arc(Vector2.ZERO, s * 0.5, -PI * 0.75, -PI * 0.25, 12, _outline_color, 3.0)
			draw_line(Vector2.ZERO, Vector2(s * 0.5, -s * 0.5), _outline_color, 3.0)
	_draw_damage_marks(s)
	_draw_hp_bar(s)


## Hasar derecesi kadar çatlak çizgisi; devre dışı iken büyük çarpı.
func _draw_damage_marks(s: float) -> void:
	var cracks := _state_index
	if is_disabled:
		draw_line(Vector2(-s, -s), Vector2(s, s), Color.BLACK, 5.0)
		draw_line(Vector2(-s, s), Vector2(s, -s), Color.BLACK, 5.0)
		return
	for i in cracks:
		var x := -s * 0.6 + s * 0.4 * float(i)
		draw_polyline(PackedVector2Array([
			Vector2(x, -s * 0.5), Vector2(x + s * 0.12, -s * 0.1),
			Vector2(x - s * 0.08, s * 0.2), Vector2(x + s * 0.1, s * 0.5)]), Color.BLACK, 2.5)


func _draw_hp_bar(s: float) -> void:
	var width := s * 2.0
	var top_left := Vector2(-s, -s * 1.3)
	var fraction := clampf(get_hp_percent() / 100.0, 0.0, 1.0)
	draw_rect(Rect2(top_left, Vector2(width, 7.0)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(top_left, Vector2(width * fraction, 7.0)), Color.RED.lerp(Color.LIME_GREEN, fraction))
	_draw_centered_text("%s %d/%d" % [display_name, hp, max_hp], 15.0, Color.WHITE)


## Yazıyı nesnenin altında ortalar; genişlik sınırlanmaz, uzun adlar kesilmez.
## `screen_y` nesnenin alt kenarından ekran pikseli cinsinden uzaklıktır; yazı koyu dış çizgiyle okunur.
func _draw_centered_text(text: String, screen_y: float, color: Color, font_size := LABEL_FONT_SIZE) -> void:
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(-text_width / 2.0, screen_y)
	_label_zoom = get_view_zoom() if is_inside_tree() else 1.0
	draw_set_transform(Vector2(0.0, _size * 1.3), 0.0, Vector2.ONE / _label_zoom)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, LABEL_OUTLINE_SIZE, Color(0, 0, 0, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	draw_set_transform(Vector2.ZERO)
