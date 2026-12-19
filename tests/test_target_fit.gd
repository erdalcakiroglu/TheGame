extends SceneTree
## Büyütülen üs yapıları komşularına girmez; yeri olan 4 katta kalır (KURALLAR §124).

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://fit_save.json"
	load("res://scripts/core/options_service.gd").path = "user://fit_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://fit_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://fit_save.json")
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null:
		_check("Girit Harekâtı sahnesi açılır", false, null)
		_finish()
		return
	for i in 10:
		await process_frame

	var PartView = load("res://scripts/view3d/base_part_view.gd")
	var structures: Array = []
	for bases in [scene.world.air_bases, scene.world.naval_bases]:
		for path: String in bases.parts:
			if path.get_slice("/", 1) in ["shelters", "buildings", "aircraft"]:
				structures.append(bases.parts[path])
	var views: Array = scene.target_views.values().filter(func(v): return v.get_script() == PartView and v._kind in ["shelters", "buildings"] and v._nodes.size() == 1)
	var full: float = scene._target_enlarge("buildings")
	var smallest: float = scene._scale_setting("fit_min", 1.0)
	var touching: Array = []
	var shrunk := {}
	for view in views:
		var node: Node3D = view._nodes[0]
		if view._enlarge < full:
			shrunk[view.target.instance_id] = view._enlarge
		if view._enlarge <= smallest:
			continue
		var mine: PackedVector2Array = PartView._outline(node, PartView._local_box(node))
		for other: Node3D in structures:
			if other != node and not Geometry2D.intersect_polygons(mine, PartView._outline(other, PartView._local_box(other))).is_empty():
				touching.append(view.target.instance_id)
				break
	print("küçülen: ", shrunk, " / ", views.size(), " yapı")
	_check("en küçük sınırın üstündeki hiçbir yapı komşusuna girmez", touching.is_empty(), touching)
	_check("katsayılar fit_min ile tam katsayı arasında", views.all(func(v): return v._enlarge >= minf(smallest, full) and v._enlarge <= full), shrunk)
	_check("yeri olan yapıların çoğu tam katsayıda", shrunk.size() * 2 < views.size(), shrunk)
	# Ayrıntılı hedef üsler (§133): vurulan yapı ve uçaklar Blender modelinden, her üste çit ve süsler var.
	var air: Node3D = scene.world.air_bases
	var plain: Array = []
	for path: String in air.parts:
		if not air.parts[path].has_node("Model"):
			plain.append(path)
	_check("hava üssü parçaları ayrıntılı modelden", plain.is_empty(), plain)
	var bare: Array = air.sites.keys().filter(func(id): return not air.sites[id].has_node("Fence") or air.sites[id].find_children("Prop*", "", false, false).size() < 10)
	_check("her hava üssünde çit ve süsler", bare.is_empty(), bare)
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute("user://fit_save.json")
	DirAccess.remove_absolute("user://fit_options.json")
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
