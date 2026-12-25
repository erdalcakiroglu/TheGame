extends SceneTree

func _init() -> void:
	await process_frame
	var scene := preload("res://scenes/mission/map_explorer.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var failed: bool = scene.regions != 77 or scene.elevation(Vector2(-12000,4800)) != 0
	var peaks := [2810.9,2812.1,2365.5]
	for i in peaks.size():
		scene.select_view(i+1)
		var h: float = scene.elevation(scene.focus)*10
		print("Peak ",i+1," ",h)
		if absf(h-peaks[i]) > 0.15 or scene.camera.position.y <= h/10:
			failed = true
	scene.select_view(0)
	var zoom := InputEventMouseButton.new()
	zoom.pressed = true
	zoom.button_index = MOUSE_BUTTON_WHEEL_UP
	var before: float = scene.distance
	scene._unhandled_input(zoom)
	if scene.distance >= before:
		failed = true
	var turn := InputEventMouseMotion.new()
	turn.button_mask = MOUSE_BUTTON_MASK_LEFT
	turn.relative = Vector2(25,10)
	scene._unhandled_input(turn)
	if scene.yaw == 0 or not scene.camera.global_transform.is_finite():
		failed = true
	print("Girit nature ",scene.nature.counts)
	for kind in ["olive","maquis","cypress","pine","oak","heather","limestone","shore","carob","maple","palm","phrygana","cushion","dune"]:
		if scene.nature.counts.get(kind,0) < 1:
			failed = true
	for tree in ["olive", "cypress", "pine", "oak"]:
		if scene.nature.counts.get(tree, 0) < 30000:
			failed = true
	# Zeytinlik kenarı çalıları (KURALLAR §153): çalı sayısı kenarsız duruma (125 bin) göre belirgin artar.
	if scene.nature.counts.get("maquis", 0) + scene.nature.counts.get("heather", 0) + scene.nature.counts.get("phrygana", 0) < 140000:
		failed = true
	# Hurmalık yalnız Vai ve Preveli'de; akçaağaç dağ kuşağında, keçiboynuzu alçakta (KURALLAR §106).
	if not scene.nature.landmarks.has("vai") or not scene.nature.landmarks.has("preveli"):
		failed = true
	if scene.nature._tree_chunks.is_empty():
		failed = true
	else:
		var chunk = scene.nature._tree_chunks[0]
		scene.nature.update_lod(chunk.center)
		if chunk.multi.mesh != chunk.detailed or chunk.detailed.get_surface_count() != 1:
			failed = true
		scene.nature.update_lod(chunk.center + Vector3.UP * 3000)
		if chunk.multi.mesh != chunk.distant or chunk.distant.get_faces().size() >= chunk.detailed.get_faces().size():
			failed = true
		# Ara uzaklıkta ara model (KURALLAR §108): ayrıntılıdan hafif, uzaktakinden ağır; uzak bölge gölge vermez.
		scene.nature.lod_distance = 1250
		scene.nature.update_lod(chunk.center + Vector3(scene.nature.CHUNK * 0.5 + scene.nature.detail_reach + 60, 0, 0))
		var middle: Mesh = chunk.middle
		if middle == null or chunk.multi.mesh != middle or middle.get_faces().size() >= chunk.detailed.get_faces().size() \
				or middle.get_faces().size() <= chunk.distant.get_faces().size():
			failed = true
		scene.nature.update_lod(chunk.center + Vector3.UP * 3000)
		if chunk.instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			failed = true
	for mode in [1,2,0]:
		scene.cycle_climate()
		if scene.climate != mode:
			failed = true
	if OS.get_cmdline_user_args().has("preview"):
		for i in 8:
			scene.hud.visible = i == 0
			scene.select_view(i if i < 7 else 4)
			if i == 7:
				scene.cycle_climate()
			for frame in 16:
				await process_frame
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg("res://docs/girit/terrain-%d.jpg" % i, 0.88) != OK:   # belge görüntüleri JPEG
				failed = true
		# Paket önizlemesi (Görev Merkezi): arayüzsüz genel görünüm, İHA üssü adası dahil.
		scene.hud.visible = false
		while scene.climate != 0:
			scene.cycle_climate()
		scene.select_view(0)
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("res://content/girit_v2/preview.png") != OK:
			failed = true
	# Deniz üsleri (KURALLAR §110): üç yer, rıhtımda yalnız lojistik gemileri (savaş gemileri devriyede, §123), binalar yerde.
	if scene.naval == null or scene.naval.sites.size() != 3 or not scene.naval.sites.souda.find_children("Frigate*", "", false, false).is_empty() \
			or scene.naval.sites.marathi.find_children("Supply*", "", false, false).size() != 1 \
			or scene.naval.sites.souda.find_children("Supply*", "", false, false).size() != 1 \
			or not scene.nature.landmarks.has("souda") or not scene.nature.landmarks.has("palaiochora"):
		failed = true
	else:
		# Gece ışıkları yalnız gece görünür.
		var lights: Node3D = scene.naval.get_node("NightLights")
		var day_off: bool = not lights.visible
		scene.naval.set_night(true)
		if not day_off or not lights.visible or scene.naval.lamp_count() < 60:
			failed = true
		scene.naval.set_night(false)
		for building in scene.naval.sites.souda.find_children("Warehouse*", "", false, false):
			if building.position.y < 0.0 or building.position.y > 3.0:
				failed = true
	# Hava üssü (KURALLAR §112): Suda; kaplama yalnız araziye düşer, pistte bitki yok, gece ışıkları.
	var air = scene.air_bases
	if air == null or air.sites.size() != 3 or air.sites.souda_ab.find_children("Shelter*", "", false, false).size() != 5 \
			or air.sites.souda_ab.find_children("Aircraft*", "", false, false).size() != 4 \
			or air.sites.kastelli.find_children("Aircraft*", "", false, false).size() != 4 \
			or air.sites.kastelli.find_children("Hangar*", "", false, false).size() != 2 \
			or not scene.nature.landmarks.has("souda_ab") or not scene.nature.landmarks.has("kastelli") or not scene.nature.landmarks.has("tympaki"):
		failed = true
	else:
		var decal: Decal = air.sites.souda_ab.get_node("Pavement")
		var layer: int = 1 << (air.GROUND_LAYER - 1)
		var middle: Vector2 = air._frames[0].origin + air._frames[0].axis * 167.0   # pistin ortası (3.346 m pistte)
		if decal.cull_mask != layer or int(scene.terrain.get("render_layers")) & layer == 0 or decal.texture_albedo == null \
				or not air.paved(middle) or air.paved(middle + Vector2(0, 600)) or not air.blocks(middle) \
				or not scene.nature._blocked.is_valid():
			failed = true
		var lights: Node3D = air.get_node("NightLights")
		var day_off: bool = not lights.visible
		air.set_night(true)
		if not day_off or not lights.visible or air.lamp_count() < 400:
			failed = true
		air.set_night(false)
	# İHA ana üssü (KURALLAR §109): inceleme sahnesinde görünür, serbest uçuş pistten kalkışla başlar.
	if scene.base == null or not scene.nature.landmarks.has("base"):
		failed = true
	else:
		scene._toggle_flight()
		var flight = scene.flight
		var start: Vector2 = flight.plane.position
		var ground: float = scene.elevation(start)
		if not flight.is_rolling() or absf(flight.altitude - ground) > 0.01 or start.distance_to(scene.nature.landmarks.base) > 0.5:
			failed = true
		for i in 200:
			flight.step(0.05, 1.0, 1.0)
			if not flight.is_rolling():
				break
		var run: float = flight.plane.position.distance_to(start)
		var west: float = start.x - flight.plane.position.x
		print("Girit runway: airborne after ", snappedf(run, 0.1), " units, ", snappedf(flight.altitude - scene.elevation(flight.plane.position), 0.01), " above ground")
		if flight.is_rolling() or absf(west - run) > 0.5 or absf(run - 120.0) > 3.0:
			failed = true
		for i in 40:
			flight.step(0.05, 0.0, 1.0)
		if flight.altitude <= scene.elevation(flight.plane.position) + 11.0:
			failed = true
	print("Girit ",scene.regions," regions ", "FAIL" if failed else "PASS")
	scene.queue_free()
	await process_frame
	quit(1 if failed else 0)
