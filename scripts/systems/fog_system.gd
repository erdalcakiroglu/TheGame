extends RefCounted
## Savaş sisi: harita küçük karelere bölünür; görevin sis bölgelerindeki kareler başta kapalıdır.
## Araç sensörleri (çevresel tarama) ve kamerası (burnun baktığı yöndeki koni) kareleri açar.
## Açılan kare görev boyunca açık kalır. Rastgelelik yoktur.

signal changed

## 3D'de bağlanır (SightRules): menzil yüksekliğe göre daralır, arazi arkası açılmaz. 2D'de boştur.
var sight: RefCounted

const RESCAN_DISTANCE := 6.0   # araç bundan az oynadıysa arazi görüşü yeniden hesaplanmaz
const RESCAN_ANGLE := 0.06
const RESCAN_HEIGHT := 6.0

var cell_size := 1.0
var columns := 0
var rows := 0

var _fogged := PackedByteArray()   # 1 = sisli
var _scanned_from := Vector2.INF
var _scanned_angle := 0.0
var _scanned_height := 0.0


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


## Kare durumlarının kopyası (satır satır, 1 = sisli); görünüm için.
func get_cells() -> PackedByteArray:
	return _fogged


## Aracın konumundan ve baktığı yönden görülen kareleri açar. Bir şey değiştiyse true döner.
## sensors: {scan_radius, camera_range, camera_angle_deg}
func reveal(origin: Vector2, forward: Vector2, sensors: Dictionary) -> bool:
	var scan := float(sensors["scan_radius"])
	var camera := float(sensors["camera_range"])
	var half_angle := deg_to_rad(float(sensors["camera_angle_deg"])) / 2.0
	if sight != null:
		var height: float = sight.sensor_height()
		if origin.distance_to(_scanned_from) < RESCAN_DISTANCE and absf(angle_difference(_scanned_angle, forward.angle())) < RESCAN_ANGLE \
				and absf(height - _scanned_height) < RESCAN_HEIGHT:
			return false
		_scanned_from = origin
		_scanned_angle = forward.angle()
		_scanned_height = height
		var factor: float = sight.sensor_factor()
		scan *= factor
		camera *= factor
	var reach := maxf(scan, camera)
	var opened := false
	for y in range(maxi(0, floori((origin.y - reach) / cell_size)), mini(rows, ceili((origin.y + reach) / cell_size))):
		for x in range(maxi(0, floori((origin.x - reach) / cell_size)), mini(columns, ceili((origin.x + reach) / cell_size))):
			if not is_fogged_cell(x, y):
				continue
			var offset := _cell_center(x, y) - origin
			var distance := offset.length()
			if (distance <= scan or (distance <= camera and absf(forward.angle_to(offset)) <= half_angle)) \
					and (sight == null or sight.sees_ground(_cell_center(x, y))):
				_fogged[y * columns + x] = 0
				opened = true
	if opened:
		changed.emit()
	return opened


func _cell_center(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * cell_size


## Görev kaydı (SAVE-01): açılmış kareler (base64) ve son tarama noktası.
func to_save() -> Dictionary:
	var scanned: Variant = null if _scanned_from == Vector2.INF else [_scanned_from.x, _scanned_from.y]
	return {"columns": columns, "rows": rows, "cells": Marshalls.raw_to_base64(_fogged),
		"scanned_from": scanned, "scanned_angle": _scanned_angle, "scanned_height": _scanned_height}


## Izgara boyutu uymuyorsa (harita değişmiş) false döner ve sis olduğu gibi kalır.
func from_save(data: Dictionary) -> bool:
	var cells := Marshalls.base64_to_raw(str(data["cells"]))
	if int(data["columns"]) != columns or int(data["rows"]) != rows or cells.size() != _fogged.size():
		return false
	_fogged = cells
	var scanned: Variant = data.get("scanned_from")
	_scanned_from = Vector2(float(scanned[0]), float(scanned[1])) if typeof(scanned) == TYPE_ARRAY else Vector2.INF
	_scanned_angle = float(data["scanned_angle"])
	_scanned_height = float(data["scanned_height"])
	changed.emit()
	return true
