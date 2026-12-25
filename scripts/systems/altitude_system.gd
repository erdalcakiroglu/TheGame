extends RefCounted
## Yükseklik kuralları (KURALLAR §42): seçili kademeye tırmanma, araziyi aşma, kalkış ve iniş.
## Kalkışta uçak `start_altitude` kademesine (Alçak) çıkar; daha yükseğe ya da Çok alçağa (§157) oyuncu geçer.
## Oyun durumudur, görüntüden bağımsızdır. `tick` oyun zamanı adımıyla çağrılır.

signal level_changed(level: int)
signal terrain_warning_changed(active: bool)

const Texts := preload("res://scripts/core/texts.gd")
const WARNING_DISTANCE := 120.0   # arazi uyarısı bu uzaklığa kadar bakar

const SETTLE_SECONDS := 0.35

var level := 0
var manual_height := -1.0      # elle seçilen hedef yükseklik; -1: kademe geçerli
var altitude := 0.0           # deniz seviyesinden
var vertical_speed := 0.0     # birim/sn; ivmesi sınırlıdır, sıçramaz
var terrain_warning := false  # arazi seçili kademeden yüksek: uçak kendiliğinden yükseliyor
var ground_offset := 3.0      # yerdeyken gövde merkezinin zeminden yüksekliği

var _settings: Dictionary
var _aircraft: Node2D
var _terrain: RefCounted      # get_surface(Vector2) verir
var _ground_level := 0.0      # kalkıştaki yükseklik: göstergede 0 m
var _was_airborne := false
var _descent_from := -1.0     # paraşüt açıldığındaki yükseklik; -1: paraşütte değil (KURALLAR §70)


func _init(aircraft: Node2D, terrain: RefCounted, settings: Dictionary, offset := 3.0) -> void:
	_aircraft = aircraft
	_terrain = terrain
	_settings = settings
	ground_offset = offset
	level = int(settings["start_altitude"])
	altitude = _terrain.get_surface(aircraft.position) + ground_offset
	_ground_level = altitude


## Başka bir uçağa geçildi (üste, yerde): yeni tavan ve gövde yüksekliği; seçili kademe korunur.
func reconfigure(settings: Dictionary, offset: float) -> void:
	_settings = settings
	ground_offset = offset
	manual_height = -1.0
	vertical_speed = 0.0
	terrain_warning = false
	altitude = _terrain.get_surface(_aircraft.position) + ground_offset
	_ground_level = altitude


## Ortak kademe ayarlarına uçağın tavanını uygular (aircraft.json › altitude):
## Çok alçak ve Alçak ortak ayardadır; Orta (sondan ikinci) tavanın yarısı, Yüksek (son) tavanın kendisidir. `height` sahnedeki, `meters` göstergedeki yüksekliktir.
## Gerçek ölçekli haritada (`unit_m` > 0, `real_altitude`) sahne yüksekliği göstergedekiyle aynıdır (§122).
static func for_aircraft(settings: Dictionary, limits: Dictionary, unit_m := 0.0) -> Dictionary:
	var result := settings.duplicate(true)
	var levels: Array = result["altitudes"]
	levels[-2]["height"] = float(limits["mid_height"])
	levels[-2]["meters"] = float(limits["ceiling_m"]) / 2.0
	levels[-1]["height"] = float(limits["high_height"])
	levels[-1]["meters"] = float(limits["ceiling_m"])
	if unit_m > 0.0 and bool(result.get("real_altitude", false)):
		for entry in levels:
			entry["height"] = float(entry["meters"]) / unit_m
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
	return Texts.t("data.altitude.%d.name" % level)   # kademe adları dil dosyasında (L10N)


func set_level(new_level: int) -> void:
	var clamped := clampi(new_level, 0, level_count() - 1)
	if clamped == level and manual_height < 0.0:
		return
	manual_height = -1.0
	level = clamped
	level_changed.emit(level)


## Dikey çekme bitti: uçak hedefe doğru tırmanmayı sürdürmez, bulunduğu yerin hemen ilerisinde düzleşir.
func settle() -> void:
	if manual_height < 0.0 or (manual_height - altitude) * vertical_speed <= 0.0:
		return
	var stop := altitude + vertical_speed * SETTLE_SECONDS
	manual_height = clampf(stop, minf(altitude, manual_height), maxf(altitude, manual_height))


