extends "res://scripts/entities/ground_object.gd"
## Hava savunması: yer nesnesi gibi can ve hasar durumu taşır (oyuncu ona ateş edebilir),
## ayrıca atış aralığı (yeniden dolum) tutar. Ne zaman ateş edeceğine AirDefenseSystem karar verir.
## Durum yazısı ve görüş çizgisi 3D görünümdedir (view3d/defense_view.gd).

var weapon_range := 0.0
var ceiling_m := INF      # bundan yüksekteki uçağa ulaşamaz (KURALLAR §55)
var sensor := "radar"     # radar | infrared; görünmezlik yalnız radarı etkiler
var fire_interval := 0.0
var hit_chance := 0.0
var damage_to_aircraft := 0
var cooldown := 0.0    # saniye; 0 ise atışa hazır
var lock_seconds := 0.0   # menzile giren araca kilitlenme süresi
var lock_left := 0.0      # kilide kalan süre (yalnızca araç menzildeyken azalır)
var is_tracking := false  # araç menzilde ve izleniyor
var is_dormant := false   # kapalı: halka, uyarı ve ateş yok
var activation_range := 0.0
var sensor_damage := 0    # sensöre (radar ya da kızılötesi kamera) gelen hasar (KURALLAR §55)
var launcher_damage := 0  # rampaya (fırlatıcı) gelen hasar

## Gemideki savunma (KURALLAR §67): bir yer hedefinin (gemi, deniz üssü) parçasıdır; ayrıca vurulamaz, hedefle
## birlikte hareket eder ve hedefin canı `host_min_hp_percent`in altına inince susar.
var host: Node2D = null
var host_min_hp_percent := 0.0

var _base_range := 0.0
var _base_interval := 0.0
var _base_lock := 0.0
var _degrade: Dictionary = {}   # game_settings › defense_degrade; boşsa hasar kabiliyeti düşürmez



func configure(game_stats: Dictionary, degrade := {}) -> void:
	_degrade = degrade
	weapon_range = float(game_stats["range"])
	ceiling_m = float(game_stats["ceiling_m"])
	sensor = str(game_stats["sensor"])
	fire_interval = float(game_stats["fire_interval"])
	hit_chance = float(game_stats["hit_chance"])
	damage_to_aircraft = int(game_stats["damage_to_aircraft"])
	lock_seconds = float(game_stats["lock_seconds"])
	_base_range = weapon_range
	_base_interval = fire_interval
	_base_lock = lock_seconds
	sensor_damage = 0
	launcher_damage = 0
	reset_lock()
	cooldown = fire_interval   # görev başında ilk atış bir aralık sonra


## İsabeti bir parçaya uygular (KURALLAR §55): "sensor" menzili kısaltır, "launcher" atış aralığını ve
## kilitlenme süresini uzatır. Can her durumda aynı miktarda düşer.
func damage_part(part: String, amount: int) -> void:
	if amount <= 0 or is_disabled:
		return
	if part == "sensor":
		sensor_damage += amount
	else:
		launcher_damage += amount
	_apply_degrade()
	apply_damage(amount)


## Parçanın kayıp payı (0–1): parçaya gelen hasar / (azami can × `part_hp_share`).
func part_loss(part: String) -> float:
	if _degrade.is_empty():
		return 0.0
	var damage := sensor_damage if part == "sensor" else launcher_damage
	return clampf(float(damage) / (float(max_hp) * float(_degrade["part_hp_share"])), 0.0, 1.0)


## İsabet hangi parçaya gelsin? roll: 0–100 zar. Kural yoksa ya da parça payı yarıysa zar
## `sensor_share` ile karşılaştırılır.
func pick_part(roll: float) -> String:
	var share := float(_degrade.get("sensor_share", 0.5))
	return "sensor" if roll < share * 100.0 else "launcher"


func get_base_range() -> float:
	return _base_range


func get_base_interval() -> float:
	return _base_interval


func _apply_degrade() -> void:
	if _degrade.is_empty():
		return
	weapon_range = _base_range * (1.0 - float(_degrade["range_loss"]) * part_loss("sensor"))
	var slower := part_loss("launcher")
	fire_interval = _base_interval * (1.0 + float(_degrade["interval_gain"]) * slower)
	var lock_before := lock_seconds
	lock_seconds = _base_lock * (1.0 + float(_degrade["lock_gain"]) * slower)
	lock_left += lock_seconds - lock_before   # süren kilit de uzar


## Gemideki savunma hedefin yerini ve görünürlüğünü alır; hedef yeterince hasar görünce susar (geri açılmaz).
func follow_host() -> void:
	if host == null:
		return
	position = host.position
	visible = host.visible
	is_disabled = is_disabled or host.is_disabled or host.get_hp_percent() < host_min_hp_percent


## Gemideki savunma mı (ayrıca vurulamaz)?
func is_onboard() -> bool:
	return host != null


## Savunmayı kapalı başlatır; araç `radius` içine girince AirDefenseSystem açar.
func set_dormant(radius: float) -> void:
	is_dormant = true
	activation_range = radius


## Açılan savunmanın silahı doludur: ilk atışı yalnızca kilit süresi geciktirir.
func activate() -> void:
	is_dormant = false
	cooldown = 0.0


## Yeniden dolum süresini oyun zamanıyla azaltır.
func tick_cooldown(game_delta: float) -> void:
	cooldown = maxf(0.0, cooldown - game_delta)


## Araç menzildeyken kilidi ilerletir. İzleme bu çağrıda başladıysa true döner.
func advance_lock(game_delta: float) -> bool:
	var started := not is_tracking
	is_tracking = true
	lock_left = maxf(0.0, lock_left - game_delta)
	if lock_left <= 0.000001:
		lock_left = 0.0
	return started


## Araç menzilden çıkınca kilit sıfırlanır.
func reset_lock() -> void:
	is_tracking = false
	lock_left = lock_seconds


## Kilitlenme sürüyor mu (henüz ateş edemez)?
func is_locking() -> bool:
	return is_tracking and lock_left > 0.0 and not is_disabled


func reset_cooldown() -> void:
	cooldown = fire_interval


## Kalıcı bölge durumu (KURALLAR §82): can ve tespit yanında parça hasarı da taşınır; kilit ve bekleme taşınmaz.
func to_world() -> Dictionary:
	var data := super()
	data.merge({"sensor_damage": sensor_damage, "launcher_damage": launcher_damage})
	return data


func from_world(data: Dictionary) -> void:
	super(data)
	sensor_damage = int(data.get("sensor_damage", 0))
	launcher_damage = int(data.get("launcher_damage", 0))
	_apply_degrade()


## Görev kaydı (SAVE-01): can ve görünürlüğe ek olarak konum (devriye), sayaçlar ve parça hasarı.
func to_save() -> Dictionary:
	var data := super()
	data.merge({
		"cooldown": cooldown, "lock_left": lock_left, "is_tracking": is_tracking, "is_dormant": is_dormant,
		"sensor_damage": sensor_damage, "launcher_damage": launcher_damage,
	})
	return data


func from_save(data: Dictionary) -> void:
	super(data)
	sensor_damage = int(data["sensor_damage"])
	launcher_damage = int(data["launcher_damage"])
	_apply_degrade()   # menzil, atış aralığı ve kilit süresi parça hasarından yeniden hesaplanır
	cooldown = float(data["cooldown"])
	lock_left = float(data["lock_left"])
	is_tracking = bool(data["is_tracking"])
	is_dormant = bool(data["is_dormant"])
