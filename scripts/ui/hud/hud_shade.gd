extends Control
## Üst ve alt kenarda ekranın ortasına doğru kaybolan koyu geçiş (HUD 2.0, KURALLAR §184): göstergeler parlak
## gökyüzü, bulut ve kar üzerinde de okunur. Yalnızca çizer; HUD kökünün ilk çocuğudur, sinematik modda onunla gizlenir.

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	var dark := Color(HudStyle.SURFACE, HudStyle.SHADE_ALPHA)
	var clear := Color(HudStyle.SURFACE, 0.0)
	var top := float(HudStyle.px(HudStyle.SHADE_TOP))
	var bottom := float(HudStyle.px(HudStyle.SHADE_BOTTOM))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, top), Vector2(0, top)]),
		PackedColorArray([dark, dark, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - bottom), Vector2(size.x, size.y - bottom), size, Vector2(0, size.y)]),
		PackedColorArray([clear, clear, dark, dark]))
