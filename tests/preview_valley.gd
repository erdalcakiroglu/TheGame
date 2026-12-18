extends SceneTree
const Flow := preload("res://scripts/core/scene_flow.gd")
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Options := preload("res://scripts/core/options_service.gd")
const Save := preload("res://scripts/core/save_service.gd")


func _init() -> void:
	await process_frame
	Options.path = "user://preview_valley_options.json"
	Save.path = "user://preview_valley_save.json"
	var args := OS.get_cmdline_user_args()
	if args.has("resupply") or args.has("response"):
		Options.forced_language = "tr"
	var hour := "noon"
	for id in ["morning", "evening", "night"]:
		if args.has(id):
			hour = id
	Options.save_daytime(hour)
	var catalog := Catalog.new()
	if not catalog.load_all():
		quit(1)
		return
	load("res://tests/fixed_balance.gd").pin_start(catalog)
	if args.has("resupply") or args.has("response"):
		catalog.get_mission("sample_basic")["base_raid"] = 3
	Save.load_or_create(catalog)
	var mission := "harbor_channel" if args.has("navy") else "sample_basic"
	Flow.start_mission(self, catalog, {"light": 2}, "rain" if args.has("rain") else "clear", mission, "ac_1")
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
	var river: Dictionary = {} if args.has("navy") else world.model.rivers[0]
	var path: PackedVector2Array = river.get("path", PackedVector2Array())
	var prefix := args[0] if not args.is_empty() else "user://valley_"
	var marine := args.has("sea")
	if marine:
		world.sea.process_mode = Node.PROCESS_MODE_ALWAYS
	var locations := ["shore", "sea"] if marine else ["river", "coast"]
	if hour != "noon":
		locations = [hour]
		world.sea.process_mode = Node.PROCESS_MODE_ALWAYS
	if args.has("base"):
		locations = ["approach", "apron", "service"]
	if args.has("activity"):
		locations = ["patrol", "tug", "service"]
	if args.has("signal"):
		locations = ["signal"]
	if args.has("tow"):
		locations = ["coupled", "released"]
	if args.has("doors"):
		locations = ["closed", "opening", "open"]
	if args.has("workshop"):
		locations = ["entry", "exit"]
	if args.has("defense_post"):
		locations = ["battery", "gate"]
	if args.has("resupply"):
		locations = ["reload", "damage"]
	if args.has("fire"):
		locations = ["flames", "smoke", "cooling"]
		world.base.set_structure_damage(3, true)
		current_scene.effects_3d.set_smoke("preview", world.base.to_global(world.base.DAMAGE_SITES[3]), 2)
	if args.has("response"):
		locations = ["extinguish", "hangar", "repair", "restored"]
	if args.has("depot_fire"):
		locations = ["depot"]
	if args.has("camp"):
		locations = ["patrol", "alarm", "water", "cover"]
	if args.has("raid"):
		locations = ["launch", "burst"]
		var raid := preload("res://scripts/view3d/base_raid.gd").new()
		raid.setup(world.base, current_scene.effects_3d, 4, 0.0)
		current_scene.set_meta("preview_raid", raid)
	if args.has("lights"):
		locations = ["sweep", "later", "flash"]
	if args.has("navy"):
		locations = ["island", "pier", "missile"]
		world.sea.process_mode = Node.PROCESS_MODE_ALWAYS
	for location in locations:
		var at := Vector3.ZERO
		var dir := Vector2.RIGHT
		if not path.is_empty():
			var i := int(river.mouth * 0.55) if location == "river" else mini(river.mouth, path.size() - 1)
			at = world.ground(path[i])
			dir = path[i - 6].direction_to(path[i]).rotated(0.45)
		camera.global_position = at + Vector3(dir.x, 0.7, dir.y) * (250 if location == "river" else 460)
		if marine:
			var offshore := Vector3(dir.x, 0, dir.y)
			var along := Vector3(-dir.y, 0, dir.x)
			at += along * 128.0
			camera.global_position = at + offshore * 105.0 + Vector3.UP * 53.0
			if location == "sea":
				at += offshore * 410.0
				camera.global_position = at - offshore * 240.0 + Vector3.UP * 19.0
		if hour != "noon":
			camera.global_position = at + Vector3(dir.x, 0.36, dir.y) * 390.0
			var light_dir: Vector3 = world.sun.global_basis.z
			light_dir.y = 0.18 if hour == "night" else 0.0
			at = camera.global_position + light_dir.rotated(Vector3.UP, 0.24)
			print("Daytime ", current_scene.daytime_id)
		if args.has("navy"):
			var fleet: Node3D = current_scene.naval_traffic
			var ship: Node3D = fleet.get_child(0)
			current_scene.naval_patrol.update(930 if location == "pier" else 435)
			fleet.update(930 if location == "pier" else 435)
			ship.visible = true
			ship.label.visible = false
			at = ship.global_position + Vector3.UP * 10
			camera.global_position = at + Vector3(-107, 54, 69)
			if location == "pier":
				camera.global_position = at + Vector3(-145, 90, 125)
			if location == "missile":
				var launcher: Node3D = current_scene.onboard_views[ship.target.onboard_defense.instance_id]
				current_scene.effects_3d.launch(launcher.get_launch_point(), at + Vector3(100, 150, 220), 1.0, func(): pass, Callable(), false, 65)
				current_scene.effects_3d.advance(0.12)
				at += Vector3.UP * 10
		elif args.has("lights"):
			world.base.update_service(2.6 if location == "sweep" else 8.0)
			at = world.base.to_global(Vector3(-85, 3, -125))
			camera.global_position = world.base.to_global(Vector3(-49, 26, -98))
			if location == "flash":
				current_scene.effects_3d.explosion(at)
				current_scene.effects_3d.advance(0.15)
		elif args.has("camp"):
			var facility: Node3D = current_scene.target_views["depot_01"]
			facility.visible = true
			facility.label.visible = false
			var team: Node3D = facility.response
			if location == "alarm":
				facility.show_damage(3, 15)
			for step in int({"patrol": 0, "alarm": 40, "water": 100, "cover": 30}[location]):
				facility.soldiers.update(0.05)
				team.update(0.05)
				current_scene.effects_3d.advance(0.05)
			at = facility.global_position
			camera.global_position = at + Vector3(82, 130, 110)
			if location == "water" and team.engine != null:
				var radial: Vector3 = team.engine.global_position - at
				camera.global_position = at + radial * 1.35 + radial.rotated(Vector3.UP, 1.57) + Vector3.UP * 20
				at += radial * 0.48 + Vector3.UP * 5
			elif location == "cover":
				for soldier in facility.soldiers._soldiers:
					if soldier.goal in facility.soldiers.cover_slots:
						at = soldier.node.global_position
						camera.global_position = at + (facility.global_position - at).normalized().rotated(Vector3.UP, 0.55) * 21 + Vector3.UP * 9
						break
			print(location, " vehicles=", team.vehicles.size(), " sheltered=", facility.soldiers.sheltered)
		elif location == "approach":
			camera.global_position = world.base.to_global(Vector3(-16, 48, 290))
			at = world.base.to_global(Vector3(6, 1, -32))
		elif location == "apron":
			camera.global_position = world.base.to_global(Vector3(-15, 32, 49))
			at = world.base.to_global(Vector3(62, 6, -48))
		elif location == "service":
			camera.global_position = world.base.to_global(Vector3(52, 15, -26))
			at = world.base.to_global(Vector3(71, 2, 0))
		elif location == "tug":
			camera.global_position = world.base.to_global(Vector3(56, 15, -135))
			at = world.base.to_global(Vector3(87, 2, -133))
		elif location in ["launch", "burst"]:
			var raid = current_scene.get_meta("preview_raid")
			if location == "launch":
				for step in 10:
					raid.update(14.0 + step * 0.05)
				camera.global_position = world.base.to_global(Vector3(-46, 19, 68))
				at = world.base.to_global(Vector3(-89, 16, 99))
			else:
				raid.update(17.0)
				current_scene.effects_3d.advance(0.12)
				camera.global_position = world.base.to_global(Vector3(-160, 118, 171))
				at = world.base.to_global(Vector3(-115, 104, 222))
		elif args.has("response"):
			var instant := float({"extinguish": 118.0, "hangar": 122.0, "repair": 155.0, "restored": 181.0}[location])
			while current_scene._clock.elapsed < instant:
				current_scene._clock.elapsed = minf(instant, current_scene._clock.elapsed + 0.1)
				current_scene._base_raid.update(current_scene._clock.elapsed)
				world.base.update_service(current_scene._clock.elapsed)
				current_scene.effects_3d.advance(0.05)
			if location == "hangar":
				camera.global_position = world.base.to_global(Vector3(164, 32, -63))
				at = world.base.to_global(Vector3(131, 15, -86))
			else:
				camera.global_position = world.base.to_global(Vector3(-43, 20, 1))
				at = world.base.to_global(Vector3(-78, 8, 20))
		elif location == "depot":
			var depot: Node3D = current_scene.target_views["depot_01"]
			depot.visible = true
			depot.show_damage(4, 0)
			depot.label.visible = false
			camera.global_position = depot.global_position + Vector3(55, 38, 67)
			at = depot.global_position + Vector3.UP * 16
			for step in 75:
				current_scene.effects_3d.advance(0.05)
		elif location in ["flames", "smoke", "cooling"]:
			camera.global_position = world.base.to_global(Vector3(-45, 28, 9))
			at = world.base.to_global(Vector3(-85, 14, -28))
			for step in int({"flames": 50, "smoke": 240, "cooling": 290}[location]):
				current_scene.effects_3d.advance(0.05)
		elif location in ["reload", "damage"]:
			current_scene._hud.visible = location == "reload"
			current_scene._clock.elapsed = 32.0 if location == "reload" else 112.0
			current_scene._advance(0.01)
			current_scene._hud._process(0.0)
			camera.global_position = world.base.to_global(Vector3(-41, 25, 103) if location == "reload" else Vector3(-46, 28, -6))
			at = world.base.to_global(Vector3(-87, 4, 87) if location == "reload" else Vector3(-83, 6, 20))
			if location == "damage":
				for step in 10:
					current_scene.effects_3d.advance(0.08)
		elif location == "battery":
			world.base.update_service(0.65)
			camera.global_position = world.base.to_global(Vector3(-73, 13, 72))
			at = world.base.to_global(Vector3(-88, 5, 87))
		elif location == "gate":
			camera.global_position = world.base.to_global(Vector3(-72, 14, 140))
			at = world.base.to_global(Vector3(-87, 3, 113))
		elif location in ["entry", "exit"]:
			var bay := Vector3(114, 0, -6.5 if location == "entry" else 113.5)
			world.base.update_hangars(0.45)
			world.base.update_service(2.6)
			camera.global_position = world.base.to_global(bay + (Vector3(-9, 8, -17) if location == "entry" else Vector3(14, 6, -10)))
			at = world.base.to_global(bay + Vector3(0 if location == "entry" else 7, 3, 0))
		elif location in ["closed", "opening", "open"]:
			world.base.update_hangars({"closed": -1.0, "opening": 0.225, "open": 0.45}[location])
			camera.global_position = world.base.to_global(Vector3(-4, 18, 95))
			at = world.base.to_global(Vector3(93, 8, 60))
		elif location in ["coupled", "released"]:
			var progress := 0.61 if location == "coupled" else 0.70
			var pose := preload("res://scripts/view3d/base_model.gd").hangar_exit_pose(progress * 2.0 - 1.0)
			var view: Node3D = current_scene.aircraft_view
			var lift := Vector3.UP * (float(view.rest) + 0.6)
			view.set_ground_pose(world.base.to_global(pose.point + lift), world.base.global_rotation.y + PI / 2)
			world.base.update_tow(progress, pose.point, view.tow_axle + lift, view.nose_distance)
			world.base.update_hangars(progress)
			camera.global_position = world.base.to_global(pose.point + Vector3(-18, 9, 26))
			at = world.base.to_global(pose.point + Vector3(-9, 2, 0))
		elif location == "signal":
			camera.global_position = world.base.to_global(Vector3(-49, 5, -12))
			at = world.base.to_global(Vector3(-61, 3.3, -17))
			world.base.update_marshaller(0.0, -1.0, true)
		elif location == "patrol":
			camera.global_position = world.base.to_global(Vector3(-54, 19, -102))
			at = world.base.to_global(Vector3(-82, 1, -121))
		if args.has("activity"):
			world.base.update_service(9.0 if args.has("later") else 2.6)
		camera.look_at(at)
		world.vegetation.update_lod(camera.global_position)
		for frame in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(prefix + location + ".jpg", 0.88) != OK:   # belge görüntüleri JPEG
			quit(1)
			return
	current_scene.queue_free()
	await process_frame
	for file in [Options.path, Save.path]:
		DirAccess.remove_absolute(file)
	quit()
