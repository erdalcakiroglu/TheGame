extends RefCounted
## 3D görüş kuralları (KURALLAR §42): savunma ancak aracı fark etme menzilindeyse ve arada arazi yoksa
## görür; fark etme menzili alçakta kısalır; atış için de hedefe görüş hattı gerekir.
## Oyun durumudur, görüntüden bağımsızdır.

var _aircraft: Node2D
var _terrain: RefCounted      # get_surface, has_line_of_sight
var _altitude: RefCounted     # AltitudeSystem
var _levels: Array
var _mast_height := 10.0
var _range_km := 15.0       # menzil sıkıştırmasının dayanağı (KURALLAR §52): reference_km = reference_units
var _range_units := 500.0
## Gerçek ölçekli haritada metre / birim (KURALLAR §117); 0 ise menziller sıkıştırılmıştır (§52).
var unit_m := 0.0
var _aim_height := 8.0
var _min_lift := 0.0        # kalkışta sensörün çalışmaya başladığı yükselme payı (KURALLAR §50)


func _init(aircraft: Node2D, terrain: RefCounted, altitude_system: RefCounted, settings: Dictionary) -> void:
	_aircraft = aircraft
	_terrain = terrain
	_altitude = altitude_system
	_levels = settings["altitudes"]
	_mast_height = float(settings["defense_mast_height"])
	_aim_height = float(settings["target_aim_height"])
	_range_km = float(settings["range_scale"]["reference_km"])
	_range_units = float(settings["range_scale"]["reference_units"])
	_min_lift = float(settings["sensor_ground"]["min_lift"])


## Uçak değişince kademe yükseklikleri de değişir.
func set_settings(settings: Dictionary) -> void:
	_levels = settings["altitudes"]


## Sensör ve kamera tekerler yerdeyken çalışmaz (KURALLAR §50): pistte yavaşlarken ve kalkış koşusunun başında
## (yükselme payı `sensor_ground.min_lift`'in altındayken) keşif yapılmaz, sensör çizimleri de gösterilmez.
func sensors_active() -> bool:
	if _aircraft.is_disabled or not _aircraft.is_airborne() or _aircraft.phase == _aircraft.Phase.ROLLOUT:
		return false
	return _aircraft.phase != _aircraft.Phase.TAKEOFF or _aircraft.get_visual_lift() >= _min_lift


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


## Kameranın hedefi izleyip lazerle işaretleyebildiği azami uzaklık (KURALLAR §76): kamera menzili x yükseklik
## çarpanı. Atakta kamera topu hedefe döner; bu yüzden koni açısı aranmaz.
func designation_reach() -> float:
	return float(_aircraft.sensors["camera_range"]) * sensor_factor()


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


## Savunmanın bu uçağa karşı etkili menzili (KURALLAR §55): uçak tavanın üstündeyse 0; radarlı savunmada
## uçağın radar iziyle kısalır. `meters` verilmezse uçağın şu anki yüksekliği kullanılır.
func effective_range(defense: Node2D, reach: float, meters := -1.0) -> float:
	var height: float = meters if meters >= 0.0 else _altitude.get_meters()
	if height > defense.ceiling_m:
		return 0.0
	return horizontal_reach(reach, height) * (_aircraft.radar_signature if defense.sensor == "radar" else 1.0)


## Savunmanın `meters` yükseklikteki uçağa yere paralel erişimi (KURALLAR §55, eğik menzil): gerçek menzil eğik
## mesafedir, uçak yükseldikçe yerde ölçülen erişim √(R² − h²) olur. Oyun menzili gerçek km'nin kareköküyle
## sıkıştırıldığı için (§52) hesap km'de yapılır ve geri sıkıştırılır. `meters` verilmezse uçağın şu anki yüksekliği.
func horizontal_reach(reach: float, meters := -1.0) -> float:
	var height_km: float = (meters if meters >= 0.0 else _altitude.get_meters()) / 1000.0
	if unit_m > 0.0:   # gerçek ölçek: sıkıştırma yok, doğrudan eğik menzil
		var real_km := reach * unit_m / 1000.0
		return 0.0 if height_km >= real_km else sqrt(real_km * real_km - height_km * height_km) * 1000.0 / unit_m
	var reach_km := _range_km * pow(reach / _range_units, 2.0)
	if height_km >= reach_km:
		return 0.0
	return _range_units * sqrt(sqrt(reach_km * reach_km - height_km * height_km) / _range_km)


## Savunma uçağa şu an ulaşabiliyor mu (kilit, ateş, etkinleşme ve tehdit uyarısı için).
func engages(defense: Node2D, reach: float) -> bool:
	var effective := effective_range(defense, reach)
	return effective > 0.0 and defense_sees(defense.position, effective)


## `reach` menzilli bir direkten araç şu an görülüyor mu (yalnız uzaklık, yükseklik çarpanı ve arazi).
func defense_sees(at: Vector2, reach: float) -> bool:
	return at.distance_to(_aircraft.position) <= reach * detection_factor(_altitude.altitude) \
		and _terrain.has_line_of_sight(mast_point(at), aircraft_point())


## Araç bu zemin noktasını (yerdeki bir nesnenin gövdesi hizasında) görebiliyor mu: sensör ve atış.
func sees_ground(point: Vector2) -> bool:
	var aim := Vector3(point.x, _terrain.get_surface(point) + _aim_height, point.y)
	return _terrain.has_line_of_sight(aircraft_point(), aim)


## Aracın yer nesnesine atış için görüş hattı var mı.
func can_attack(target: Node2D) -> bool:
	return sees_ground(target.get_sight_point() if target.has_method("get_sight_point") else target.position)


## Kapısı önden görülebilen (korunaklı) hedef keşfedildi mi (KURALLAR §92): uçak kapının önündeki yayda, kamera
## menzilinde ve arada arazi yok.
func spots(target: Node2D) -> bool:
	return target.is_exposed_to(_aircraft.position) and target.position.distance_to(_aircraft.position) <= designation_reach() \
		and can_attack(target)


## Verilen yükseklikte uçan bir aracın görüleceği zemin kareleri (görüş örtüsü için).
func visible_cells(at: Vector2, reach: float, height: float, clearance: float, step: float,
		first_column := 0, column_count := -1) -> Array:
	var eye := mast_point(at)
	var radius := reach * detection_factor(height)
	var cells: Array = []
	var column := first_column   # parça parça hesap için: yalnız istenen sütunlar
	var x := at.x - radius + first_column * step
	while x < at.x + radius and (column_count < 0 or column < first_column + column_count):
		var y := at.y - radius
		while y < at.y + radius:
			var point := Vector2(x + step / 2.0, y + step / 2.0)
			if point.distance_to(at) <= radius:
				var flying := maxf(height, _terrain.get_surface(point) + clearance)
				if _terrain.has_line_of_sight(eye, Vector3(point.x, flying, point.y)):
					cells.append(Rect2(x, y, step, step))
			y += step
		x += step
		column += 1
	return cells
