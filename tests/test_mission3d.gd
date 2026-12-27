extends SceneTree
## 3D görev (1.1–1.2): yönlendirme, uçuş, yükseklik, zaman, enerji, ikmal, görevi bırakma, sonuç, tekrar,
## hedef modelleri, keşif, seçme, atış, mühimmat uçuşu, hasar görünümü ve görevi kazanma.
## 1.3: büyütülmüş harita, sırt arkasına saklanma, kademeye göre fark etme, görüş hattı olmadan atış,
## gizli ve devriye savunma, görüş örtüsü, vurulup düşme.
## Terrain3D eklentisi (addons/terrain_3d) gerekir.

const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const GroundTargetView := preload("res://scripts/view3d/ground_target_view.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_save.json"
	OptionsService.path = "user://test_options.json"
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	DirAccess.remove_absolute("user://test_options.json")
	DirAccess.remove_absolute(SaveService.path)
	OptionsService.save_hud_guides(true)   # menzil ve sensör çizimleri bu testte açık (varsayılan kapalı, KURALLAR §186)
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(catalog)
	catalog.settings["briefing_weather_id"] = "clear"   # testler rastgele havaya bağlı kalmasın (KURALLAR §63)
	# Oyuncunun yolu: hazırlık ekranı → seçili gelen görev → Başla düğmesi
	Texts.load_locale(catalog.language)
	SaveService.load_or_create(catalog)
	SceneFlow.go_to_preparation(self, catalog, "sample_basic", "ac_1")
	var prep: Node = await _wait_scene("BriefingScreen")
	_check("hazırlıkta ilk görev seçili, dört hava seçeneği var", prep.mission_id == "sample_basic"
		and prep.mission_picker.item_count == catalog.get_available_missions().size() and prep.weather_buttons.size() == 5, prep.mission_id)
	prep.change_count("light", 2)
	prep._on_start()
	var scene: Node = await _wait_scene("MissionScene")
	_check("3D sahne kurulur", scene != null and scene.get("world") != null and scene.aircraft_view != null
		and scene.camera_rig.camera.current, [])
	scene.set_process(false)
	var aircraft: Node2D = scene._aircraft
	_check("mantık düğümleri çizilmez", not aircraft.visible and scene.get_node("GroundObjects").visible == false, [])
	_check("görev kuralları aynı: araç, yükleme, süre", aircraft.get_ammo("light") == 2
		and scene._controller.get_time_limit() == 900.0, [])
	_check("görev 2x hızla başlar, 2x düğmesi seçili", scene._clock.multiplier == 2.0 and scene._hud._speed_buttons[2.0].button_pressed,
		scene._clock.multiplier)
	_check("yerde başlar", not aircraft.is_airborne() and scene.altitude.altitude < 20.0, scene.altitude.altitude)

	# Sağ tık: ekranın ortasındaki yere uçma komutu
	scene.camera_rig.set_chase(false)
	scene.camera_rig._apply()
	var screen: Vector2 = root.get_visible_rect().size / 2.0
	var picked: Vector2 = scene.camera_rig.pick_ground(screen)
	_check("ekran noktası zemine çevrilir", picked.distance_to(aircraft.position) < 60.0, [picked, aircraft.position])
	_press_mouse(scene, MOUSE_BUTTON_RIGHT, screen + Vector2(0, -150))
	_check("sağ tık hareket komutu verir", aircraft.state == aircraft.State.MOVING, aircraft.state)
	scene.camera_rig.set_chase(true)

	var start := aircraft.position
	_run(scene, 25.0)
	_check("kalkar ve yalnız en alçak kademeye tırmanır", aircraft.is_airborne() and scene.altitude.altitude > 50.0 and scene.altitude.altitude < 110.0
		and scene.altitude.level == 1 and aircraft.position.distance_to(start) > 50.0, [scene.altitude.altitude, aircraft.position])
	_check("enerji harcanır", aircraft.energy < aircraft.max_energy - 1.5, aircraft.energy)
	_press_action(scene, &"altitude_up")
	_press_action(scene, &"altitude_up")
	_run(scene, 11.0)
	_check("E ile yükselir", scene.altitude.level == 3 and scene.altitude.altitude > 280.0, scene.altitude.altitude)
	scene._hud.instrument_panel.refresh()
	_check("panel gerçek yüksekliği ve kademeyi yazar", scene._hud.instrument_panel.get_value_text("altitude").contains("Yüksek"),
		scene._hud.instrument_panel.get_value_text("altitude"))
	for i in 4:
		_press_action(scene, &"altitude_down")
	_check("Q ile en alçak kademede durur", scene.altitude.level == 0, scene.altitude.level)
	_check("düğmeler tuşla değişen kademeyi gösterir", scene.altitude_control.buttons.map(func(b): return b.button_pressed) == [true, false, false, false], [])
	scene.altitude_control.buttons[3].pressed.emit()
	_check("Yüksek düğmesi kademeyi değiştirir", scene.altitude.level == 3, scene.altitude.level)
	scene.altitude_control.buttons[1].pressed.emit()

	_press_action(scene, &"pause_toggle")
	var held := aircraft.position
	var held_altitude: float = scene.altitude.altitude
	_run(scene, 3.0)
	_check("duraklatmada uçak ve yükseklik donar", aircraft.position == held and scene.altitude.altitude == held_altitude, [])
	_press_action(scene, &"pause_toggle")
	_press_action(scene, &"speed_3")
	var before: float = scene._clock.elapsed
	scene._process(0.1)
	_check("3 tuşu 5x hız", is_equal_approx(scene._clock.elapsed - before, 0.5), scene._clock.elapsed - before)
	_press_action(scene, &"speed_1")

	# Dağın üstünden: arazi uyarısı ve yere girmeme
	aircraft.command_move(Vector2(1212, 992))
	var lowest := 1e9
	var warned := false
	for i in 600:
		scene._advance(0.1)
		if aircraft.is_airborne() and aircraft.get_visual_lift() >= 1.0:
			lowest = minf(lowest, scene.altitude.altitude - scene.terrain.get_surface(aircraft.position))
			warned = warned or scene.altitude.terrain_warning
		if not aircraft.is_airborne():
			break
	_check("dağa gelince uyarır ve üstünden aşar", warned and lowest > 2.9, [warned, lowest])

	# Üsse dönüş ve ikmal: pistin herhangi bir yerine verilen komut üsse dönüştür (KURALLAR §25)
	var runway: Vector2 = Vector2.UP.rotated(aircraft._runway_angle)
	var base_point: Vector2 = aircraft.get_base_position()
	_check("pistin iki ucu ve kenarı üs sayılır, pist dışı sayılmaz", aircraft.is_base_point(base_point + runway * 225.0)
		and aircraft.is_base_point(base_point - runway * 120.0) and aircraft.is_base_point(base_point + runway * 100.0 + runway.orthogonal() * 60.0)
		and not aircraft.is_base_point(base_point + runway * 100.0 + runway.orthogonal() * 75.0)
		and not aircraft.is_base_point(base_point + runway * 250.0), [])
	aircraft.command_move(base_point + runway * 225.0)
	_check("pistin ucuna tıklayınca inişe döner", aircraft.phase == aircraft.Phase.APPROACH and aircraft._target == base_point,
		[aircraft.phase, aircraft._target])
	for i in 2500:
		scene._advance(0.1)
		scene.refresh_view()
		if aircraft.is_docked() and aircraft.state == aircraft.State.READY and aircraft.energy == aircraft.max_energy:
			break
	_run(scene, 3.0)
	_check("üsse iner, ikmal alır, yerde durur", aircraft.is_docked() and aircraft.energy == aircraft.max_energy
		and scene.altitude.altitude < 20.0 and scene.aircraft_view._gear.visible,
		[aircraft.phase, aircraft.energy, scene.altitude.altitude])
	_check("hedefler vurulmadan görev bitmez", scene._controller.status == scene._controller.Status.RUNNING, [])

	# Üs: düz zeminde durur, rüzgar tulumu rüzgarın estiği yönü gösterir
	var base: Node3D = scene.world.base
	var uneven: Array = []
	var parts := base.find_children("*", "MeshInstance3D", true, false)
	# Sabit saha ve birleşik binaların bütçesi. Hareketli araçlar ve park uçağı ayrı modellerdir.
	var buildings := base.get_node_or_null("Buildings")
	var fixed_parts := 0
	for node in parts:
		if node.get_parent() == base or (buildings != null and buildings.is_ancestor_of(node)):
			fixed_parts += 1
		var mesh: Mesh = node.mesh
		var placement: Transform3D = node.global_transform
		for surface in mesh.get_surface_count():
			for vertex in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at: Vector3 = placement * vertex
				if absf(scene.terrain.get_surface(Vector2(at.x, at.z)) - base.position.y) > 2.0:
					uneven.append(at)
	_check("üs ve alt modelleri düz zeminde", uneven.is_empty(), [uneven.size(), uneven.slice(0, 5)])
	_check("sabit üs geometrisi birleştirilmiş", fixed_parts > 5 and fixed_parts < 40, fixed_parts)
	var blows := scene.world.windsock.global_basis.x as Vector3
	_check("rüzgar tulumu rüzgar yönünde", Vector2(blows.x, blows.z).distance_to(scene._wind_to.normalized()) < 0.01,
		[blows, scene._wind_to])

	# Kaydırılmış kuş bakışında uçak yükselince görüntüden çıkmaz
	var rig: Node3D = scene.camera_rig
	rig.set_process(false)
	scene.altitude.set_level(1)
	_run(scene, 8.0)
	rig.set_chase(false)
	rig._process(1.0)
	Input.action_press(&"pan_up")
	rig._process(0.1)
	Input.action_release(&"pan_up")
	scene.altitude.set_level(3)
	for i in 100:
		_run(scene, 0.1)
		rig._process(0.1)
	var on_screen: Vector2 = rig.camera.unproject_position(scene.aircraft_view.global_position)
	_check("kaydırıp yükselince uçak ekranda kalır", not rig.camera.is_position_behind(scene.aircraft_view.global_position)
		and root.get_visible_rect().has_point(on_screen), [scene.altitude.altitude, on_screen])
	rig.reset()
	rig.set_chase(true)

	# Yüksekte takip kamerası dikleşir, önündeki yere bakar, görüşü biraz daralır; uçak ekranın alt yarısında kalır
	var chase_settings: Dictionary = scene._view_settings["chase_camera"]
	_check("yükseğe çıkmak için depoya uçar", aircraft.command_move(scene._find_ground_object("depot_01").position), aircraft.phase)
	_run(scene, 0.1)
	var panel: Control = scene._hud.instrument_panel
	_check("kalkış koşusunda durum \"Kalkışta\", sensör yelpazesi ve koni gizli", aircraft.phase == aircraft.Phase.TAKEOFF
		and panel._state_key() == "takeoff" and not scene.sensor_rays.visible and not scene.camera_cone.visible
		and not scene.scan_ring.visible, [aircraft.phase, panel._state_key(), scene.sensor_rays.visible])
	_check("tekerler yerdeyken sensör keşif yapmaz (kalkış koşusunun başı)", not scene.sight.sensors_active()
		and not scene._sensors_active(), aircraft.get_visual_lift())
	scene.altitude.set_level(3)
	for i in 900:
		_run(scene, 0.1)
		rig._process(0.1)
		if rig._ground_height > float(chase_settings["height_view"]["to"]) * 0.85:
			break
	for i in 30:
		_run(scene, 0.1)
		rig._process(0.1)
	var high_look: Vector3 = -rig.camera.global_basis.z
	var high_px: Vector2 = rig.camera.unproject_position(scene.aircraft_view.global_position)
	_check("yüksekte takip kamerası dikleşir (21°'den dik), görüş daralır, uçak ekranın alt yarısında",
		rig._ground_height > float(chase_settings["height_view"]["to"]) * 0.8 and high_look.y < -sin(deg_to_rad(30.0))
		and rig.camera.fov < float(chase_settings["fov"]) - 5.0 and high_px.y > root.get_visible_rect().size.y * 0.5,
		[rig._ground_height, high_look, rig.camera.fov, high_px])
	# Alttan bakış (KURALLAR §42): takip kamerası sürüklenerek uçağın altına iner; bakış uçakta kalır.
	var pitch_before: float = rig._chase_pitch
	rig._dragging = true
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.relative = Vector2(0, -2000)
	rig._unhandled_input(drag)
	rig._dragging = false
	rig._apply()
	var plane_at: Vector3 = scene.aircraft_view.global_position
	var under_look: Vector3 = -rig.camera.global_basis.z
	_check("takip kamerası uçağın altına iner (alt sınır min_pitch_deg), uçak kadrajda, kamera arazinin üstünde",
		is_equal_approx(rig._chase_pitch, deg_to_rad(float(chase_settings["min_pitch_deg"]))) and float(chase_settings["min_pitch_deg"]) < 0.0
		and rig.camera.global_position.y < plane_at.y - 10.0 and under_look.y > 0.2
		and under_look.dot(rig.camera.global_position.direction_to(plane_at)) > 0.9
		and rig.camera.global_position.y >= scene.terrain.get_surface(Vector2(rig.camera.global_position.x, rig.camera.global_position.z)) + 3.9,
		[rad_to_deg(rig._chase_pitch), rig.camera.global_position.y, plane_at.y, under_look])
	rig._chase_pitch = pitch_before
	rig._apply()
	_check("havada durum seyir ya da bekleme, sensör yelpazesi ve koni görünür", ["moving", "loiter"].has(panel._state_key())
		and scene.sensor_rays.visible and scene.camera_cone.visible, [panel._state_key(), scene.sensor_rays.visible])
	_check("havada sensör keşif yapar", scene.sight.sensors_active() and scene._sensors_active(), null)
	scene.altitude.set_level(1)
	aircraft.command_move(base_point + runway * 225.0)   # sonraki adımlar uçağı üste bekler
	var rollout := []
	var legs := {}   # karşı bacakta uçulan yan(lar)
	for i in 2500:
		scene._advance(0.1)
		scene.refresh_view()
		if aircraft.phase == aircraft.Phase.APPROACH and aircraft._approach_stage == aircraft.ApproachStage.ROUTE \
				and aircraft.get_forward().dot(runway) < -0.9:   # karşı bacak: pist yönünün tersine
			legs[signf(aircraft._cross_track())] = true
		if aircraft.phase == aircraft.Phase.ROLLOUT and rollout.is_empty():
			rollout = [panel._state_key(), scene.sensor_rays.visible, scene.camera_cone.visible, scene.scan_ring.visible]
			rollout.append(scene.sight.sensors_active())
		if aircraft.is_docked() and aircraft.state == aircraft.State.READY and aircraft.energy == aircraft.max_energy:
			break
	_check("pistte yavaşlarken durum \"İnişte\", sensör yelpazesi ve koni gizli", rollout == ["landing", false, false, false, false], rollout)
	_check("meydan turu pistin sol (hangarsız) yanından: haritada pattern_side \"left\"", aircraft._pattern_side == 1.0
		and legs.keys() == [1.0], [aircraft._pattern_side, legs.keys()])
	aircraft.set_pattern_side("right")
	var right_side: float = aircraft._pattern_side
	aircraft.set_pattern_side("nearest")
	_check("pattern_side: right -1, nearest 0", right_side == -1.0 and aircraft._pattern_side == 0.0, [right_side, aircraft._pattern_side])
	aircraft.set_pattern_side("left")
	_run(scene, 3.0)

	# İçeriden görünüm: V takip → içeriden → kuş bakışı
	rig._unhandled_input(_action(&"camera_toggle"))
	rig._process(0.1)
	var body: Node3D = scene.aircraft_view.get_node("Body")
	var eye: Vector3 = rig.camera.global_position
	_check("V ile içeriden görünüm: kamera burunda, gövde gizli, HUD açık (eski uçuş göstergesi yok)", rig.inside
		and eye.distance_to(scene.aircraft_view.position) < 12.0 and not body.visible
		and scene._hud.visible and not scene.flight_hud.visible,
		[rig.inside, eye.distance_to(scene.aircraft_view.position), body.visible, scene._hud.visible, scene.flight_hud.visible])
	var ahead: Vector3 = -rig.camera.global_basis.z
	_check("içeriden kamera burun yönüne bakar", Vector2(ahead.x, ahead.z).normalized().dot(aircraft.get_forward()) > 0.99,
		[ahead, aircraft.get_forward()])
	var radar: Control = scene.radar_scope
	radar.refresh_range()
	var front: Vector2 = radar.to_scope(aircraft.position + aircraft.get_forward() * radar.scale_range * 0.5)
	_check("radarda burun yönü yukarıdadır", front.distance_to(Vector2(0, -radar.radius * 0.5)) < 0.5, [front, radar.radius])
	_check("radar yalnızca keşfedilenleri gösterir", radar.get_contacts().all(func(o): return o.visible)
		and radar.get_contacts().size() == scene._ground_objects.filter(func(o): return o.visible).size(), radar.get_contacts().size())
	_check("yön göstergesi uçağın yönü", absf(wrapf(scene.flight_hud.get_heading() - rad_to_deg(aircraft.rotation), -180.0, 180.0)) <= 0.6,
		scene.flight_hud.get_heading())
	var wide: float = rig.camera.fov
	rig.zoom(-1)
	rig._process(0.1)
	_check("içeriden tekerlek görüşü daraltır", rig.camera.fov < wide, [wide, rig.camera.fov])
	rig._unhandled_input(_action(&"camera_toggle"))
	_check("ikinci V kuş bakışı, gövde geri gelir", not rig.inside and not rig.chase and body.visible
		and not scene.flight_hud.visible and not scene.radar_scope.visible, [rig.inside, rig.chase])
	rig._unhandled_input(_action(&"camera_toggle"))
	_check("üçüncü V takip kamerası", rig.chase and not rig.inside, [rig.chase, rig.inside])
	rig.reset()
	rig.set_process(true)

	# Uçağın tavanı: Yüksek kademe her uçakta kendi servis tavanıdır
	var ceilings := {"uav_tb2": 6100, "uav_anka": 9100, "uav_wing_loong2": 9900, "uav_akinci": 12200, "uav_aksungur": 12200, "uav_mq9b": 12200, "uav_anka3": 12200,
		"uav_kizilelma": 13700, "uav_valkyrie": 13700, "uav_global_hawk": 18300}   # tavana göre sıralı
	var wrong: Array = []
	var top := 0.0
	for type in ceilings:
		var limits: Dictionary = catalog.get_aircraft(type)["altitude"]
		var probe: RefCounted = AltitudeSystem.new(aircraft, scene.terrain,
			AltitudeSystem.for_aircraft(ViewSettings.read(), limits), 3.0)
		var ground: float = probe.altitude
		probe.altitude = float(limits["high_height"])
		var at_high: float = probe.get_meters()
		probe.altitude = float(limits["mid_height"])
		var at_mid: float = probe.get_meters()
		probe.altitude = ground
		if int(at_high) != ceilings[type] or int(at_mid) != ceilings[type] / 2 or probe.get_meters() != 0.0 \
				or float(limits["high_height"]) < top:
			wrong.append([type, at_high, at_mid])
		top = float(limits["high_height"])
	_check("her uçağın göstergesi kendi tavanına çıkar, tavanı yüksek olan sahnede de yüksekte", wrong.is_empty(), wrong)
	scene.altitude.altitude = 360.0
	scene._hud.instrument_panel.refresh()
	_check("panel gerçek ölçekli metre yazar", scene._hud.instrument_panel.get_value_text("altitude").begins_with("6.100 m")
		or not aircraft.is_airborne(), scene._hud.instrument_panel.get_value_text("altitude"))

	# Fareyle yönlendirme (sol tuş basılı çekme)
	aircraft.energy = aircraft.max_energy
	scene.altitude.set_level(2)
	aircraft.command_move(aircraft.get_base_position() + Vector2(0, -600))
	_run(scene, 8.0)
	var steer_origin: Vector2 = root.get_visible_rect().size / 2.0
	_press_mouse(scene, MOUSE_BUTTON_LEFT, steer_origin)
	_drag(scene, steer_origin + Vector2(-140, 0))
	var steer_heading: float = aircraft.rotation
	_check("sola çekince elle yönlendirme başlar", scene.steering and aircraft.phase == aircraft.Phase.MANUAL
		and scene.stick.x == -1.0 and scene.steering_indicator.visible, [aircraft.phase, scene.stick])
	_run(scene, 1.0)
	_check("sola döner", wrapf(aircraft.rotation - steer_heading, -PI, PI) < -0.2, [steer_heading, aircraft.rotation])
	_drag(scene, steer_origin + Vector2(140, 0))
	steer_heading = aircraft.rotation
	_run(scene, 1.0)
	_check("sağa çekince sağa döner", wrapf(aircraft.rotation - steer_heading, -PI, PI) > 0.2, [steer_heading, aircraft.rotation])
	var steer_before: float = scene.altitude.altitude
	_drag(scene, steer_origin + Vector2(0, -140))
	_run(scene, 3.0)
	_check("yukarı çekince yükselir", scene.altitude.manual_height > steer_before + 60.0 and scene.altitude.altitude > steer_before + 40.0,
		[steer_before, scene.altitude.altitude])
	steer_before = scene.altitude.altitude
	_drag(scene, steer_origin + Vector2(0, 140))
	_run(scene, 3.0)
	_check("aşağı çekince alçalır", scene.altitude.altitude < steer_before - 30.0, [steer_before, scene.altitude.altitude])
	_release_mouse(scene, MOUSE_BUTTON_LEFT, steer_origin + Vector2(0, 140))
	var steer_held: float = scene.altitude.manual_height
	steer_heading = aircraft.rotation
	var steer_from: Vector2 = aircraft.position
	_run(scene, 4.0)
	_check("bırakınca yönünü ve yüksekliğini korur", not scene.steering and is_equal_approx(aircraft.rotation, steer_heading)
		and aircraft.position.distance_to(steer_from) > 100.0 and absf(scene.altitude.altitude - steer_held) < 12.0,
		[scene.altitude.altitude, steer_held])
	_press_action(scene, &"altitude_up")
	_check("Q / E elle seçilen yüksekliğin yerini alır", scene.altitude.manual_height < 0.0, scene.altitude.manual_height)
	_press_mouse(scene, MOUSE_BUTTON_LEFT, steer_origin)
	_release_mouse(scene, MOUSE_BUTTON_LEFT, steer_origin + Vector2(2, 1))
	_check("sürüklemeden sol tık yönlendirmez", not scene.steering, [])
	aircraft.command_move(aircraft.get_base_position() + Vector2(0, -300))
	_check("sağ tık komutu otomatik rotaya döndürür", aircraft.phase == aircraft.Phase.ENROUTE and aircraft.manual_turn == 0.0, aircraft.phase)
	# Harita kenarında dışarı çıkmaz
	aircraft.command_steer(0.0)
	aircraft.position = Vector2(200, 1500)
	aircraft.rotation = -PI / 2.0   # batıya
	var steer_leftmost := 1e9
	for i in 200:
		aircraft.tick(0.1)
		steer_leftmost = minf(steer_leftmost, aircraft.position.x)
	_check("elle uçarken harita kenarında içeri döner", steer_leftmost > 0.0 and aircraft.position.x > 100.0, [steer_leftmost, aircraft.position])
	aircraft.position = aircraft.get_base_position() + Vector2(0, -400)
	aircraft.command_steer(0.5)
	aircraft.energy = 1.0
	aircraft.tick(0.1)
	_check("düşük enerjide elle uçuş biter, üsse döner", aircraft.state == aircraft.State.RETURNING
		and not aircraft.command_steer(1.0), [aircraft.state, aircraft.phase])
	aircraft.energy = aircraft.max_energy
	var glide: Array = []   # son yaklaşmada: [teker koymaya kalan yol, pistten yükseklik]
	for i in 1500:
		aircraft.tick(0.1)
		scene.altitude.tick(0.1)
		if aircraft.phase == aircraft.Phase.FINAL:
			glide.append([aircraft.get_glide_distance(), scene.altitude.altitude])
		if aircraft.is_docked():
			break
	_check("elle uçuştan sonra iner; yerde yönlendirilemez", aircraft.is_docked() and not aircraft.command_steer(1.0), aircraft.phase)
	# Süzülüş: pist uzantısında uzaktan başlar, yükseklik (deniz seviyesinden) yola oranla azalır (düşer gibi değil).
	var steady: bool = glide.size() > 50 and glide[0][0] >= 400.0   # pist başına 500 m (400 birim) kala hizalı
	var steepest := 0.0
	for i in range(10, glide.size()):
		var run: float = glide[i - 10][0] - glide[i][0]
		if run > 1.0:
			steepest = maxf(steepest, (glide[i - 10][1] - glide[i][1]) / run)
	_check("pist başına 500 m kala hizalanır, alçalma açısı sınırlı", steady and steepest < 0.3,
		[glide.size(), glide.slice(0, 1), steepest])
	aircraft.energy = aircraft.max_energy

	# Nehir suyu ve bitki örtüsü
	var terrain_model: RefCounted = scene.world.model
	_check("iki nehirde su yüzeyi var", terrain_model.rivers.size() == 2 and scene.world.river_view.get_child_count() == 2, terrain_model.rivers.size())
	# Arazi resmi bölge boyuna tamamlanır; artan şerit kenar değerini alır (harita sınırında köpük çizgisi olmaz).
	var sample := Image.create_empty(250, 250, false, Image.FORMAT_RF)
	sample.fill(Color(-30.0, 0, 0))
	sample.set_pixel(249, 100, Color(-12.0, 0, 0))
	var grown: Image = load("res://scripts/view3d/terrain_builder.gd").pad_to_regions(sample)
	_check("arazi resmi bölge boyuna kenar değeriyle tamamlanır (0 kalmaz)", grown.get_width() == 256 and grown.get_height() == 256
		and is_equal_approx(grown.get_pixel(255, 255).r, -30.0) and is_equal_approx(grown.get_pixel(253, 100).r, -12.0)
		and is_equal_approx(grown.get_pixel(10, 252).r, -30.0), [grown.get_width(), grown.get_pixel(255, 255).r])
	var uphill := 0.0
	var highest_mouth_half := 0.0
	for river in terrain_model.rivers:
		var bed: PackedFloat32Array = river["bed"]
		for i in range(1, bed.size()):
			uphill = maxf(uphill, bed[i] - bed[i - 1])
		for i in range(bed.size() / 2, bed.size()):
			highest_mouth_half = maxf(highest_mouth_half, bed[i])
	_check("nehir yatağı kaynaktan denize yükselmez", uphill < 0.01, uphill)
	_check("nehirlerin alt yarısı dağa çıkmaz", highest_mouth_half < 45.0, highest_mouth_half)
	var covered := 0
	var samples := 0
	for river in terrain_model.rivers:
		var path: PackedVector2Array = river["path"]
		for i in range(14, int(river["mouth"]) - 8):
			samples += 1
			if terrain_model.get_height(path[i]) < river["bed"][i] + 1.0:
				covered += 1
	_check("su yatağın üstünde kalır, zemin delmez", covered >= samples * 0.97, [covered, samples])
	var vegetation: Node3D = scene.world.vegetation
	var planted: Array = Array(vegetation.forest_positions) + Array(vegetation.scatter_positions)
	_check("bitkiler suda ve üs çevresinde değil", planted.size() > 3000 and planted.all(func(at):
		var point := Vector2(at.x, at.z)
		return not vegetation.is_wet(point) and point.distance_to(terrain_model.base_position) > 200.0), planted.size())
	var drawn := func() -> int:
		var total := 0
		for child in vegetation.get_children():
			var multi: MultiMesh = child.multimesh
			total += multi.instance_count if multi.visible_instance_count < 0 else multi.visible_instance_count
		return total
	vegetation.set_density(1.0)
	var full: int = drawn.call()
	vegetation.set_density(0.25)
	_check("düşük kalitede ek bitkiler seyrelir, ormanlar kalır", drawn.call() < full
		and drawn.call() >= vegetation.forest_positions.size(), [drawn.call(), full])

	# Görüntü kalitesi
	var sun: DirectionalLight3D = scene.world.sun
	_check("varsayılan görüntü Orta, kenar yumuşatma SMAA", scene.quality_control.buttons["medium"].button_pressed
		and is_equal_approx(root.scaling_3d_scale, 0.75) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR and sun.shadow_enabled and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA and root.msaa_3d == Viewport.MSAA_DISABLED, root.scaling_3d_scale)
	scene.quality_control.buttons["low"].pressed.emit()
	_check("Düşük: gölge yok, 3D çözünürlük azalır, kenar yumuşatma yok", is_equal_approx(root.scaling_3d_scale, 0.67) and not sun.shadow_enabled
		and root.msaa_3d == Viewport.MSAA_DISABLED and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED,
		root.scaling_3d_scale)
	OptionsService.save_volume_percent(40)
	_check("kalite ve ses birbirini silmez", OptionsService.load_quality("") == "low"
		and OptionsService.load_volume_percent(100) == 40, [])
	scene.quality_control.buttons["high"].pressed.emit()
	_check("Yüksek: %90, gölge açık, kenar yumuşatma SMAA", is_equal_approx(root.scaling_3d_scale, 0.9) and sun.shadow_enabled
		and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA, root.screen_space_aa)
	scene.quality_control.buttons["ultra"].pressed.emit()
	_check("Ultra: tam çözünürlük (keskinleştirme yok) ve SSAO", is_equal_approx(root.scaling_3d_scale, 1.0) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR
		and scene.world.environment.ssao_enabled, root.scaling_3d_scale)
	scene.quality_control.buttons["auto"].pressed.emit()
	_check("otomatik seçim orta ile başlar", scene._quality.automatic and scene._quality.active == "medium"
		and OptionsService.load_quality("") == "auto" and not scene.world.environment.ssao_enabled, scene._quality.active)
	scene.quality_control.buttons["medium"].pressed.emit()
	_check("elle seçim otomatik geçişi durdurur", not scene._quality.automatic, scene._quality.active)
	OptionsService.save_quality("medium")
	OptionsService.save_volume_percent(100)

	# Görevi bırak → sonuç → tekrar dene yine 3D
	scene.set_process(true)
	scene._hud.abandon_button.pressed.emit()
	scene._hud.abandon_dialog.confirmed.emit()
	var results: Node = await _wait_scene("DebriefingScreen")
	_check("görevi bırakınca sonuç ekranı", results != null and results.result["reason"] == "abandoned"
		and results.result["mission_id"] == "sample_basic", current_scene)
	SceneFlow.start_mission(self, catalog, {"light": 1}, "cloudy", "sample_basic", "ac_2")
	scene = await _wait_scene("MissionScene")
	_check("yeni 3D görev temiz başlar", scene != null and scene.get("world") != null and scene._clock.elapsed < 2.0
		and scene.altitude.level == 1, [])
	scene.queue_free()
	await process_frame
	await _strike(catalog)
	current_scene.queue_free()
	await process_frame
	await _defense(catalog)
	if current_scene != null:
		current_scene.queue_free()
	await process_frame
	await _recon(catalog)
	if current_scene != null:
		current_scene.queue_free()
	await process_frame
	await _content(catalog)
	if current_scene != null:
		current_scene.queue_free()
	await process_frame
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## "Örnek A" baştan sona: bul, seç, vur, üsse dön, kazan.
func _strike(catalog: RefCounted) -> void:
	SceneFlow.start_mission(self, catalog, {"light": 8}, "clear", "sample_basic", "ac_1")
	await process_frame
	var scene: Node = await _wait_scene("MissionScene")
	scene.set_process(false)
	scene.effects_3d.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var combat: RefCounted = scene._combat
	var credits_before: int = SaveService.load_or_create(catalog)["state"].credits
	combat.hit_modifier = 100.0   # sonuç zara bağlı kalmasın
	var depot: Node2D = scene._find_ground_object("depot_01")
	var radar: Node2D = scene._find_ground_object("radar_01")
	var depot_view: Node3D = scene.target_views["depot_01"]
	_check("hedefler kurulur, keşfedilene dek sis altında gizli", scene.target_views.size() == 2 and not depot_view.visible
		and not depot.visible and scene.fog_3d.veil_quads > 1000, [scene.target_views.keys(), scene.fog_3d.veil_quads])

	aircraft.command_move(depot.position + Vector2(-150, 0))
	_fly(scene, 90.0, func(): return depot.visible and aircraft.position.distance_to(depot.position) < 165.0)
	scene.refresh_view()
	_check("yaklaşınca depo görünür", depot.visible and depot_view.visible, [aircraft.position, depot.position])
	var guards: Node3D = depot_view.soldiers
	_check("deponun çevresinde askerler devriye gezer", guards != null and guards.count() >= 6 and guards.count() <= 10 and guards.prone_count() == 0,
		guards.count() if guards != null else -1)
	var barracks: Array = depot_view.buildings
	_check("deponun çevresinde kışla, karada ve hedefe dönük", barracks.size() == 1 and barracks[0].name == "Camp_barracks"
		and barracks[0].visible and scene.terrain.get_height(Vector2(barracks[0].global_position.x, barracks[0].global_position.z)) > 1.5
		and (depot_view.position - barracks[0].global_position).normalized().dot(barracks[0].global_basis.z) > 0.95,
		barracks.size())
	var clear := true
	for spot in scene.camp_spots:
		for guard in guards.get_children():
			var at := Vector2(guard.global_position.x, guard.global_position.z)
			if at.distance_to(spot["position"]) < float(spot["radius"]):
				clear = false
	_check("askerler binaların içinde durmaz", clear, scene.camp_spots.size())

	# Kamera hedefe baksın, ekran noktasından seç ve vur
	scene.camera_rig.set_chase(false)
	scene.camera_rig._focus = depot_view.position
	scene.camera_rig._follow = false
	scene.camera_rig._distance = 260.0
	scene.camera_rig._apply()
	var screen: Vector2 = scene.camera_rig.camera.unproject_position(depot_view.get_aim_point())
	_check("ekrandaki hedef bulunur, boş yerde bulunmaz", scene.target_at(screen) == depot
		and scene.target_at(screen + Vector2(400, 200)) == null, screen)
	_press_mouse(scene, MOUSE_BUTTON_LEFT, screen)
	_release_mouse(scene, MOUSE_BUTTON_LEFT, screen)
	_check("sol tık hedef bilgisini açar", scene._hud.target_info.visible
		and scene._hud.target_info.get_text().contains("Depo"), scene._hud.target_info.get_text())
	_press_mouse(scene, MOUSE_BUTTON_LEFT, screen + Vector2(500, 0))
	_release_mouse(scene, MOUSE_BUTTON_LEFT, screen)
	_check("sürükleme tık sayılmaz", scene._hud.target_info.visible, [])

	aircraft.select_munition("light")
	scene.refresh_view()
	_check("seçili mühimmatın menzil halkası", scene.range_rings["light"].visible
		and is_equal_approx(scene.range_rings["light"].radius, 360.0 * scene.sight.weapon_factor())
		and scene.min_range_ring.visible and scene.min_range_ring.radius == 130.0, scene.range_rings.keys())
	var ammo: int = aircraft.get_ammo("light")
	_press_mouse(scene, MOUSE_BUTTON_RIGHT, screen)
	_check("sağ tık atış yapar; hasar varışta", aircraft.get_ammo("light") == ammo - 1 and depot.hp == 100
		and combat.in_flight() == 1 and scene.effects_3d.munitions_in_flight() == 1, [depot.hp, aircraft.get_ammo("light")])
	_check("görüntü mühimmat varana dek değişmez", depot_view.shown_hp == 100 and depot_view.shown_state == 0, depot_view.shown_hp)
	_advance_effects(scene, 2.0)
	for i in 100:
		guards.update(0.1)
	_check("hedef vurulunca askerler kaçıp yere yatar", guards.prone_count() == guards.count(), guards.prone_count())
	_check("varınca hasar görünür", scene.effects_3d.munitions_in_flight() == 0 and depot_view.shown_hp == 70
		and depot_view.shown_state == 1 and depot_view.label.text.contains("70/100"), depot_view.label.text)
	for i in 3:
		scene.command_at(screen)
	_advance_effects(scene, 2.5)
	_check("depo yıkılır: yoğun duman ve çarpı işareti", depot.is_disabled and depot_view.shown_state == 4
		and depot_view.label.text.begins_with("✕") and scene.effects_3d.smoke_level("depot_01") == 3, depot_view.label.text)
	_press_action(scene, &"pause_toggle")
	var held: int = scene.effects_3d.count("smoke")
	await process_frame
	scene.effects_3d._process(1.0)
	_check("duraklatmada efektler donar", scene.effects_3d.count("smoke") == held, [held, scene.effects_3d.count("smoke")])
	_press_action(scene, &"pause_toggle")

	# Atak dairesi (KURALLAR §57): menzil dışındaki hedefe sağ tık uçağı daireye götürür, atış kendiliğinden olur.
	combat.hit_modifier = -100.0
	var far := radar.position + Vector2(-760, 0)
	aircraft.command_move(far)
	_fly(scene, 90.0, func(): return aircraft.position.distance_to(far) < 40.0)
	var sensor: Vector3 = scene.aircraft_view.get_sensor_point()
	_check("sensör ışınları burundan çıkar", scene.sensor_rays.visible
		and (Vector2(sensor.x, sensor.z) - aircraft.position).dot(aircraft.get_forward()) > 4.0
		and is_equal_approx(scene.camera_cone.center.x, sensor.x), [sensor, aircraft.position])
	var before: int = aircraft.get_ammo("light")
	scene.begin_attack(radar)
	_check("menzil dışında atak: daireye gider, atış bekler", scene.attack_pending and aircraft.is_orbiting()
		and aircraft.get_ammo("light") == before, [scene.attack_pending, aircraft.phase])
	_fly(scene, 90.0, func(): return not scene.attack_pending)
	var reach: float = combat.get_reach("light")
	_check("menzile girince atış kendiliğinden yapılır", aircraft.get_ammo("light") == before - 1
		and aircraft.position.distance_to(radar.position) <= reach + 1.0, [aircraft.position.distance_to(radar.position), reach])
	_fly(scene, 40.0, func(): return false)
	var radius: float = scene.attack_radius()
	_check("uçak hedefin çevresinde daire çizer, kamera hedefi izler", aircraft.is_orbiting() and scene.attack_target == radar
		and absf(aircraft.position.distance_to(radar.position) - radius) < radius * 0.3
		and scene.camera_rig._target_focus != null, [aircraft.position.distance_to(radar.position), radius])
	scene.refresh_view()
	# Saldırı görünümü (KURALLAR §66): kamera daralır, uçak hedefin önüne geçmez, örtüler hedefte saydamlaşır.
	var rig: Node3D = scene.camera_rig
	rig.target_blend = 1.0
	rig._apply()
	var cam: Camera3D = rig.camera
	var aim_point: Vector3 = scene.target_views["radar_01"].get_aim_point()
	var to_target := cam.global_position.direction_to(aim_point)
	var to_plane := cam.global_position.direction_to(scene.aircraft_view.global_position)
	_check("saldırıda kamera yakınlaşır, uçak hedefi örtmez", cam.fov < 62.0 and rad_to_deg(to_target.angle_to(to_plane)) > cam.fov * 0.12,
		[cam.fov, rad_to_deg(to_target.angle_to(to_plane))])
	# Hedef görüntüsü penceresi (KURALLAR §66): atakta, orta/yüksek kademede sensörden hedefe yakın görüntü.
	var window: Control = scene.target_window
	var win_settings: Dictionary = scene._view_settings["target_window"]
	var level_before: int = scene.altitude.level
	scene.altitude.set_level(1)
	scene.refresh_view()
	_check("alçak kademede hedef penceresi kapalı", not window.visible, scene.altitude.level)
	scene.altitude.set_level(3)
	scene.refresh_view()
	var win_cam: Camera3D = window.camera
	var win_dir: Vector3 = -win_cam.global_basis.z
	_check("yüksek kademede atakta hedef penceresi açık: kamera sensörde, hedefe bakar, örtü katmanı çizilmez",
		window.visible and win_cam.global_position.distance_to(scene.aircraft_view.get_sensor_point()) < 5.0
		and win_dir.dot(win_cam.global_position.direction_to(aim_point)) > 0.99
		and win_cam.fov >= float(win_settings["min_fov"]) and win_cam.fov <= float(win_settings["max_fov"])
		and not win_cam.get_cull_mask_value(window.OVERLAY_LAYER) and scene.sensor_rays.layers == window.OVERLAY_LAYER
		and scene.scan_ring.layers == window.OVERLAY_LAYER and window.caption.text.contains(radar.display_name),
		[window.visible, win_cam.fov, window.caption.text, win_dir.dot(win_cam.global_position.direction_to(aim_point))])
	# Sensör ekranı seçimi (KURALLAR §66): kapalı, kamera, termal, otomatik (akşam ve gece termal).
	var hud3d: Node = scene._hud
	var daytime_before: String = scene.daytime_id
	hud3d.choose_sensor("off")
	scene.refresh_view()
	_check("sensör ekranı kapalıyken pencere açılmaz", not window.visible, null)
	hud3d.choose_sensor("camera")
	scene.refresh_view()
	_check("kamera seçiminde renkli görüntü: termal katman ve gölgelendirici yok", window.visible and not window.thermal
		and not win_cam.get_cull_mask_value(window.HEAT_LAYER) and window._rect.material == null
		and not win_cam.get_cull_mask_value(window.LABEL_LAYER)
		and window.caption.text == Texts.t("hud2.target_window", [radar.display_name]), [window.thermal, window.caption.text])
	hud3d.choose_sensor("thermal")
	scene.refresh_view()
	_check("termal seçiminde sıcak katman çizilir, görüntü gri tona çevrilir, başlık TERMAL", window.thermal
		and win_cam.get_cull_mask_value(window.HEAT_LAYER) and window._rect.material is ShaderMaterial
		and not win_cam.get_cull_mask_value(window.LABEL_LAYER) and scene.camera_rig.camera.get_cull_mask_value(window.LABEL_LAYER)
		and scene.target_views["radar_01"].label.layers == 1 << (window.LABEL_LAYER - 1)
		and not scene.camera_rig.camera.get_cull_mask_value(window.HEAT_LAYER)
		and window.caption.text == Texts.t("hud2.target_window_thermal", [radar.display_name]), [window.thermal, window.caption.text])
	hud3d.choose_sensor("auto")
	scene.daytime_id = "noon"
	scene.refresh_view()
	var auto_noon: bool = window.thermal
	scene.daytime_id = "night"
	scene.refresh_view()
	var night_gain: float = window._thermal_material.get_shader_parameter("gain")
	_check("otomatik: öğlen kamera, gece termal (gece arazi parlaklığı yükseltilir)", not auto_noon and window.thermal
		and is_equal_approx(night_gain, float(win_settings["thermal"]["gain"]["night"])), [auto_noon, window.thermal, night_gain])
	scene.daytime_id = daytime_before
	hud3d.choose_sensor("camera")
	scene.refresh_view()
	var heat_parts: Array = scene.target_views["radar_01"]._model.find_children("*", "MeshInstance3D", true, false)
	var cold: Array = (win_settings["thermal"]["cold_surfaces"] as Array).map(func(value): return int(value))
	var is_cold := func(p: MeshInstance3D) -> bool:
		var skin := p.material_override as ShaderMaterial
		return skin != null and cold.has(int(skin.get_shader_parameter("surface")))
	_check("sıcaklık malzemesi vurgunun ikinci geçişi; beton zemin gibi soğuk yüzeylerde kapalı", not heat_parts.is_empty()
		and heat_parts.all(func(p): return (p.material_overlay as ShaderMaterial).next_pass is ShaderMaterial)
		and heat_parts.any(is_cold) and not heat_parts.all(is_cold)
		and heat_parts.all(func(p): return (p.get_instance_shader_parameter("heat") == 0.0) == is_cold.call(p)),
		[heat_parts.size(), heat_parts.filter(is_cold).size()])
	# Uçan mühimmat termalde sıcak; köprü gibi soğuk cisimler bütünüyle soğuk.
	var flying_before: int = scene.effects_3d._munitions.size()
	scene.effects_3d.launch(Vector3(0, 500, 0), Vector3(50, 500, 0), 5.0, func(): pass)
	var shell: Node3D = scene.effects_3d._munitions[flying_before]["node"]
	_check("uçan mühimmatın parçaları sıcaklık malzemesi taşır", scene.effects_3d.heat_material is ShaderMaterial
		and shell.get_child_count() > 0 and shell.get_children().all(func(p): return p.material_overlay == scene.effects_3d.heat_material), null)
	scene.effects_3d._munitions.remove_at(flying_before)
	shell.free()
	# Uçan mühimmat kendi biçimiyle çizilir (KURALLAR §42): bomba motorsuzdur, alev ve duman izi yoktur.
	scene.effects_3d.launch(Vector3(0, 500, 0), Vector3(50, 500, 0), 5.0, func(): pass, Callable(), false, 0.0, "bomb")
	var bomb_entry: Dictionary = scene.effects_3d._munitions[flying_before]
	var bomb_node: Node3D = bomb_entry["node"]
	scene.effects_3d.launch(Vector3(0, 500, 0), Vector3(50, 500, 0), 5.0, func(): pass, Callable(), false, 0.0, "rocket")
	var rocket_entry: Dictionary = scene.effects_3d._munitions[flying_before + 1]
	_check("uçan bomba: biçim modeli var, motorsuz (alev yok); roket motorlu", bomb_node.get_meta("shape") == "bomb"
		and not bomb_entry["powered"] and rocket_entry["powered"] and bomb_node.get_child_count() == 1
		and (rocket_entry["node"] as Node3D).get_child_count() == 2
		and bomb_node.find_children("*", "MeshInstance3D", true, false).all(func(p): return p.material_overlay == scene.effects_3d.heat_material),
		[bomb_node.get_child_count(), bomb_entry["powered"]])
	for entry in [rocket_entry, bomb_entry]:
		scene.effects_3d._munitions.erase(entry)
		(entry["node"] as Node3D).free()
	# Patriot önleyicisi (KURALLAR §156): PAC-3 biçimi, motorlu.
	scene.effects_3d.launch(Vector3(0, 500, 0), Vector3(50, 500, 0), 5.0, func(): pass, Callable(), false, 0.0, "pac3")
	var pac3_entry: Dictionary = scene.effects_3d._munitions[flying_before]
	_check("PAC-3 önleyicisi: gövde, burun, kuşak, sekiz kanat ve motor alevi", pac3_entry["powered"]
		and (pac3_entry["node"] as Node3D).get_child_count() == 12, (pac3_entry["node"] as Node3D).get_child_count())
	scene.effects_3d.launch(Vector3(0, 500, 0), Vector3(50, 500, 0), 5.0, func(): pass, Callable(), false, 65.0, "48n6")
	var s300_entry: Dictionary = scene.effects_3d._munitions[flying_before + 1]
	_check("48N6 füzesi: gövde, burun, iki kuşak, dört kanat ve motor alevi", s300_entry["powered"]
		and (s300_entry["node"] as Node3D).get_child_count() == 9, (s300_entry["node"] as Node3D).get_child_count())
	scene.effects_3d._munitions.erase(s300_entry)
	(s300_entry["node"] as Node3D).free()
	var smoke_before: int = scene.effects_3d.count("smoke")
	var fire_before: int = scene.effects_3d.count("fire")
	scene.effects_3d.launch_blast(Vector3(0, 500, 0), Vector3(0, 0.6, -0.8))
	_check("kanisterden çıkışta ağızda alev ve duman bulutu", scene.effects_3d.count("smoke") == smoke_before + 9
		and scene.effects_3d.count("fire") == fire_before + 5, [scene.effects_3d.count("smoke"), scene.effects_3d.count("fire")])
	scene.effects_3d._munitions.erase(pac3_entry)
	(pac3_entry["node"] as Node3D).free()
	var probe_view: Node3D = GroundTargetView.new()
	root.add_child(probe_view)
	probe_view.setup(radar, Vector3.ZERO, radar.get_visual_size(), scene.effects_3d)
	probe_view.add_highlight(scene.target_views["radar_01"]._model.find_children("*", "MeshInstance3D", true, false)[0].material_overlay, range(32))
	_check("soğuk cisimde bütün parçalar soğuk (köprü: cold_shapes)", (win_settings["thermal"]["cold_shapes"] as Array).has("bridge")
		and probe_view._model.find_children("*", "MeshInstance3D", true, false).all(func(p): return p.get_instance_shader_parameter("heat") == 0.0), null)
	probe_view.free()
	hud3d.choose_sensor("auto")
	rig.set_inside(true)
	scene.refresh_view()
	_check("içeriden görünümde hedef penceresi kapalı", not window.visible, null)
	rig.set_inside(false)
	scene.altitude.set_level(level_before)
	scene.refresh_view()
	# Delik hesabı boyu belli bir görüntüde denenir (ekransız çalışmada ana pencerenin boyu gerçek değil).
	var holder := SubViewport.new()
	holder.size = Vector2i(1280, 720)
	root.add_child(holder)
	var probe := Camera3D.new()
	holder.add_child(probe)
	probe.current = true
	probe.global_position = aim_point + Vector3(0, 300, 300)
	probe.look_at(aim_point)
	var holes: Array = scene.overlay_clearing.compute(probe, scene.target_views.values(), radar)
	var aim_at := probe.unproject_position(aim_point) / Vector2(1280, 720)
	var parts: Array = scene.target_views["radar_01"]._model.find_children("*", "MeshInstance3D", true, false)
	_check("hedef modelinin bütün parçalarında vurgu var", not parts.is_empty()
		and parts.all(func(p): return p.material_overlay is ShaderMaterial), parts.size())
	_check("örtüler saldırılan hedefin çevresinde saydamlaşır", not holes.is_empty()
		and Vector2(holes[0].x, holes[0].y).distance_to(aim_at) < 0.01 and holes[0].z * 720.0 >= 28.0, [holes, aim_at])
	holder.queue_free()
	var marks: Array = scene.target_reticle.get_shown()
	_check("saldırılan hedefe nişangah, araziyi aşan kamera görüşü", marks.filter(func(m): return m["attack"]).size() == 1
		and scene.camera_rig._sight_lift(scene.camera_rig.camera.global_position, scene.target_views["radar_01"].get_aim_point() - Vector3(0, 8, 0)) < 60.0,
		[marks.size(), scene.camera_rig._sight_raise])
	_advance_effects(scene, 5.0)   # otomatik atışın mühimmatı varsın
	combat.request_attack(aircraft, radar)
	_advance_effects(scene, 0.0)
	_check("ıskada hedef sağlam kalır", radar.hp == 60 and scene.effects_3d.munitions_in_flight() == 1, radar.hp)
	_advance_effects(scene, 3.0)   # dairede hedefe uzaklık ~180: uçuş ~2 sn
	_check("ıska toz kaldırır", scene.effects_3d.count("dust") > 0, [])
	combat.hit_modifier = 100.0
	for i in 2:
		combat.request_attack(aircraft, radar)
	_advance_effects(scene, 2.5)
	_check("radar da yıkılır", radar.is_disabled and scene.target_views["radar_01"].shown_state == 4, radar.hp)
	_check("üsse dönmeden görev bitmez", scene._controller.status == scene._controller.Status.RUNNING, [])

	aircraft.command_move(aircraft.get_base_position())
	scene.set_process(true)
	for i in 3000:
		if not is_instance_valid(scene) or scene._controller.status != scene._controller.Status.RUNNING:
			break
		scene._advance(0.1)
	var results: Node = await _wait_scene("DebriefingScreen")
	_check("görev 3D'de kazanılır", results != null and results.result["success"], current_scene)
	var credits_after: int = SaveService.load_or_create(catalog)["state"].credits
	_check("filo ve ekonomi 3D sonucunu işler: kredi artar", credits_after > credits_before, [credits_before, credits_after])


## Büyütülmüş haritada konumlar görev dosyasındakinden bu kadar kaydırılmıştır.
const SHIFT := Vector2(512, 512)


func _place(scene: Node, at: Vector2, height: float) -> void:
	scene._aircraft.position = at + SHIFT
	scene.altitude.altitude = height
	scene.aircraft_view.position = Vector3(scene._aircraft.position.x, height, scene._aircraft.position.y)


func _defense_ticks(scene: Node, seconds: float) -> void:
	for i in int(seconds * 10.0):
		scene._defense_system.tick(0.1)


func _defense(catalog: RefCounted) -> void:
	SceneFlow.start_mission(self, catalog, {"light": 6}, "clear", "sample_standard", "ac_1")
	await process_frame
	var scene: Node = await _wait_scene("MissionScene")
	scene.set_process(false)
	scene.effects_3d.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var sight: RefCounted = scene.sight
	var defense: Node2D = scene._find_ground_object("defense_01")
	_check("savunma isabet kuralları ve havası yüklenir", scene._defense_system.hit_rules.has("range_penalty")
		and float(scene._defense_system.weather_modifiers["radar"]) == 0.0 and float(scene._defense_system.weather_modifiers["infrared"]) == 0.0,
		scene._defense_system.weather_modifiers)
	var view: Node3D = scene.target_views["defense_01"]
	var source: Array = catalog.get_mission("sample_standard")["air_defense_spawns"][0]["position"]
	_check("harita büyür, konumlar kayar, veri dosyası değişmez", scene.terrain.size * scene.terrain.cell == 3072.0
		and defense.position == Vector2(source[0], source[1]) + SHIFT and source[0] == 1000
		and aircraft.get_base_position() == Vector2(1536, 1962), [scene.terrain.size, defense.position])
	_check("kademeye göre fark etme çarpanı", is_equal_approx(sight.detection_factor(20), 0.55) and is_equal_approx(sight.detection_factor(45), 0.625) and is_equal_approx(sight.detection_factor(60), 0.7)
		and is_equal_approx(sight.detection_factor(100), 0.775) and is_equal_approx(sight.detection_factor(500), 1.0),
		sight.detection_factor(100))

	var behind := Vector2(1000, 1200)     # güney sırtının arkası
	var open := Vector2(880, 1120)        # güneybatı geçidi (170 birim)
	_place(scene, behind, 60)
	_check("alçakta sırt arkasında görülmez", not sight.defense_sees(defense.position, defense.weapon_range), [])
	_defense_ticks(scene, 12.0)
	scene._hud.instrument_panel.refresh()
	_check("saklanırken kilit, ateş ve tehdit uyarısı yok", not defense.is_locking() and aircraft.hp == aircraft.max_hp
		and not scene._hud.instrument_panel.threat_warning, [aircraft.hp])
	_check("yüksekte aynı yerde görülür", _sees_at(scene, defense, behind, 360), [])
	_place(scene, open, 140)
	_check("açıkta görülür", sight.defense_sees(defense.position, defense.weapon_range), [])
	var far := defense.position - SHIFT + Vector2(-0.7, 0.7) * 230.0
	_check("alçakta fark etme menzili kısalır (230 birim)", not _sees_at(scene, defense, far, 60)
		and _sees_at(scene, defense, far, 360), far)

	# Atış için görüş hattı
	aircraft.select_munition("light")
	_place(scene, behind - Vector2(0, 40), 60)
	var ammo: int = aircraft.get_ammo("light")
	var blocked: Dictionary = scene._combat.request_attack(aircraft, defense)
	_check("sırt arkasından atış reddedilir", not blocked["ok"] and blocked["reason"] == "no_line_of_sight"
		and aircraft.get_ammo("light") == ammo, blocked["reason"])
	_place(scene, open, 140)
	scene._combat.hit_modifier = -100.0
	var shot: Dictionary = scene._combat.request_attack(aircraft, defense)
	_check("görüş varken atış yapılır", shot["ok"], shot["reason"])

	# Keşfedilmemiş savunma yerini belli etmez; keşfedilince görünür, örtü ve çizgi çıkar
	scene.altitude.set_level(2)   # Orta'dan Alçak'a inilecek
	_check("keşfedilmeden savunma ve örtü görünmez", not view.visible and scene.coverage.cell_count("defense_01") == 0, [])
	scene._update_fog(false)
	defense.visible = true
	scene.refresh_view()
	var cells: int = scene.coverage.cell_count("defense_01")
	_check("keşfedilince araç, görüş örtüsü ve kırmızı çizgi", view.visible and cells > 100 and view.sight_state == "seen", [cells, view.sight_state])
	_press_action(scene, &"altitude_down")
	scene.refresh_view()
	_check("alçak kademede örtü küçülür", scene.coverage.cell_count("defense_01") < cells * 0.8,
		[cells, scene.coverage.cell_count("defense_01")])
	_press_action(scene, &"coverage_toggle")
	scene.refresh_view()
	_check("C örtüyü kapatır", scene.coverage.cell_count("defense_01") == 0, [])
	_place(scene, behind, 60)
	scene.refresh_view()
	_check("saklanırken çizgi yeşil", view.sight_state == "hidden", view.sight_state)

	# İsabet alan uçaktan duman ve alev (KURALLAR §42)
	var effects: Node = scene.effects_3d
	var smokes: int = effects.count("smoke")
	scene._update_damage_trail(0.5)
	_check("sağlam uçak tütmez", effects.count("smoke") == smokes, effects.count("smoke"))
	aircraft.hp = int(aircraft.max_hp * 0.3)
	scene._on_defense_effect({"defense_id": "defense_01", "hit": true})
	smokes = effects.count("smoke")   # fırlatıcının ağzındaki duman uçağın dumanı değildir (§207)
	scene._update_damage_trail(0.5)
	_check("isabet görüntüde varmadan duman ve iz çıkmaz", effects.count("smoke") == smokes and scene.shown_health == 1.0
		and scene.aircraft_view.get_damage_hits().is_empty(), scene.shown_health)
	scene._cues.advance(1.0)
	smokes = effects.count("smoke")
	var fires: int = effects.count("fire")
	scene._update_damage_trail(0.5)
	var damage_point: Vector3 = scene.aircraft_view.get_damage_point()
	_check("isabet varınca uçaktan koyu duman ve alev çıkar", effects.count("smoke") >= smokes + 2
		and effects.count("fire") >= fires + 4 and damage_point.distance_to(scene.aircraft_view.global_position) < 30.0,
		[effects.count("smoke") - smokes, effects.count("fire") - fires, damage_point])
	var skins: Array = scene.aircraft_view._skins
	var hits: Array = scene.aircraft_view.get_damage_hits()
	var hit: Vector4 = hits[0] if hits.size() == 1 else Vector4.ZERO
	var wing: Vector3 = scene.aircraft_view._damage_local
	_check("isabet gövdede iz bırakır: kanatta, yanık, şarapnel deliği ve kor", hits.size() == 1 and not skins.is_empty()
		and Vector3(hit.x, hit.y, hit.z).distance_to(wing) < scene.aircraft_view._span * 0.15
		and skins.all(func(m): return m.get_shader_parameter("hit_count") == 1 and m.get_shader_parameter("pits") > 0.5 and m.get_shader_parameter("burn") == 1.0),
		[hits, wing])
	var store_skins: Array = []
	for store in scene.aircraft_view.find_children("Store", "Node3D", true, false):
		for part in store.find_children("*", "MeshInstance3D", true, false):
			if part.material_override is ShaderMaterial:
				store_skins.append(part.material_override)
	_check("mühimmatta iz çıkmaz", store_skins.all(func(m): return not skins.has(m) and m.get_shader_parameter("hit_count") in [null, 0]),
		store_skins.size())
	aircraft.hp = int(aircraft.max_hp * 0.05)
	scene._on_defense_effect({"defense_id": "defense_01", "hit": true})
	scene._cues.advance(1.0)
	_check("ikinci isabet başka yerde ikinci iz", scene.aircraft_view.get_damage_hits().size() == 2
		and Vector3(hits[1].x, hits[1].y, hits[1].z).distance_to(Vector3(hit.x, hit.y, hit.z)) > hit.w, hits)
	aircraft.hp = aircraft.max_hp
	smokes = effects.count("smoke")
	scene._update_damage_trail(0.5)
	_check("onarılan uçak tütmez, izler silinir", scene.shown_health == 1.0 and effects.count("smoke") == smokes
		and scene.aircraft_view.get_damage_hits().is_empty()
		and skins.all(func(m): return m.get_shader_parameter("hit_count") == 0 and m.get_shader_parameter("burn") == 0.0), scene.shown_health)

	# Vurulup düşme
	_place(scene, open, 140)
	defense.hit_chance = 100.0
	defense.damage_to_aircraft = 1000
	_defense_ticks(scene, 20.0)
	_check("açıkta kalan uçak vurulup düşer", aircraft.is_disabled and aircraft.disabled_reason == "hp", aircraft.hp)
	var ground_y: float = scene.world.ground(aircraft.position).y
	scene.refresh_view()
	var top: float = scene.aircraft_view.position.y
	scene._cues.advance(1.0)
	_check("vurulan uçak havada kaybolmaz, yanarak düşmeye başlar", scene.aircraft_view.is_falling() and scene.aircraft_view.visible
		and scene.shown_health == 0.0 and not scene.camera_rig.inside, [top - ground_y, scene._clock.multiplier])
	var crash_fires: int = scene.effects_3d.count("fire")
	var steps := 0
	while scene.aircraft_view.is_falling() and steps < 600:
		scene._advance_crash(1.0 / 30.0)
		steps += 1
	var wreck: Vector3 = scene.aircraft_view.position
	_check("yaklaşık 3 sn'de yere düşer, ileri savrulur, yerde patlar ve tüter", not scene.aircraft_view.is_falling()
		and not scene.aircraft_view.visible and steps > 60 and steps < 150 and scene.effects_3d.smoke_level("aircraft") == 3
		and scene.effects_3d.count("fire") > crash_fires and Vector2(wreck.x, wreck.z).distance_to(aircraft.position) > 20.0
		and absf(wreck.y - scene.world.ground(Vector2(wreck.x, wreck.z)).y) < 10.0, [steps, top - ground_y, wreck])
	# Vurulan savunma parçası (KURALLAR §55): kurallar yüklenir, mesaj ve bilgi paneli düşen kabiliyeti yazar
	_check("savunma parça hasarı kuralları yüklenir", not defense._degrade.is_empty() and scene._combat.part_random != null, [])
	var full_range: float = defense.weapon_range
	defense.damage_part("sensor", 5)
	var part_text: String = scene._hud._part_text({"target_id": "defense_01", "part": "sensor"})
	scene._hud.target_info.show_target(defense)
	var info_text: String = scene._hud.target_info.get_text()
	_check("sensörü vurulan SUNGUR: menzil kısalır, mesaj ve bilgi yazar", defense.weapon_range < full_range
		and part_text.begins_with("Kızılötesi sensör vuruldu") and info_text.contains("Sensör hasarlı"), [part_text, info_text])
	scene.set_process(true)
	scene.effects_3d.set_process(true)
	scene._controller.check()
	_check("hangarda yedek varken görev sürer", scene._controller.status == scene._controller.Status.RUNNING, scene._controller.status)
	scene.offer_replacement()
	scene._hud.hangar_panel.abandon_pressed.emit()   # yedek penceresinden görevi bırakma
	var results: Node = await _wait_scene("DebriefingScreen")
	_check("sonuç ekranı: uçak kaybedildi", results != null and not results.result["success"]
		and results.result["reason"] == "aircraft_lost", current_scene)
	results.queue_free()
	await process_frame

	# Gizli ve devriye savunma
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "sample_complex", "ac_2")
	await process_frame
	scene = await _wait_scene("MissionScene")
	scene.set_process(false)
	var patrol: Node2D = scene._find_ground_object("defense_01")
	var dormant: Node2D = scene._find_ground_object("defense_02")
	var start := patrol.position
	_place(scene, Vector2(1000, 1700), 140)
	_defense_ticks(scene, 5.0)
	scene.refresh_view()
	var patrol_view: Node3D = scene.target_views["defense_01"]
	_check("devriye hareket eder, 3D araç onu izler", patrol.position.distance_to(start) > 30.0
		and Vector2(patrol_view.position.x, patrol_view.position.z).distance_to(patrol.position) < 0.1, [start, patrol.position])
	var center := dormant.position - SHIFT
	_place(scene, center + Vector2(-230, 0), 140)    # batı sırtının arkası
	_defense_ticks(scene, 1.0)
	_check("gizli savunma sırt arkasındayken açılmaz", dormant.is_dormant, [])
	_place(scene, center + Vector2(0, 150), 140)     # güneyi açık
	_defense_ticks(scene, 1.0)
	_check("görüşe girince açılır", not dormant.is_dormant, [])


