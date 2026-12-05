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
var patrol_speed := 0.0   # 0 ise sabit

var _patrol_from := Vector2.ZERO
var _patrol_to := Vector2.ZERO
var _patrol_travelled := 0.0


func configure(game_stats: Dictionary) -> void:
	weapon_range = float(game_stats["range"])
	ceiling_m = float(game_stats["ceiling_m"])
	sensor = str(game_stats["sensor"])
	fire_interval = float(game_stats["fire_interval"])
	hit_chance = float(game_stats["hit_chance"])
	damage_to_aircraft = int(game_stats["damage_to_aircraft"])
	lock_seconds = float(game_stats["lock_seconds"])
	reset_lock()
	cooldown = fire_interval   # görev başında ilk atış bir aralık sonra


## Bulunduğu konum ile `to` arasında devriye başlatır (konum ayarlandıktan sonra çağrılır).
func set_patrol(to: Vector2, speed: float) -> void:
	_patrol_from = position
	_patrol_to = to
	_patrol_travelled = 0.0
	patrol_speed = speed


## Devriyeyi oyun zamanıyla ilerletir: uçlarda geri döner. Devre dışı savunma durur.
func patrol_step(game_delta: float) -> void:
	var length := _patrol_from.distance_to(_patrol_to)
	if patrol_speed <= 0.0 or is_disabled or length <= 0.0:
		return
	_patrol_travelled = fposmod(_patrol_travelled + patrol_speed * game_delta, length * 2.0)
	position = _patrol_from.lerp(_patrol_to, pingpong(_patrol_travelled, length) / length)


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
