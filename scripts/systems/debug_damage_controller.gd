extends Node
## Test aracı (yalnızca debug sürümde): Ctrl + sol tık yer nesnesine hasar verir, Ctrl + sağ tık can yeniler.
## Ctrl'li tıklamayı tüketir; seçim ve hareket komutu üretmez. Ağaçta CommandController'dan sonra durmalıdır.

var _objects: Array = []
var _camera: Camera2D
var _amount := 0
var _min_screen_radius := 0.0


func setup(objects: Array, camera: Camera2D, debug_settings: Dictionary, min_screen_radius: float) -> void:
	_objects = objects
	_camera = camera
	_amount = int(debug_settings["damage_per_click"])
	_min_screen_radius = min_screen_radius


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or not click.ctrl_pressed:
		return
	if click.button_index != MOUSE_BUTTON_LEFT and click.button_index != MOUSE_BUTTON_RIGHT:
		return
	get_viewport().set_input_as_handled()
	var target := _object_at(_camera.get_global_mouse_position())
	if target == null:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		target.apply_damage(_amount)
	else:
		target.repair(_amount)


func _object_at(world_point: Vector2) -> Node2D:
	for obj in _objects:
		var radius := maxf(obj.get_pick_radius(), _min_screen_radius / _camera.zoom.x)
		if obj.global_position.distance_to(world_point) <= radius:
			return obj
	return null
