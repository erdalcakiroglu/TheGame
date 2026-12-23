extends SceneTree
## Rota düğmelerini liste sırasıyla seçen oyuncu. Hava açık, üs ve uçak katalogdan.
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Route := preload("res://scripts/systems/flight_route.gd")
const BasinAircraft := preload("res://scripts/entities/aircraft.gd")
var catalog := Catalog.new()


func _init() -> void:
	if not catalog.load_all():
		quit(1)
		return
	var failed := 0
	var count := 0
	for mission in catalog.get_available_missions():
		if mission.get("world_id") != "basin_level_3":
			continue
		for type_id in ["uav_tb2", "uav_kizilelma"]:
			count += 1
			if not _flight(mission, type_id):
				failed += 1
	print("%d test, %d başarısız" % [count, failed])
	quit(int(failed > 0 or count != 16))


func _flight(mission: Dictionary, type_id: String) -> bool:
	var map: Dictionary = catalog.get_map(mission.map_id)
	var p: Array = map.spawn_points[0].position
	var base := Vector2(p[0], p[1])
	var aircraft := BasinAircraft.new()
	aircraft.setup(catalog.get_aircraft(type_id), base, Vector2(map.world_size[0], map.world_size[1]), map.base_radius)
	aircraft.set_runway(map.runway_heading_deg, map.runway_length, map.runway_click_width)
	aircraft.set_recovery_zone(map.recovery_zone.side, map.recovery_zone.radius)
	aircraft.set_pattern_side(map.pattern_side)
	aircraft.set_loadout({})
	var route := Route.new(mission)
	var takeoffs := 0
	var revision := -1
	var success := false
	var ticks := 0
	while ticks < 14400 and not aircraft.is_disabled:
		if route.progress().x == route.total and aircraft.is_docked():
			success = true
			break
		if revision != route.revision and aircraft.state != aircraft.State.SERVICING:
			var destination := base
			if route.capacity == 0 or route.cargo > 0:
				for stop in route.stops:
					if route.available(stop):
						destination = stop.at
						break
			var parked := aircraft.is_docked()
			if aircraft.command_move(destination):
				takeoffs += int(parked)
				revision = route.revision
		aircraft.tick(0.25)
		route.update(aircraft.position, aircraft.is_airborne())
		ticks += 1
	if route.capacity > 0 and takeoffs < 2:
		success = false
	print("PASS " if success else "FAIL ", mission.id, " ", type_id, " ", ticks * 0.25, " s, ", takeoffs, " uçuş ", route.progress())
	aircraft.free()
	return success
