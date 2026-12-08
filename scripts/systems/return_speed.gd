extends RefCounted
## Üsse dönüşte zaman hızı (KURALLAR §16). Uçak üsse dönüş rotasına girince (üs komutu veya otomatik
## dönüş) oyun saati `time_settings.return_multiplier` hızına geçer; dönüş bitince (park, yeni komut,
## elle yönlendirme, düşüş) önceki hıza döner. Oyuncu dönüş sırasında hızı değiştirdiyse ona dokunulmaz.
## Duraklatılmışken veya zaten o hızda ya da daha hızlıyken hız değişmez.

var _clock: RefCounted
var _speed := 1.0
var _active := false
var _previous := -1.0   # dönüş başında bu kural hızı değiştirdiyse eski hız, değilse -1


func _init(clock: RefCounted, return_multiplier: float) -> void:
	_clock = clock
	_speed = return_multiplier


## Her oyun adımında çağrılır: returning, uçağın şu an üsse dönüş rotasında olup olmadığıdır.
func update(returning: bool) -> void:
	if returning == _active:
		return
	_active = returning
	if returning:
		_previous = -1.0
		if _clock.is_paused() or _clock.multiplier >= _speed:
			return
		_previous = _clock.multiplier
		_clock.set_speed(_speed)
		return
	if _previous > 0.0 and _clock.multiplier == _speed:
		_clock.set_speed(_previous)
	_previous = -1.0


func is_active() -> bool:
	return _active


## Görev kaydı (SAVE-01).
func to_save() -> Dictionary:
	return {"active": _active, "previous": _previous}


func from_save(data: Dictionary) -> void:
	_active = bool(data["active"])
	_previous = float(data["previous"])
