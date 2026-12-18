extends SceneTree
## Godot --resolution 960x540 --script tests/aircraft_paint_gallery.gd
## Godot --fullscreen --disable-vsync --script tests/aircraft_paint_gallery.gd -- bench
## Model-only benchmark. Each view has 60 warmup frames and 120 measured frames.
const Aircraft := preload("res://scripts/view3d/aircraft/catalog.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const SKIN_SHADER := preload("res://scripts/view3d/aircraft/skin.gdshader")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var bench := OS.get_cmdline_user_args().has("bench")
	if bench and root.size != Vector2i(1920, 1080):
		push_error("Expected 1920x1080, got " + str(root.size))
		quit(1)
		return
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-55, 25, 0)
	var camera := Camera3D.new()
	root.add_child(camera)
	RenderingServer.set_default_clear_color(Color("7396af"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var sheet := Image.create_empty(800, 225 * Aircraft.BUILDERS.size(), false, Image.FORMAT_RGB8)
	var row := 0
	for id in Aircraft.BUILDERS:
		var body := Aircraft.build(id, "")
		root.add_child(body)
		var props := body.find_children("Propeller*", "Node3D", false, false)
		var exhaust := body.get_node_or_null("Exhaust") as Node3D
		var heat := body.get_node_or_null("Exhaust/Heat") as MeshInstance3D
		if bench:
			for prop in props:
				Kit.set_spinning(prop, true)
			if exhaust:
				exhaust.visible = true
				Kit.set_heat_quality(exhaust, true)
		var bounds := AABB()
		for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			var mat := part.material_override as ShaderMaterial
			if mat and mat.shader == SKIN_SHADER and part.is_visible_in_tree():
				bounds = bounds.merge(part.global_transform * part.get_aabb())
		print(id, " ", bounds.size)
		if bounds.size.x <= 0:
			push_error("Missing skin " + id)
			quit(1)
			return
		for view in 2:
			var target := bounds.get_center()
			if view == 0:
				target = Vector3(0.85, 0.2, 0)
			var distance := maxf(bounds.size.x, bounds.size.z * 1.65)
			if heat and bench:
				distance += heat.get_aabb().size.y
			var offset := Vector3(0.35, 1.65, 0.8) if view == 0 else Vector3(0.13, 0.37, 0.45) * distance
			camera.position = target + offset
			camera.look_at(target)
			if bench:
				var times: Array[float] = []
				var last := Time.get_ticks_usec()
				for frame in 180:
					for prop in props:
						prop.rotation.z = frame * 0.6
					if heat:
						heat.set_instance_shader_parameter("flow_time", frame / 60.0)
					await process_frame
					var now := Time.get_ticks_usec()
					if frame >= 60:
						times.append((now - last) / 1000.0)
					last = now
				times.sort()
				print("%s view=%d median_ms=%.3f p95_ms=%.3f" % [id, view, times[60], times[114]])
			else:
				for frame in 8:
					await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if shot.save_png("res://build/paint_%s_%d.png" % [id, view]) != OK:
				quit(1)
				return
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(400, 225, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot, Rect2(0, 0, 400, 225), Vector2i(view * 400, row * 225))
		row += 1
		body.free()
	quit(sheet.save_png("res://build/paint_gallery.png"))