## Uçağın tutmaya çalıştığı yükseklik: elle seçilen değer veya kademe.
func wanted_height() -> float:
	return manual_height if manual_height >= 0.0 else float(_settings["altitudes"][level]["height"])


## Elle yükselme/alçalma: en alçak ve en yüksek kademe arasında kalır. `level` en yakın kademeyi gösterir.
func adjust(amount: float) -> void:
	if amount == 0.0:
		return
	var levels: Array = _settings["altitudes"]
	var lowest := float(levels[0]["height"])
	var highest := float(levels[-1]["height"])
	# Ters yöne çekince beklemeden tepki verir: hedef, uçağın bulunduğu yükseklikten geride kalmaz.
	if manual_height < 0.0:
		manual_height = altitude
	manual_height = maxf(manual_height, altitude) if amount > 0.0 else minf(manual_height, altitude)
	manual_height = clampf(manual_height + amount, lowest, highest)
	var nearest := 0
	for i in levels.size():
		if absf(float(levels[i]["height"]) - manual_height) < absf(float(levels[nearest]["height"]) - manual_height):
			nearest = i
	if nearest != level:
		level = nearest
		level_changed.emit(level)


func tick(game_delta: float) -> void:
	if game_delta <= 0.0:
		return
	var here: float = _terrain.get_surface(_aircraft.position)
	var ground := here + ground_offset
	var airborne: bool = _aircraft.is_airborne()
	# İndi: sonraki kalkışta yine başlangıç kademesine çıkar, oyuncu yerde başka kademe seçebilir.
	if _was_airborne and not airborne:
		manual_height = -1.0
		set_level(int(_settings["start_altitude"]))
	_was_airborne = airborne
	var descent: float = _aircraft.get_descent_ratio() if airborne else -1.0
	if descent >= 0.0:   # paraşüt: açıldığı yükseklikten sabit hızla yere iner
		if _descent_from < 0.0:
			_descent_from = altitude
		var previous := altitude
		altitude = maxf(lerpf(_descent_from, ground, descent), ground)
		vertical_speed = (altitude - previous) / game_delta
		_aircraft.runway_height = altitude - ground
		if terrain_warning:
			terrain_warning = false
			terrain_warning_changed.emit(false)
		return
	_descent_from = -1.0
	var lift: float = _aircraft.get_visual_lift() if airborne else 0.0
	var gliding: bool = airborne and _aircraft.get_glide_distance() >= 0.0
	var plan := _plan() if airborne and not gliding else {}
	var before := altitude
	if gliding:
		_glide(game_delta)
	elif lift >= 1.0:
		_follow(plan, game_delta)
	else:   # yerde, kalkışta ve pistte yükseklik doğrudan yaklaşma oranına bağlıdır
		var target: float = lerpf(ground, plan["target"], lift) if airborne else ground
		altitude = move_toward(altitude, target, float(_settings["climb_rate"]) * game_delta)
	altitude = maxf(altitude, ground)
	_aircraft.runway_height = altitude - ground
	if lift < 1.0 and not gliding:
		vertical_speed = (altitude - before) / game_delta
	var warning: bool = lift >= 1.0 and not gliding and plan["warning"]
	if warning != terrain_warning:
		terrain_warning = warning
		terrain_warning_changed.emit(warning)


## Pist başına inen sabit açılı süzülüş çizgisinin bu noktadaki yüksekliği (KURALLAR §42): pist başında
## gövde yerde, geriye doğru `glide_slope` oranında yükselir; yaklaşma (dolaşma) yüksekliğini aşmaz.
func glide_height(distance: float) -> float:
	var runway: float = _terrain.get_surface(_aircraft.get_touchdown_point()) + ground_offset
	return minf(runway + float(_settings["landing"]["glide_slope"]) * distance, pattern_height())


