extends Control
## Hedef işaretleri (KURALLAR §57): keşfedilmiş her yer hedefinin üstünde küçük bir eşkenar dörtgen,
## saldırılan hedefin çevresinde köşeli nişangah. Arazinin önüne çizilir: hedef dağın ya da ağaçların
## arkasında kalsa da yeri görünür. Saldırılan hedef ekran dışındaysa kenarda yönünü gösteren ok çıkar.
## Yalnızca gösterir; oyun durumunu okumaz, sahne her karede show_targets ile bildirir.

const MARK := Color(1.0, 0.82, 0.3, 0.95)
const ATTACK := Color(1.0, 0.35, 0.25, 1.0)
const SHADOW := Color(0.0, 0.0, 0.0, 0.6)
const EDGE := 36.0   # ekran kenarındaki okun kenardan uzaklığı

var _camera: Camera3D
var _targets: Array = []   # her öğe: {point: Vector3, attack: bool, size: float}


func setup(camera: Camera3D) -> void:
	_camera = camera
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
		if target["attack"]:
			if inside:
				_brackets(at, _screen_size(point, float(target["size"])))
			else:
				_edge_arrow(at, behind, screen)
		elif inside:
			_diamond(at)


## Hedefin ekrandaki yarı boyu (uzaktayken de en az 16 piksel).
func _screen_size(point: Vector3, size: float) -> float:
	var side := _camera.unproject_position(point + _camera.global_basis.x * size)
	return clampf(side.distance_to(_camera.unproject_position(point)), 16.0, 90.0)


func _diamond(at: Vector2) -> void:
	var lift := at + Vector2(0, -26)   # yazının ve modelin üstünde kalır
	var points := PackedVector2Array([lift + Vector2(0, -7), lift + Vector2(7, 0), lift + Vector2(0, 7), lift + Vector2(-7, 0), lift + Vector2(0, -7)])
	draw_polyline(points, SHADOW, 4.0, true)
	draw_polyline(points, MARK, 2.0, true)
	draw_line(lift + Vector2(0, 8), at + Vector2(0, -4), Color(MARK, 0.5), 1.0, true)


func _brackets(at: Vector2, half: float) -> void:
	var leg := maxf(7.0, half * 0.45)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip: Vector2 = at + corner * half
		var lines := PackedVector2Array([tip - Vector2(corner.x * leg, 0), tip, tip - Vector2(0, corner.y * leg)])
		draw_polyline(lines, SHADOW, 5.0, true)
		draw_polyline(lines, ATTACK, 2.5, true)
	draw_circle(at, 2.5, ATTACK)


func _edge_arrow(at: Vector2, behind: bool, screen: Vector2) -> void:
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
	draw_colored_polygon(points, ATTACK)
	draw_polyline(points, SHADOW, 2.0, true)
