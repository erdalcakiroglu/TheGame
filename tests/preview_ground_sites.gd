extends SceneTree
const Sites := preload("res://scripts/view3d/target_models.gd")


func _init() -> void:
	await process_frame
	var scene := Node3D.new()
	root.add_child(scene)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -36, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.6
	scene.add_child(sun)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 98
	camera.position = Vector3(36, 120, 142)
	camera.look_at(Vector3.ZERO)
	var args := OS.get_cmdline_user_args()
	var prefix := args[0] if not args.is_empty() else "user://preview_"
	for shape in ["depot", "command", "airfield"]:
		var site := Sites.build(shape, 36.0)
		scene.add_child(site)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(prefix + shape + ".png") != OK:
			quit(1)
			return
		site.free()
	scene.queue_free()
	await process_frame
	quit()
