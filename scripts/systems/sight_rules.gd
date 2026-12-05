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


## Uçak değişince kademe yükseklikleri de değişir.
func set_settings(settings: Dictionary) -> void:
	_levels = settings["altitudes"]


## Yüksekliğe göre savunmanın fark etme menzili çarpanı.
func detection_factor(height: float) -> float:
	return _level_value("detection_range_factor", height)


## Aracın şu anki yüksekliğinde kendi sensör ve kamera menzili çarpanı: alçakta daralır.
func sensor_factor() -> float:
	return _level_value("sensor_range_factor", _altitude.altitude)


func sensor_height() -> float:
	return _altitude.altitude


## Mühimmatın azami menzil çarpanı: alçaktan atışta kısalır (KURALLAR §52).
func weapon_factor() -> float:
	return _level_value("weapon_range_factor", _altitude.altitude)


## Kademe değerleri arasında ara değerlenir.
func _level_value(key: String, height: float) -> float:
	var previous: Dictionary = _levels[0]
	for level in _levels:
		if height <= float(level["height"]):
			var span := float(level["height"]) - float(previous["height"])
			var t := 0.0 if span <= 0.0 else clampf((height - float(previous["height"])) / span, 0.0, 1.0)
			return lerpf(float(previous[key]), float(level[key]), t)
		previous = level
	return float(previous[key])


func mast_point(at: Vector2) -> Vector3:
	return Vector3(at.x, _terrain.get_surface(at) + _mast_height, at.y)


func aircraft_point() -> Vector3:
	return Vector3(_aircraft.position.x, _altitude.altitude, _aircraft.position.y)


## `reach` menzilli bir savunma aracı şu an görüyor mu (kilit, ateş ve etkinleşme için).
func defense_sees(at: Vector2, reach: float) -> bool:
	return at.distance_to(_aircraft.position) <= reach * detection_factor(_altitude.altitude) \
		and _terrain.has_line_of_sight(mast_point(at), aircraft_point())


## Araç bu zemin noktasını (yerdeki bir nesnenin gövdesi hizasında) görebiliyor mu: sensör ve atış.
func sees_ground(point: Vector2) -> bool:
	var aim := Vector3(point.x, _terrain.get_surface(point) + _aim_height, point.y)
	return _terrain.has_line_of_sight(aircraft_point(), aim)


## Aracın yer nesnesine atış için görüş hattı var mı.
func can_attack(target: Node2D) -> bool:
	return sees_ground(target.position)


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
