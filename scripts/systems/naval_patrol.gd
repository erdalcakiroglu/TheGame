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
var _periods: Array[float] = []
var _docks: Array[float] = []
var _own: Array[bool] = []   # kendi rotasındaki gemi yarım tur kaydırılmaz


## route: harita verisindeki ortak rota; kendi rotasıyla dolaşan gemiler için boş olabilir.
func _init(route: Dictionary) -> void:
	period = float(route.get("period_seconds", 0.0))
	dock_seconds = float(route.get("dock_seconds", 0.0))
	for point in route.get("points", []):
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
	_periods.append(period)
	_docks.append(dock_seconds)
	_own.append(false)


## Kendi kapalı rotasında rıhtıma uğramadan sabit hızla dolaşan gemi (§123).
## `dock` > 0 ise ilk nokta rıhtımdır (§137): gemi her turda oraya yanaşıp `dock` saniye bekler.
func add_looping_ship(ship: Node2D, points: Array, speed: float, dock := 0.0) -> void:
	var path := Curve2D.new()
	var count := points.size()
	for i in count + 1:
		var here := Vector2(points[i % count][0], points[i % count][1])
		var before := Vector2(points[(i + count - 1) % count][0], points[(i + count - 1) % count][1])
		var after := Vector2(points[(i + 1) % count][0], points[(i + 1) % count][1])
		var tangent := (after - before) / 6.0 if dock <= 0.0 or i % count != 0 else Vector2.ZERO
		path.add_point(here, -tangent, tangent)
	ships.append(ship)
	_routes.append(path)
	_periods.append(path.get_baked_length() / speed + dock)
	_docks.append(dock if dock > 0.0 else -1.0)   # -1: rıhtım yok
	_own.append(true)


## Geminin kapalı rotası (denetim için).
func route_of(index: int) -> Curve2D:
	return _routes[index]


## Geminin turdaki zamanı. Ortak rotadaki gemiler yarım tur arayla dolaşır.
func _time(index: int, elapsed: float) -> float:
	var shift := 0.0 if _docks[index] < 0.0 or _own[index] else _periods[index] * 0.5 * index
	return fposmod(elapsed + shift, _periods[index])


func _ramp(index: int) -> float:
	return 0.0 if _docks[index] < 0.0 else minf(RAMP_SECONDS, (_periods[index] - _docks[index]) * 0.25)


## Bütün gemileri görev saatine göre yerleştirir. Batan gemi olduğu yerde kalır.
func update(elapsed: float) -> void:
	for i in ships.size():
		var ship: Node2D = ships[i]
		var travel := _periods[i] - maxf(_docks[i], 0.0)
		var ramp := _ramp(i)
		var time := _time(i, elapsed)
		ship.sailing = time < travel and not ship.is_disabled
		if not ship.is_disabled:
			var path := _routes[i]
			var length := path.get_baked_length()
			var t := minf(time, travel)
			var distance := t - ramp * 0.5
			if ramp > 0.0 and t < ramp:
				distance = t * t / (2.0 * ramp)
			elif ramp > 0.0 and t > travel - ramp:
				distance = travel - ramp - (travel - t) ** 2 / (2.0 * ramp)
			var at := length * distance / (travel - ramp)
			ship.position = path.sample_baked(at)
			ship.facing = path.sample_baked(maxf(0, at - 3)).direction_to(path.sample_baked(minf(length, at + 3)))
			if not ship.sailing:
				var outward := path.sample_baked(0).direction_to(path.sample_baked(3))
				ship.facing = ship.facing.slerp(outward, smoothstep(travel, _periods[i], time))
		if ship.onboard_defense != null:
			ship.onboard_defense.follow_host()


## Seyir hızının en yüksek hıza oranı (0–1); kalkış ve yanaşmada düşer. Dümen suyu görünümü kullanır.
func throttle(index: int, elapsed: float) -> float:
	var ramp := _ramp(index)
	if ramp <= 0.0:
		return 1.0
	var time := _time(index, elapsed)
	var travel := _periods[index] - _docks[index]
	return clampf(minf(time, travel - time) / ramp, 0.0, 1.0)
