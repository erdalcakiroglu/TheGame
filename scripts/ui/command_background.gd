extends Control
## Menü ekranlarının zemini: koyu harita masası, ızgara ve radar halkaları. Yalnızca çizer.

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const BASE := Color(0.025, 0.06, 0.08)
const GRID_STEP := 40.0
const RING_STEP := 130.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BASE)
	var minor := Color(UiTheme.ACCENT, 0.05)
	var major := Color(UiTheme.ACCENT, 0.11)
	for i in range(1, int(size.x / GRID_STEP) + 1):
		draw_line(Vector2(i * GRID_STEP, 0), Vector2(i * GRID_STEP, size.y), major if i % 4 == 0 else minor, 1.0)
	for i in range(1, int(size.y / GRID_STEP) + 1):
		draw_line(Vector2(0, i * GRID_STEP), Vector2(size.x, i * GRID_STEP), major if i % 4 == 0 else minor, 1.0)
	var center := size / 2.0
	for i in range(1, 7):
		draw_arc(center, RING_STEP * i, 0.0, TAU, 128, Color(UiTheme.ACCENT, 0.09), 1.5)
	draw_line(center - Vector2(size.x, 0), center + Vector2(size.x, 0), Color(UiTheme.ACCENT, 0.09), 1.0)
	draw_line(center - Vector2(0, size.y), center + Vector2(0, size.y), Color(UiTheme.ACCENT, 0.09), 1.0)
	# Süs amaçlı tarama dilimi
	var sweep := PackedVector2Array([center])
	for i in 9:
		sweep.append(center + Vector2.from_angle(-1.1 + 0.05 * i) * RING_STEP * 6.0)
	draw_colored_polygon(sweep, Color(UiTheme.ACCENT, 0.035))
