extends Control
## Fareyle yönlendirme göstergesi: basılan yerde daire, çekilen noktaya çizgi. Yalnızca görünümdür.

var radius := 140.0

var _origin := Vector2.ZERO
var _point := Vector2.ZERO


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_stick(origin: Vector2, point: Vector2) -> void:
	_origin = origin
	_point = origin + (point - origin).limit_length(radius)
	visible = true
	queue_redraw()


func _draw() -> void:
	var color := Color(0.45, 0.95, 0.8, 0.8)
	draw_arc(_origin, radius, 0.0, TAU, 64, Color(color, 0.3), 2.0, true)
	draw_circle(_origin, 5.0, Color(color, 0.6))
	draw_line(_origin, _point, color, 3.0, true)
	draw_circle(_point, 11.0, color)