## Üsse dönerken uçulan yükseklik: kalkış kademesi (Alçak), pist başı alçak kademeden yüksekse ondan `pattern_clearance` üstü.
func pattern_height() -> float:
	var runway: float = _terrain.get_surface(_aircraft.get_touchdown_point()) + ground_offset
	return maxf(float(_settings["altitudes"][int(_settings["start_altitude"])]["height"]), runway + float(_settings["landing"]["pattern_clearance"]))


## Son yaklaşma: süzülüş çizgisinin altındaysa o yükseklikte bekler, çizgiye gelince yere hız oranında
## alçalarak çizgiyi izler (düşer gibi değil, sabit açıyla). Yukarıda kalırsa pist başında pas geçilir.
func _glide(game_delta: float) -> void:
	var follow: Dictionary = _settings["terrain_follow"]
	var slope := float(_settings["landing"]["glide_slope"])
	var distance: float = _aircraft.get_glide_distance()
	var line := glide_height(distance)
	# Yaklaşma altındaki tepeye yaklaşmaz: pist başına doğru azalan bir pay bırakır.
	var below: float = _terrain.get_surface(_aircraft.position) + ground_offset
	line = maxf(line, below + minf(float(_settings["landing"]["terrain_margin"]), float(_settings["landing"]["glide_slope"]) * distance))
	var target := minf(line, maxf(altitude, glide_height(0.0)))
	# Çizginin eğimli bölümünde ve üstündeyken yer hızı × eğim kadar alçalır (çizgiyi geriden izlemez).
	var on_slope := line < pattern_height() - 0.01 and line < altitude + 1.0
	var speed: float = _aircraft.get_ground_speed(_aircraft.get_forward(), _aircraft.get_airspeed())
	var sink := speed * slope if on_slope else 0.0
	var limit := minf(float(follow["descend_rate"]), speed * float(_settings["landing"]["max_descent_slope"]))
	var wanted_speed := clampf((target - altitude) * float(follow["response"]) - sink, -limit, float(_settings["climb_rate"]))
	vertical_speed = move_toward(vertical_speed, wanted_speed, float(follow["vertical_accel"]) * game_delta)
	altitude += vertical_speed * game_delta


## Dikey hız hedefe doğru yumuşakça değişir: tırmanış erken başlar, tepede yumuşak düzelir.
func _follow(plan: Dictionary, game_delta: float) -> void:
	var follow: Dictionary = _settings["terrain_follow"]
	var climb := float(_settings["climb_rate"])
	var needed: float = plan["needed_climb"]
	var wanted_speed := clampf((plan["target"] - altitude) * float(follow["response"]),
		-minf(float(follow["descend_rate"]), plan.get("descend_limit", INF)), climb)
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
	var wanted := wanted_height()
	if _aircraft.is_approaching():   # üsse dönerken yaklaşma yüksekliğine iner
		wanted = minf(wanted, pattern_height())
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
	var result := {"target": target, "needed_climb": needed_climb, "warning": warning}
	if _aircraft.is_approaching():   # üsse dönerken dalmadan, sınırlı açıyla alçalır
		result["descend_limit"] = speed * float(_settings["landing"]["max_descent_slope"])
	return result


## Görev kaydı (SAVE-01).
func to_save() -> Dictionary:
	return {"level": level, "level_count": level_count(), "manual_height": manual_height, "altitude": altitude, "vertical_speed": vertical_speed,
		"terrain_warning": terrain_warning, "ground_level": _ground_level, "was_airborne": _was_airborne,
		"descent_from": _descent_from}


func from_save(data: Dictionary) -> void:
	# Eski kayıtta kademe sayısı azdı (§157: alta Çok alçak eklendi): numara aynı kademeyi göstersin diye kayar.
	var shift := level_count() - int(data.get("level_count", 3))
	level = clampi(int(data["level"]) + shift, 0, level_count() - 1)
	manual_height = float(data["manual_height"])
	altitude = float(data["altitude"])
	vertical_speed = float(data["vertical_speed"])
	terrain_warning = bool(data["terrain_warning"])
	_ground_level = float(data["ground_level"])
	_was_airborne = bool(data["was_airborne"])
	_descent_from = float(data.get("descent_from", -1.0))   # 2.0 Valkyrie: eski kayıtlarda yok
