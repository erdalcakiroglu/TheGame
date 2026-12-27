extends SceneTree
## Girit Harekâtı'nın kara savunmaları (KURALLAR §127): 1 Patriot, 1 S-300, 5 Tor-M1.
const GroundTargetView := preload("res://scripts/view3d/ground_target_view.gd")

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://defense_save.json"
	load("res://scripts/core/options_service.gd").path = "user://defense_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://defense_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://defense_save.json")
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

	var own: Array = scene._air_defenses.filter(func(d): return not d.is_onboard())
	var kinds := {}
	for defense in own:
		kinds[defense.target_id] = int(kinds.get(defense.target_id, 0)) + 1
	_check("1 Patriot, 1 S-300, 5 Tor-M1 karada", kinds == {"patriot": 1, "s300": 1, "tor_m1": 5}, kinds)
	var s300: Node2D = scene._find_ground_object("s300_south")
	_check("S-300 menzili gerçek uzaklık (150 km), aracı gerçek boyda", absf(s300.weapon_range - 15000.0) < 100.0 and scene.target_views[s300.instance_id].real_scale > 0.0,
		[s300.weapon_range, scene.target_views[s300.instance_id].real_scale])
	var patriot: Node2D = scene._find_ground_object("patriot_souda")
	var tor: Node2D = scene._find_ground_object("tor_palaiochora")
	_check("menziller gerçek uzaklık: Patriot 100 km, Tor 12 km", absf(patriot.weapon_range - 10000.0) < 100.0 and absf(tor.weapon_range - 1200.0) < 20.0,
		[patriot.weapon_range, tor.weapon_range])
	_check("hepsi karada", own.all(func(d): return scene.terrain.get_surface(d.position) > 0.2), own.map(func(d): return scene.terrain.get_surface(d.position)))
	# Ana üs ve batıya kalkış hattı hiçbir savunmanın menzilinde değil.
	var home: Vector2 = scene._aircraft.get_recovery_point()
	var covering: Array = own.filter(func(d): return Geometry2D.get_closest_point_to_segment(d.position, home, home + Vector2(-3000, 0)).distance_to(d.position) <= d.weapon_range)
	_check("ana üs ve kalkış hattı menzil dışında", covering.is_empty(), covering.map(func(d): return d.instance_id))
	var view: Node3D = scene.target_views[tor.instance_id]
	_check("araç gerçek boyda (§124 büyütmesiyle), eski ölçekte değil", absf(view.get_view_size() - 8.0 / 10.0 * scene._unit_enlarge(tor.target_id)) < 0.01
		and view.real_scale > 0.0 and is_equal_approx(view._model.scale.x, view.real_scale), [view.get_view_size(), view._model.scale])
	# Tek ölçek kuralı (§204): hava savunması, genel hedef ve kara birliği aynı çizim ölçeğini kullanır.
	var draw: float = scene._unit_draw("")
	var depot_view: Node3D = scene.target_views["depot_lefka"]
	var tank_part: Node3D = scene.scenery.parts["s300_tanks_w"][0]
	_check("Girit'te çizim ölçeği 2,5 birim/metre; savunma, depo ve tank aynı katsayıda",
		is_equal_approx(draw, 2.5) and is_equal_approx(view.real_scale, 1.0) and is_equal_approx(depot_view.unit_scale, 1.0)
		and is_equal_approx(tank_part.transform.basis.get_scale().x, 1.0), [draw, view.real_scale, depot_view.unit_scale, tank_part.transform.basis.get_scale()])
	scene._unit_m = 5.0   # iki kat ayrıntılı bir haritada hepsi birlikte iki katına çıkar
	_check("harita ölçeği değişince bütün aileler aynı oranda ölçeklenir", is_equal_approx(scene._unit_draw("tor_m1"), 5.0)
		and is_equal_approx(scene._unit_draw("mountain_depot"), 5.0) and is_equal_approx(scene._unit_draw("scenery"), 5.0), scene._unit_draw(""))
	scene._unit_m = 10.0
	var scaled := GroundTargetView.new()
	scaled.unit_scale = 2.0
	root.add_child(scaled)
	scaled.setup(scene._find_ground_object("depot_lefka"), Vector3.ZERO, 40.0, scene.effects_3d)
	_check("ölçeklenen genel hedefte model, görünen boy ve nişan noktası birlikte büyür", is_equal_approx(scaled._model.scale.x, 2.0)
		and is_equal_approx(scaled.get_view_size(), scaled.target.get_visual_size() * 2.0)
		and scaled.get_aim_point().is_equal_approx(Vector3(scaled.target.facing.x * 12.0, 16.0, scaled.target.facing.y * 12.0)),
		[scaled._model.scale, scaled.get_view_size(), scaled.get_aim_point()])
	scaled.queue_free()
	var catalog_sizes: Array = scene.catalog._air_defense.values().filter(func(d): return not d["visual"].has("size_m")).map(func(d): return d["id"])
	_check("ölçüsü olmayan yalnız gemi üstü ve omuz savunmaları", catalog_sizes == ["sea_sparrow", "ram", "stinger"], catalog_sizes)
	# S-300 kanister kapakları (§158): atışta sıradaki kapak fırlar, füze o kanisterin ağzından çıkar.
	var s300_view: Node3D = scene.target_views[s300.instance_id]
	var caps: Array = s300_view._model.find_children("Cap*", "Node3D", true, false).filter(func(n): return not n is MeshInstance3D)
	var mouth: Vector3 = s300_view.get_launch_point()
	var flying: int = s300_view._lids.size()
	for i in 5:
		s300_view._update_canisters(0.1)
	# Kapağın merkezi ağzın 1,5–5 m üstünde ve yanında olmalı: kendi çevresinde döner, menteşe çevresinde savrulmaz.
	var lid_at: Vector3 = (s300_view._lids[0]["node"].transform * (s300_view._lids[0]["pivot"] as Vector3)) - (s300_view._lids[0]["pivot"] as Vector3) if flying == 1 else Vector3.ZERO
	var lid_moved: bool = flying == 1 and s300_view._lids[0]["node"].visible and lid_at.y > 1.5 and lid_at.y < 5.0 and Vector2(lid_at.x, lid_at.z).length() < 3.0
	s300_view._update_canisters(1.5)
	var open_caps: Array = caps.filter(func(n): return not n.visible)
	_check("atılan kapak önce yukarı fırlar, sonra kaybolur", lid_moved and s300_view._lids.is_empty(), [flying, lid_moved])
	_check("S-300'de 16 kapak; atışta biri açılır, füze ağzından çıkar", caps.size() == 16 and open_caps.size() == 1
		and mouth.y > s300_view.global_position.y and Vector2(mouth.x - s300.position.x, mouth.z - s300.position.y).length() < 120.0,
		[caps.size(), open_caps.size(), mouth])
	for i in 16:
		s300_view.get_launch_point()
	s300_view._update_canisters(2.0)
	_check("on altı atıştan sonra bütün kapaklar açık, atış sürer", caps.all(func(n): return not n.visible), caps.filter(func(n): return n.visible).size())
	s300_view._update_canisters(60.0)
	_check("yeniden dolumdan sonra kapaklar kapalı ve yerinde", caps.all(func(n): return n.visible) and s300_view._lids.is_empty() and s300_view._packs.values().all(func(state): return state["fired"] == 0), caps.filter(func(n): return n.visible).size())
	patriot.apply_damage(patriot.max_hp)
	_check("Patriot vurulabilir", patriot.is_disabled, patriot.hp)
	# S-300'ü koruyan birlikler (KURALLAR §161): yalnız görüntü, karada, mevziyle ve birbirleriyle çakışmaz.
	var all_units: Array = scene.scenery.batteries.filter(func(b): return b["kind"] != "bridge")   # köprüler birlik değildir (§171)
	var guards: Array = all_units.filter(func(b): return str(b["id"]).begins_with("s300_"))
	# Kastelli ve Tympaki çevresindeki birlikler (§164): üs başına bir tank, bir topçu, iki piyade; karada, kaplamanın dışında.
	for base in ["kastelli", "tympaki"]:
		var around: Array = all_units.filter(func(b): return str(b["id"]).begins_with(base + "_"))
		var base_kinds: Array = around.map(func(b): return b["kind"])
		_check(base + ": 1 tank, 1 topçu, 2 piyade; karada, üs kaplamasının dışında", base_kinds.count("tank_battery") == 1
			and base_kinds.count("artillery_battery") == 1 and base_kinds.count("infantry_position") == 2
			and around.all(func(b): return scene.terrain.get_surface(b["position"]) > 0.2 and not scene.world.air_bases.paved(b["position"])),
			around.map(func(b): return [b["id"], scene.terrain.get_surface(b["position"])]))
	var crowd: Array = []
	for i in all_units.size():
		for j in range(i + 1, all_units.size()):
			if all_units[i]["position"].distance_to(all_units[j]["position"]) < 180.0:
				crowd.append([all_units[i]["id"], all_units[j]["id"]])
		for defense in own:
			if all_units[i]["position"].distance_to(defense.position) < 150.0:
				crowd.append([all_units[i]["id"], defense.instance_id])
	_check("on beş birlik birbirine ve savunmalara girmiyor", all_units.size() == 15 and crowd.is_empty(), [all_units.size(), crowd])
	var guard_kinds: Array = guards.map(func(b): return b["kind"])
	_check("S-300 çevresinde 2 tank, 2 topçu, 3 piyade mevzii", guard_kinds.count("tank_battery") == 2 and guard_kinds.count("artillery_battery") == 2
		and guard_kinds.count("infantry_position") == 3, guard_kinds)
	_check("birlikler karada ve S-300'e 8 km'den yakın", guards.all(func(b): return scene.terrain.get_surface(b["position"]) > 0.2 and b["position"].distance_to(s300.position) < 800.0), guards.map(func(b): return [b["id"], scene.terrain.get_surface(b["position"])]))
	var clash: Array = []
	for i in guards.size():
		if guards[i]["position"].distance_to(s300.position) < 200.0:
			clash.append(guards[i]["id"])
		for j in range(i + 1, guards.size()):
			if guards[i]["position"].distance_to(guards[j]["position"]) < 180.0:
				clash.append([guards[i]["id"], guards[j]["id"]])
	_check("birlikler mevziyle ve birbirleriyle çakışmıyor", clash.is_empty(), clash)
	var infantry: Array = guards.filter(func(b): return b["kind"] == "infantry_position")
	_check("piyade mevziinde askerler var, bataryada yok", infantry.all(func(b): return b["soldiers"] != null) and guards.filter(func(b): return b["kind"] != "infantry_position").all(func(b): return b["soldiers"] == null), infantry.map(func(b): return b["soldiers"]))
	# Birlikler gerçek hedeftir (§162, §166): bataryada her tank ve her obüs ayrı hedef, piyade mevzii tek hedef.
	var units: Array = []
	for b in guards:
		units.append_array([scene._find_ground_object(b["id"])] if b["kind"] == "infantry_position" else range(1, 5).map(func(n): return scene._find_ground_object("%s_%d" % [b["id"], n])))
	_check("19 hedef (8 tank, 8 obüs, 3 mevzi) vurulabilir, savunma değil", units.size() == 19 and units.all(func(u): return u != null and u.max_hp > 0 and not scene._air_defenses.has(u)), units)
	var cirit: Dictionary = scene.catalog.get_munition("cirit")["game_stats"]
	var tanks: Node2D = scene._find_ground_object("s300_tanks_w_1")
	var tank_view: Node3D = scene.target_views[tanks.instance_id]
	var battery_w: Dictionary = guards.filter(func(b): return b["id"] == "s300_tanks_w")[0]
	_check("her tank kendi modeline bağlı tek hedef; adı tank tipini söyler", tank_view._nodes.size() == 1 and tank_view._kind == "units"
		and tank_view.global_position.distance_to(Vector3(tanks.position.x, tank_view.global_position.y, tanks.position.y)) < 0.1
		and (tank_view._nodes[0] as Node3D).global_position.distance_to(tank_view.global_position) < 1.0
		and tanks.position.distance_to(battery_w["position"]) > 20.0 and tanks.display_name.contains("Leopard 2A4")
		and scene._find_ground_object("s300_tanks_e_1").display_name.contains("M1A2"), [tank_view._nodes.size(), tanks.display_name, tanks.position])
	var gun: Node2D = scene._find_ground_object("s300_guns_1_3")
	_check("tek Cirit bir tankı ve bir obüsü devre dışı bırakır", tanks.max_hp <= int(cirit["damage"]) and gun.max_hp <= int(cirit["damage"]), [tanks.max_hp, gun.max_hp, cirit["damage"]])
	tanks.apply_damage(int(cirit["damage"]))
	tank_view.show_damage(tanks.get_state_index(), tanks.hp)
	var second: Node2D = scene._find_ground_object("s300_tanks_w_2")
	_check("vurulan tank yanar, yanındaki sağlam kalır", tanks.hp == 0 and tank_view._ruined == 1 and second.hp == second.max_hp
		and scene.target_views[second.instance_id]._ruined == 0, [tanks.hp, tank_view._ruined, second.hp])
	# Piyade mevziinde omuzdan atılan füze (§163): FIM-92 Stinger, 4,8 km, kızılötesi; mevzi yarı hasarda susar.
	var posts: Array = guards.filter(func(b): return b["kind"] == "infantry_position").map(func(b): return scene._find_ground_object(b["id"]))
	var stingers: Array = posts.map(func(p): return p.onboard_defense)
	_check("üç piyade mevziinde Stinger var, bataryalarda yok", stingers.all(func(d): return d != null and d.sensor == "infrared" and absf(d.weapon_range - 480.0) < 15.0 and d.ceiling_m == 3800 and scene._air_defenses.has(d)) and tanks.onboard_defense == null,
		stingers.map(func(d): return [d.weapon_range, d.sensor] if d != null else null))
	var west: Node2D = scene._find_ground_object("s300_infantry_w")
	scene._aircraft.position = west.position + Vector2(-200, 150)
	scene.altitude.altitude = scene.terrain.get_surface(scene._aircraft.position) + 50.0
	_check("500 m'de 2,5 km uzaktaki uçağa ulaşır", scene.sight.engages(west.onboard_defense, west.onboard_defense.weapon_range), scene.altitude.get_meters())
	scene.altitude.altitude = 450.0
	_check("4.500 m'deki uçağa ulaşamaz (tavan 3.800 m)", not scene.sight.engages(west.onboard_defense, west.onboard_defense.weapon_range), scene.altitude.get_meters())
	# Nişancı (§163): omzunda fırlatıcı, uçağa döner; füze fırlatıcının ucundan çıkar; mevzi susunca nişancı kalkar.
	var plane_at := Vector3(scene._aircraft.position.x, 60.0, scene._aircraft.position.y)
	scene.scenery.update(func(_at): return true, 0.1, plane_at)
	var west_unit: Dictionary = guards.filter(func(b): return b["id"] == "s300_infantry_w")[0]
	var gunner: Node3D = west_unit["gunner"]
	var shoulder: Variant = scene.scenery.launch_point("s300_infantry_w")
	var facing: Vector3 = -gunner.global_transform.basis.z.normalized()
	var wanted: Vector3 = (plane_at - gunner.global_position) * Vector3(1, 0, 1)
	_check("piyade mevziinde nişancı uçağa dönük, fırlatıcı ucu omuz hizasında", gunner.visible and shoulder != null
		and facing.dot(wanted.normalized()) > 0.99 and (shoulder as Vector3).y > gunner.global_position.y + 0.1
		and (shoulder as Vector3).distance_to(gunner.global_position) < 3.0 * gunner.scale.x, [facing, wanted.normalized(), shoulder, gunner.global_position])
	_check("tank bataryasında nişancı yok", scene.scenery.launch_point("s300_tanks_e") == null, null)
	west.apply_damage(west.max_hp * 6 / 10)
	west.onboard_defense.follow_host()
	scene.scenery.update(func(_at): return true, 0.1, plane_at)
	_check("mevzi yarıdan çok hasar alınca Stinger susar, nişancı kalkar", west.hp > 0 and west.onboard_defense.is_disabled
		and not gunner.visible and scene.scenery.launch_point("s300_infantry_w") == null, [west.hp, west.onboard_defense.is_disabled, gunner.visible])
	var post: Node2D = scene._find_ground_object("s300_infantry_s")
	post.apply_damage(post.max_hp)
	scene.scenery.update(func(_at): return true, 0.1)
	var post_soldiers: Array = guards.filter(func(b): return b["id"] == "s300_infantry_s")
	var other_soldiers: Array = guards.filter(func(b): return b["id"] == "s300_infantry_w")
	_check("imha edilen piyade mevziinde asker kalmaz, ötekinde kalır", not post_soldiers[0]["soldiers"].visible and other_soldiers[0]["soldiers"].visible,
		[post_soldiers[0]["soldiers"].visible, other_soldiers[0]["soldiers"].visible])
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute("user://defense_save.json")
	DirAccess.remove_absolute("user://defense_options.json")
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
