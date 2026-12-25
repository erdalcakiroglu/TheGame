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
## Hasarlı gemi kuralı (KURALLAR §183, `game_settings.json › naval_damage`); boşsa uygulanmaz.
var rules := {}
var _speeds: Array[float] = []   # seyir hızı (birim/sn)
var _ports: Array = []           # rotanın başından limana giden yol (Curve2D); rotanın başı limansa null
var _last := -1.0                # son `update` saati: limana dönen gemi geçen süre kadar ilerler
var _offsets: Array[Vector2] = []   # görev grubundaki yer (§197): rota noktasına göre (sancak, ileri), birim
var _returns: Array[float] = []     # gemiye özel dönüş hızı çarpanı (§198); 0: genel kural (`return_speed_factor`)
const OFFSET_FADE := 300.0       # limana dönen gemi rotanın ucuna bu kadar kala rota çizgisine yaklaşır (birim)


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
	_speeds.append(path.get_baked_length() / maxf(period - dock_seconds, 1.0))
	_ports.append(null)
	_offsets.append(Vector2.ZERO)
	_returns.append(0.0)


## Kendi kapalı rotasında rıhtıma uğramadan sabit hızla dolaşan gemi (§123).
## `dock` > 0 ise ilk nokta rıhtımdır (§137): gemi her turda oraya yanaşıp `dock` saniye bekler.
## `port`: rotanın ilk noktasından limandaki yerine giden noktalar (§183); boşsa liman rotanın ilk noktasıdır.
## `offset`: görev grubundaki yer (§197). Aynı rota ve hızı paylaşan gemiler rota noktasının çevresinde bu kadar
## sancakta ve ileride gider; böylece grup tek parça hareket eder.
## `return_factor`: hasarlı geminin limana dönüş hızı çarpanı (§198); 0 ise genel kural geçerlidir.
func add_looping_ship(ship: Node2D, points: Array, speed: float, dock := 0.0, port: Array = [], offset := Vector2.ZERO,
		return_factor := 0.0) -> void:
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
	_speeds.append(speed)
	var lane: Curve2D = null
	if not port.is_empty():
		lane = Curve2D.new()
		lane.add_point(Vector2(points[0][0], points[0][1]))
		for point: Array in port:
			lane.add_point(Vector2(point[0], point[1]))
	_ports.append(lane)
	_offsets.append(offset)
	_returns.append(return_factor)


## Geminin kapalı rotası (denetim için).
func route_of(index: int) -> Curve2D:
	return _routes[index]


## Geminin turdaki zamanı. Ortak rotadaki gemiler yarım tur arayla dolaşır.
func _time(index: int, elapsed: float) -> float:
	var shift := 0.0 if _docks[index] < 0.0 or _own[index] else _periods[index] * 0.5 * index
	return fposmod(elapsed + shift, _periods[index])


func _ramp(index: int) -> float:
	return 0.0 if _docks[index] < 0.0 else minf(RAMP_SECONDS, (_periods[index] - _docks[index]) * 0.25)


## Geminin devriyedeki yeri: rota boyunca uzaklık (birim), görev saatinden.
func _patrol_at(index: int, elapsed: float) -> float:
	var travel := _periods[index] - maxf(_docks[index], 0.0)
	var ramp := _ramp(index)
	var t := minf(_time(index, elapsed), travel)
	var distance := t - ramp * 0.5
	if ramp > 0.0 and t < ramp:
		distance = t * t / (2.0 * ramp)
	elif ramp > 0.0 and t > travel - ramp:
		distance = travel - ramp - (travel - t) ** 2 / (2.0 * ramp)
	return _routes[index].get_baked_length() * distance / (travel - ramp)


## Rota üstündeki noktanın yanında, geminin gruptaki yeri: `facing` baş yönü; sancak onun sağıdır.
func _placed(index: int, at: Vector2, facing: Vector2, share := 1.0) -> Vector2:
	var offset := _offsets[index] * share
	return at + facing * offset.y + Vector2(-facing.y, facing.x) * offset.x


## Hasarlı geminin limana dönüş hızı çarpanı: gemiye özel değer, yoksa genel kural.
func return_factor(index: int) -> float:
	return _returns[index] if _returns[index] > 0.0 else float(rules.get("return_speed_factor", 0.5))


## Geminin limandaki yeri ve baş yönü.
func berth(index: int) -> Array:
	var lane: Curve2D = _ports[index]
	if lane != null:
		var length := lane.get_baked_length()
		return [lane.sample_baked(length), lane.sample_baked(maxf(0.0, length - 3.0)).direction_to(lane.sample_baked(length))]
	var path := _routes[index]
	return [path.sample_baked(0), path.sample_baked(0).direction_to(path.sample_baked(3))]


