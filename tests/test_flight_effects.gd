extends SceneTree
## Geniş bekleme dairesi (KURALLAR §148) ve jet kanat ucu izi.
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
	var jet := _view(catalog, settings, "uav_anka3")
	var prop := _view(catalog, settings, "uav_01")
	for pair in [jet, prop]:
		pair[1].game_speed = 5.0
		_fly(pair[0], pair[1], 20)
	var trails: Node3D = jet[1].trails
	_check("jet 5x hızda kanat ucunda iz bırakır", trails.point_count() > 10, trails.point_count())
	_check("kanat uçları gövdenin iki yanında", jet[1].wingtips.size() == 2 and jet[1].wingtips[0].x < -1.0 and jet[1].wingtips[1].x > 1.0, jet[1].wingtips)
	_check("pervaneli uçakta iz yok", prop[1].trails.point_count() == 0, prop[1].trails.point_count())
	jet[1].game_speed = 2.0
	_fly(jet[0], jet[1], 40)
	_check("5x altında iz söner", trails.point_count() == 0, trails.point_count())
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
	var a := _aircraft(catalog, "uav_01", feel)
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
	view.trail_settings = settings["jet_trail"]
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
