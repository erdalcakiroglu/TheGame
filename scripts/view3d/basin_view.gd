extends Node3D
const Models := preload("res://scripts/view3d/models.gd")
var route: RefCounted
var markers: Array = []
var rotors: Array = []
var _revision := -1
var stone := Models.material(Color("f3dfbb"))
var slate := Models.material(Color("344858"))
var clay := Models.material(Color("b55234"))


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	return Models.part(parent, Models.box(size), at, mat)


func _site(world: Node3D, at: Vector2, title: String) -> Node3D:
	var site := Node3D.new()
	site.name = title
	add_child(site)
	site.position = world.ground(at)
	return site


func build(world: Node3D, plan: RefCounted) -> void:
	route = plan
	var farm := _site(world, Vector2(3300, 7600), "Farm")
	for i in 5:
		_box(farm, Vector3(160, 2, 21), Vector3(0, 1, i * 24), Models.material(Color("b49b47") if i % 2 == 0 else Color("7f903b")))
	_box(farm, Vector3(46, 20, 30), Vector3(0, 9, -40), stone)
	for side in [-1, 1]:
		_box(farm, Vector3(51, 3, 19), Vector3(0, 23, -40 + side * 8), clay).rotation.x = side * 0.45
	for i in 3:
		var mill := _site(world, Vector2(2700 + i * 120, 3950 + i * 40), "Mill%d" % i)
		Models.part(mill, Models.cylinder(10, 16, 50), Vector3.UP * 22, stone)
		Models.part(mill, Models.cylinder(0, 14, 16), Vector3.UP * 55, clay)
		var rotor := Node3D.new()
		mill.add_child(rotor)
		rotor.position = Vector3(0, 40, 16)
		for n in 4:
			var angle := n * PI / 2
			_box(rotor, Vector3(7, 31, 2), Vector3(-sin(angle), cos(angle), 0) * 19, slate).rotation.z = angle
		rotors.append(rotor)
	var dome := _site(world, Vector2(8800, 3400), "Observatory")
	Models.part(dome, Models.cylinder(35, 39, 32), Vector3.UP * 13, slate)
	var roof := SphereMesh.new()
	roof.radius = 34
	roof.height = 68
	Models.part(dome, roof, Vector3.UP * 29, stone)
	_box(dome, Vector3(6, 5, 66), Vector3.UP * 58, slate)
	var city := _site(world, Vector2(9050, 8850), "ClockTower")
	_box(city, Vector3(24, 93, 24), Vector3.UP * 43, stone)
	Models.part(city, Models.cylinder(0, 22, 31, 4), Vector3.UP * 105, clay)
	for i in 4:
		var face := Node3D.new()
		city.add_child(face)
		face.rotation.y = i * PI / 2
		Models.part(face, Models.cylinder(9, 9, 1), Vector3(0, 75, 12), slate, Vector3(PI / 2, 0, 0))
		_box(face, Vector3(1, 7, 1), Vector3(0, 78, 13), stone)
		_box(face, Vector3(6, 1, 1), Vector3(3, 75, 13), stone)
	for i in 12:
		var house := _site(world, Vector2(9050, 8850) + Vector2.RIGHT.rotated(i * TAU / 12) * 122, "House%d" % i)
		var h := 23 + i % 4 * 8
		_box(house, Vector3(37, h + 6, 29), Vector3.UP * (h / 2.0 - 3), stone)
		_box(house, Vector3(39, 3, 31), Vector3.UP * h, clay if i % 2 else slate)
		for side in [-1, 1]:
			for column in 4:
				var x := column * 8 - 12
				_box(house, Vector3(4, 6, 1), Vector3(x, h - 9, side * 14.6), slate)
				_box(house, Vector3(4, 6, 1), Vector3(side * 18.6, h - 9, x), slate).rotation.y = PI / 2
			_box(house, Vector3(6, 12, 1), Vector3(0, 5, side * 14.6), clay)
		_box(house, Vector3(6, 6, 7), Vector3(8, h + 4, 5), slate)
	var ring := TorusMesh.new()
	ring.inner_radius = route.RADIUS - 5
	ring.outer_radius = route.RADIUS
	var mint := Models.material(Color("35f2cf"))
	mint.emission_enabled = true
	mint.emission = Color("198c88")
	for i in route.stops.size():
		var stop: Dictionary = route.stops[i]
		var marker := _site(world, stop.at, "Stop%d" % i)
		Models.part(marker, ring, Vector3.UP * 32, mint)
		if route.groups[stop.group].get("ordered", false):
			for side in [-1, 1]:
				_box(marker, Vector3(7, 95, 7), Vector3(side * 80, 43, 0), mint)
			_box(marker, Vector3(167, 7, 7), Vector3(0, 90, 0), mint)
		var label := Label3D.new()
		label.text = route.caption(stop)
		label.position.y = 140
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.pixel_size = 0.001
		label.font_size = 28
		label.modulate = Color("8cffe3")
		marker.add_child(label)
		markers.append(marker)
	update(0)


func update(elapsed: float) -> void:
	for rotor in rotors:
		rotor.rotation.z = elapsed * 0.43
	if _revision == route.revision:
		return
	_revision = route.revision
	for i in markers.size():
		markers[i].visible = route.available(route.stops[i]) and (route.capacity == 0 or route.cargo > 0)
