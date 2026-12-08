extends RefCounted
## Oyun rastgeleliği: yalnızca görev seed'inden üretilen RandomNumberGenerator kullanılır.
## Aynı seed + aynı çağrı sırası = aynı sonuçlar. Global rastgelelik (randi/randf) kullanılmaz.
## (Görsel rastgelelik ayrı akıştır; harita şekli kendi harita seed'ini kullanır.)

var seed_value := 0
var _rng := RandomNumberGenerator.new()


func _init(seed_for_mission: int) -> void:
	seed_value = seed_for_mission
	_rng.seed = seed_for_mission


## [0, 100) aralığında bir yüzde değeri döndürür.
func roll_percent() -> float:
	return _rng.randf() * 100.0


## Seed ayarı 0 ise görev başında bir kez saat zamanından seed üretir. Üretilen seed kayda yazılır, böylece görev tekrarlanabilir.
static func make_seed_from_clock() -> int:
	return maxi(1, int(Time.get_unix_time_from_system() * 1000.0) & 0x7FFFFFFF)


## Görev kaydı (SAVE-01): üretecin durumu 64 bit tam sayıdır; JSON sayısı bozacağı için metin olarak yazılır.
func to_save() -> Dictionary:
	return {"seed": str(seed_value), "state": str(_rng.state)}


func from_save(data: Dictionary) -> void:
	seed_value = str(data["seed"]).to_int()
	_rng.seed = seed_value
	_rng.state = str(data["state"]).to_int()
