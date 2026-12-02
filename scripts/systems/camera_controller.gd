extends Camera2D
## Kamera: WASD/ok tuşları ve orta fare tuşu ile kaydırma (pan), fare tekerleği ile yakınlaştırma (zoom).
## Kamera harita sınırlarının dışına çıkmaz. Hareket gerçek süre (delta) ile ölçülür, kare hızından bağımsızdır.

var _world_size := Vector2.ZERO
var _pan_speed := 0.0
var _zoom_min := 0.0
var _zoom_max := 0.0
var _zoom_step := 1.0
var _dragging := false


func setup(world_size: Vector2, input_settings: Dictionary) -> void:
	_world_size = world_size
	_pan_speed = float(input_settings["pan_speed"])
	_zoom_min = float(input_settings["zoom_min"])
	_zoom_max = float(input_settings["zoom_max"])
	_zoom_step = float(input_settings["zoom_step"])
	limit_left = 0
	limit_top = 0
	limit_right = int(world_size.x)
	limit_bottom = int(world_size.y)
	zoom = Vector2.ONE * clampf(float(input_settings["zoom_start"]), _zoom_min, _zoom_max)
	position = world_size / 2.0
	_clamp_position()


func _process(delta: float) -> void:
	var dir := Input.get_vector(&"pan_left", &"pan_right", &"pan_up", &"pan_down")
	if dir != Vector2.ZERO:
		position += dir * _pan_speed * delta / zoom.x
		_clamp_position()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		_zoom_at_mouse(_zoom_step)
	elif event.is_action_pressed(&"zoom_out"):
		_zoom_at_mouse(1.0 / _zoom_step)
	elif event.is_action(&"pan_drag"):
		_dragging = event.is_pressed()
	elif event is InputEventMouseMotion and _dragging:
		position -= (event as InputEventMouseMotion).relative / zoom.x
		_clamp_position()


## Fare imlecinin altındaki dünya noktası yerinde kalacak şekilde yakınlaştırır.
func _zoom_at_mouse(factor: float) -> void:
	var new_zoom := clampf(zoom.x * factor, _zoom_min, _zoom_max)
	if is_equal_approx(new_zoom, zoom.x):
		return
	var viewport_center := get_viewport_rect().size / 2.0
	var offset := get_viewport().get_mouse_position() - viewport_center
	var world_point := position + offset / zoom.x
	zoom = Vector2.ONE * new_zoom
	position = world_point - offset / new_zoom
	_clamp_position()


func _clamp_position() -> void:
	var half_view := get_viewport_rect().size / (2.0 * zoom.x)
	position.x = _clamp_axis(position.x, half_view.x, _world_size.x)
	position.y = _clamp_axis(position.y, half_view.y, _world_size.y)


## Görünüm dünyadan büyükse kamerayı ortalar, değilse kenarlardan taşmasını engeller.
func _clamp_axis(value: float, half_view: float, world_extent: float) -> float:
	if half_view * 2.0 >= world_extent:
		return world_extent / 2.0
	return clampf(value, half_view, world_extent - half_view)
