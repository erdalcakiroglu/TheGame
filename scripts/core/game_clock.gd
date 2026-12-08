extends RefCounted
## Oyun saati: duraklatma ve zaman çarpanı (1x, 2x, 5x). Oyun zamanı UI zamanından ayrıdır.
## Çarpan YALNIZCA burada uygulanır: `steps()` gerçek kare süresini oyun adımlarına böler,
## oyun kuralları (hareket, savunma) bu adımları olduğu gibi kullanır. Böylece çarpan iki kez uygulanmaz.
## Adımlar `max_step_seconds` ile sınırlıdır: düşük FPS veya yüksek hızda tek büyük sıçrama olmaz,
## sonuçlar kare hızından bağımsız kalır. Tek karenin gerçek süresi `max_frame_seconds` ile sınırlanır.

signal speed_changed(multiplier: float)

var elapsed := 0.0        # oyun zamanı (saniye)
var multiplier := 1.0     # 0 = duraklatıldı

var _modes: Array
var _max_step := 0.1
var _max_frame := 0.5
var _last_running := 1.0


func _init(time_modes: Array, time_settings: Dictionary, start_multiplier := 1.0) -> void:
	_modes = time_modes.map(func(m): return float(m))
	_max_step = float(time_settings["max_step_seconds"])
	_max_frame = float(time_settings["max_frame_seconds"])
	multiplier = start_multiplier
	if multiplier > 0.0:
		_last_running = multiplier


func get_modes() -> Array:
	return _modes


func is_paused() -> bool:
	return multiplier == 0.0


## Yalnızca tanımlı modlara geçer (data: time_modes). Geçersiz çarpanda false döner.
func set_speed(new_multiplier: float) -> bool:
	if not _modes.has(new_multiplier):
		return false
	if new_multiplier == multiplier:
		return true
	multiplier = new_multiplier
	if multiplier > 0.0:
		_last_running = multiplier
	speed_changed.emit(multiplier)
	return true


## Duraklatıksa son çalışan hıza döner, değilse duraklatır.
func toggle_pause() -> void:
	set_speed(_last_running if is_paused() else 0.0)


## Gerçek kare süresini oyun adımlarına böler (duraklatmada boş liste). Oyun zamanını (elapsed) ilerletir.
func steps(real_delta: float) -> Array[float]:
	var result: Array[float] = []
	var remaining := minf(real_delta, _max_frame) * multiplier
	elapsed += remaining
	while remaining > 0.0:
		var step := minf(remaining, _max_step)
		result.append(step)
		remaining -= step
	return result


## Görev kaydı (SAVE-01). Yüklenen görev duraklatılmış açılır; oyuncu devam edince son çalışan hıza döner.
func to_save() -> Dictionary:
	return {"elapsed": elapsed, "last_running": _last_running}


func from_save(data: Dictionary) -> void:
	elapsed = float(data["elapsed"])
	var running := float(data["last_running"])
	_last_running = running if _modes.has(running) and running > 0.0 else _last_running
	if multiplier != 0.0:
		multiplier = 0.0
		speed_changed.emit(multiplier)
