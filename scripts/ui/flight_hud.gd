extends Control
## İçeriden görünümün uçuş göstergesi: ufuk ve yunuslama çizgileri, burun işareti, yön şeridi,
## hız ve yükseklik kutuları. Yalnızca okur; hız ve yükseklik yazıları gösterge panelinden gelir.

const COLOR := Color(0.55, 1.0, 0.7, 0.9)
const SHADOW := Color(0.0, 0.0, 0.0, 0.55)
const Texts := preload("res://scripts/core/texts.gd")
const TAPE_Y := 66.0
const TAPE_HALF := 170.0
const TAPE_DEGREES := 50.0
const BOX_OFFSET := 230.0

var _camera: Camera3D
var _aircraft: Node2D
var _view: Node3D
var _panel: PanelContainer


func setup(camera: Camera3D, aircraft: Node2D, view: Node3D, instrument_panel: PanelContainer) -> void:
	_camera = camera
	_aircraft = aircraft
	_view = view
	_panel = instrument_panel
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func get_heading() -> int:
	return int(round(fposmod(rad_to_deg(_aircraft.rotation), 360.0))) % 360


func _draw() -> void:
	if _camera == null:
		return
	_draw_horizon()
	_draw_nose()
	_draw_heading()
	var middle := size / 2.0
	_draw_box(middle + Vector2(-BOX_OFFSET, 0), _panel.get_value_text("speed"))
	_draw_box(middle + Vector2(BOX_OFFSET, 0), _panel.get_value_text("altitude"))


## Çizgiler gerçek ufka oturur: kameradan verilen yükseliş açısındaki uzak noktalar ekrana yansıtılır.
func _draw_horizon() -> void:
	var flat := -_camera.global_basis.z
	flat.y = 0.0
	if flat.length() < 0.01:
		return
	flat = flat.normalized()
	var side := flat.cross(Vector3.UP).normalized()
	for degrees in [-20, -10, 0, 10, 20]:
		var angle := deg_to_rad(float(degrees))
		var direction := flat * cos(angle) + Vector3.UP * sin(angle)
		var inner := 0.07 if degrees == 0 else 0.05
		var outer := 0.24 if degrees == 0 else 0.11
		for sign_x: float in [-1.0, 1.0]:
			var from: Vector3 = _camera.global_position + (direction + side * inner * sign_x) * 1000.0
			var to: Vector3 = _camera.global_position + (direction + side * outer * sign_x) * 1000.0
			if _camera.is_position_behind(from) or _camera.is_position_behind(to):
				continue
			var a := _camera.unproject_position(from)
			var b := _camera.unproject_position(to)
			if a.y < TAPE_Y + 30.0 or a.y > size.y - 70.0:
				continue
			_line(a, b, 2.0 if degrees == 0 else 1.2)
			if degrees != 0:
				_text(b + Vector2(-8 if sign_x > 0.0 else -22, -4), str(degrees), 13)


## Burnun baktığı nokta.
func _draw_nose() -> void:
	var ahead := _camera.global_position - _view.global_basis.z * 1000.0
	if _camera.is_position_behind(ahead):
		return
	var at := _camera.unproject_position(ahead)
	var points := [Vector2(-28, 0), Vector2(-10, 0), Vector2(-5, 7), Vector2(0, 0), Vector2(5, 7), Vector2(10, 0), Vector2(28, 0)]
	for i in points.size() - 1:
		_line(at + points[i], at + points[i + 1], 2.0)


func _draw_heading() -> void:
	var heading := get_heading()
	var center := Vector2(size.x / 2.0, TAPE_Y)
	_line(center + Vector2(-TAPE_HALF, 0), center + Vector2(TAPE_HALF, 0), 1.2)
	var first := int(floor((heading - TAPE_DEGREES) / 10.0)) * 10
	for mark in range(first, heading + int(TAPE_DEGREES) + 10, 10):
		var offset := float(mark - heading)
		if absf(offset) > TAPE_DEGREES:
			continue
		var x := center.x + offset / TAPE_DEGREES * TAPE_HALF
		var value := posmod(mark, 360)
		_line(Vector2(x, TAPE_Y), Vector2(x, TAPE_Y - (9.0 if value % 30 == 0 else 5.0)), 1.2)
		if value % 30 == 0:
			var label: String = Texts.compass(value) if int(value) % 90 == 0 else str(value)
			_text(Vector2(x - 4.0 * label.length(), TAPE_Y - 12.0), label, 13)
	_line(center + Vector2(0, 3), center + Vector2(-6, 12), 2.0)
	_line(center + Vector2(0, 3), center + Vector2(6, 12), 2.0)
	_text(center + Vector2(-16, 30), "%03d°" % heading, 15)


func _draw_box(at: Vector2, value: String) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20.0
	var box := Rect2(at - Vector2(width / 2.0, 15), Vector2(width, 30))
	draw_rect(box, Color(0.0, 0.05, 0.05, 0.4))
	draw_rect(box, COLOR, false, 1.2)
	_text(box.position + Vector2(10, 21), value, 18)


func _line(from: Vector2, to: Vector2, width: float) -> void:
	draw_line(from + Vector2.ONE, to + Vector2.ONE, SHADOW, width + 1.0, true)
	draw_line(from, to, COLOR, width, true)


func _text(at: Vector2, value: String, font_size: int) -> void:
	var font := get_theme_default_font()
	draw_string(font, at + Vector2.ONE, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, SHADOW)
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR)
