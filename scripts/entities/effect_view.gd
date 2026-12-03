extends Node2D
## Kısa süreli görsel efektler: uçan mühimmat, isabet, ıska, patlama ve uçağa isabet parlaması.
## Atışın sonucu atış anında belirlenir; mühimmatın uçuşu yalnızca gösterimdir, isabet efektleri varışı bekler.
## Yalnızca çizer; oyun durumunu değiştirmez ve rastgelelik kullanmaz. Gerçek süreyle oynar,
## oyun duraklatılınca donar (görev sonu enkaz patlaması hariç).

const MUNITION_SPEED := 500.0                    # gösterim hızı (birim/sn)
const FLIGHT_RANGE := Vector2(0.25, 0.6)         # uçuş süresinin alt ve üst sınırı (sn)
const DEFENSE_FLIGHT := 0.35
const DURATIONS := {"impact": 0.5, "miss": 0.6, "explosion": 1.3, "aircraft_hit": 0.45}

var effects: Array = []   # {type, from, to, age, duration, follow, offset}; age < 0 ise henüz başlamadı
var run_while_paused := false

var _cues: Array = []     # {left, callback}: varışı bekleyen işler (ör. isabet sesi)
var _clock: RefCounted


func setup(clock: RefCounted) -> void:
	_clock = clock
	z_index = 3   # uçağın ve sisin üstünde


static func flight_time(from: Vector2, to: Vector2) -> float:
	return clampf(from.distance_to(to) / MUNITION_SPEED, FLIGHT_RANGE.x, FLIGHT_RANGE.y)


## `delay` kadar sonra başlar. `follow` verilirse başlayana kadar o düğümle birlikte yer değiştirir.
func spawn(type: String, at: Vector2, delay := 0.0, follow: Node2D = null) -> void:
	_add(type, at, at, float(DURATIONS[type]), delay, follow, at)


## Uçan mühimmat; `follow` verilirse hareketli hedefe doğru gider.
func spawn_munition(from: Vector2, to: Vector2, duration: float, follow: Node2D = null) -> void:
	_add("munition", from, to, duration, 0.0, follow, to)


## `delay` sonra çağırır; efektlerle aynı saati kullandığı için duraklatınca bekler. 0 gecikme hemen çağırır.
func after(delay: float, callback: Callable) -> void:
	if delay <= 0.0:
		callback.call()
		return
	_cues.append({"left": delay, "callback": callback})


func _add(type: String, from: Vector2, to: Vector2, duration: float, delay: float, follow: Node2D, aim: Vector2) -> void:
	effects.append({"type": type, "from": from, "to": to, "age": -delay, "duration": duration,
		"follow": follow, "offset": aim - follow.position if follow != null else Vector2.ZERO})
	queue_redraw()


func count(type: String) -> int:
	return effects.filter(func(e): return e["type"] == type).size()


func _process(delta: float) -> void:
	if (effects.is_empty() and _cues.is_empty()) or (_clock != null and _clock.multiplier == 0.0 and not run_while_paused):
		return
	advance(delta)


func advance(delta: float) -> void:
	for cue in _cues:
		cue["left"] -= delta
	for cue in _cues.filter(func(c): return c["left"] <= 0.0):
		cue["callback"].call()
	_cues = _cues.filter(func(c): return c["left"] > 0.0)
	for effect in effects:
		effect["age"] += delta
		var follow: Node2D = effect["follow"]
		if follow == null:
			continue
		if effect["type"] == "munition":
			effect["to"] = follow.position + effect["offset"]
		elif effect["age"] <= 0.0:
			effect["from"] = follow.position + effect["offset"]
	effects = effects.filter(func(e): return e["age"] < e["duration"])
	queue_redraw()


func _draw() -> void:
	for effect in effects:
		if effect["age"] < 0.0:
			continue
		var t: float = clampf(effect["age"] / effect["duration"], 0.0, 1.0)
		var at: Vector2 = effect["from"]
		var fade := 1.0 - t
		match effect["type"]:
			"munition":
				_draw_munition(at, effect["to"], t)
			"impact":
				draw_circle(at, 10.0 + 18.0 * t, Color(1.0, 0.7, 0.2, 0.8 * fade))
				draw_circle(at, 8.0 * fade, Color(1.0, 0.95, 0.8, fade))
				_draw_sparks(at, 14.0 + 30.0 * t, 8, Color(1.0, 0.85, 0.4, fade))
			"miss":
				draw_circle(at, 7.0 + 14.0 * t, Color(0.75, 0.7, 0.6, 0.7 * fade))
				draw_arc(at, 12.0 + 20.0 * t, 0.0, TAU, 32, Color(0.85, 0.8, 0.7, fade), 2.0)
			"explosion":
				draw_circle(at, 18.0 + 52.0 * t, Color(0.2, 0.18, 0.17, 0.55 * fade))
				draw_circle(at, 45.0 * sin(PI * minf(1.0, t * 1.6)), Color(1.0, 0.5, 0.12, 0.9 * fade))
				draw_circle(at, 24.0 * sin(PI * minf(1.0, t * 2.2)), Color(1.0, 0.92, 0.55, fade))
				draw_arc(at, 20.0 + 75.0 * t, 0.0, TAU, 48, Color(1.0, 0.8, 0.5, 0.8 * fade), 3.0)
				_draw_sparks(at, 25.0 + 70.0 * t, 12, Color(1.0, 0.65, 0.25, fade))
			"aircraft_hit":
				draw_circle(at, 14.0 + 20.0 * t, Color(1.0, 0.25, 0.15, 0.6 * fade))
				_draw_sparks(at, 20.0 + 28.0 * t, 6, Color(1.0, 0.9, 0.6, fade))


## Gövde, alevi ve arkasında incelen duman izi.
func _draw_munition(from: Vector2, to: Vector2, t: float) -> void:
	var head := from.lerp(to, t)
	var direction := (to - from).normalized()
	var travelled := from.distance_to(head)
	draw_line(head - direction * minf(travelled, 90.0), head, Color(0.9, 0.9, 0.88, 0.45), 3.0)
	draw_line(head - direction * minf(travelled, 22.0), head, Color(1.0, 0.65, 0.2, 0.95), 5.0)
	draw_line(head, head + direction * 12.0, Color(0.1, 0.1, 0.12), 6.0)
	draw_line(head, head + direction * 11.0, Color(0.95, 0.96, 0.98), 3.0)


## Eşit aralıklı kıvılcım çizgileri (rastgelelik yok).
func _draw_sparks(at: Vector2, reach: float, spokes: int, color: Color) -> void:
	for i in spokes:
		var direction := Vector2.RIGHT.rotated(TAU * i / spokes + 0.35)
		draw_line(at + direction * reach * 0.55, at + direction * reach, color, 2.5)
