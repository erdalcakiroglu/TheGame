extends SceneTree
## Geniş bekleme dairesi (KURALLAR §148) ve jet buhar bulutu.
const AircraftScene := preload("res://scenes/entities/aircraft.tscn")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	await process_frame
	var catalog = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	var narrow := _loiter_width(catalog, {})
	var wide := _loiter_width(catalog, catalog.settings["flight_feel"])
	_check("tıklanan noktada bekleme dairesi 3 kat geniş", wide > narrow * 2.7 and wide < narrow * 3.3, [narrow, wide])
	var settings: Dictionary = preload("res://scripts/view3d/view_settings.gd").read()
	var jet := _view(catalog, settings, "uav_valkyrie")
	var prop := _view(catalog, settings, "uav_tb2")
	for pair in [jet, prop]:
		pair[1].game_speed = 5.0
		_fly(pair[0], pair[1], 20)
	var vapor: Node3D = jet[1].vapor
	_check("jet 5x hızda buhar bulutu belirir", vapor.visible and vapor.strength == 1.0, [vapor.visible, vapor.strength])
	var size: Vector3 = vapor.get_child(0).mesh.get_aabb().size
	_check("bulut kanatları sarar ve basıktır", size.x > 5.0 and size.y < size.x * 0.5, size)
	_check("pervaneli uçakta bulut yok", not prop[1].vapor.visible, prop[1].vapor.strength)
	var glider := _view(catalog, settings, "uav_global_hawk")
	glider[1].game_speed = 5.0
	_fly(glider[0], glider[1], 20)
	_check("uzun ince kanatlı jette bulut yok", not glider[1].vapor.visible, glider[1].vapor.strength)
	for id in ["uav_anka3", "uav_kizilelma"]:   # kullanıcı kararı: ANKA-3 ve KIZILELMA'da bulut yok (§148)
		var bare := _view(catalog, settings, id)
		bare[1].game_speed = 5.0
		_fly(bare[0], bare[1], 20)
		_check("%s: 5x hızda da bulut yok" % id, bare[1].vapor.settings.is_empty() and not bare[1].vapor.visible, bare[1].vapor.strength)
	jet[1].game_speed = 2.0
	_fly(jet[0], jet[1], 40)
	_check("5x altında bulut söner", not vapor.visible and vapor.strength == 0.0, vapor.strength)
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed else 0)


func _aircraft(catalog: RefCounted, id: String, feel: Dictionary) -> Node2D:
	var a: Node2D = AircraftScene.instantiate()
	a.set_flight_feel(feel)
	a.setup(catalog.get_aircraft(id), Vector2(1000, 1000), Vector2(6000, 6000))
	a.set_runway(90.0)
	return a


## Hedefe vardıktan sonra çizilen dairede en uzak iki nokta arası.
func _loiter_width(catalog: RefCounted, feel: Dictionary) -> float:
	var a := _aircraft(catalog, "uav_tb2", feel)
	a.command_move(Vector2(3000, 1000))
	for i in 2000:
		a.tick(0.1)
		if a.phase == a.Phase.LOITER:
			break
	var points: Array = []
	for i in 400:
		a.tick(0.1)
		points.append(a.position)
	var width := 0.0
	for p: Vector2 in points:
		width = maxf(width, p.distance_to(points[0]))
	a.free()
	return width


func _view(catalog: RefCounted, settings: Dictionary, id: String) -> Array:
	var a := _aircraft(catalog, id, {})
	root.add_child(a)
	var view := AircraftView.new()
	view.motion = settings["aircraft_motion"]
	view.vapor_settings = settings["jet_vapor"]
	root.add_child(view)
	view.setup(a, id, id, float(settings["model_scale"]))
	a.command_move(Vector2(5000, 1000))
	for i in 100:
		a.tick(0.1)
	return [a, view]


func _fly(a: Node2D, view: Node3D, frames: int) -> void:
	for i in frames:
		a.tick(0.1)
		view.update(100.0, 0.1)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
