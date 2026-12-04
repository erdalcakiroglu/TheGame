extends RefCounted
## 3D görüş kuralları (KURALLAR §42): savunma ancak aracı fark etme menzilindeyse ve arada arazi yoksa
## görür; fark etme menzili alçakta kısalır; atış için de hedefe görüş hattı gerekir.
## Oyun durumudur, görüntüden bağımsızdır.

var _aircraft: Node2D
var _terrain: RefCounted      # get_surface, has_line_of_sight
var _altitude: RefCounted     # AltitudeSystem
var _levels: Array
var _mast_height := 10.0
var _aim_height := 8.0


func _init(aircraft: Node2D, terrain: RefCounted, altitude_system: RefCounted, settings: Dictionary) -> void:
	_aircraft = aircraft
	_terrain = terrain
	_altitude = altitude_system
	_levels = settings["altitudes"]
	_mast_height = float(settings["defense_mast_height"])
	_aim_height = float(settings["target_aim_height"])


## Yüksekliğe göre savunmanın fark etme menzili çarpanı; kademeler arasında ara değerlenir.
func detection_factor(height: float) -> float:
	var previous: Dictionary = _levels[0]
	for level in _levels:
		if height <= float(level["height"]):
			var span := float(level["height"]) - float(previous["height"])
			var t := 0.0 if span <= 0.0 else clampf((height - float(previous["height"])) / span, 0.0, 1.0)
			return lerpf(float(previous["detection_range_factor"]), float(level["detection_range_factor"]), t)
		previous = level
	return float(previous["detection_range_factor"])


func mast_point(at: Vector2) -> Vector3:
	return Vector3(at.x, _terrain.get_surface(at) + _mast_height, at.y)


func aircraft_point() -> Vector3:
	return Vector3(_aircraft.position.x, _altitude.altitude, _aircraft.position.y)


## `reach` menzilli bir savunma aracı şu an görüyor mu (kilit, ateş ve etkinleşme için).
func defense_sees(at: Vector2, reach: float) -> bool:
	return at.distance_to(_aircraft.position) <= reach * detection_factor(_altitude.altitude) \
		and _terrain.has_line_of_sight(mast_point(at), aircraft_point())


## Aracın yer nesnesine atış için görüş hattı var mı.
func can_attack(target: Node2D) -> bool:
	var aim := Vector3(target.position.x, _terrain.get_surface(target.position) + _aim_height, target.position.y)
	return _terrain.has_line_of_sight(aircraft_point(), aim)


## Verilen yükseklikte uçan bir aracın görüleceği zemin kareleri (görüş örtüsü için).
func visible_cells(at: Vector2, reach: float, height: float, clearance: float, step: float) -> Array:
	var eye := mast_point(at)
	var radius := reach * detection_factor(height)
	var cells: Array = []
	var x := at.x - radius
	while x < at.x + radius:
		var y := at.y - radius
		while y < at.y + radius:
			var point := Vector2(x + step / 2.0, y + step / 2.0)
			if point.distance_to(at) <= radius:
				var flying := maxf(height, _terrain.get_surface(point) + clearance)
				if _terrain.has_line_of_sight(eye, Vector3(point.x, flying, point.y)):
					cells.append(Rect2(x, y, step, step))
			y += step
		x += step
	return cells
