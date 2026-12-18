extends Node3D
## Devriye gemilerinin görünümü: gövde, dümen suyu ve radar dönüşü. Konum, yön ve seyir durumu kuraldan
## (`scripts/systems/naval_patrol.gd`) okunur; bu dosya oyun durumunu değiştirmez.
const Models := preload("res://scripts/view3d/models.gd")

var patrol: RefCounted   # NavalPatrol
var _radars: Array[Node3D] = []
var _wakes: Array[MeshInstance3D] = []


func build(naval_patrol: RefCounted) -> void:
	patrol = naval_patrol


func register(view: Node3D, host: Node2D) -> Node3D:
	var frigate: bool = host.ship_class == "frigate"
	view.name = "Frigate" if frigate else "Corvette"
	add_child(view)
	if not frigate:
		view.scale = Vector3(0.78, 0.78, 0.7)
	var hull := Node3D.new()
	_build_ship(hull, frigate)
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://scripts/view3d/ship_wake.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 178)
	var wake := Models.part(view, plane, Vector3(0, 0.44, 56), foam)
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wakes.append(wake)
	return hull


func update(elapsed: float) -> void:
	for i in get_child_count():
		var ship: Node3D = get_child(i)
		var host: Node2D = ship.target
		var at: Vector2 = host.position
		var phase := elapsed * 0.95 + i
		var sunk: bool = host.is_disabled
		ship.position = Vector3(at.x, -7.0 if sunk else 0.13 * sin(phase), at.y)
		ship.rotation = Vector3(0.004 * sin(phase * 0.8), -PI / 2 - host.facing.angle(), 0.48 if sunk else 0.015 * cos(phase))
		var wake := _wakes[i]
		wake.visible = host.sailing
		if wake.visible:
			var foam := wake.material_override as ShaderMaterial
			foam.set_shader_parameter("phase", elapsed)
			foam.set_shader_parameter("speed", patrol.throttle(patrol.ships.find(host), elapsed))
		if not host.onboard_defense.is_disabled:
			_radars[i].rotation.y = elapsed * TAU / 4.0


# İki yatay kesit arasındaki yüzeyler. Burun yerel -Z yönündedir.
func _shell(ship: Node3D, lower: PackedVector3Array, upper: PackedVector3Array, side: Material, top: Material) -> void:
	var walls := SurfaceTool.new()
	var lid := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	lid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	for point in upper:
		center += point
	center /= upper.size()
	for i in upper.size():
		var j := (i + 1) % upper.size()
		for v in [upper[i], lower[i], upper[j], lower[i], lower[j], upper[j]]:
			walls.add_vertex(v)
		for v in [upper[i], upper[j], center]:
			lid.add_vertex(v)
	walls.generate_normals()
	lid.generate_normals()
	Models.part(ship, walls.commit(), Vector3.ZERO, side)
	Models.part(ship, lid.commit(), Vector3.ZERO, top)


func _block(ship: Node3D, at: Vector3, size: Vector3, taper: float, mat: Material, roof: Material) -> void:
	var bottom := PackedVector3Array()
	var upper := PackedVector3Array()
	for corner in [Vector2(-0.8, 1), Vector2(-1, 0.76), Vector2(-1, -0.7), Vector2(-0.62, -1),
			Vector2(0.62, -1), Vector2(1, -0.7), Vector2(1, 0.76), Vector2(0.8, 1)]:
		var p := Vector3(corner.x * size.x, 0, corner.y * size.z) * 0.5
		bottom.append(at + p)
		upper.append(at + p * taper + Vector3.UP * size.y)
	_shell(ship, bottom, upper, mat, roof)


