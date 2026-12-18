extends Node3D
## Rota görevlerinin (Turna Havzası) durak işaretleri. Haritada sivil yapı kurulmaz (AGENTS.md).
const Models := preload("res://scripts/view3d/models.gd")
var route: RefCounted
var markers: Array = []
var _revision := -1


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


func update(_elapsed: float) -> void:
	if _revision == route.revision:
		return
	_revision = route.revision
	for i in markers.size():
		markers[i].visible = route.available(route.stops[i]) and (route.capacity == 0 or route.cargo > 0)