## Keşif: sensör araziye takılır, alçakta daralır; üç nokta bulunup üsse dönülür.
func _recon(catalog: RefCounted) -> void:
	SceneFlow.start_mission(self, catalog, {}, "clear", "sample_survey", "ac_2")
	await process_frame
	var scene: Node = await _wait_scene("MissionScene")
	scene.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var sight: RefCounted = scene.sight
	var fog: RefCounted = scene._fog
	_check("keşif sahnesi açılır", scene.get("world") != null and aircraft.get_ammo_ids().is_empty(), null)
	scene.altitude.altitude = 60.0
	var low: float = sight.sensor_factor()
	scene.altitude.altitude = 360.0
	_check("sensör alçakta daralır", is_equal_approx(low, 0.65) and is_equal_approx(sight.sensor_factor(), 1.0), low)

	# Aynı yerden, aynı yöne: sırtın arkası alçakta açılmaz, yüksekte açılır.
	var shadow := _find_shadow(scene)
	_check("sensör menzilinde arazinin gizlediği nokta var", shadow.has("from"), shadow)
	if shadow.has("from"):
		aircraft.position = shadow["from"]
		scene.altitude.altitude = 60.0
		fog.reveal(shadow["from"], shadow["forward"], aircraft.sensors)
		var hidden: bool = not fog.is_revealed(shadow["point"])
		scene.altitude.altitude = 360.0
		fog.reveal(shadow["from"], shadow["forward"], aircraft.sensors)
		_check("arazi arkası alçakta görülmez, yüksekte görülür", hidden and fog.is_revealed(shadow["point"]), [hidden, shadow])

	aircraft.position = Vector2(225, 1755)
	aircraft.hp = 100000          # keşif akışı savunma zarlarına bağlı kalmasın
	scene.altitude.set_level(3)
	var points: Array = scene._ground_objects.filter(func(o): return not scene._air_defenses.has(o))
	_check("üç nokta başta gizli", points.size() == 3 and points.all(func(o): return not o.visible), [])
	var fogged_before: int = fog.get_cells().count(1)
	for point in points:
		if point.visible:
			continue
		aircraft.command_move(point.position)
		_fly(scene, 120.0, func(): return point.visible)
		_check("keşif: %s bulunur" % point.instance_id, point.visible and scene.target_views[point.instance_id].visible,
			[aircraft.position, point.position, aircraft.energy])
	scene.refresh_view()
	_check("örtü açıldıkça güncellenir", fog.get_cells().count(1) < fogged_before and scene.fog_3d.shown_fogged == fog.get_cells().count(1),
		[fogged_before, fog.get_cells().count(1), scene.fog_3d.shown_fogged])
	_check("uçarken sensör alanı çizilir", scene.scan_ring.visible and scene.camera_cone.visible
		and is_equal_approx(scene.scan_ring.radius, float(aircraft.sensors["scan_radius"]) * sight.sensor_factor()),
		scene.scan_ring.radius)
	var overlay_key := InputEventKey.new()
	overlay_key.physical_keycode = KEY_G
	overlay_key.pressed = true
	scene._unhandled_input(overlay_key)
	_check("G: alan gizlenir", not scene.scan_ring.visible and not scene.camera_cone.visible and not scene.sensor_rays.visible, scene.sensor_overlay_enabled)
	scene._unhandled_input(overlay_key)
	_check("G: alan geri gelir", scene.scan_ring.visible and scene.camera_cone.visible, scene.sensor_overlay_enabled)
	scene._hud.toggle_cinematic()
	scene.refresh_view()
	_check("sinematik mod takip kamerasına iletilir", scene.camera_rig.cinematic, scene.camera_rig.cinematic)
	_check("Sinematik modda alan gizlenir", not scene.scan_ring.visible and not scene.camera_cone.visible, scene.sensor_overlay_enabled)
	scene._hud.toggle_cinematic()
	aircraft.command_move(aircraft.get_base_position())
	scene.set_process(true)
	for i in 4000:
		if not is_instance_valid(scene) or scene._controller.status != scene._controller.Status.RUNNING:
			break
		scene._advance(0.1)
	var results: Node = await _wait_scene("DebriefingScreen")
	_check("keşif görevi 3D'de tamamlanır", results != null and results.result["success"]
		and results.result["reason"] == "recon_done", results.result if results != null else current_scene)