func _build_ship(ship: Node3D, frigate: bool) -> void:
	var steel := Models.material(Color("899ba8" if frigate else "607b89"), 0.66, 0.18)
	var light := Models.material(Color("b5c2c9" if frigate else "96aeb6"))
	var deck := Models.material(Color("435461"))
	var dark := Models.material(Color("202f3b"))
	var glass := Models.material(Color("143346"), 0.2, 0.35)
	var white := Models.material(Color("e6e8d5"))
	var rim := PackedVector3Array()
	var keel := PackedVector3Array()
	for point in [Vector2(-7, 54), Vector2(-9, 45), Vector2(-10, 14), Vector2(-9, -25),
			Vector2(-6, -44), Vector2(0, -62), Vector2(6, -44), Vector2(9, -25),
			Vector2(10, 14), Vector2(9, 45), Vector2(7, 54)]:
		rim.append(Vector3(point.x, 5.2 + maxf(0, -point.y - 25) * 0.05, point.y))
		keel.append(Vector3(point.x * 0.74, -3, point.y * 0.94))
	_shell(ship, keel, rim, steel, deck)
	_block(ship, Vector3(0, 5.15, -9), Vector3(17, 5, 49 if frigate else 56), 0.85, steel, deck)
	_block(ship, Vector3(0, 10.15, -16), Vector3(14, 5, 23), 0.78, light, deck)
	_block(ship, Vector3(0, 15.15, -19), Vector3(12, 2.2, 10), 1.12, glass, light)
	_block(ship, Vector3(0, 17.35, -19), Vector3(14, 0.5, 12), 0.98, steel, deck)
	_block(ship, Vector3(0, 14.9, -10), Vector3(7, 12 if frigate else 8, 8), 0.36, steel, dark)
	var peak := 27.0 if frigate else 23.0
	var radar := Node3D.new()
	radar.name = "Radar"
	ship.add_child(radar)
	radar.position = Vector3(0, peak + 6.5, -10)
	_radars.append(radar)
	Models.part(radar, Models.box(Vector3(7, 2.2, 0.65)), Vector3.ZERO, light)
	Models.part(radar, Models.box(Vector3(6.7, 1.9, 0.12)), Vector3(0, 0, -0.35), dark)
	# Baş güvertedeki dikey fırlatma hücreleri.
	Models.part(ship, Models.box(Vector3(8, 1.2, 10)), Vector3(0, 6.1, -36), steel)
	for x in [-2.7, -0.9, 0.9, 2.7]:
		for z in [-39.2, -37.1, -35.0, -32.9]:
			Models.part(ship, Models.box(Vector3(1.55, 0.2, 1.8)), Vector3(x, 6.8, z), dark)
	Models.part(ship, Models.cylinder(0.13, 0.36, 7), Vector3(0, peak + 3, -10), dark)
	for h in [0, 3]:
		Models.part(ship, Models.box(Vector3(9 - h, 0.32, 0.6)), Vector3(0, peak + h, -10), dark)
	for z in ([1, 10] if frigate else [5]):
		_block(ship, Vector3(0, 10, z), Vector3(7, 6, 6), 0.72, steel, dark)
		_block(ship, Vector3(0, 16, z), Vector3(5.2, 1.3, 4.5), 0.95, dark, dark)
	if frigate:
		_block(ship, Vector3(0, 5.15, 23), Vector3(16, 8, 20), 0.83, steel, deck)
		Models.part(ship, Models.box(Vector3(10, 5.8, 0.45)), Vector3(0, 8.14, 32.65), dark, Vector3(-0.2, 0, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = 5.8
		ring.outer_radius = 6.2
		Models.part(ship, ring, Vector3(0, 5.35, 43), white)
		for x in [-1.6, 1.6]:
			Models.part(ship, Models.box(Vector3(0.5, 0.1, 5)), Vector3(x, 5.45, 43), white)
		Models.part(ship, Models.box(Vector3(3, 0.1, 0.5)), Vector3(0, 5.45, 43), white)
	else:
		_block(ship, Vector3(0, 5.15, 23), Vector3(13, 4, 18), 0.6, dark, deck)
		for x in [-5, 5]:
			Models.part(ship, Models.box(Vector3(0.45, 0.1, 17)), Vector3(x, 5.4, 42), white)
	for side in [-1, 1]:
		for z in range(-23, 12, 4):
			Models.part(ship, Models.box(Vector3(0.55, 0.85, 2)), Vector3(side * 7.7, 8.3, z), dark)
		Models.part(ship, Models.box(Vector3(0.25, 0.8, 12)), Vector3(side * 9.42, 3.2, 21), white)
