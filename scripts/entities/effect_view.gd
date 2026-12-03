extends Node2D
## Kısa süreli görsel efektler: atış izi, isabet, ıska, patlama ve uçağa isabet parlaması.
## Yalnızca çizer; oyun durumunu değiştirmez ve rastgelelik kullanmaz. Gerçek süreyle oynar,
## oyun duraklatılınca donar (görev sonu enkaz patlaması hariç).

const DURATIONS := {"tracer": 0.25, "impact": 0.5, "miss": 0.6, "explosion": 1.3, "aircraft_hit": 0.45}

var effects: Array = []   # {type, from, to, age}
var run_while_paused := false

var _clock: RefCounted


func setup(clock: RefCounted) -> void:
	_clock = clock
	z_index = 3   # uçağın ve sisin üstünde


func spawn(type: String, at: Vector2, to := Vector2.ZERO) -> void:
	effects.append({"type": type, "from": at, "to": to, "age": 0.0})
	queue_redraw()


func count(type: String) -> int:
	return effects.filter(func(e): return e["type"] == type).size()


func _process(delta: float) -> void:
	if effects.is_empty() or (_clock != null and _clock.multiplier == 0.0 and not run_while_paused):
		return
	advance(delta)


func advance(delta: float) -> void:
	for effect in effects:
		effect["age"] += delta
	effects = effects.filter(func(e): return e["age"] < DURATIONS[e["type"]])
	queue_redraw()


func _draw() -> void:
	for effect in effects:
		var t: float = clampf(effect["age"] / DURATIONS[effect["type"]], 0.0, 1.0)
		var at: Vector2 = effect["from"]
		var fade := 1.0 - t
		match effect["type"]:
			"tracer":
				draw_line(at, effect["to"], Color(1.0, 0.9, 0.5, fade), 3.0)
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


## Eşit aralıklı kıvılcım çizgileri (rastgelelik yok).
func _draw_sparks(at: Vector2, reach: float, spokes: int, color: Color) -> void:
	for i in spokes:
		var direction := Vector2.RIGHT.rotated(TAU * i / spokes + 0.35)
		draw_line(at + direction * reach * 0.55, at + direction * reach, color, 2.5)
