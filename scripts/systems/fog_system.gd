extends RefCounted
## Savaş sisi: harita küçük karelere bölünür; görevin sis bölgelerindeki kareler başta kapalıdır.
## Araç sensörleri (çevresel tarama) ve kamerası (burnun baktığı yöndeki koni) kareleri açar.
## Açılan kare görev boyunca açık kalır. Rastgelelik yoktur.

signal changed

var cell_size := 1.0
var columns := 0
var rows := 0

var _fogged := PackedByteArray()   # 1 = sisli


func _init(world_size: Vector2, zones: Array, size_of_cell: float) -> void:
	cell_size = size_of_cell
	columns = ceili(world_size.x / cell_size)
	rows = ceili(world_size.y / cell_size)
	_fogged.resize(columns * rows)
	_fogged.fill(0)
	for zone in zones:
		var center := Vector2(zone["position"][0], zone["position"][1])
		var radius := float(zone["radius"])
		for y in rows:
			for x in columns:
				if _cell_center(x, y).distance_to(center) <= radius:
					_fogged[y * columns + x] = 1


func is_fogged_cell(x: int, y: int) -> bool:
	return _fogged[y * columns + x] == 1


## Noktanın bulunduğu kare açık mı (harita dışı açık sayılır).
func is_revealed(point: Vector2) -> bool:
	var x := floori(point.x / cell_size)
	var y := floori(point.y / cell_size)
	if x < 0 or y < 0 or x >= columns or y >= rows:
		return true
	return not is_fogged_cell(x, y)


## Aracın konumundan ve baktığı yönden görülen kareleri açar. Bir şey değiştiyse true döner.
## sensors: {scan_radius, camera_range, camera_angle_deg}
func reveal(origin: Vector2, forward: Vector2, sensors: Dictionary) -> bool:
	var scan := float(sensors["scan_radius"])
	var camera := float(sensors["camera_range"])
	var half_angle := deg_to_rad(float(sensors["camera_angle_deg"])) / 2.0
	var reach := maxf(scan, camera)
	var opened := false
	for y in range(maxi(0, floori((origin.y - reach) / cell_size)), mini(rows, ceili((origin.y + reach) / cell_size))):
		for x in range(maxi(0, floori((origin.x - reach) / cell_size)), mini(columns, ceili((origin.x + reach) / cell_size))):
			if not is_fogged_cell(x, y):
				continue
			var offset := _cell_center(x, y) - origin
			var distance := offset.length()
			if distance <= scan or (distance <= camera and absf(forward.angle_to(offset)) <= half_angle):
				_fogged[y * columns + x] = 0
				opened = true
	if opened:
		changed.emit()
	return opened


func _cell_center(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * cell_size
