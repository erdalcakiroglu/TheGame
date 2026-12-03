extends Node2D
## Hareket hissi: uçağın gölgesi, arkasındaki iz, hasarlı uçağın ve vurulan yer nesnelerinin dumanı.
## Yalnızca uçağı ve nesneleri okur; oyun durumunu değiştirmez ve rastgelelik kullanmaz.

const SHADOW_OFFSET := Vector2(26, 34)   # tam yükseklikte gölgenin uçağa uzaklığı (güneş kuzeybatıda)
const SHADOW_COLOR := Color(0.02, 0.05, 0.08, 0.3)
const TRAIL_LENGTH := 260.0     # izin en uzun hali (dünya birimi)
const TRAIL_SPACING := 8.0      # iki iz noktası arası
const TRAIL_FADE_SPEED := 220.0 # uçak yerdeyken izin kısalma hızı (birim/sn)
const DAMAGE_SMOKE_RATIO := 0.5 # can bu oranın altındaysa uçak kara duman bırakır
const PUFFS := 9
const PUFF_RATE := 0.28         # bir duman topağının saniyedeki ömür payı
const PUFF_RISE := 110.0        # topağın ömrü boyunca sürüklendiği yol

var trail := PackedVector2Array()   # eskiden yeniye
var run_while_paused := false

var _clock: RefCounted
var _aircraft: Node2D
var _ground_objects: Array = []
var _drift := Vector2.UP     # dumanın sürüklendiği yön: yukarı + rüzgar
var _time := 0.0


func setup(clock: RefCounted, aircraft: Node2D, ground_objects: Array, wind_to: Vector2) -> void:
	_clock = clock
	_aircraft = aircraft
	_ground_objects = ground_objects
	_drift = (Vector2.UP * 0.7 + wind_to.normalized()).normalized()
	z_index = 1   # yer nesnelerinin üstünde, uçağın altında


func _process(delta: float) -> void:
	if _clock == null or (_clock.multiplier == 0.0 and not run_while_paused):
		return
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	if _aircraft.is_airborne() and not _aircraft.is_disabled:
		var tail: Vector2 = _aircraft.position - _aircraft.get_forward() * _aircraft.get_pick_radius() * 0.6
		if trail.is_empty() or trail[-1].distance_to(tail) >= TRAIL_SPACING:
			trail.append(tail)
		_trim_trail(TRAIL_LENGTH)
	elif not trail.is_empty():
		_trim_trail(maxf(0.0, _trail_length() - TRAIL_FADE_SPEED * delta))
	queue_redraw()


## Şu an duman çıkaran yer nesneleri.
func get_smoking_objects() -> Array:
	return _ground_objects.filter(func(o): return o.is_disabled and o.visible)


func is_damage_smoking() -> bool:
	return not _aircraft.is_disabled and _aircraft.hp < _aircraft.max_hp * DAMAGE_SMOKE_RATIO


func _trail_length() -> float:
	var length := 0.0
	for i in trail.size() - 1:
		length += trail[i].distance_to(trail[i + 1])
	return length


func _trim_trail(limit: float) -> void:
	var length := _trail_length()
	while trail.size() > 1 and length > limit:
		length -= trail[0].distance_to(trail[1])
		trail.remove_at(0)
	if limit <= 0.0:
		trail.clear()


func _draw() -> void:
	if _aircraft == null:
		return
	for obj in get_smoking_objects():
		_draw_smoke(obj.position, 1.0)
	_draw_trail()
	if _aircraft.is_disabled:
		_draw_smoke(_aircraft.position, 0.8)
	else:
		_draw_shadow()


## Gölge yalnızca havadayken ayrılır; kalkış ve inişte yükseklikle birlikte açılıp kapanır.
func _draw_shadow() -> void:
	var lift: float = _aircraft.get_visual_lift()
	if lift <= 0.0:
		return
	draw_set_transform(_aircraft.position + SHADOW_OFFSET * lift, _aircraft.rotation)
	for part in _aircraft.get_silhouette():
		draw_colored_polygon(part, SHADOW_COLOR)
	draw_set_transform(Vector2.ZERO)


func _draw_trail() -> void:
	var dark := is_damage_smoking()
	for i in trail.size() - 1:
		var age := float(i + 1) / trail.size()   # 0 = en eski
		if dark:
			draw_circle(trail[i], 4.0 + 9.0 * (1.0 - age), Color(0.12, 0.11, 0.1, 0.5 * age))
		else:
			draw_line(trail[i], trail[i + 1], Color(1, 1, 1, 0.65 * age), 2.0 + 3.5 * (1.0 - age))


## Sırayla doğup büyüyen, sürüklenip dağılan topaklar.
func _draw_smoke(at: Vector2, strength: float) -> void:
	for i in PUFFS:
		var life := fmod(_time * PUFF_RATE + float(i) / PUFFS, 1.0)
		var sway := _drift.orthogonal() * sin(i * 2.4 + life * 4.0) * 9.0 * life
		var center := at + _drift * PUFF_RISE * life + sway
		var shade := lerpf(0.12, 0.5, life)
		draw_circle(center, (9.0 + 22.0 * life) * strength, Color(shade, shade, shade, 0.65 * (1.0 - life) * strength))
	var flicker := 0.75 + 0.25 * sin(_time * 11.0 + at.x)
	draw_circle(at, 6.0 * flicker * strength, Color(1.0, 0.5, 0.12, 0.8))
