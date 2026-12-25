extends SceneTree
## Girit görevi ana üsten başlar (KURALLAR §109): uçak pistte bekler, kalkıştan sonra
## başlangıç hızında (2x) yaklaşık 10 gerçek saniyede Girit'in doğu kıyısına ulaşır.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const COAST_X := 12600.0   # merkezli koordinat: bunun batısındaki kara Girit'tir (üs adası doğuda)
var failures := 0


func _init() -> void:
	SaveService.path = "user://test_girit_base_save.json"
	OptionsService.path = "user://test_girit_base_options.json"
	MissionSave.path = "user://test_girit_base_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	var map: Dictionary = catalog.get_map("girit")
	var mission: Dictionary = catalog.get_mission("girit_recon")
	_check(map.get("has_base", false) and map.spawn_points[0].id == "base", "Girit haritasında ana üs var")
	_check(not mission.get("air_start", true) and mission.get("free_flight", false), "Girit görevi yerden kalkışla, serbest uçuş")
	SceneFlow.start_mission(self, catalog, {}, "clear", "girit_recon", "ac_1")
	var scene: Node = null
	var limit := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < limit:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	_check(scene != null and scene.get("world") != null, "3B görev sahnesi açıldı")
	if scene == null or scene.get("world") == null:
		_finish()
		return
	for i in 3:
		await process_frame
	scene.set_process(false)
	var aircraft: Node2D = scene._aircraft
	var world: Node3D = scene.world
	var half := Vector2(map.world_size[0], map.world_size[1]) / 2.0
	var base: Vector2 = aircraft.get_base_position()
	var ground: float = world.model.get_surface(base)
	_check(world.base != null and world.base.is_inside_tree(), "üs modeli kuruldu")
	_check(world.naval_bases != null and world.naval_bases.sites.size() == 3, "deniz üsleri kuruldu (KURALLAR §110)")
	# Beton sahanın çevresinde çakıl kuşağı: kaplama sahadan geniştir, kuşağın dış köşesi boş, sahanın ortası dolu (§152).
	var apron := float(load("res://scripts/view3d/view_settings.gd").read().get("naval_base", {}).get("yard_apron", 0.0))
	var yard_decal: Decal = world.naval_bases.sites["palaiochora"].get_node("Yard")
	var yard_image: Image = yard_decal.texture_albedo.get_image()
	_check(apron > 0.0 and is_equal_approx(yard_decal.size.x, 152.0 + apron * 2.0) and is_equal_approx(yard_decal.size.z, 230.0 + apron * 2.0),
		"deniz üssü sahasının kaplaması çakıl kuşağı kadar geniş (§152)")
	_check(yard_image.get_pixel(0, 0).a == 0.0 and yard_image.get_pixel(yard_image.get_width() / 2, yard_image.get_height() / 2).a == 1.0,
		"çakıl kuşağının dış köşesi boş, sahanın ortası beton (§152)")
	var gravel := 0
	for x in yard_image.get_width():
		if yard_image.get_pixel(x, int(apron * 2.0)).a > 0.5:   # sahanın kuzey kenarının dışında, kuşağın ortası
			gravel += 1
	_check(gravel > yard_image.get_width() / 4, "kuşakta çakıl boyalı (§152)")
	# Liman ayrıntıları (KURALLAR §195): sahada asfalt yol, iskelede ayrıntı ağı, taş dolgu dalgakıran, kapı ve yüzer bariyer.
	var edge := int(apron / 0.25) / 4 * 4
	var asphalt := yard_image.get_pixel(edge + int((4220.0 - 4178.0) / 0.25), edge + int((6363.0 - 6290.0) / 0.25))
	_check(asphalt.r < 0.4 and asphalt.a == 1.0, "sahada servis yolu boyalı (§195)")
	var naval_parts: Dictionary = world.naval_bases.parts
	_check(naval_parts["souda/piers/0"].get_node_or_null("Detail") != null and naval_parts["marathi/piers/1"].get_node_or_null("Detail") != null,
		"iskelelerde ayrıntı ağı (§195)")
	var rubble: MultiMeshInstance3D = naval_parts["palaiochora/piers/1"].get_node_or_null("Rubble")
	_check(rubble != null and rubble.multimesh.instance_count > 300, "dalgakıran taş dolgu (§195)")
	_check(world.naval_bases.sites["souda"].get_node_or_null("PropGate") != null and world.naval_bases.sites["palaiochora"].get_node_or_null("PropBoom") != null
		and is_zero_approx(world.naval_bases.sites["palaiochora"].get_node("PropBoom").position.y), "kapı kuruldu, yüzer bariyer deniz yüzeyinde (§195)")
	var souda_site: Node3D = world.naval_bases.sites["souda"]
	var dock: Node3D = souda_site.get_node_or_null("PropDrydock")
	_check(dock != null and is_zero_approx(dock.position.y) and world.model.get_height(Vector2(dock.position.x, dock.position.z)) < 0.0,
		"yüzer havuz denizde (%.2f, §196)" % world.model.get_height(Vector2(dock.position.x, dock.position.z)))
	var bunker: Node3D = souda_site.get_node_or_null("PropBunker")
	_check(bunker != null and bunker.position.y > 0.0 and souda_site.get_node_or_null("Link") != null and world.naval_bases.sites["palaiochora"].get_node_or_null("Link") != null and world.naval_bases.sites["palaiochora"].get_node_or_null("PropGate") != null and souda_site.get_node_or_null("PropFlag") != null,
		"sığınak karada, kapı bağlantı yolu ve bayrak direği kuruldu (§196)")
	_check(world.air_bases != null and world.air_bases.sites.has("souda_ab") and world.air_bases.sites.has("kastelli") and world.air_bases.sites.has("tympaki"), "Suda, Kastelli ve Tympaki hava üsleri kuruldu (KURALLAR §112–§114)")
	_check(not aircraft.is_airborne() and aircraft.position.distance_to(base) < 1.0, "uçak üste, yerde")
	_check(ground > 3.0 and ground < 5.0, "üs adası 40 m'de düz (%.2f)" % ground)
	var heading := Vector2.UP.rotated(deg_to_rad(float(map.runway_heading_deg)))
	for along in [-120.0, 0.0, 120.0, 230.0]:
		_check(absf(world.model.get_surface(base + heading * along) - ground) < 0.05, "pist düz (%d)" % along)
	_check(world.model.get_surface(base + Vector2(-560, 0)) == 0.0, "üs ile Girit arasında deniz")
	_check(scene._clock.multiplier == 2.0, "başlangıç hızı 2x")
	var stats: Dictionary = catalog.get_aircraft("uav_tb2").game_stats
	_check(is_equal_approx(aircraft.get_endurance_seconds(), float(stats.energy) / float(stats.energy_per_second) * 2.0),
		"Girit'te dayanım iki kat (KURALLAR §111): %.0f s" % aircraft.get_endurance_seconds())
	# Kıyıya doğru batıya uçuş: gerçek süre = oyun süresi / hız çarpanı.
	aircraft.command_move(half + Vector2(COAST_X - 1500.0, base.y - half.y))
	var real := 0.0
	var airborne_at := -1.0
	var arrived := -1.0
	for i in 2000:
		for step in scene._clock.steps(0.05):
			scene._advance(step)
		real += 0.05
		if airborne_at < 0.0 and aircraft.is_airborne():
			airborne_at = real
		var centred: Vector2 = aircraft.position - half
		if centred.x < COAST_X and world.model.get_surface(aircraft.position) > 0.0:
			arrived = real
			break
	print("Girit base: airborne %.1f s, coast %.1f s real (x %.0f)" % [airborne_at, arrived, aircraft.position.x - half.x])
	_check(arrived > 0.0 and arrived <= 12.0 and arrived >= 8.0, "kalkıştan Girit kıyısına ~10 s (%.1f)" % arrived)
	# Havadayken kaydedilen uçuş, uçak havada ve aynı yerde sürer; üs yerinde kalır.
	var at: Vector2 = aircraft.position
	_check(scene.save_mission(), "uçuş kaydedildi")
	var saved := MissionSave.read()
	_check(saved.status == "ok", "kayıt okundu (%s)" % saved.status)
	if saved.status == "ok":
		SceneFlow.resume_mission(self, catalog, saved.data)
		var resumed: Node = null
		limit = Time.get_ticks_msec() + 90000
		while Time.get_ticks_msec() < limit:
			await process_frame
			# Eski sahne silinmeden eklendiği için yeni sahnenin adı değişebilir: türüne bakılır.
			if current_scene != scene and current_scene != null and current_scene.is_node_ready() \
					and current_scene.get("_aircraft") != null:
				resumed = current_scene
				break
		for i in 3:
			await process_frame
		_check(resumed != null and resumed._aircraft.is_airborne(), "sürdürülen uçuşta uçak havada")
		if resumed != null:
			_check(resumed._aircraft.position.distance_to(at) < 5.0, "sürdürülen uçuş aynı yerde (%.1f)" % resumed._aircraft.position.distance_to(at))
			_check(resumed.world.base != null and resumed._aircraft.get_base_position().distance_to(base) < 0.5, "sürdürülen uçuşta üs yerinde")
			_check(resumed._controller.free_flight, "sürdürülen uçuş serbest uçuş")
	_finish()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)


func _finish() -> void:
	DirAccess.remove_absolute(SaveService.path)
	DirAccess.remove_absolute(OptionsService.path)
	MissionSave.delete()
	print("Girit base ", "FAIL" if failures else "PASS")
	quit(1 if failures else 0)
