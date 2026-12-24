extends SceneTree
## Girit arazi hedefleri ve yol trafiği (KURALLAR §178–§180): dağ depoları (gizli, yalnız kapı yönünden), otobanda gidip
## gelen konvoylar, servis yollarında araç trafiği (tünel, köprü), büyütülmüş hedefte orantılı yangın.
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const MissionSave := preload("res://scripts/core/mission_save_service.gd")
const Packages := preload("res://scripts/data/content_packages.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = "user://test_field_save.json"
	OptionsService.path = "user://test_field_options.json"
	MissionSave.path = "user://test_field_sortie.json"
	MissionSave.delete()
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	var catalog: RefCounted = preload("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	SaveService.load_or_create(catalog)
	# Paket kuralı: serbest arazi hedefleri
	var reader: RefCounted = Packages.new()
	var map := {"world_size": [1000, 1000]}
	var good: Variant = reader._field_targets([{"id": "d1", "target_id": "mountain_depot", "position": [10, 10], "facing_deg": 90},
		{"id": "c1", "target_id": "convoy", "position": [20, 20], "patrol": {"to": [80, 20], "speed": 2.0}}], map)
	_check("geçerli arazi hedefleri okunur (yön, devriye)", good is Array and good.size() == 2 and good[0]["facing_deg"] == 90.0
		and good[1]["patrol"]["to"] == [80, 20] and good[1]["facing_deg"] == 180.0, good)
	var bad: Array = [
		[{"id": "d1", "target_id": "mountain_depot", "position": [10, 10], "part": "x"}],
		[{"id": "d1", "target_id": "mountain_depot", "position": [10, 2000]}],
		[{"id": "c1", "target_id": "convoy", "position": [20, 20], "patrol": {"to": [20, 20], "speed": 2.0}}],
		[{"id": "c1", "target_id": "convoy", "position": [20, 20], "patrol": {"to": [80, 20], "speed": 0}}],
		[{"id": "d1", "target_id": "convoy", "position": [1, 1]}, {"id": "d1", "target_id": "convoy", "position": [2, 2]}]]
	_check("geçersiz kayıtlar reddedilir", bad.all(func(list): return reader._field_targets(list, map) == null), null)
	for mission_id: String in ["girit_strike", "girit_recon"]:
		var spawns: Array = catalog.get_mission(mission_id)["object_spawns"]
		var depots: Array = spawns.filter(func(s): return s["target_id"] == "mountain_depot" and s.has("facing_deg") and not s.has("part"))
		var convoys: Array = spawns.filter(func(s): return s["target_id"] == "convoy" and s.has("patrol"))
		_check("%s: 4 dağ deposu, 2 konvoy" % mission_id, depots.size() == 4 and convoys.size() == 2, [depots.size(), convoys.size()])
	SceneFlow.start_mission(self, catalog, {"light": 4}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	var limit := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < limit:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null or scene.get("world") == null:
		_check("sahne açılır", false, null)
		_finish()
		return
	for i in 3:
		await process_frame
	scene.set_process(false)
	# Dağ depoları (§179)
	var depots: Array = scene._ground_objects.filter(func(o): return o.target_id == "mountain_depot")
	var rock: Array = []
	var roadless: Array = []
	var service: Array = scene.world.vegetation.road_paths
	for depot: Node2D in depots:
		var yard: float = scene.terrain.get_surface(depot.position + depot.facing * 22.0)
		var behind: float = scene.terrain.get_surface(depot.position - depot.facing * 30.0)
		var beside: float = minf(scene.terrain.get_surface(depot.position - depot.facing * 20.0 + depot.facing.orthogonal() * 40.0),
			scene.terrain.get_surface(depot.position - depot.facing * 20.0 - depot.facing.orthogonal() * 40.0))
		var flat: float = absf(scene.terrain.get_surface(depot.position + depot.facing * 10.0) - yard)
		if yard < 250.0 / 10.0 or behind - yard < 20.0 or beside - yard < 10.0 or flat > 0.5:
			rock.append([depot.instance_id, yard, behind - yard, beside - yard, flat])
		var gate: Vector2 = depot.position + depot.facing * 36.0
		if not service.any(func(path): return path[0].distance_to(gate) < 6.0 or path[path.size() - 1].distance_to(gate) < 6.0):
			roadless.append(depot.instance_id)
	_check("4 dağ deposu: görev başında gizli, korunaklı", depots.size() == 4 \
		and depots.all(func(d): return not d.visible and int(d.protection["armor"]) == 25 and d.max_hp == 180), depots.size())
	_check("depolar dağda (avlu 250 m üstünde), kaya yamaca gömülü, avlu düz", rock.is_empty(), rock)
	_check("her deponun avlusuna yol gelir", roadless.is_empty(), roadless)
	var depot: Node2D = depots[0]
	_check("depo yalnız kapı yönünden görülür", depot.is_exposed_to(depot.position + depot.facing * 300.0)
		and not depot.is_exposed_to(depot.position - depot.facing * 300.0), null)
	var depot_view: Node3D = scene.target_views[depot.instance_id]
	_check("depo modeli sahnede, hedef sayısında", depot_view != null and depot_view.get_view_size() >= 30.0
		and scene._controller.get_objective_progress().y == 90, scene._controller.get_objective_progress())
	# Konvoylar (§179)
	var nature: Node3D = scene.world.vegetation
	var convoys: Array = scene._ground_objects.filter(func(o): return o.target_id == "convoy")
	var off_road: Array = []
	var still: Array = []
	for convoy: Node2D in convoys:
		var from: Vector2 = convoy.position
		for n in 40:
			convoy.patrol_step(5.0)
			if _road_distance(nature.road_paths, nature.road_classes(), convoy.position) > 3.0:
				off_road.append([convoy.instance_id, convoy.position])
				break
		if convoy.position.distance_to(from) < 20.0 or not convoy.is_moving():
			still.append(convoy.instance_id)
	_check("2 konvoy: görünür, hareketli, otobandan çıkmaz", convoys.size() == 2 and convoys.all(func(c): return c.visible)
		and still.is_empty() and off_road.is_empty(), [convoys.size(), still, off_road])
	var moved: Node2D = convoys[0]
	var moved_view: Node3D = scene.target_views[moved.instance_id]
	moved_view.update(0.1)
	_check("konvoy görünümü hedefi izler", Vector2(moved_view.position.x, moved_view.position.z).distance_to(moved.position) < 0.1,
		[moved_view.position, moved.position])
	# Trafik (§180)
	var traffic: Node3D = scene.traffic
	if traffic == null:
		_check("trafik kurulur", false, null)
		_finish()
		return
	var network: RefCounted = traffic._planner
	var rules: Dictionary = scene._view_settings["package_traffic"]
	var tunnels: Array = network.edges.filter(func(e): return e["tunnel"])
	var crossings: Array = network.edges.filter(func(e): return e["bridge"] != null)
	_check("yol ağı: 16 tünel, 7 köprü (hedefine bağlı), kollar yol ağzında bağlanır", tunnels.size() == 16 and crossings.size() == 7
		and crossings.all(func(e): return e["bridge"].target_id == "road_bridge") and network.edges.size() > 47 + 21, network.edges.size())
	var hidden: Array = traffic.vehicles.filter(func(v): return network.edges[v["edge"]]["tunnel"] or network.edges[v["edge"]]["bridge"] != null)
	_check("araçlar açık yolda başlar, sayısı ayardaki sınırda, askersiz", traffic.vehicles.size() == int(rules["max_vehicles"]) and hidden.is_empty()
		and traffic.walkers.is_empty(), [traffic.vehicles.size(), hidden.size()])
	var first: Dictionary = traffic.vehicles[0]
	_check("araç ölçeği ayardan", is_equal_approx(first["node"].transform.basis.get_scale().x, float(rules["vehicle_scale"])),
		first["node"].transform.basis.get_scale())
	var seen := func(_at: Vector2) -> bool: return true
	var eye := Vector3(first["node"].position.x, 50.0, first["node"].position.z)
	var starts: Array = traffic.vehicles.map(func(v): return traffic.position_of(v))
	var in_tunnel := 0
	var on_bridge := 0
	var shown_in_tunnel := 0
	for step in 3000:
		traffic.update(0.4, eye, seen)
		if step % 25 == 0:
			for vehicle: Dictionary in traffic.vehicles:
				var edge: Dictionary = network.edges[vehicle["edge"]]
				in_tunnel += 1 if edge["tunnel"] else 0
				on_bridge += 1 if edge["bridge"] != null else 0
				shown_in_tunnel += 1 if edge["tunnel"] and vehicle["node"].visible else 0
	var parked := 0
	for i in traffic.vehicles.size():
		parked += 1 if traffic.position_of(traffic.vehicles[i]).distance_to(starts[i]) < 1.0 else 0
	_check("araçlar yol alır, tünelden ve köprüden geçer; tüneldeki çizilmez", parked < 5 and in_tunnel > 0 and on_bridge > 0 and shown_in_tunnel == 0,
		[parked, in_tunnel, on_bridge, shown_in_tunnel])
	for edge: Dictionary in crossings:
		edge["bridge"].apply_damage(edge["bridge"].max_hp)
	var crossing := 0
	for step in 1500:
		traffic.update(0.4, eye, seen)
		if step > 200 and step % 25 == 0:
			crossing += traffic.vehicles.filter(func(v): return not v["lost"] and network.edges[v["edge"]]["bridge"] != null).size()
	_check("yıkık köprüden araç geçmez", crossing == 0, crossing)
	# Yangın büyütülmüş hedefe orantılıdır (§178)
	var tank: Node2D = scene._ground_objects.filter(func(o): return o.target_id == "tank")[0]
	var tank_view: Node3D = scene.target_views[tank.instance_id]
	var share := float(scene._view_settings["effects"]["fire_size_share"])
	var size: float = scene.part_effects.fire_scale_for(tank_view.get_view_size())
	_check("yangın ölçeği hedef boyundan türer, sınırlıdır; eski haritada 1", size > 1.0 and size <= float(scene._view_settings["effects"]["fire_max_scale"])
		and is_equal_approx(scene.effects_3d.fire_scale_for(500.0), 1.0) and share > 0.0, size)
	tank.apply_damage(tank.max_hp)
	tank_view.show_damage(tank.get_state_index(), tank.hp)
	_check("vurulan tank yanar", scene.part_effects.smoke_level(tank.instance_id) > 0, scene.part_effects.smoke_level(tank.instance_id))
	# Vurulan F-16'lar parçalanır (§182)
	var park: Node2D = scene._ground_objects.filter(func(o): return o.target_id == "base_aircraft_park")[0]
	var park_view: Node3D = scene.target_views[park.instance_id]
	park.apply_damage(park.max_hp / 2)
	park_view.show_damage(park.get_state_index(), park.hp)
	var broken: Array = park_view._nodes.filter(func(n): return n.get_children().filter(func(c): return c.has_meta("wreck")).size() == 3)
	_check("yarı hasarda uçakların yarısı parçalanır, kalanı sağlam", park_view._nodes.size() == 4 and broken.size() == 2
		and park_view._nodes.filter(func(n): return n.get_node("Model").visible).size() == 2, [park_view._nodes.size(), broken.size()])
	park.apply_damage(park.max_hp)
	park_view.show_damage(park.get_state_index(), park.hp)
	broken = park_view._nodes.filter(func(n): return n.get_children().filter(func(c): return c.has_meta("wreck")).size() == 3 and not n.get_node("Model").visible)
	var apart: Array = broken.filter(func(n): return n.get_children().filter(func(c): return c.has_meta("wreck") and c.material_overlay == null \
		and absf(c.rotation.z) > 0.1).size() == 3)
	_check("imhada dört uçak da üç parça: burun, gövde, kuyruk ayrı ve yatık", broken.size() == 4 and apart.size() == 4, [broken.size(), apart.size()])
	_finish()


func _road_distance(paths: Array, classes: Array, at: Vector2) -> float:
	var best := 1e9
	for i in paths.size():
		if str(classes[i]) != "motorway":
			continue
		for point: Vector2 in paths[i]:
			best = minf(best, point.distance_to(at))
	return best


func _finish() -> void:
	DirAccess.remove_absolute(SaveService.path)
	DirAccess.remove_absolute(OptionsService.path)
	MissionSave.delete()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(name: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)
