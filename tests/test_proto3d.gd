extends SceneTree
## 3D denemesi: yükseklik verisi, görüş hattı ve yükseklik kademeleri.
## Terrain3D eklentisi (addons/terrain_3d) gerekir.

var _total := 0
var _failed := 0


func _init() -> void:
	await process_frame
	var scene: Node = load("res://scenes/proto3d/proto3d.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.set_process(false)
	var model: RefCounted = scene.model
	_check("deniz seviyesi altında deniz, tepede dağ", model.get_height(Vector2(100, 100)) < 0.0
		and model.get_height(Vector2(700, 520)) > 80.0, [model.get_height(Vector2(100, 100)), model.get_height(Vector2(700, 520))])
	_check("üs düz", absf(model.get_height(model.base_position) - 9.0) < 0.1, model.get_height(model.base_position))
	_check("dağ görüşü keser", not model.has_line_of_sight(Vector3(700, 40, 750), Vector3(700, 60, 300)), [])
	_check("dağın çok üstünden görülür", model.has_line_of_sight(Vector3(700, 400, 750), Vector3(700, 400, 300)), [])
	var counts: Array = [0, 1, 2].map(func(l): return scene.visible_cells(l).size())
	_check("yükseldikçe daha çok yerden görülürsün", counts[0] < counts[1] and counts[1] < counts[2], counts)
	var scale: float = scene.settings["model_scale"]
	# [kimlik, kanat açıklığı, boy, pervane sayısı]
	for spec in [["uav_scout", 17.5, 8.6, 1], ["uav_heavy", 20.0, 12.2, 2], ["uav_anka3", 13.1, 8.9, 0],
			["uav_kizilelma", 10.0, 14.5, 0], ["uav_01", 12.0, 6.5, 1]]:
		scene.set_aircraft(spec[0])
		var body: Node3D = scene._view.get_node("Body")
		var span := _bounds(body)
		_check("%s ölçüleri" % spec[0], absf(span.size.x / scale - spec[1]) < 0.25
			and absf(span.size.z / scale - spec[2]) < 0.35, span.size / scale)
		var clearance: float = scene._view.position.y + span.position.y - model.get_surface(scene.aircraft.position)
		_check("%s yerde: iniş takımı zeminde, pervane sayısı" % spec[0], scene._gear.visible
			and absf(clearance) < 1.0 and scene._propellers.size() == spec[3], [clearance, scene._propellers.size()])
		var names := body.find_children("Lettering*", "Label3D", false, false)
		_check("%s üzerinde adı yazar" % spec[0], not names.is_empty() and names.all(func(label):
			return span.grow(0.5).has_point(body.transform * label.position) and str(label.text).length() > 4),
			names.map(func(label): return [label.text, label.position]))
	scene.next_aircraft()
	_check("T sıradaki uçağa geçer", scene.aircraft_id == "uav_scout", scene.aircraft_id)
	scene.set_aircraft("uav_01")
	var home: Vector2 = scene.aircraft.position
	for heading in [0.0, PI / 2.0, -2.0]:
		scene.aircraft.rotation = heading
		scene.step(0.0)
		for i in 60:
			scene.follow_heading(0.1)
		scene._update_camera()
		var to_camera: Vector3 = scene._camera.position - scene._view.position
		var forward: Vector2 = scene.aircraft.get_forward()
		_check("takip kamerası arkada ve yukarıda (yön %.1f)" % heading, Vector2(to_camera.x, to_camera.z).normalized().dot(forward) < -0.98
			and to_camera.y > 10.0 and to_camera.length() < 130.0, to_camera)
	scene.aircraft.rotation = 0.0
	scene.set_chase(false)
	scene._update_camera()
	_check("V ile kuş bakışına geçilir", scene._camera.position.distance_to(scene._view.position) > 200.0, scene._camera.position)
	scene.set_chase(true)
	scene.step(0.1)
	_check("yerdeyken savunma görmez", scene.sam_state == "out" and scene.altitude < 20.0, [scene.sam_state, scene.altitude])
	scene.set_level(2)
	scene.aircraft.command_move(Vector2(880, 700))
	for i in 600:
		scene.step(0.1)
		if scene.shots > 0:
			break
	_check("yüksekte menzile girince kilitlenip atış yapar", scene.shots > 0 and scene.sam_state == "seen",
		[scene.shots, scene.sam_state, scene.altitude])
	_check("havada iniş takımı gizlenir", not scene._gear.visible, [])
	scene.set_level(0)
	var lowest := 1e9
	var hidden := false
	scene.aircraft.command_move(Vector2(780, 330))
	for i in 900:
		scene.step(0.1)
		hidden = hidden or scene.sam_state == "hidden"
		lowest = minf(lowest, scene.altitude - scene.model.get_surface(scene.aircraft.position))
	_check("alçakta dağın arkasına saklanılabilir", hidden, [scene.sam_state, scene.aircraft.position])
	_check("uçak araziye girmez", lowest >= scene._rest - 0.1, lowest)
	scene.set_level(1)
	scene.aircraft.command_move(home)
	for i in 1500:
		scene.step(0.1)
		if not scene.aircraft.is_airborne():
			break
	for i in 100:
		scene.step(0.1)
	_check("üsse inince yere iner", not scene.aircraft.is_airborne() and scene.altitude < 20.0, [scene.aircraft.phase, scene.altitude])
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Modelin ağlarını saran kutu (model düğümünün üst düğümüne göre).
func _bounds(node: Node3D, at := Transform3D.IDENTITY) -> AABB:
	var here := at * node.transform
	var result := AABB()
	if node is MeshInstance3D and not (node.name in ["Blur", "Probe"]):
		result = here * (node as MeshInstance3D).get_aabb()
	for child in node.get_children():
		var other := _bounds(child, here)
		if other.has_surface():
			result = result.merge(other) if result.has_surface() else other
	return result


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