## 1.5: her görevde hedefler karada ve vurulabilir; dört hava koşulu; kanat altı yükleme; 4. görev.
func _content(catalog: RefCounted) -> void:
	DirAccess.remove_absolute(SaveService.path)
	SaveService.load_or_create(catalog)
	for mission in catalog.get_available_missions():
		var id := str(mission["id"])
		SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", id, "ac_1")
		await process_frame
		var scene: Node = await _wait_scene("MissionScene")
		scene.set_process(false)
		var bad: Array = []
		for object in scene._ground_objects:
			# Gemi denizde gider (KURALLAR §65); diğer her nesne karadadır.
			var at_sea: bool = scene.terrain.get_height(object.position) < 0.0
			var placed: bool = at_sea if object.get_shape() == "ship" else scene.terrain.get_height(object.position) >= 1.0
			if not placed or not _attackable(scene, object):
				bad.append([object.instance_id, object.position, scene.terrain.get_height(object.position)])
		_check("%s: nesneler karada, bir yerden görülüp vurulabilir" % id, scene.get("world") != null and bad.is_empty(), bad)
		for object in scene._ground_objects:
			if object.get_shape() == "naval":
				var view: Node3D = scene.target_views[object.instance_id]
				var afloat: Node3D = view._model.get_node("Afloat")
				var tip: Vector3 = afloat.global_position + afloat.global_basis.x.normalized() * 90.0 * object.get_visual_size() / 36.0
				_check("%s: deniz üssünün iskelesi ve gemileri denizde" % id, absf(afloat.global_position.y) < 0.01
					and scene.terrain.get_height(Vector2(tip.x, tip.z)) < -2.0, [afloat.global_position, tip])
			# 2.0 YER-4: giden gemide dümen suyu görünür; konvoy eğimli yolda iki ucuyla zemine oturur.
			if object.get_shape() == "ship":
				var ship_view: Node3D = scene.target_views[object.instance_id]
				ship_view.update(0.0)
				var wake: Node3D = ship_view._model.get_node_or_null("Wake")
				_check("%s: devriye gemisi yüzeyde, giderken dümen suyu görünür" % id, wake != null and wake.visible == object.is_moving()
					and absf(ship_view._model.global_position.y) < 0.01, [object.is_moving(), ship_view._model.global_position])
			if object.get_shape() == "convoy":
				var convoy_view: Node3D = scene.target_views[object.instance_id]
				convoy_view.update(0.0)
				var off := []
				for x in [-15.0, 15.0]:
					var end: Vector3 = convoy_view._model.global_transform * Vector3(x * 2.5, 0, 0)
					off.append(end.y - scene.terrain.get_surface(Vector2(end.x, end.z)))
				_check("%s: konvoyun iki ucu zemine oturur (eğimde yatar)" % id, off.all(func(d): return absf(d) < 0.5), off)
		# KURALLAR §67: gemideki hava savunması gemiyle kurulur; vurulamaz (yer nesnesi değil), 3D'de görüş çizgisi
		# görünümü vardır ve görev kaydına yazılır.
		var hosts: Array = scene._ground_objects.filter(func(o): return o.get_shape() in ["ship", "naval"])
		if not hosts.is_empty():
			var onboard: Array = scene._air_defenses.filter(func(d): return d.is_onboard())
			var saved: Dictionary = scene.capture()["state"]["targets"]
			var wrong := []
			for host in hosts:
				var defense: Node2D = host.onboard_defense
				if defense == null or defense.host != host or scene._ground_objects.has(defense) \
						or not scene.onboard_views.has(defense.instance_id) or not saved.has(defense.instance_id):
					wrong.append(host.instance_id)
			_check("%s: her gemi hedefinde hava savunması var, vurulamaz, 3D görünümü ve kaydı var" % id,
				onboard.size() == hosts.size() and wrong.is_empty(), [hosts.size(), onboard.size(), wrong])
		scene.queue_free()
		await process_frame

	# Efektler: yanık izi, enkaz, sarsıntı, toz, egzoz, şimşek
	SceneFlow.start_mission(self, catalog, {"light": 3}, "rain", "sample_standard")
	await process_frame
	var fx_scene: Node = await _wait_scene("MissionScene")
	fx_scene.set_process(false)
	var fx: Node3D = fx_scene.effects_3d
	fx.set_process(false)
	var spot: Vector3 = fx_scene.world.ground(fx_scene._aircraft.position + Vector2(40, 0))
	fx_scene.camera_rig.shake = 0.0
	fx.explosion(spot)
	_check("yerdeki patlama: şok halkası, enkaz, yanık izi", fx.count("shock") == 1 and fx.count("debris") >= 10 and fx.scorch_count() == 1,
		[fx.count("shock"), fx.count("debris"), fx.scorch_count()])
	fx_scene.aircraft_view.position = spot + Vector3(0, 40, 0)
	fx.explosion(spot)
	_check("yakın patlama kamerayı sarsar", fx_scene.camera_rig.shake > 0.5, fx_scene.camera_rig.shake)
	fx_scene.camera_rig.advance_shake(2.0)
	_check("sarsıntı söner", fx_scene.camera_rig.shake == 0.0 and fx_scene.camera_rig.camera.h_offset == 0.0, fx_scene.camera_rig.shake)
	fx.explosion(spot + Vector3(2000, 0, 0))
	_check("uzak patlama sarsmaz", fx_scene.camera_rig.shake == 0.0, fx_scene.camera_rig.shake)
	var marks: int = fx.scorch_count()
	fx.explosion(spot + Vector3(0, 200, 0))
	_check("havadaki patlama iz bırakmaz", fx.scorch_count() == marks, fx.scorch_count())
	for i in 20:
		fx.explosion(spot)
	_check("yanık izi sayısı sınırlı", fx.scorch_count() == 12, fx.scorch_count())
	for i in 100:
		fx.advance(0.05)
	_check("enkaz ve halka bir süre sonra kalkar, iz kalır", fx.count("debris") == 0 and fx.count("shock") == 0 and fx.scorch_count() == 12, fx.count("debris"))
	fx_scene._aircraft.command_move(fx_scene._aircraft.get_base_position() + Vector2(0, -900))
	var dusted := 0
	for i in 40:
		fx_scene._process(1.0 / 20.0)
		dusted = maxi(dusted, fx.count("dust"))
	_check("kalkışta pist tozu", dusted > 3, dusted)
	var base: Vector2 = fx_scene._aircraft.get_base_position()
	_check("pist tozu yalnız pist şeridinde: üs noktası pistte, uzak arazi değil", fx_scene._aircraft.is_over_runway(base)
		and not fx_scene._aircraft.is_over_runway(base + Vector2(1500, 1500)), base)
	var storm: Node3D = fx_scene.weather_3d
	storm.set_process(false)
	var ambient: float = fx_scene.world.environment.ambient_light_energy
	var heard: Array = []
	fx_scene._sfx.played.connect(func(id: String): heard.append(id))
	fx_scene._sfx.muted = false
	storm.strike()
	_check("yağmurda şimşek çakar", storm.bolt != null and storm.bolt.visible and fx_scene.world.environment.ambient_light_energy > ambient * 1.5,
		fx_scene.world.environment.ambient_light_energy)
	for i in 60:
		storm.advance_storm(0.05)
	_check("çakma söner, ışık eski haline döner, gök gürler", not storm.bolt.visible
		and is_equal_approx(fx_scene.world.environment.ambient_light_energy, ambient) and heard.has("thunder"),
		[fx_scene.world.environment.ambient_light_energy, ambient, heard])

	# Gün saati: hazırlık ekranından seçilir, yalnızca ışığı değiştirir
	SceneFlow.go_to_preparation(self, catalog, "sample_standard")
	var prep: Node = await _wait_scene("BriefingScreen")
	_check("hazırlıkta dört gün saati ve rastgele; varsayılan rastgele", prep.daytime_buttons.size() == 5 and prep.daytime_id == "random"
		and prep.daytime_buttons["random"].button_pressed, [prep.daytime_buttons.keys(), prep.daytime_id])
	var lights := {}
	for id in ["noon", "morning", "night", "evening"]:
		prep.daytime_buttons[id].pressed.emit()
		SceneFlow.start_mission(self, catalog, {"light": 3}, "clear", "sample_standard", "ac_1")
		await process_frame
		var lit: Node = await _wait_scene("MissionScene")
		var sun: DirectionalLight3D = lit.world.sun
		lights[id] = [rad_to_deg(sun.rotation.x), sun.light_color, lit._combat.hit_modifier, sun.shadow_enabled, sun.light_energy]
		SceneFlow.go_to_preparation(self, catalog, "sample_standard")
		await process_frame
		prep = await _wait_scene("BriefingScreen")
	_check("öğle bugünkü ışıktır", is_equal_approx(lights["noon"][0], -34.0) and lights["noon"][1].is_equal_approx(Color.html("fff0d6")), lights["noon"])
	_check("sabah ve akşam güneş alçak ve sıcak renkli", lights["morning"][0] > -20.0 and lights["evening"][0] > -20.0
		and lights["evening"][1].b < lights["morning"][1].b and lights["morning"][1].b < lights["noon"][1].b, lights)
	_check("gece: ışık zayıf ve soğuk renkli", lights["night"][1].r < lights["night"][1].b and lights["night"][4] < lights["noon"][4] * 0.5, lights["night"])
	_check("gün saati atış kurallarını değiştirmez", lights["morning"][2] == lights["noon"][2] and lights["evening"][2] == lights["noon"][2]
		and lights["night"][2] == lights["noon"][2], lights)
	_check("seçim kaydedilir", prep.daytime_id == "evening" and prep.daytime_buttons["evening"].button_pressed, prep.daytime_id)
	# Rastgele hava: görev seed'inden; oyuncunun seçimi ("random") ayrıca saklanır.
	var weathers: Array = []
	for seed_value in [21, 21, 22, 23, 24, 25, 26, 27, 28]:
		catalog.settings["mission_seed"] = seed_value
		SceneFlow.start_mission(self, catalog, {"light": 3}, "random", "sample_standard", "ac_1")
		await process_frame
		var windy: Node = await _wait_scene("MissionScene")
		var setup: Dictionary = windy.capture()["setup"]
		weathers.append([windy.weather_id, windy.weather_choice, setup["weather_id"], setup["weather_choice"],
			is_equal_approx(windy._combat.hit_modifier, float(catalog.get_weather(windy.weather_id)["game_stats"]["hit_modifier"]))])
		SceneFlow.go_to_preparation(self, catalog, "sample_standard")
		await process_frame
		await _wait_scene("BriefingScreen")
	catalog.settings["mission_seed"] = 0
	_check("rastgele hava: katalogdan bir hava, seçim 'random' kalır, kayıt ikisini de yazar, kurallar o havanınkidir",
		weathers.all(func(w): return not catalog.get_weather(w[0]).is_empty() and w[1] == "random" and w[2] == w[0] and w[3] == "random" and w[4]),
		weathers)
	_check("rastgele hava: aynı seed aynı hava, seed'e göre değişir", weathers[0][0] == weathers[1][0]
		and weathers.any(func(w): return w[0] != weathers[0][0]), weathers.map(func(w): return w[0]))
	# Rastgele: gün saati görev seed'inden; aynı seed aynı saat, kurallar değişmez.
	OptionsService.save_daytime("random")
	var rolled: Array = []
	for seed_value in [11, 11, 12, 13, 14, 15, 16, 17]:
		catalog.settings["mission_seed"] = seed_value
		SceneFlow.start_mission(self, catalog, {"light": 3}, "clear", "sample_standard", "ac_1")
		await process_frame
		var lit: Node = await _wait_scene("MissionScene")
		rolled.append(lit.daytime_id)
		SceneFlow.go_to_preparation(self, catalog, "sample_standard")
		await process_frame
		await _wait_scene("BriefingScreen")
	catalog.settings["mission_seed"] = 0
	var daytime_ids := ["morning", "noon", "evening", "night"]
	_check("rastgele gün saati: geçerli bir saat, aynı seed aynı saat, seed'e göre değişir", rolled.all(func(id): return daytime_ids.has(id))
		and rolled[0] == rolled[1] and rolled.any(func(id): return id != rolled[0]), rolled)
	# Hava savunması görüş örtüsü üst üste binince koyulaşmaz (stencil); gece soluklaşır (KURALLAR §66)
	OptionsService.save_daytime("night")
	SceneFlow.start_mission(self, catalog, {"light": 3}, "clear", "sample_standard", "ac_1")
	await process_frame
	var dark: Node = await _wait_scene("MissionScene")
	var danger: ShaderMaterial = dark.coverage._material
	var night_scale := 0.0
	for level in dark._view_settings["daytime"]["levels"]:
		if level["id"] == "night":
			night_scale = float(level["danger_scale"])
	var danger_color: Color = danger.get_shader_parameter("color")
	_check("gece görüş örtüsü soluk (danger_scale), örtüler üst üste koyulaşmaz", dark.daytime_id == "night"
		and danger.shader.resource_path.ends_with("overlay_clear_union.gdshader") and night_scale > 0.0 and night_scale < 1.0
		and is_equal_approx(danger_color.r, dark.coverage.COLOR.r * night_scale) and is_equal_approx(danger_color.a, dark.coverage.COLOR.a),
		[dark.daytime_id, danger.shader.resource_path, danger_color, night_scale])
	var fan_scale := 1.0
	for level in dark._view_settings["daytime"]["levels"]:
		if level["id"] == "night":
			fan_scale = float(level["sensor_scale"])
	_check("gece sensör yelpazesinin dolgusu soluk (sensor_scale)", fan_scale < 1.0
		and is_equal_approx(dark.sensor_rays._fan_scale, fan_scale), [dark.sensor_rays._fan_scale, fan_scale])
	SceneFlow.go_to_preparation(self, catalog, "sample_standard")
	await process_frame
	await _wait_scene("BriefingScreen")
	OptionsService.save_daytime("noon")

	var energy := {}
	var sea_states := {}
	for weather in ["clear", "cloudy", "rain", "fog"]:
		SceneFlow.start_mission(self, catalog, {"light": 3, "standard": 2}, weather, "sample_standard", "ac_1")
		await process_frame
		var scene: Node = await _wait_scene("MissionScene")
		var environment: Environment = scene.world.environment
		var water: ShaderMaterial = scene.world.sea.material
		sea_states[weather] = [water.get_shader_parameter("wave_height"), water.get_shader_parameter("whitecaps")]
		_check("bulut katmanı hava durumuna uyar: %s" % weather,
			scene.weather_3d.cloud_material != null and is_equal_approx(scene.weather_3d.cloud_material.get_shader_parameter("cover"),
				float(scene._view_settings["weather"][weather]["cloud_cover"])), weather)
		energy[weather] = [scene.world.sun.light_energy, environment.fog_density, scene.weather_3d.rain != null,
			scene._combat.hit_modifier]
		if weather == "rain":
			await process_frame
			var camera: Camera3D = scene.camera_rig.camera
			_check("yağmur kamerayı izler, duraklatınca donar", scene.weather_3d.rain.global_position.distance_to(camera.global_position) < 200.0
				and scene.weather_3d.rain.speed_scale == 1.0, scene.weather_3d.rain.global_position)
			var drift: Vector2 = scene.weather_3d._drift
			_press_action(scene, &"pause_toggle")
			await process_frame
			_check("duraklatmada bulut gölgeleri durur", drift != Vector2.ZERO and scene.weather_3d._drift == drift, drift)
			_check("duraklatmada yağmur durur", scene.weather_3d.rain.speed_scale == 0.0, scene.weather_3d.rain.speed_scale)
		if weather == "fog":
			var view: Node3D = scene.aircraft_view
			var aircraft: Node2D = scene._aircraft
			_check("TB2 kanadında seçilen yükleme: dört istasyon, büyükler içte", view.get_shown_stores() == ["standard", "standard", "light", "light"],
				view.get_shown_stores())
			# Mühimmat biçimleri (KURALLAR §42): her mühimmatın bir biçimi var, kanatta yalnız o biçim görünür.
			var Kit: GDScript = load("res://scripts/view3d/aircraft/kit.gd")
			var shapes: Dictionary = scene._view_settings["store_shape"]
			var munition_ids: Array = scene.catalog.get_all_munitions().map(func(m): return str(m["id"]))
			_check("her mühimmatın tanımlı bir biçimi var; biçimlerin hepsi kullanılır", munition_ids.all(func(id): return Kit.STORE_SHAPES.has(shapes.get(id, "")))
				and Kit.STORE_SHAPES.all(func(s): return shapes.values().has(s)), munition_ids.filter(func(id): return not shapes.has(id)))
			_check("TB2 kanadında MAM-L içte, MAM-C dışta: istasyon başına tek biçim görünür", view.get_shown_shapes() == ["maml", "maml", "mamc", "mamc"], view.get_shown_shapes())
			var sample: Node3D = view.find_children("Store", "Node3D", true, false)[0]
			_check("istasyonda bütün biçimler kurulu, hepsinin ağı var", sample.get_child_count() == Kit.STORE_SHAPES.size()
				and sample.get_children().all(func(m): return m.find_children("*", "MeshInstance3D", true, false).size() >= 3), sample.get_child_count())
			view.get_release_point()   # önceki atışlardan kalan nokta okunur ve silinir
			for i in 2:
				aircraft.consume_ammo("light")
			_check("atıldıkça kanat boşalır", view.get_shown_stores() == ["standard", "standard", "light"], view.get_shown_stores())
			var point: Vector3 = view.get_release_point()
			_check("mühimmat kendi tipini taşıyan dış istasyondan çıkar (§201)", point.distance_to(view.position) > 3.5
				and point.distance_to(view.position) < 40.0, [point, view.position])
			_check("TB2 modelinde dört kumanda yüzeyi, üç teker, dört ışık", view._smooth and view._controls.size() == 4
				and view._wheels.size() == 3 and view._lights.size() == 4, [view._controls.size(), view._wheels.size(), view._lights.size()])
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatışa geçiş
			var turns := {}
			for i in view._controls.size():
				turns["%s%d" % [view._controls[i]["kind"], int(view._controls[i]["side"])]] = view._deflections[i]
			_check("sola yatışta sol kanatçık yukarı, sağ aşağı; dümenler zıt", turns["aileron-1"] > 0.0 and turns["aileron1"] < 0.0
				and turns["tail-1"] * turns["tail1"] < 0.0, turns)
			view._steer_surfaces(0.0, 0.0, false, 1.0)
			_check("yerde kumanda yüzeyleri düzdür", Array(view._deflections).all(func(d: float) -> bool: return is_zero_approx(d)), view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE   # yalnız görüntü denemesi
			view.update(view.position.y, 0.2)
			_check("TB2 takımı sabittir: seyirde de görünür", view._fixed_gear and view._gear.visible, view._gear.visible)
			aircraft.phase = aircraft.Phase.PARKED
			# ANKA-3 (ANKA3-3): dört elevon, dört teker, dört ışık, yedi katlanır parça (üç bacak, dört kapak)
			view.rebuild("uav_anka3", "X", view._scale_factor)
			_check("ANKA-3 modelinde dört elevon, dört teker, dört ışık, katlanır takım", view._smooth and view._controls.size() == 4
				and view._wheels.size() == 4 and view._lights.size() == 4 and view._retract.size() == 7
				and view._controls.all(func(c: Dictionary) -> bool: return c["kind"] == "elevon"),
				[view._controls.size(), view._wheels.size(), view._lights.size(), view._retract.size()])
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatışa geçiş
			var banked_left := true   # sol yukarı (+), sağ aşağı (-)
			for i in view._controls.size():
				banked_left = banked_left and view._deflections[i] * -float(view._controls[i]["side"]) > 0.0
			_check("ANKA-3 sola yatışta sol elevonlar yukarı, sağlar aşağı", banked_left, view._deflections)
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("ANKA-3 tırmanışta dört elevon birlikte yukarı", Array(view._deflections).all(func(d: float) -> bool: return d > 0.0), view._deflections)
			_check("ANKA-3 yerde takım açık ve görünür", view.get_gear_state() == 0.0 and view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.ENROUTE   # yalnız görüntü denemesi: seyirde takım toplanır
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("ANKA-3 seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			view.update(view.position.y, 1.0)
			_check("ANKA-3 takım açılırken görünür, yarı yolda", view._gear.visible and view.get_gear_state() > 0.0
				and view.get_gear_state() < 1.0, view.get_gear_state())
			for i in 10:
				view.update(view.position.y, 0.5)
			var legs_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("ANKA-3 yerde takım tam açılır", view.get_gear_state() == 0.0 and legs_down, view.get_gear_state())
			# Akıncı (AKINCI-3): iki kanatçık, iki irtifa dümeni, istikamet dümeni; üç teker, dört ışık, yedi katlanır parça
			view.rebuild("uav_akinci", "X", view._scale_factor)
			var kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			kinds.sort()
			_check("Akıncı modelinde kanatçık, irtifa ve istikamet dümeni, üç teker, dört ışık, katlanır takım",
				view._smooth and kinds == ["aileron", "aileron", "elevator", "elevator", "rudder"] and view._wheels.size() == 3
				and view._lights.size() == 4 and view._retract.size() == 7, [kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			# Artı sapma firar kenarını yukarı (dümende sağa) götürür: menteşenin arkasındaki nokta o yöne gider.
			var surfaces_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				surfaces_right = surfaces_right and (moved.x > 0.0 if control["kind"] == "rudder" else moved.y > 0.0)
			_check("Akıncı kumanda yüzeylerinde artı sapma firar kenarını yukarı / sağa götürür", surfaces_right, view._controls.size())
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var akinci_turns := {}
			for i in view._controls.size():
				akinci_turns["%s%d" % [view._controls[i]["kind"], int(view._controls[i]["side"])]] = view._deflections[i]
			_check("Akıncı sola dönüşte sol kanatçık yukarı, sağ aşağı, istikamet dümeni sola", akinci_turns["aileron-1"] > 0.0
				and akinci_turns["aileron1"] < 0.0 and akinci_turns["rudder0"] < 0.0, akinci_turns)
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("Akıncı tırmanışta irtifa dümenleri yukarı", view._controls.all(
				func(c: Dictionary) -> bool: return c["kind"] != "elevator" or view._deflections[view._controls.find(c)] > 0.0), view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("Akıncı seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var akinci_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("Akıncı yerde takım tam açılır", view.get_gear_state() == 0.0 and akinci_down and view._gear.visible, view.get_gear_state())
			# Kızılelma (KIZILELMA-3): iki kanatçık, iki flaperon, iki ön kanatçık, iki dümen; üç teker, dört ışık, yedi katlanır parça
			view.rebuild("uav_kizilelma", "X", view._scale_factor)
			var kz_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			kz_kinds.sort()
			_check("Kızılelma modelinde kanatçık, flaperon, ön kanatçık ve dümenler, üç teker, dört ışık, katlanır takım",
				view._smooth and kz_kinds == ["aileron", "aileron", "canard", "canard", "flaperon", "flaperon", "rudder", "rudder"]
				and view._wheels.size() == 3 and view._lights.size() == 4 and view._retract.size() == 7,
				[kz_kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			var kz_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				kz_right = kz_right and (moved.x > 0.0 if control["kind"] == "rudder" else moved.y > 0.0)
			_check("Kızılelma kumanda yüzeylerinde artı sapma firar kenarını yukarı / sağa götürür", kz_right, view._controls.size())
			# Flap (KURALLAR §175): parkta toplu, kalkış koşusunda takım açıkken iki flaperon birlikte aşağıda.
			var kz_flaps: Array = range(view._controls.size()).filter(func(i: int) -> bool: return view._controls[i]["kind"] == "flaperon")
			aircraft.phase = aircraft.Phase.PARKED
			view._gear_state = 0.0
			view._steer_surfaces(0.0, 0.0, false, 5.0)
			var kz_parked: bool = view.get_flap_setting() == 0.0 and kz_flaps.all(func(i: int) -> bool: return is_zero_approx(view._deflections[i]))
			aircraft.phase = aircraft.Phase.TAKEOFF
			view._steer_surfaces(0.0, 0.0, false, 5.0)
			var kz_low: bool = view.get_flap_setting() == 1.0 and kz_flaps.all(func(i: int) -> bool: return is_equal_approx(view._deflections[i], -deg_to_rad(20.0)))
			_check("Kızılelma flapları parkta toplu, kalkışta takım açıkken ikisi birden 20° aşağıda", kz_flaps.size() == 2 and kz_parked and kz_low, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			view._gear_state = 1.0
			view._steer_surfaces(0.0, 0.0, true, 5.0)
			_check("Kızılelma flapları takım toplanınca toplanır", view.get_flap_setting() == 0.0 and kz_flaps.all(func(i: int) -> bool: return is_zero_approx(view._deflections[i])), view._deflections)
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var kz_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				var d: float = view._deflections[i]
				if c["kind"] == "aileron" or c["kind"] == "flaperon":
					kz_turn = kz_turn and (d > 0.0 if float(c["side"]) < 0.0 else d < 0.0)
				elif c["kind"] == "rudder":
					kz_turn = kz_turn and d < 0.0
			_check("Kızılelma sola dönüşte sol kanatçık ve flaperon yukarı, sağdakiler aşağı, iki dümen sola", kz_turn, view._deflections)
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("Kızılelma tırmanışta ön kanatçıkların hücum kenarı kalkar (firar kenarı aşağı)", view._controls.all(
				func(c: Dictionary) -> bool: return c["kind"] != "canard" or view._deflections[view._controls.find(c)] < 0.0), view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("Kızılelma seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var kz_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("Kızılelma yerde takım tam açılır", view.get_gear_state() == 0.0 and kz_down and view._gear.visible, view.get_gear_state())
			# ANKA (ANKA-3): iki kanatçık, iki yukarı V dümeni; üç teker, dört ışık, beş katlanır parça (üç bacak, iki kapak)
			view.rebuild("uav_anka", "X", view._scale_factor)
			var an_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			an_kinds.sort()
			_check("ANKA modelinde kanatçıklar ve V kuyruk dümenleri, üç teker, dört ışık, katlanır takım",
				view._smooth and an_kinds == ["aileron", "aileron", "vtail", "vtail"] and view._wheels.size() == 3
				and view._lights.size() == 4 and view._retract.size() == 5, [an_kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			var an_up := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				an_up = an_up and moved.y > 0.0
			_check("ANKA kumanda yüzeylerinde artı sapma firar kenarını yukarı götürür", an_up, view._controls.size())
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("ANKA tırmanışta iki V kuyruk dümeni birlikte yukarı", view._controls.all(
				func(c: Dictionary) -> bool: return c["kind"] != "vtail" or view._deflections[view._controls.find(c)] > 0.0), view._deflections)
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var an_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				if c["kind"] == "aileron":
					an_turn = an_turn and (view._deflections[i] > 0.0 if float(c["side"]) < 0.0 else view._deflections[i] < 0.0)
				else:   # firar kenarı sola gider: menteşenin arkasındaki nokta -x yönünde
					var moved: Vector3 = Basis(c["axis"], view._deflections[i] * float(c["sign"])) * Vector3(0, 0, 0.5)
					an_turn = an_turn and moved.x < 0.0
			_check("ANKA sola dönüşte sol kanatçık yukarı, sağ aşağı, iki V kuyruk dümeninin firar kenarı sola", an_turn, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("ANKA seyirde takım katlanır, ana tekerler yuvada yarı açık görünür", view.get_gear_state() == 1.0
				and view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var an_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("ANKA yerde takım tam açılır", view.get_gear_state() == 0.0 and an_down and view._gear.visible, view.get_gear_state())
			# AKSUNGUR (AKSUNGUR-3): iki kanatçık, iki irtifa dümeni, iki istikamet dümeni; üç teker, dört ışık, dokuz katlanır parça
			view.rebuild("uav_aksungur", "X", view._scale_factor)
			var ak_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			ak_kinds.sort()
			_check("AKSUNGUR modelinde kanatçık, irtifa ve iki istikamet dümeni, üç teker, dört ışık, katlanır takım",
				view._smooth and ak_kinds == ["aileron", "aileron", "elevator", "elevator", "rudder", "rudder"]
				and view._wheels.size() == 3 and view._lights.size() == 4 and view._retract.size() == 9,
				[ak_kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			var ak_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				ak_right = ak_right and (moved.x > 0.0 if control["kind"] == "rudder" else moved.y > 0.0)
			_check("AKSUNGUR kumanda yüzeylerinde artı sapma firar kenarını yukarı / sağa götürür", ak_right, view._controls.size())
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var ak_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				var d: float = view._deflections[i]
				if c["kind"] == "aileron":
					ak_turn = ak_turn and (d > 0.0 if float(c["side"]) < 0.0 else d < 0.0)
				elif c["kind"] == "rudder":
					ak_turn = ak_turn and d < 0.0
			_check("AKSUNGUR sola dönüşte sol kanatçık yukarı, sağ aşağı, iki istikamet dümeni sola", ak_turn, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("AKSUNGUR seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var ak_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("AKSUNGUR yerde takım tam açılır", view.get_gear_state() == 0.0 and ak_down and view._gear.visible, view.get_gear_state())
			# MQ-9B (MQ-9B-3): iki kanatçık, iki yukarı V dümeni, karın yüzgecinde istikamet dümeni; üç teker, dört ışık, beş katlanır parça
			view.rebuild("uav_mq9b", "X", view._scale_factor)
			var ag_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			ag_kinds.sort()
			_check("MQ-9B modelinde kanatçıklar, V kuyruk dümenleri ve karın dümeni, üç teker, dört ışık, katlanır takım",
				view._smooth and ag_kinds == ["aileron", "aileron", "rudder", "vtail", "vtail"] and view._wheels.size() == 3
				and view._lights.size() == 4 and view._retract.size() == 5, [ag_kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			var ag_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				ag_right = ag_right and (moved.x > 0.0 if control["kind"] == "rudder" else moved.y > 0.0)
			_check("MQ-9B kumanda yüzeylerinde artı sapma firar kenarını yukarı / sağa götürür", ag_right, view._controls.size())
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("MQ-9B tırmanışta iki V kuyruk dümeni birlikte yukarı", view._controls.all(
				func(c: Dictionary) -> bool: return c["kind"] != "vtail" or view._deflections[view._controls.find(c)] > 0.0), view._deflections)
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var ag_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				if c["kind"] == "aileron":
					ag_turn = ag_turn and (view._deflections[i] > 0.0 if float(c["side"]) < 0.0 else view._deflections[i] < 0.0)
				else:   # V dümenleri ve karın dümeni: firar kenarı sola gider (menteşenin arkasındaki nokta -x yönünde)
					var moved: Vector3 = Basis(c["axis"], view._deflections[i] * float(c["sign"])) * Vector3(0, 0, 0.5)
					ag_turn = ag_turn and moved.x < 0.0
			_check("MQ-9B sola dönüşte sol kanatçık yukarı, sağ aşağı, V ve karın dümenlerinin firar kenarı sola", ag_turn, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("MQ-9B seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var ag_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("MQ-9B yerde takım tam açılır", view.get_gear_state() == 0.0 and ag_down and view._gear.visible, view.get_gear_state())
			# Wing Loong II (Wing Loong II-3): iki kanatçık, iki yukarı V dümeni, karın yüzgecinde istikamet dümeni; üç teker, dört ışık, beş katlanır parça
			view.rebuild("uav_wing_loong2", "X", view._scale_factor)
			var al_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			al_kinds.sort()
			_check("Wing Loong II modelinde kanatçıklar, V kuyruk dümenleri ve karın dümeni, üç teker, dört ışık, katlanır takım",
				view._smooth and al_kinds == ["aileron", "aileron", "rudder", "vtail", "vtail"] and view._wheels.size() == 3
				and view._lights.size() == 4 and view._retract.size() == 5, [al_kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			var al_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				al_right = al_right and (moved.x > 0.0 if control["kind"] == "rudder" else moved.y > 0.0)
			_check("Wing Loong II kumanda yüzeylerinde artı sapma firar kenarını yukarı / sağa götürür", al_right, view._controls.size())
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("Wing Loong II tırmanışta iki V kuyruk dümeni birlikte yukarı", view._controls.all(
				func(c: Dictionary) -> bool: return c["kind"] != "vtail" or view._deflections[view._controls.find(c)] > 0.0), view._deflections)
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var al_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				if c["kind"] == "aileron":
					al_turn = al_turn and (view._deflections[i] > 0.0 if float(c["side"]) < 0.0 else view._deflections[i] < 0.0)
				else:   # V dümenleri ve karın dümeni: firar kenarı sola gider (menteşenin arkasındaki nokta -x yönünde)
					var moved: Vector3 = Basis(c["axis"], view._deflections[i] * float(c["sign"])) * Vector3(0, 0, 0.5)
					al_turn = al_turn and moved.x < 0.0
			_check("Wing Loong II sola dönüşte sol kanatçık yukarı, sağ aşağı, V ve karın dümenlerinin firar kenarı sola", al_turn, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("Wing Loong II seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var al_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("Wing Loong II yerde takım tam açılır", view.get_gear_state() == 0.0 and al_down and view._gear.visible, view.get_gear_state())
			# Global Hawk (Global Hawk-3): iki kanatçık, iki yukarı V dümeni; beş teker (ana bacaklarda çift), dört ışık, beş katlanır parça
			view.rebuild("uav_global_hawk", "X", view._scale_factor)
			var ha_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			ha_kinds.sort()
			_check("Global Hawk modelinde kanatçıklar, V kuyruk dümenleri, beş teker, dört ışık, katlanır takım; silah istasyonu yok",
				view._smooth and ha_kinds == ["aileron", "aileron", "vtail", "vtail"] and view._wheels.size() == 5
				and view._lights.size() == 4 and view._retract.size() == 5 and view._stations.is_empty(), [ha_kinds, view._wheels.size(), view._lights.size(), view._retract.size()])
			var ha_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				ha_right = ha_right and moved.y > 0.0
			_check("Global Hawk kumanda yüzeylerinde artı sapma firar kenarını yukarı götürür", ha_right, view._controls.size())
			view._steer_surfaces(0.0, deg_to_rad(8.0), true, 1.0)   # tırmanış
			_check("Global Hawk tırmanışta iki V kuyruk dümeni birlikte yukarı", view._controls.all(
				func(c: Dictionary) -> bool: return c["kind"] != "vtail" or view._deflections[view._controls.find(c)] > 0.0), view._deflections)
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var ha_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				if c["kind"] == "aileron":
					ha_turn = ha_turn and (view._deflections[i] > 0.0 if float(c["side"]) < 0.0 else view._deflections[i] < 0.0)
				else:   # V dümenleri: firar kenarı sola gider (menteşenin arkasındaki nokta -x yönünde)
					var moved: Vector3 = Basis(c["axis"], view._deflections[i] * float(c["sign"])) * Vector3(0, 0, 0.5)
					ha_turn = ha_turn and moved.x < 0.0
			_check("Global Hawk sola dönüşte sol kanatçık yukarı, sağ aşağı, V dümenlerinin firar kenarı sola", ha_turn, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			for i in 30:
				view.update(view.position.y, 0.2)
			_check("Global Hawk seyirde takım katlanır ve gizlenir", view.get_gear_state() == 1.0 and not view._gear.visible, view.get_gear_state())
			aircraft.phase = aircraft.Phase.PARKED
			for i in 12:
				view.update(view.position.y, 0.5)
			var ha_down: bool = view._retract.all(func(p: Dictionary) -> bool: return (p["pivot"] as Node3D).basis.is_equal_approx(Basis()))
			_check("Global Hawk yerde takım tam açılır", view.get_gear_state() == 0.0 and ha_down and view._gear.visible, view.get_gear_state())
			# Valkyrie (Valkyrie-1): iki kanatçık, iki V kuyruk dümeni, dört ışık; takım ve kanat altı istasyonu yok
			view.rebuild("uav_valkyrie", "X", view._scale_factor)
			var ho_kinds: Array = view._controls.map(func(c: Dictionary) -> String: return str(c["kind"]))
			ho_kinds.sort()
			_check("Valkyrie modelinde kanatçıklar, V kuyruk dümenleri, dört ışık; teker, katlanır takım ve istasyon yok",
				view._smooth and ho_kinds == ["aileron", "aileron", "vtail", "vtail"] and view._wheels.is_empty()
				and view._lights.size() == 4 and view._retract.is_empty() and view._stations.is_empty(),
				[ho_kinds, view._wheels.size(), view._lights.size(), view._retract.size(), view._stations.size()])
			var ho_right := true
			for control: Dictionary in view._controls:
				var moved: Vector3 = Basis(control["axis"], 0.3 * float(control["sign"])) * Vector3(0, 0, 0.5)
				ho_right = ho_right and moved.y > 0.0
			_check("Valkyrie kumanda yüzeylerinde artı sapma firar kenarını yukarı götürür", ho_right, view._controls.size())
			view._steer_surfaces(deg_to_rad(30.0), 0.0, true, 1.0)   # sola yatış ve dönüş
			var ho_turn := true
			for i in view._controls.size():
				var c: Dictionary = view._controls[i]
				if c["kind"] == "aileron":
					ho_turn = ho_turn and (view._deflections[i] > 0.0 if float(c["side"]) < 0.0 else view._deflections[i] < 0.0)
				else:
					var moved: Vector3 = Basis(c["axis"], view._deflections[i] * float(c["sign"])) * Vector3(0, 0, 0.5)
					ho_turn = ho_turn and moved.x < 0.0
			_check("Valkyrie sola dönüşte sol kanatçık yukarı, sağ aşağı, V dümenlerinin firar kenarı sola", ho_turn, view._deflections)
			aircraft.phase = aircraft.Phase.ENROUTE
			view.update(view.position.y, 0.2)
			aircraft.phase = aircraft.Phase.PARKED
			view.update(view.position.y, 0.2)
			_check("Valkyrie görünümü takımsız güncellenir; jet izi yerde söner", view._exhaust != null and not view._exhaust.visible,
				view._exhaust)
		scene.queue_free()
		await process_frame
	_check("yağmurda deniz kabarır ve köpürür, açık ve sisli havada sakindir", sea_states["rain"][0] > sea_states["cloudy"][0]
		and sea_states["cloudy"][0] > sea_states["clear"][0] and sea_states["rain"][1] > 0.5
		and sea_states["clear"][1] == 0.0 and sea_states["fog"][0] < sea_states["clear"][0], sea_states)
	_check("hava koşulları: güneş, pus, yağmur ve isabet farkı", energy["clear"][0] > energy["cloudy"][0]
		and energy["cloudy"][0] > energy["rain"][0] and energy["fog"][1] > energy["rain"][1]
		and energy["rain"][2] and not energy["clear"][2]
		and [energy["clear"][3], energy["cloudy"][3], energy["rain"][3], energy["fog"][3]] == [0.0, -5.0, -10.0, -8.0], energy)


## Orta yükseklikte hafif mühimmat menzilinde, nesneye görüş hattı olan en az bir yer var mı.
func _attackable(scene: Node, object: Node2D) -> bool:
	var found := false
	for turn in 16:
		scene._aircraft.position = object.position + Vector2.from_angle(TAU * turn / 16.0) * 160.0
		scene.altitude.altitude = maxf(140.0, scene.terrain.get_surface(scene._aircraft.position) + 28.0)
		found = found or scene.sight.can_attack(object)
	return found


## Alçaktan sensör menzilinde olup arazinin gizlediği, yüksekten görülen sisli bir nokta arar.
func _find_shadow(scene: Node) -> Dictionary:
	var sight: RefCounted = scene.sight
	var fog: RefCounted = scene._fog
	var reach := float(scene._aircraft.sensors["camera_range"]) * 0.6
	for y in range(fog.rows):
		for x in range(fog.columns):
			if not fog.is_fogged_cell(x, y):
				continue
			var point: Vector2 = Vector2(x + 0.5, y + 0.5) * fog.cell_size
			for turn in 8:
				var forward := Vector2.from_angle(TAU * turn / 8.0)
				var from: Vector2 = point - forward * reach
				scene._aircraft.position = from
				scene.altitude.altitude = 60.0
				if scene.terrain.get_surface(from) > 20.0 or sight.sees_ground(point):
					continue
				scene.altitude.altitude = 360.0
				if sight.sees_ground(point):
					return {"from": from, "point": point, "forward": forward}
	return {}


func _sees_at(scene: Node, defense: Node2D, at: Vector2, height: float) -> bool:
	_place(scene, at, height)
	return scene.sight.defense_sees(defense.position, defense.weapon_range)


func _fly(scene: Node, seconds: float, done: Callable) -> void:
	for i in int(seconds * 10.0):
		scene._advance(0.1)
		scene.refresh_view()
		if done.call():
			return


func _advance_effects(scene: Node, seconds: float) -> void:
	for i in int(seconds * 20.0):
		scene._combat.tick(0.05)
		scene.effects_3d.advance_game(0.05)
		scene.effects_3d.advance(0.05)


func _release_mouse(scene: Node, button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = false
	event.position = at
	scene._unhandled_input(event)


func _wait_scene(scene_name: String) -> Node:
	var deadline := Time.get_ticks_msec() + 20000   # enkaz gecikmesi gerçek zamanla sayılır; kare sayısına bağlanmaz
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with(scene_name):
			for j in 3:
				await process_frame
			return current_scene
	return null


## Oyun adımlarını saatten geçirir (duraklatma uygulanır).
func _run(scene: Node, seconds: float) -> void:
	for i in int(seconds * 10.0):
		for step in scene._clock.steps(0.1 / maxf(1.0, scene._clock.multiplier)):
			scene._advance(step)
		scene.refresh_view()


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _press_action(scene: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	scene._unhandled_input(event)


func _press_mouse(scene: Node, button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	scene._unhandled_input(event)


func _drag(scene: Node, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	scene._unhandled_input(event)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
