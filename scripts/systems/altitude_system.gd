extends RefCounted
## Yükseklik kuralları (KURALLAR §42): seçili kademeye tırmanma, araziyi aşma, kalkış ve iniş.
## Oyun durumudur, görüntüden bağımsızdır. `tick` oyun zamanı adımıyla çağrılır.

signal level_changed(level: int)
signal terrain_warning_changed(active: bool)

const LOOKAHEAD := [0.0, 40.0, 80.0, 120.0]   # öndeki arazi bu uzaklıklarda yoklanır

var level := 0
var altitude := 0.0           # deniz seviyesinden
var terrain_warning := false  # arazi seçili kademeden yüksek: uçak kendiliğinden yükseliyor
var ground_offset := 3.0      # yerdeyken gövde merkezinin zeminden yüksekliği

var _settings: Dictionary
var _aircraft: Node2D
var _terrain: RefCounted      # get_surface(Vector2) verir


func _init(aircraft: Node2D, terrain: RefCounted, settings: Dictionary, offset := 3.0) -> void:
	_aircraft = aircraft
	_terrain = terrain
	_settings = settings
	ground_offset = offset
	level = int(settings["start_altitude"])
	altitude = _terrain.get_surface(aircraft.position) + ground_offset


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
	var here: float = _terrain.get_surface(_aircraft.position)
	var target := here + ground_offset
	var warning := false
	if _aircraft.is_airborne():
		var wanted := float(_settings["altitudes"][level]["height"])
		var clearance := float(_settings["terrain_clearance"])
		var ahead := here
		for distance in LOOKAHEAD:
			ahead = maxf(ahead, _terrain.get_surface(_aircraft.position + _aircraft.get_forward() * distance))
		warning = ahead + clearance > wanted and _aircraft.get_visual_lift() >= 1.0
		target = lerpf(here + ground_offset, maxf(wanted, ahead + clearance), _aircraft.get_visual_lift())
	var rate := float(_settings["climb_rate"]) * (2.0 if warning else 1.0)
	altitude = move_toward(altitude, target, rate * game_delta)
	altitude = maxf(altitude, here + ground_offset)
	if warning != terrain_warning:
		terrain_warning = warning
		terrain_warning_changed.emit(warning)
