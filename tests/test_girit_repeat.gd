extends SceneTree
## Girit Harekâtı'nda gün geçişi ve rıhtıma dönen fırkateynler (KURALLAR §137).

const WorldState := preload("res://scripts/systems/world_state.gd")
const PackageHeights := preload("res://scripts/data/package_heights.gd")
const NavalPatrol := preload("res://scripts/systems/naval_patrol.gd")
const GroundObjectScene := preload("res://scenes/entities/ground_object.tscn")

var _total := 0
var _failed := 0


func _init() -> void:
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	var mission: Dictionary = catalog.get_mission("girit_strike")
	var map: Dictionary = catalog.get_map(mission.map_id)
	var rules: Dictionary = catalog.settings["enemy_repair"]
	var heights: RefCounted = PackageHeights.open(map.terrain_path)
	_check("arazi okunur: Suda pisti karada, açık deniz suda",
		heights.height(Vector2(8480, 3020)) > 5.0 and heights.height(Vector2(1000, 1000)) <= 0.0, null)

	var targets := {}
	for spawn in mission.air_defense_spawns:
		targets[spawn.id] = {"hp": 0, "visible": true, "sensor_damage": 9, "launcher_damage": 9}
	var damaged: Dictionary = mission.object_spawns[0]
	var full := int(catalog.get_ground_target(damaged.target_id).max_hp)
	targets[damaged.id] = {"hp": full / 2, "visible": true}
	var dead: String = mission.object_spawns[1].id
	targets[dead] = {"hp": 0, "visible": true}
	var snapshot := {"targets": targets}
	var limits := WorldState.max_hps(catalog, "girit_strike")
	for day in 3:
		WorldState.repair_day(snapshot, limits, rules)
		WorldState.redeploy_day(snapshot, catalog, "girit_strike", rules)
		if day == 1:
			_check("2. günde savunma henüz dönmez",
				mission.air_defense_spawns.all(func(s): return int(targets[s.id].hp) == 0), null)
	_check("hasarlı hedef iyileşir, yıkılan kalır",
		int(targets[damaged.id].hp) > full / 2 and int(targets[dead].hp) == 0, [targets[damaged.id].hp, targets[dead].hp])
	for spawn in mission.air_defense_spawns:
		var item: Dictionary = targets[spawn.id]
		var offset := Vector2.ZERO
		if item.has("deployment") and item.deployment.has("offset"):
			offset = Vector2(item.deployment.offset[0], item.deployment.offset[1])
		var at := Vector2(spawn.position[0], spawn.position[1]) + offset
		_check("%s 3. günde yakında, karada döner" % spawn.id,
			int(item.hp) > 0 and not item.visible and offset.length() >= 119.0 and offset.length() <= 241.0
			and heights.height(at) > 0.5 and not WorldState.inside_base(map, at), [item.hp, offset.length(), heights.height(at), at])

	var docking: Array = mission.object_spawns.filter(func(s): return float(s.get("dock_seconds", 0.0)) > 0.0)
	_check("limanda kalan fırkateyn rıhtıma döner (öteki görev grubunda, §197)", docking.size() == 1, docking.size())
	for spawn in docking:
		var ship: Node2D = GroundObjectScene.instantiate()
		root.add_child(ship)
		var berth := Vector2(spawn.position[0], spawn.position[1])
		ship.position = berth
		var patrol := NavalPatrol.new({})
		patrol.add_looping_ship(ship, spawn.route, spawn.speed, spawn.dock_seconds)
		var path := patrol.route_of(0)
		var period: float = path.get_baked_length() / spawn.speed + spawn.dock_seconds
		patrol.update(period * 0.5)
		var away := ship.position.distance_to(berth)
		var sailing: bool = ship.sailing
		patrol.update(period - 1.0)
		_check("%s açılır, tur sonunda rıhtımda bekler" % spawn.id,
			sailing and away > 800.0 and not ship.sailing and ship.position.distance_to(berth) < 1.0, [away, ship.position])
		var aground := []
		var along := 0.0
		while along < path.get_baked_length():
			var at := path.sample_baked(along)
			if heights.height(at) > 0.0:
				aground.append(at)
			along += 20.0
		_check("%s rotası suda (tur %d dk)" % [spawn.id, roundi(period / 60.0)], aground.is_empty(), aground.slice(0, 3))
		ship.queue_free()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
