extends Node
## Fare girdisini komuta çevirir: sol tık seçer; sağ tık yer nesnesine ise atış, boşluğa ise hareket komutu verir.
## Yalnızca _unhandled_input kullanır; UI (Control) tıkı tüketirse buraya ulaşmaz.

## Sol tıkla bir nesne incelendi (null: bilgi paneli kapansın).
signal inspected(target: Node2D)

var _aircraft: Node2D
var _camera: Camera2D
var _ground_objects: Array = []
var _combat: RefCounted
var _min_pick_screen_radius := 0.0


func setup(aircraft: Node2D, camera: Camera2D, input_settings: Dictionary, ground_objects: Array, combat: RefCounted) -> void:
	_aircraft = aircraft
	_camera = camera
	_ground_objects = ground_objects
	_combat = combat
	_min_pick_screen_radius = float(input_settings["select_min_screen_radius"])


func _unhandled_input(event: InputEvent) -> void:
	if _aircraft == null:
		return
	if event.is_action_pressed(&"select"):
		var point := _camera.get_global_mouse_position()
		left_click(point)
	elif event.is_action_pressed(&"move_command"):
		if not _aircraft.is_selected:
			return
		var point := _camera.get_global_mouse_position()
		var target := _ground_object_at(point)
		if target != null:
			_combat.request_attack(_aircraft, target)
		else:
			_aircraft.command_move(point)


## Sol tık: araç → seçer; görünür nesne → bilgisini gösterir (araç seçimi korunur); boşluk → seçimi kaldırır.
func left_click(point: Vector2) -> void:
	if _is_over(_aircraft, point):
		_aircraft.select()
		return
	var target := _ground_object_at(point)
	if target == null:
		_aircraft.deselect()
	inspected.emit(target)


## Uzaklaştırınca nesneler küçülür; seçimi kolay tutmak için ekranda en az N piksellik alan kullanılır.
func _is_over(node: Node2D, world_point: Vector2) -> bool:
	var radius := maxf(node.get_pick_radius(), _min_pick_screen_radius / _camera.zoom.x)
	return node.global_position.distance_to(world_point) <= radius


func _ground_object_at(world_point: Vector2) -> Node2D:
	for obj in _ground_objects:
		if obj.visible and _is_over(obj, world_point):
			return obj
	return null
