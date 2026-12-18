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

## Kayıt hangi sis alanlarıyla alındığını yazıyor mu? 15 Aralık 2026'dan önceki kayıtlar yazmaz (KURALLAR §94).
var zones_known := true

var _zones: Array = []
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
	_zones = zones
	close_zones(zones)


func get_zones() -> Array:
	return _zones


static func zone_contains(zone: Dictionary, point: Vector2) -> bool:
	return point.distance_to(Vector2(zone["position"][0], zone["position"][1])) <= float(zone["radius"])


## Verilen sis alanlarını kapatır; başka bir alanla (`_zones` içinde olup listede olmayan) ortak kareler olduğu gibi kalır.
func close_zones(zones: Array) -> void:
	var others: Array = _zones.filter(func(zone): return not zones.has(zone))
	for zone in zones:
		var center := Vector2(zone["position"][0], zone["position"][1])
		var radius := float(zone["radius"])
		for y in range(maxi(0, floori((center.y - radius) / cell_size)), mini(rows, ceili((center.y + radius) / cell_size))):
			for x in range(maxi(0, floori((center.x - radius) / cell_size)), mini(columns, ceili((center.x + radius) / cell_size))):
				var point := _cell_center(x, y)
				if zone_contains(zone, point) and not others.any(func(other): return zone_contains(other, point)):
					_fogged[y * columns + x] = 1
	zones_known = true


## Alanın kayıttaki adı: konumu ya da yarıçapı değişen alan yeni alan sayılır.
static func _zone_key(zone: Dictionary) -> String:
	return "%d,%d,%d" % [roundi(float(zone["position"][0])), roundi(float(zone["position"][1])), roundi(float(zone["radius"]))]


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


## Görev kaydı (SAVE-01): açılmış kareler (base64), son tarama noktası ve kaydın bildiği sis alanları.
func to_save() -> Dictionary:
	var scanned: Variant = null if _scanned_from == Vector2.INF else [_scanned_from.x, _scanned_from.y]
	var data := {"columns": columns, "rows": rows, "cells": Marshalls.raw_to_base64(_fogged),
		"scanned_from": scanned, "scanned_angle": _scanned_angle, "scanned_height": _scanned_height}
	if zones_known:
		data["zones"] = _zones.map(_zone_key)
	return data


## Izgara boyutu uymuyorsa (harita değişmiş) false döner ve sis olduğu gibi kalır. Kayıttan sonra eklenen sis
## alanları kapalı başlar. Kayıt alanlarını yazmıyorsa `zones_known` false olur; kararı WorldState verir.
func from_save(data: Dictionary) -> bool:
	var cells := Marshalls.base64_to_raw(str(data["cells"]))
	if int(data["columns"]) != columns or int(data["rows"]) != rows or cells.size() != _fogged.size():
		return false
	_fogged = cells
	var scanned: Variant = data.get("scanned_from")
	_scanned_from = Vector2(float(scanned[0]), float(scanned[1])) if typeof(scanned) == TYPE_ARRAY else Vector2.INF
	_scanned_angle = float(data["scanned_angle"])
	_scanned_height = float(data["scanned_height"])
	zones_known = typeof(data.get("zones")) == TYPE_ARRAY
	if zones_known:
		var saved: Array = data["zones"]
		close_zones(_zones.filter(func(zone): return not saved.has(_zone_key(zone))))
	changed.emit()
	return true