## Görev başında (bölge durumu yazıldıktan sonra) çağrılır: canı `return_below_percent` altındaki gemi limanda
## onarımdadır; `immobile_below_percent` altındaki, kaldığı yerde hareketsizdir (§183).
func settle() -> void:
	if rules.is_empty():
		return
	for i in ships.size():
		var ship: Node2D = ships[i]
		if ship.is_disabled:
			continue
		var share := 100.0 * float(ship.hp) / float(ship.max_hp)
		if share < float(rules["immobile_below_percent"]):
			ship.nav_mode = "adrift"
		elif share < float(rules["return_below_percent"]):
			ship.nav_mode = "docked"
			var place := berth(i)
			ship.position = place[0]
			ship.facing = place[1]
		else:
			ship.nav_mode = ""
		ship.sailing = false
		for defense in ship.onboard_defenses:
			defense.follow_host()


## Hasarlı gemi rota boyunca kısa yoldan rotanın başına, oradan limana gider; hızı düşüktür.
func _sail_home(index: int, delta: float) -> void:
	var ship: Node2D = ships[index]
	var path := _routes[index]
	var length := path.get_baked_length()
	var step := _speeds[index] * return_factor(index) * delta
	ship.sailing = true
	if ship.nav_at >= 0.0:   # rota üstünde
		var way := -1.0 if ship.nav_at <= length * 0.5 else 1.0
		ship.nav_at += way * step
		if ship.nav_at > 0.0 and ship.nav_at < length:
			ship.facing = path.sample_baked(clampf(ship.nav_at - 3.0 * way, 0.0, length)).direction_to(path.sample_baked(clampf(ship.nav_at + 3.0 * way, 0.0, length)))
			# Gruptaki gemi yerinden ayrılıp rotanın ucuna yaklaşırken rota çizgisine süzülür (sıçramaz).
			ship.position = _placed(index, path.sample_baked(ship.nav_at), ship.facing * -way,
				clampf(minf(ship.nav_at, length - ship.nav_at) / OFFSET_FADE, 0.0, 1.0))
			return
		ship.nav_at = -1.0
		ship.nav_port = 0.0
		step = 0.0
	var lane: Curve2D = _ports[index]
	ship.nav_port += step
	if lane == null or ship.nav_port >= lane.get_baked_length():
		var place := berth(index)
		ship.position = place[0]
		ship.facing = place[1]
		ship.nav_mode = "docked"
		ship.sailing = false
		return
	ship.position = lane.sample_baked(ship.nav_port)
	ship.facing = lane.sample_baked(maxf(0.0, ship.nav_port - 3.0)).direction_to(lane.sample_baked(ship.nav_port + 3.0))


## Bütün gemileri görev saatine göre yerleştirir. Batan gemi olduğu yerde kalır. Hasarlı gemi (§183) devriyeyi
## bırakır: limana döner, limanda ya da hareketsiz kaldığı yerde bekler.
func update(elapsed: float) -> void:
	var delta := maxf(0.0, elapsed - _last) if _last >= 0.0 else 0.0
	_last = elapsed
	for i in ships.size():
		var ship: Node2D = ships[i]
		var travel := _periods[i] - maxf(_docks[i], 0.0)
		var time := _time(i, elapsed)
		if not rules.is_empty() and not ship.is_disabled:
			var share := 100.0 * float(ship.hp) / float(ship.max_hp)
			if ship.nav_mode != "adrift" and share < float(rules["immobile_below_percent"]):
				ship.nav_mode = "adrift"
			elif ship.nav_mode == "" and share < float(rules["return_below_percent"]):
				ship.nav_mode = "return"
				ship.nav_at = clampf(_patrol_at(i, elapsed), 0.001, _routes[i].get_baked_length() - 0.001)
		if ship.nav_mode != "" and not ship.is_disabled:
			if ship.nav_mode == "return":
				_sail_home(i, delta)
			else:
				ship.sailing = false
			for defense in ship.onboard_defenses:
				defense.follow_host()
			continue
		ship.sailing = time < travel and not ship.is_disabled
		if not ship.is_disabled:
			var path := _routes[i]
			var length := path.get_baked_length()
			var at := _patrol_at(i, elapsed)
			ship.facing = path.sample_baked(maxf(0, at - 3)).direction_to(path.sample_baked(minf(length, at + 3)))
			ship.position = _placed(i, path.sample_baked(at), ship.facing)
			if not ship.sailing:
				var outward := path.sample_baked(0).direction_to(path.sample_baked(3))
				ship.facing = ship.facing.slerp(outward, smoothstep(travel, _periods[i], time))
		for defense in ship.onboard_defenses:
			defense.follow_host()


## Seyir hızının en yüksek hıza oranı (0–1); kalkış ve yanaşmada düşer. Dümen suyu görünümü kullanır.
func throttle(index: int, elapsed: float) -> float:
	if ships[index].nav_mode != "":
		return minf(return_factor(index), 1.0) if ships[index].nav_mode == "return" else 0.0
	var ramp := _ramp(index)
	if ramp <= 0.0:
		return 1.0
	var time := _time(index, elapsed)
	var travel := _periods[index] - _docks[index]
	return clampf(minf(time, travel - time) / ramp, 0.0, 1.0)
