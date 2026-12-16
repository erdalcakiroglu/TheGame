extends SceneTree
const Flow := preload("res://scripts/core/scene_flow.gd")
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Options := preload("res://scripts/core/options_service.gd")
const Save := preload("res://scripts/core/save_service.gd")


func _init() -> void:
	await process_frame
	Options.path = "user://preview_valley_options.json"
	Save.path = "user://preview_valley_save.json"
	Options.save_daytime("noon")
	var catalog := Catalog.new()
	if not catalog.load_all():
		quit(1)
		return
	load("res://tests/fixed_balance.gd").pin_start(catalog)
	Save.load_or_create(catalog)
	var args := OS.get_cmdline_user_args()
	Flow.start_mission(self, catalog, {"light": 2}, "rain" if args.has("rain") else "clear", "sample_basic", "ac_1")
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.get("world") != null:
			break
	# Hava katmanının ilk karede ışık yönü ve bulut rengini almasını bekle.
	await process_frame
	await process_frame
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.fog_3d.visible = false
	for child in current_scene.get_children():
		if child is CanvasLayer:
			child.visible = false
	var camera := Camera3D.new()
	current_scene.add_child(camera)
	camera.far = 12000
	camera.cull_mask = 1
	camera.make_current()
	var world: Node = current_scene.world
	world.terrain_node.process_mode = Node.PROCESS_MODE_ALWAYS
	world.terrain_node.call("set_camera", camera)
	var river: Dictionary = world.model.rivers[0]
	var path: PackedVector2Array = river.path
	var prefix := args[0] if not args.is_empty() else "user://valley_"
	var marine := args.has("sea")
	if marine:
		world.sea.process_mode = Node.PROCESS_MODE_ALWAYS
	for location in (["shore", "sea"] if marine else ["river", "coast"]):
		var i := int(river.mouth * 0.55) if location == "river" else mini(river.mouth, path.size() - 1)
		var at: Vector3 = world.ground(path[i])
		var dir := path[i - 6].direction_to(path[i]).rotated(0.45)
		camera.global_position = at + Vector3(dir.x, 0.7, dir.y) * (250 if location == "river" else 460)
		if marine:
			var offshore := Vector3(dir.x, 0, dir.y)
			var along := Vector3(-dir.y, 0, dir.x)
			at += along * 128.0
			camera.global_position = at + offshore * 105.0 + Vector3.UP * 53.0
			if location == "sea":
				at += offshore * 410.0
				camera.global_position = at - offshore * 240.0 + Vector3.UP * 19.0
		camera.look_at(at)
		world.vegetation.update_lod(camera.global_position)
		for frame in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(prefix + location + ".png") != OK:
			quit(1)
			return
	current_scene.queue_free()
	await process_frame
	for file in [Options.path, Save.path]:
		DirAccess.remove_absolute(file)
	quit()
