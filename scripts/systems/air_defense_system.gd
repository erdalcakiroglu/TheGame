extends RefCounted
## Hava savunması kuralları (KURALLAR §6): her savunma yeniden dolum süresi dolunca, araç menzildeyse ateş eder.
## - Devre dışı savunma ateş etmez. Devre dışı araca ateş edilmez.
## - Menzil dışındayken savunma "hazır" bekler; araç menzile girer girmez ateş eder, sonra süre yeniden başlar.
## - İsabet zarı kendi RandomService akışından gelir (oyuncunun atış zarlarını etkilemez).
## `tick` oyun zamanı farkıyla çağrılır; zaman çarpanı (0.0.9) dışarıdan uygulanır, burada tekrar uygulanmaz.

signal defense_fired(result: Dictionary)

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
			continue
		defense.tick_cooldown(game_delta)
		if defense.cooldown > 0.0 or _aircraft.is_disabled:
			continue
		var distance: float = defense.position.distance_to(_aircraft.position)
		if distance > defense.weapon_range:
			continue
		_fire(defense, distance)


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
