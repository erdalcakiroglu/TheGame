extends SceneTree
const Vegetation := preload("res://scripts/view3d/vegetation.gd")

class Probe:
	extends Vegetation
	var points := []

	func _commit(mesh: Mesh, places: Array, shades: Array, optional: bool, distance: float, shadows: bool, distant: Mesh, middle_mesh: Mesh = null) -> void:
		for pose: Transform3D in places:
			points.append(Vector2(pose.origin.x, pose.origin.z))
		super._commit(mesh, places, shades, optional, distance, shadows, distant, middle_mesh)


class Hills:
	extends RefCounted
	var size := 257
	var cell := 4.0
	var base_position := Vector2(512, 512)
	var flat := false

	func get_height(point: Vector2) -> float:
		if not Rect2(0, 0, 1024, 1024).has_point(point):
			return -35.0
		return 50.0 if flat else 150.0 + point.x * 0.42


func _sample(flat: bool) -> Array:
	var hills := Hills.new()
	hills.flat = flat
	var view := Probe.new()
	view._model = hills
	view._rng.seed = 53
	view._base_clear = 180.0
	view._mark(view._wet, Vector2(200, 200), 120)
	view._mark(view._cleared, Vector2(800, 800), 120)
	view._outcrops(1600.0)
	var points := view.points
	view.set_density(0.0)
	for node in view.get_children():
		assert(node.multimesh.visible_instance_count == 0)
	view.free()
	return points


func _init() -> void:
	var points := _sample(false)
	var valid := points.size() > 100 and points == _sample(false) and _sample(true).is_empty()
	for point: Vector2 in points:
		valid = valid and point.distance_to(Vector2(512, 512)) > 180.0
		valid = valid and point.distance_to(Vector2(200, 200)) > 114.0
		valid = valid and point.distance_to(Vector2(800, 800)) > 114.0
	print("Kaya dağılımı ", points.size(), " geçerli ", valid)
	quit(0 if valid else 1)
