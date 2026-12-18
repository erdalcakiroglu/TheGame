extends RefCounted
## Görev durumu ve bitişi (KURALLAR §7). Durumlar: RUNNING, COMPLETED, FAILED.
## - Başarı: tüm hedefler tamam VE araç hayatta üsse döndü (süre sınırı içinde).
##   Taarruz ("strike") görevinde hedef devre dışı kalınca, keşif ("recon") görevinde tespit edilince tamamdır.
## - Başarısızlık: araç düştü (can 0), enerji bitti, süre doldu veya oyuncu görevi terk etti.
## - Puan yalnızca başarıda: tamamlanan hedef başına puan + hayatta kalma bonusu + kalan enerji × katsayı.
## `check()` her oyun adımından sonra çağrılır; ilk bitiş koşulu kazanır ve `finished` sinyali bir kez yayılır.

enum Status { RUNNING, COMPLETED, FAILED }

signal finished(result: Dictionary)

var status: Status = Status.RUNNING
## -1 ise görevde üs savunması yoktur. Her 25 puanlık kayıp başarı puanını %5 azaltır.
var base_hp := -1
## true dönerse uçak düşse de görev sürer: hangarda yedek var (KURALLAR §51).
var has_spare := Callable()

var _aircraft: Node2D
const FlightRoute := preload("res://scripts/systems/flight_route.gd")
var route: FlightRoute
var _objectives: Array
var _clock: RefCounted
var _time_limit := 0.0
var _scoring: Dictionary
var _loadout: Dictionary
var _context: Dictionary   # seed, weather_id, mission_id gibi sonuca yazılacak bilgiler
var _recon := false
var free_flight := false
var _finish_in_air := false


func _init(aircraft: Node2D, objectives: Array, clock: RefCounted, mission_rules: Dictionary,
		scoring: Dictionary, loadout: Dictionary, context: Dictionary) -> void:
	_aircraft = aircraft
	_objectives = objectives
	if mission_rules.has("route"):
		route = FlightRoute.new(mission_rules)
		_finish_in_air = mission_rules.get("air_start", false)
	free_flight = mission_rules.get("free_flight", false)
	_clock = clock
	_time_limit = float(mission_rules["time_limit_seconds"])
	_recon = str(mission_rules["objective"]) == "recon"
	_scoring = scoring
	_loadout = loadout
	_context = context


func set_aircraft_uid(uid: String) -> void:
	_context["aircraft_uid"] = uid


func _loss_reason() -> String:
	return "energy_depleted" if _aircraft.disabled_reason == "energy" else "aircraft_lost"


func get_time_limit() -> float:
	return _time_limit


func is_recon() -> bool:
	return _recon


## Tamamlanan (taarruz: devre dışı, keşif: tespit edilmiş) hedef sayısı ve toplam hedef sayısı.
## Tespit edilen nesne görünür olur ve görev boyunca görünür kalır.
func get_objective_progress() -> Vector2i:
	if route != null:
		return route.progress()
	var done := 0
	for obj in _objectives:
		# Keşifte imha edilmiş hedef de tespit sayılır (kalıcı bölgede önceki harekâttan vurulmuş olabilir).
		if obj.visible if _recon else obj.is_disabled:
			done += 1
	return Vector2i(done, _objectives.size())


func all_objectives_done() -> bool:
	var progress := get_objective_progress()
	return not free_flight and progress.x == progress.y


func check() -> void:
	if status != Status.RUNNING:
		return
	if base_hp == 0:
		_finish(false, "base_lost")
	elif _aircraft.is_disabled and not (has_spare.is_valid() and has_spare.call()):
		_finish(false, _loss_reason())
	elif _finish_in_air and not _aircraft.is_disabled and all_objectives_done():
		_aircraft.landing_energy = _aircraft.energy
		_finish(true, "survey_done")
	elif not _aircraft.is_disabled and not _aircraft.needs_sortie and all_objectives_done() and _aircraft.is_docked() \
			and (_aircraft.state == _aircraft.State.READY or _aircraft.state == _aircraft.State.SERVICING):
		_finish(true, "recon_done" if _recon else "objectives_done")
	elif _time_limit > 0.0 and _clock.elapsed >= _time_limit:   # 0: süre sınırı yok (KURALLAR §84)
		_finish(false, _loss_reason() if _aircraft.is_disabled else "time_up")


func abandon() -> void:
	if status == Status.RUNNING:
		# Düşmüş uçakla bırakılan görevde uçak yine kayıptır.
		_finish(false, _loss_reason() if _aircraft.is_disabled else "abandoned")


func _finish(success: bool, reason: String) -> void:
	status = Status.COMPLETED if success else Status.FAILED
	var progress := get_objective_progress()
	# Başarıda araç üste ikmal almıştır; puanda inişteki enerji sayılır.
	var energy_left := int(_aircraft.landing_energy if success else _aircraft.energy)
	var score := 0
	if success:
		score = progress.x * int(_scoring["points_per_target"]) + int(_scoring["survival_bonus"]) \
			+ energy_left * int(_scoring["points_per_energy"])
		if base_hp >= 0:
			score -= roundi(score * (100 - base_hp) / 500.0)
	finished.emit({
		"success": success, "reason": reason, "elapsed": _clock.elapsed,
		"aircraft_hp": _aircraft.hp, "aircraft_max_hp": _aircraft.max_hp,
		"energy_left": energy_left, "targets_down": progress.x, "targets_total": progress.y,
		"munitions_used": _aircraft.get_used_ammo(), "munitions_left": _aircraft.get_ammo_counts(), "score": score,
		"seed": _context.get("seed", 0), "weather_id": _context.get("weather_id", ""),
		"mission_id": _context.get("mission_id", ""),
		"objective": "recon" if _recon else "strike",
		"aircraft_uid": _context.get("aircraft_uid", ""),
		"difficulty_id": _context.get("difficulty_id", ""),
	})
