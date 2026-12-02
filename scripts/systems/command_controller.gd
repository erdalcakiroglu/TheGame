extends Node
## Fare girdisini komuta çevirir: sol tık seçer, sağ tık hareket komutu verir.
## Yalnızca _unhandled_input kullanır; UI (Control) tıkı tüketirse buraya ulaşmaz.

var _aircraft: Node2D
var _camera: Camera2D
var _min_pick_screen_radius := 0.0


func setup(aircraft: Node2D, camera: Camera2D, input_settings: Dictionary) -> void:
	_aircraft = aircraft
	_camera = camera
	_min_pick_screen_radius = float(input_settings["select_min_screen_radius"])


func _unhandled_input(event: InputEvent) -> void:
	if _aircraft == null:
		return
	if event.is_action_pressed(&"select"):
		var point := _camera.get_global_mouse_position()
		if _is_over_aircraft(point):
			_aircraft.select()
		else:
			_aircraft.deselect()
	elif event.is_action_pressed(&"move_command"):
		if _aircraft.is_selected:
			_aircraft.command_move(_camera.get_global_mouse_position())


## Uzaklaştırınca araç küçülür; seçimi kolay tutmak için ekranda en az N piksellik alan kullanılır.
func _is_over_aircraft(world_point: Vector2) -> bool:
	var radius := maxf(_aircraft.get_pick_radius(), _min_pick_screen_radius / _camera.zoom.x)
	return _aircraft.global_position.distance_to(world_point) <= radius
