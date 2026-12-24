extends Control
## İçeriden görünümün radar ekranı: uçak ortada, burnu yukarıda. Radar dairesi, kamera konisi,
## mühimmat menzilleri, üs ve keşfedilmiş (görünür) hedefler. Yalnızca okur; keşfedilmemiş
## hedefi ve savunmayı göstermez (KURALLAR §23).

const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")

const RADIUS := 92.0   # varsayılan yarıçap (klasik HUD)
const MARGIN := 1.15   # en uzak çizginin çevresindeki boşluk
const SENSOR_COLOR := Color(0.45, 0.85, 1.0, 0.8)
const ACTIVE_COLOR := Color(0.4, 1.0, 0.55, 0.95)
const IDLE_COLOR := Color(1.0, 1.0, 1.0, 0.25)
const TARGET_COLOR := Color(1.0, 0.82, 0.2)
const DEFENSE_COLOR := Color(1.0, 0.32, 0.25)
const WRECK_COLOR := Color(0.55, 0.55, 0.55)
const SCOPE_COLOR := Color(0.02, 0.09, 0.157, 0.8)     # HUD 2.0 panel zemini (KURALLAR §185)
const RIM_COLOR := Color(0.74, 0.82, 0.88, 0.8)

var radius := RADIUS   # yeni HUD mini haritası boyunu değiştirir
var scale_range := 1.0   # ekranın kenarına denk gelen mesafe (birim)

var _aircraft: Node2D
var _objects: Array = []
var _defenses: Array = []
var _sight: RefCounted


func setup(aircraft: Node2D, objects: Array, defenses: Array, sight: RefCounted) -> void:
	_aircraft = aircraft
	_objects = objects
	_defenses = defenses
	_sight = sight
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 8.0
	offset_right = 8.0 + radius * 2.0 + 8.0
	offset_bottom = -56.0
	offset_top = offset_bottom - radius * 2.0 - 8.0
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Dünyadaki noktanın radar ekranındaki yeri (merkeze göre).
func to_scope(point: Vector2) -> Vector2:
	return (point - _aircraft.position).rotated(-_aircraft.rotation) * (radius / scale_range)


## Radarda çizilen nesneler: yalnızca oyuncunun gördükleri.
func get_contacts() -> Array:
	return _objects.filter(func(o): return o.visible)


func refresh_range() -> void:
	var factor: float = _sight.sensor_factor()
	var longest := maxf(float(_aircraft.sensors["scan_radius"]), float(_aircraft.sensors["camera_range"])) * factor
	for ring in _aircraft.get_range_rings():
		longest = maxf(longest, float(ring["radius"]))
	scale_range = longest * MARGIN


func _draw() -> void:
	if _aircraft == null:
		return
	refresh_range()
	var center := size / 2.0
	draw_circle(center, radius, SCOPE_COLOR)
	draw_arc(center, radius, 0.0, TAU, 96, RIM_COLOR, 1.0, true)
	# Çevre çentikleri kuzeyle birlikte döner (10°'de bir, ana yönlerde uzun).
	for i in 36:
		var direction := Vector2.UP.rotated(deg_to_rad(i * 10.0) - _aircraft.rotation)
		draw_line(center + direction * radius, center + direction * (radius - (7.0 if i % 9 == 0 else 3.5)), RIM_COLOR, 1.0, true)
	if _aircraft.is_airborne() and not _aircraft.is_disabled:
		_draw_sensors(center)
		for ring in _aircraft.get_range_rings():
			_circle(center, Vector2.ZERO, float(ring["radius"]) * radius / scale_range,
				ACTIVE_COLOR if ring["active"] else IDLE_COLOR, 1.5 if ring["active"] else 1.0)
			if ring["active"] and float(ring["min"]) > 0.0:
				_circle(center, Vector2.ZERO, float(ring["min"]) * radius / scale_range, Color(1.0, 0.55, 0.25, 0.9), 1.0)
	if not _aircraft.free_flight:
		var base := to_scope(_aircraft.get_base_position()).limit_length(radius - 6.0)
		draw_rect(Rect2(center + base - Vector2(4, 4), Vector2(8, 8)), ACTIVE_COLOR, false, 1.5)
	for object in get_contacts():
		_draw_contact(center, object)
	var north := Vector2.UP.rotated(-_aircraft.rotation) * (radius - 11.0)
	var font := get_theme_default_font()
	draw_string(font, center + north + Vector2(-4, 5), Texts.compass(0.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -7), center + Vector2(5, 5), center + Vector2(-5, 5)]), Color.WHITE)
	# Mesafe yazısı altta durur; kuzey harfi alta denk gelirse üste geçer (üst üste binmesinler).
	var range_y := -radius + 22.0 if north.y > radius * 0.5 and absf(north.x) < 40.0 else radius - 6.0
	var range_at := center + Vector2(-26, range_y)
	# Koyu kontur: yazı, altına denk gelen üs veya hedef işaretinin üstünde de okunur.
	draw_string_outline(font, range_at, UiFormat.distance(scale_range), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 5, Color(0.02, 0.08, 0.09))
	draw_string(font, range_at, UiFormat.distance(scale_range), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.85, 0.85))


