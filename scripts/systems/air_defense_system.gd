extends RefCounted
## Hava savunması kuralları (KURALLAR §6): her savunma yeniden dolum süresi dolunca, araç menzildeyse ateş eder.
## - Kapalı (gizli) savunma, araç etkinleşme yarıçapına girene kadar izlemez ve ateş etmez.
## - Devriyedeki savunma her adımda önce yer değiştirir; kilit ve ateş yeni konumuna göre işler.
## - Devre dışı savunma ateş etmez. Devre dışı araca ateş edilmez.
## - Menzil dışındayken savunma "hazır" bekler. Araç menzile girince önce kilitlenir (`lock_seconds`); kilit
##   tamamlanınca ve yeniden dolum bitmişse ateş eder. Menzilden çıkmak kilidi sıfırlar.
## - İsabet zarı kendi RandomService akışından gelir (oyuncunun atış zarlarını etkilemez).
## - İsabet şansı (KURALLAR §55): savunmanın oranı (zorlukla) + havanın sensöre göre payı − menzilin ucunda
##   düşüş − radarlı savunmada düşük radar izinin payı. Bkz. `hit_chance`.
## `tick` oyun zamanı farkıyla çağrılır; zaman çarpanı (0.0.9) dışarıdan uygulanır, burada tekrar uygulanmaz.

signal defense_fired(result: Dictionary)
signal lock_started(defense_id: String)
signal activated(defense_id: String)

## 3D görevde SightRules: menzil yerine görüş hattı ve yüksekliğe göre fark etme sorulur (KURALLAR §42).
var detector: RefCounted = null

## `game_settings.json` › `defense_hit`; boşsa savunmanın oranı aynen kullanılır.
var hit_rules: Dictionary = {}
## `weather.json` › `game_stats` › `defense_hit_modifier`: sensör → puan.
var weather_modifiers: Dictionary = {}

var _defenses: Array
var _aircraft: Node2D
var _random: RefCounted


func _init(defenses: Array, aircraft: Node2D, random_service: RefCounted) -> void:
	_defenses = defenses
	_aircraft = aircraft
	_random = random_service


func tick(game_delta: float) -> void:
	for defense in _defenses:
		defense.follow_host()   # gemideki savunma (KURALLAR §67): yer, görünürlük ve susma hedeften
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
		return detector.engages(defense, reach)
	return defense.position.distance_to(_aircraft.position) <= reach


func _fire(defense: Node2D, distance: float) -> void:
	var chance := current_hit_chance(defense, distance)
	var roll: float = _random.roll_percent()
	var hit: bool = roll < chance
	defense.reset_cooldown()
	var damage := 0
	if hit:
		damage = defense.damage_to_aircraft
		_aircraft.apply_damage(damage)
	defense_fired.emit({
		"defense_id": defense.instance_id, "defense_name": defense.display_name,
		"hit": hit, "hit_chance": snappedf(chance, 0.1), "base_hit_chance": defense.hit_chance, "roll": snappedf(roll, 0.01),
		"damage": damage, "distance": int(distance),
		"aircraft_hp": _aircraft.hp, "aircraft_max_hp": _aircraft.max_hp,
		"aircraft_disabled": _aircraft.is_disabled,
	})


## Savunmanın bu uzaklıktaki uçağa şu anki isabet şansı (yüzde). 3D'de menzilin ucu, uçağın yüksekliğindeki
## yere paralel erişimdir (eğik menzil, KURALLAR §55).
func current_hit_chance(defense: Node2D, distance: float) -> float:
	var reach := float(defense.weapon_range)
	if detector != null:
		reach = detector.horizontal_reach(reach)
	return hit_chance(float(defense.hit_chance), str(defense.sensor), distance, reach,
		float(_aircraft.radar_signature), weather_modifiers, hit_rules, _aircraft.get_move_speed())


## İsabet şansı (KURALLAR §55). base: savunmanın oranı (zorluk eklenmiş); reach: savunmanın menzili.
## - Menzil: uzaklık menzilin `falloff_start` payını aşınca şans menzilin ucuna dek `range_penalty` puan düşer.
## - Radar izi: radarlı savunmada (1 − iz) × `signature_penalty` puan düşer (iz 0,5 → 15 puan).
## - Yavaş uçak: radarlı savunmada `slow_speed` ve altında `slow_penalty` puan düşer, `fast_speed` üstünde düşmez.
## - Hava: sensöre göre puan (yağmur kızılötesini en çok bozar).
## - Sonuç `min_chance` ile 100 arasındadır; savunmanın oranı zaten daha düşükse o alt sınırdır.
static func hit_chance(base: float, sensor: String, distance: float, reach: float, signature: float,
		weather: Dictionary, rules: Dictionary, speed := INF) -> float:
	if rules.is_empty():
		return base
	var chance := base + float(weather.get(sensor, 0.0))
	var start := float(rules["falloff_start"])
	var share := clampf((distance / maxf(reach, 0.001) - start) / (1.0 - start), 0.0, 1.0)
	chance -= float(rules["range_penalty"]) * share
	if sensor == "radar":
		chance -= float(rules["signature_penalty"]) * clampf(1.0 - signature, 0.0, 1.0)
		if rules.has("slow_penalty"):   # yavaş uçağa karşı radarlı savunma daha az isabetli (§131)
			var slow := float(rules["slow_speed"])
			chance -= float(rules["slow_penalty"]) * clampf((float(rules["fast_speed"]) - speed) / (float(rules["fast_speed"]) - slow), 0.0, 1.0)
	return clampf(chance, minf(base, float(rules["min_chance"])), 100.0)
