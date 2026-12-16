extends SceneTree
const Terrain := preload("res://scripts/view3d/terrain_model.gd")
const Settings := preload("res://scripts/view3d/view_settings.gd")


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json")).maps[0]
	data.id = "ridge_fixture"
	data.visual.islands = [{"position": [1024, 1024], "radius": 980}]
	data.visual.rivers = []
	data.visual.ridges = [{"points": [[512, 800], [1536, 800]], "size_range": [80, 80]}]
	var settings := Settings.read()
	settings.cell_size = 8
	var terrain := Terrain.new()
	terrain.build(data, settings)
	var segments := terrain._ridge_segments(settings)
	if segments.is_empty() or not segments[0].has("pass"):
		quit(1)
		return
	var pass_at: Vector2 = segments[0]["pass"]
	var axis: Vector2 = segments[0].axis
	var offset := axis * float(segments[0].span)
	var saddle := terrain.get_height(pass_at)
	var left := terrain.get_height(pass_at - offset)
	var right := terrain.get_height(pass_at + offset)
	print("Sol sırt / geçit / sağ sırt ", Vector3(left, saddle, right))
	var ok := saddle + 10.0 < minf(left, right)
	ok = ok and is_equal_approx(terrain.get_height(terrain.base_position), float(settings.base_flat_height))
	var heights := terrain.heights.duplicate()
	terrain.build(data, settings)
	ok = ok and terrain.heights == heights
	quit(0 if ok else 1)