func _draw_sensors(center: Vector2) -> void:
	if not _sight.sensors_active():   # tekerler yerdeyken sensör çalışmaz (KURALLAR §50)
		return
	var factor: float = _sight.sensor_factor()
	var sensors: Dictionary = _aircraft.sensors
	var unit := radius / scale_range
	_circle(center, Vector2.ZERO, float(sensors["scan_radius"]) * factor * unit, SENSOR_COLOR, 1.0)
	var reach := float(sensors["camera_range"]) * factor * unit
	var half := deg_to_rad(float(sensors["camera_angle_deg"])) / 2.0
	var up := -PI / 2.0
	draw_arc(center, reach, up - half, up + half, 24, SENSOR_COLOR, 1.0, true)
	for side in [-half, half]:
		draw_line(center, center + Vector2.from_angle(up + side) * reach, SENSOR_COLOR, 1.0, true)


## Hedef: sarı daire; savunma: kırmızı kare ve (açıksa) ateş menzili. Ekran dışındaki kenarda küçük görünür.
func _draw_contact(center: Vector2, object: Node2D) -> void:
	var at := to_scope(object.position)
	var defense := _defenses.has(object)
	var color := WRECK_COLOR if object.is_disabled else (DEFENSE_COLOR if defense else TARGET_COLOR)
	if defense and not object.is_disabled and not object.is_dormant:
		var reach: float = _sight.effective_range(object, object.weapon_range)
		if reach > 0.0:
			_circle(center, at, reach * radius / scale_range, Color(DEFENSE_COLOR, 0.5), 1.0)
	var onboard: Node2D = object.get("onboard_defense")   # gemideki savunma (KURALLAR §67)
	if onboard != null and not onboard.is_disabled:
		var reach: float = _sight.effective_range(onboard, onboard.weapon_range)
		if reach > 0.0:
			_circle(center, at, reach * radius / scale_range, Color(DEFENSE_COLOR, 0.5), 1.0)
	var outside := at.length() > radius - 6.0
	var spot := center + at.limit_length(radius - 6.0)
	var half := 2.5 if outside else 4.0
	if defense:
		draw_rect(Rect2(spot - Vector2(half, half), Vector2(half, half) * 2.0), color)
	else:
		draw_circle(spot, half, color)


## Yalnızca radar ekranının içinde kalan yayları çizer. offset: dairenin merkeze göre yeri.
func _circle(center: Vector2, offset: Vector2, circle_radius: float, color: Color, width: float) -> void:
	var previous := offset + Vector2(circle_radius, 0)
	for i in range(1, 73):
		var point := offset + Vector2.from_angle(TAU * i / 72.0) * circle_radius
		if previous.length() <= radius and point.length() <= radius:
			draw_line(center + previous, center + point, color, width, true)
		previous = point
