extends Control
## Hedef işaretleri (KURALLAR §57, §121): keşfedilmiş her yer hedefinin üstünde türünü gösteren küçük bir simge,
## saldırılan hedefin çevresinde köşeli nişangah. Arazinin önüne çizilir: hedef dağın ya da ağaçların
## arkasında kalsa da yeri görünür. Saldırılan hedef ekran dışındaysa kenarda yönünü gösteren ok çıkar.
## Yalnızca gösterir; oyun durumunu okumaz, sahne her karede show_targets ile bildirir.

const MARK := Color(1.0, 0.82, 0.3, 0.95)
const ATTACK := Color(1.0, 0.35, 0.25, 1.0)
const SHADOW := Color(0.0, 0.0, 0.0, 0.6)
const EDGE := 36.0   # ekran kenarındaki okun kenardan uzaklığı

var _camera: Camera3D
var _targets: Array = []   # her öğe: {point, attack, size, state} ve işaretliyse {at: Vector2, icon, hover, text}
var _settings: Dictionary = {"size": 7.0, "hover_scale": 1.0, "lift": 26.0}


## settings: data/view3d.json › target_marks
func setup(camera: Camera3D, settings: Dictionary = {}) -> void:
	_camera = camera
	_settings.merge(settings, true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## point: hedefin dünyadaki nişan noktası; size: görsel yarı genişlik (nişangahın ekrandaki boyu için).
func show_targets(targets: Array) -> void:
	_targets = targets
	queue_redraw()


func get_shown() -> Array:
	return _targets


func _draw() -> void:
	if _camera == null:
		return
	var screen := get_viewport_rect().size
	for target in _targets:
		var point: Vector3 = target["point"]
		var behind := _camera.is_position_behind(point)
		var at := _camera.unproject_position(point)
		var inside := not behind and Rect2(Vector2.ZERO, screen).grow(-4.0).has_point(at)
		var state := str(target.get("state", ""))
		if target["attack"]:
			var tint := state_color(state, ATTACK)
			if inside:
				_brackets(at, _screen_size(point, float(target["size"])), tint)
			else:
				_edge_arrow(at, behind, screen, tint)
		elif inside:
			_mark(at, target.get("at", at + Vector2(0, -float(_settings["lift"]))), str(target.get("icon", "diamond")),
				bool(target.get("hover", false)), str(target.get("text", "")), state_color(state, MARK))


## Atış durumunun rengi (KURALLAR §169; data/view3d.json › target_marks.state_colors): yeşil atılabilir,
## kırmızı menzil dışı, sarı menzilde ama engelli. Durum bildirilmemişse `fallback`.
func state_color(state: String, fallback: Color) -> Color:
	var colors: Dictionary = _settings.get("state_colors", {})
	return Color(str(colors[state])) if colors.has(state) else fallback


## Hedefin ekrandaki yarı boyu (uzaktayken de en az 16 piksel).
func _screen_size(point: Vector3, size: float) -> float:
	var side := _camera.unproject_position(point + _camera.global_basis.x * size)
	return clampf(side.distance_to(_camera.unproject_position(point)), 16.0, 90.0)


## Simgenin köşeleri, birim boyda (yarıçap 1). "circle" ayrı çizilir.
static func icon_points(icon: String) -> PackedVector2Array:
	match icon:
		"triangle":
			return PackedVector2Array([Vector2(0, -1.1), Vector2(1, 0.8), Vector2(-1, 0.8)])
		"square":
			return PackedVector2Array([Vector2(-0.85, -0.85), Vector2(0.85, -0.85), Vector2(0.85, 0.85), Vector2(-0.85, 0.85)])
		"bar":
			return PackedVector2Array([Vector2(-1.3, -0.45), Vector2(1.3, -0.45), Vector2(1.3, 0.45), Vector2(-1.3, 0.45)])
		"boat":
			return PackedVector2Array([Vector2(-1.3, -0.4), Vector2(0.7, -0.4), Vector2(1.3, 0.1), Vector2(0.7, 0.6), Vector2(-1.3, 0.6)])
		"circle":
			var ring := PackedVector2Array()
			for step in 12:
				ring.append(Vector2.from_angle(TAU * step / 12.0) * 0.95)
			return ring
	return PackedVector2Array([Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)])


## at: hedefin ekrandaki yeri; place: işaretin yeri (kümede yana açılmış olabilir, ince çizgi hedefe bağlar).
func _mark(at: Vector2, place: Vector2, icon: String, hover: bool, text: String, color := MARK) -> void:
	var radius := float(_settings["size"]) * (float(_settings["hover_scale"]) if hover else 1.0)
	var points := PackedVector2Array()
	for corner in icon_points(icon):
		points.append(place + corner * radius)
	points.append(points[0])
	draw_line(place + (at - place).normalized() * (radius + 1.0), at, Color(color, 0.9 if hover else 0.5), 1.5 if hover else 1.0, true)
	if hover:
		draw_colored_polygon(points.slice(0, points.size() - 1), Color(color, 0.35))
		draw_circle(at, 3.0, color)
	draw_polyline(points, SHADOW, 4.0, true)
	draw_polyline(points, color, 2.0, true)
	if text != "":
		var font := ThemeDB.fallback_font
		var corner := place + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x / 2.0, -radius - 8.0)
		draw_string_outline(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, SHADOW)
		draw_string(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


func _brackets(at: Vector2, half: float, color := ATTACK) -> void:
	var leg := maxf(7.0, half * 0.45)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip: Vector2 = at + corner * half
		var lines := PackedVector2Array([tip - Vector2(corner.x * leg, 0), tip, tip - Vector2(0, corner.y * leg)])
		draw_polyline(lines, SHADOW, 5.0, true)
		draw_polyline(lines, color, 2.5, true)
	draw_circle(at, 2.5, color)


func _edge_arrow(at: Vector2, behind: bool, screen: Vector2, color := ATTACK) -> void:
	var center := screen / 2.0
	var direction := at - center
	if behind:   # kameranın arkasındaki nokta ters izdüşer
		direction = -direction
	if direction.length() < 1.0:
		direction = Vector2.DOWN
	direction = direction.normalized()
	var box := Rect2(Vector2.ZERO, screen).grow(-EDGE)
	# Merkezden yöne doğru, ekran kenarının biraz içindeki nokta
	var scale_x := (box.size.x / 2.0) / maxf(0.001, absf(direction.x))
	var scale_y := (box.size.y / 2.0) / maxf(0.001, absf(direction.y))
	var tip := center + direction * minf(scale_x, scale_y)
	var side := direction.orthogonal() * 10.0
	var points := PackedVector2Array([tip + direction * 12.0, tip + side, tip - side, tip + direction * 12.0])
	draw_colored_polygon(points, color)
	draw_polyline(points, SHADOW, 2.0, true)
