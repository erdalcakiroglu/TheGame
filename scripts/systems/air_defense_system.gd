extends RefCounted
## Hava savunması kuralları (KURALLAR §6): her savunma yeniden dolum süresi dolunca, araç menzildeyse ateş eder.
## - Kapalı (gizli) savunma, araç etkinleşme yarıçapına girene kadar izlemez ve ateş etmez.
## - Devriyedeki savunma her adımda önce yer değiştirir; kilit ve ateş yeni konumuna göre işler.
## - Devre dışı savunma ateş etmez. Devre dışı araca ateş edilmez.
## - Menzil dışındayken savunma "hazır" bekler. Araç menzile girince önce kilitlenir (`lock_seconds`); kilit
##   tamamlanınca ve yeniden dolum bitmişse ateş eder. Menzilden çıkmak kilidi sıfırlar.
## - İsabet zarı kendi RandomService akışından gelir (oyuncunun atış zarlarını etkilemez).
## `tick` oyun zamanı farkıyla çağrılır; zaman çarpanı (0.0.9) dışarıdan uygulanır, burada tekrar uygulanmaz.

signal defense_fired(result: Dictionary)
signal lock_started(defense_id: String)
signal activated(defense_id: String)

## 3D görevde SightRules: menzil yerine görüş hattı ve yüksekliğe göre fark etme sorulur (KURALLAR §42).
var detector: RefCounted = null

var _defenses: Array
var _aircraft: Node2D
var _random: RefCounted


func _init(defenses: Array, aircraft: Node2D, random_service: RefCounted) -> void:
	_defenses = defenses
	_aircraft = aircraft
	_random = random_service


func tick(game_delta: float) -> void:
	for defense in _defenses:
		if defense.is_disabled:
			defense.reset_lock()
			continue
		defense.patrol_step(game_delta)
		if defense.is_dormant:
			if _aircraft.is_disabled or not _reaches(defense, defense.activation_range):
				continue
			defense.activate()
			activated.emit(defense.instance_id)
		defense.tick_cooldown(game_delta)
		var distance: float = defense.position.distance_to(_aircraft.position)
		if _aircraft.is_disabled or not _reaches(defense, defense.weapon_range):
			defense.reset_lock()
			continue
		if defense.advance_lock(game_delta):
			lock_started.emit(defense.instance_id)
		if defense.lock_left > 0.0 or defense.cooldown > 0.0:
			continue
		_fire(defense, distance)


func _reaches(defense: Node2D, reach: float) -> bool:
	if detector != null:
		return detector.defense_sees(defense.position, reach)
	return defense.position.distance_to(_aircraft.position) <= reach


func _fire(defense: Node2D, distance: float) -> void:
	var roll: float = _random.roll_percent()
	var hit: bool = roll < float(defense.hit_chance)
	defense.reset_cooldown()
	var damage := 0
	if hit:
		damage = defense.damage_to_aircraft
		_aircraft.apply_damage(damage)
	defense_fired.emit({
		"defense_id": defense.instance_id, "defense_name": defense.display_name,
		"hit": hit, "hit_chance": defense.hit_chance, "roll": snappedf(roll, 0.01),
		"damage": damage, "distance": int(distance),
		"aircraft_hp": _aircraft.hp, "aircraft_max_hp": _aircraft.max_hp,
		"aircraft_disabled": _aircraft.is_disabled,
	})
