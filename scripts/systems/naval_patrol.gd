extends RefCounted
## Fırkateyn ve korvetin devriyesi (KURALLAR §99). Gemi rıhtımdan çıkar, `naval_route` noktalarını dolaşır ve
## rıhtıma döner. Konum yalnız görev saatinden hesaplanır: aynı saat aynı konumu, yönü ve seyir durumunu verir.
## Görünümden bağımsızdır; görev sahnesi her oyun adımında `update` çağırır, 3D görünüm yalnız sonucu okur.

const RAMP_SECONDS := 20.0   # kalkış ve yanaşmada hızın doğrusal değiştiği süre

var period: float
var dock_seconds: float
var ships: Array[Node2D] = []
var _points := PackedVector2Array()
var _routes: Array[Curve2D] = []


func _init(route: Dictionary) -> void:
	period = float(route["period_seconds"])
	dock_seconds = float(route["dock_seconds"])
	for point in route["points"]:
		_points.append(Vector2(point[0], point[1]))


## Gemiyi rotaya ekler. Rotanın iki ucu geminin başladığı rıhtımdır.
func add_ship(ship: Node2D) -> void:
	var dock: Vector2 = ship.position
	var path := Curve2D.new()
	path.add_point(dock)
	for i in _points.size():
		var before := _points[i - 1] if i > 0 else dock
		var after := _points[i + 1] if i + 1 < _points.size() else dock
		var tangent := (after - before) / 6.0
		path.add_point(_points[i], -tangent, tangent)
	path.add_point(dock)
	ships.append(ship)
	_routes.append(path)


## Geminin turdaki zamanı. Gemiler yarım tur arayla dolaşır.
func _time(index: int, elapsed: float) -> float:
	return fposmod(elapsed + period * 0.5 * index, period)


func _ramp() -> float:
	return minf(RAMP_SECONDS, (period - dock_seconds) * 0.25)


## Bütün gemileri görev saatine göre yerleştirir. Batan gemi olduğu yerde kalır.
func update(elapsed: float) -> void:
	var travel := period - dock_seconds
	var ramp := _ramp()
	for i in ships.size():
		var ship: Node2D = ships[i]
		var time := _time(i, elapsed)
		ship.sailing = time < travel and not ship.is_disabled
		if not ship.is_disabled:
			var path := _routes[i]
			var length := path.get_baked_length()
			var t := minf(time, travel)
			var distance := t - ramp * 0.5
			if t < ramp:
				distance = t * t / (2.0 * ramp)
			elif t > travel - ramp:
				distance = travel - ramp - (travel - t) ** 2 / (2.0 * ramp)
			var s := length * distance / (travel - ramp)
			ship.position = path.sample_baked(s)
			ship.facing = path.sample_baked(maxf(0, s - 3)).direction_to(path.sample_baked(minf(length, s + 3)))
			if not ship.sailing:
				var outward := path.sample_baked(0).direction_to(path.sample_baked(3))
				ship.facing = ship.facing.slerp(outward, smoothstep(travel, period, time))
		if ship.onboard_defense != null:
			ship.onboard_defense.follow_host()


## Seyir hızının en yüksek hıza oranı (0–1); kalkış ve yanaşmada düşer. Dümen suyu görünümü kullanır.
func throttle(index: int, elapsed: float) -> float:
	var time := _time(index, elapsed)
	var travel := period - dock_seconds
	return clampf(minf(time, travel - time) / _ramp(), 0.0, 1.0)
