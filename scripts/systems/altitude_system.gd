extends RefCounted
## Yükseklik kuralları (KURALLAR §42): seçili kademeye tırmanma, araziyi aşma, kalkış ve iniş.
## Oyun durumudur, görüntüden bağımsızdır. `tick` oyun zamanı adımıyla çağrılır.

signal level_changed(level: int)
signal terrain_warning_changed(active: bool)

const WARNING_DISTANCE := 120.0   # arazi uyarısı bu uzaklığa kadar bakar

var level := 0
var altitude := 0.0           # deniz seviyesinden
var vertical_speed := 0.0     # birim/sn; ivmesi sınırlıdır, sıçramaz
var terrain_warning := false  # arazi seçili kademeden yüksek: uçak kendiliğinden yükseliyor
var ground_offset := 3.0      # yerdeyken gövde merkezinin zeminden yüksekliği

var _settings: Dictionary
var _aircraft: Node2D
var _terrain: RefCounted      # get_surface(Vector2) verir
var _ground_level := 0.0      # kalkıştaki yükseklik: göstergede 0 m


func _init(aircraft: Node2D, terrain: RefCounted, settings: Dictionary, offset := 3.0) -> void:
	_aircraft = aircraft
	_terrain = terrain
	_settings = settings
	ground_offset = offset
	level = int(settings["start_altitude"])
	altitude = _terrain.get_surface(aircraft.position) + ground_offset
	_ground_level = altitude


## Ortak kademe ayarlarına uçağın tavanını uygular (aircraft.json › altitude):
## Orta tavanın yarısı, Yüksek tavanın kendisidir. `height` sahnedeki, `meters` göstergedeki yüksekliktir.
static func for_aircraft(settings: Dictionary, limits: Dictionary) -> Dictionary:
	var result := settings.duplicate(true)
	var levels: Array = result["altitudes"]
	levels[1]["height"] = float(limits["mid_height"])
	levels[1]["meters"] = float(limits["ceiling_m"]) / 2.0
	levels[2]["height"] = float(limits["high_height"])
	levels[2]["meters"] = float(limits["ceiling_m"])
	return result


## Göstergede yazılacak gerçek ölçekli yükseklik. Sahne sıkıştırılmıştır: kademeler arasında ara değerlenir.
func get_meters() -> float:
	var previous := Vector2(_ground_level, 0.0)   # sahne yüksekliği, metre
	var levels: Array = _settings["altitudes"]
	var point := previous
	for entry in levels:
		point = Vector2(float(entry["height"]), float(entry["meters"]))
		if altitude <= point.x or entry == levels[-1]:
			break
		previous = point
	return clampf(remap(altitude, previous.x, point.x, previous.y, point.y), 0.0, float(levels[-1]["meters"]))


func level_count() -> int:
	return _settings["altitudes"].size()


func level_name() -> String:
	return str(_settings["altitudes"][level]["name"])


func set_level(new_level: int) -> void:
	var clamped := clampi(new_level, 0, level_count() - 1)
	if clamped == level:
		return
	level = clamped
	level_changed.emit(level)


func tick(game_delta: float) -> void:
	if game_delta <= 0.0:
		return
	var here: float = _terrain.get_surface(_aircraft.position)
	var ground := here + ground_offset
	var airborne: bool = _aircraft.is_airborne()
	var lift: float = _aircraft.get_visual_lift() if airborne else 0.0
	var plan := _plan() if airborne else {}
	var before := altitude
	if lift >= 1.0:
		_follow(plan, game_delta)
	else:   # yerde, kalkışta ve inişte yükseklik doğrudan yaklaşma oranına bağlıdır
		var target: float = lerpf(ground, plan["target"], lift) if airborne else ground
		altitude = move_toward(altitude, target, float(_settings["climb_rate"]) * game_delta)
	altitude = maxf(altitude, ground)
	if lift < 1.0:
		vertical_speed = (altitude - before) / game_delta
	var warning: bool = lift >= 1.0 and plan["warning"]
	if warning != terrain_warning:
		terrain_warning = warning
		terrain_warning_changed.emit(warning)


## Dikey hız hedefe doğru yumuşakça değişir: tırmanış erken başlar, tepede yumuşak düzelir.
func _follow(plan: Dictionary, game_delta: float) -> void:
	var follow: Dictionary = _settings["terrain_follow"]
	var climb := float(_settings["climb_rate"])
	var needed: float = plan["needed_climb"]
	var wanted_speed := clampf((plan["target"] - altitude) * float(follow["response"]),
		-float(follow["descend_rate"]), climb)
	if needed > 0.0 and needed > wanted_speed:
		wanted_speed = minf(needed, float(follow["max_climb_rate"]))
	# Önüne aniden dağ çıkarsa (keskin dönüş) daha sert tırmanabilir.
	var acceleration := float(follow["vertical_accel"]) * (3.0 if needed > climb else 1.0)
	# Tırmanışı kesmek daha hızlıdır: tepeyi aşınca gereğinden yukarı taşmaz.
	if vertical_speed > maxf(0.0, wanted_speed):
		acceleration = float(follow["level_off_accel"])
	vertical_speed = move_toward(vertical_speed, wanted_speed, acceleration * game_delta)
	altitude += vertical_speed * game_delta


## Öndeki araziye göre hedef yükseklik, tepelere yetişmek için gereken tırmanma hızı ve uyarı.
func _plan() -> Dictionary:
	var follow: Dictionary = _settings["terrain_follow"]
	var wanted := float(_settings["altitudes"][level]["height"])
	var clearance := float(_settings["terrain_clearance"])
	var forward: Vector2 = _aircraft.get_forward()
	var speed: float = maxf(1.0, _aircraft.get_ground_speed(forward, _aircraft.get_airspeed()))
	var horizon := minf(speed * float(follow["lookahead_seconds"]), float(follow["max_lookahead"]))
	var plan_rate := float(follow["plan_climb_rate"])
	var target := wanted
	var highest := 0.0
	var needed_climb := 0.0
	var warning := false
	var distance := 0.0
	while distance <= horizon:
		var need: float = _terrain.get_surface(_aircraft.position + forward * distance) + clearance
		var seconds := distance / speed
		highest = maxf(highest, need)
		target = maxf(target, need - plan_rate * seconds)
		if need > altitude:
			needed_climb = maxf(needed_climb, (need - altitude) / maxf(seconds - 0.8, 0.5))
		if distance <= WARNING_DISTANCE and need > wanted:
			warning = true
		distance += float(follow["sample_step"])
	# İleride yine yüksek arazi varsa iki tepe arasında alçalıp yeniden tırmanılmaz.
	target = maxf(target, minf(altitude, highest))
	return {"target": target, "needed_climb": needed_climb, "warning": warning}
