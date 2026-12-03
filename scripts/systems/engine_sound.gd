extends Node
## Motor sesi: araç havadayken döngüsel ses çalar, perdesi hıza göre değişir. Yalnızca okur;
## araç inince sesi ve perdesi `engine_fade_out_seconds` içinde sönerek durur.
## Oyun duraklatılınca, araç devre dışıyken ve ses kapalıyken hemen susar.

const SoundBank := preload("res://scripts/core/sound_bank.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

const SPOOL_DOWN_PITCH := 0.6   # sönme sonunda perdenin başlangıca oranı

var player: AudioStreamPlayer

var _aircraft: Node2D
var _clock: RefCounted
var _base_db := 0.0
var _min_pitch := 1.0
var _max_pitch := 1.0
var _cruise_speed := 1.0
var _fade_seconds := 1.0
var _fade := 0.0          # 1: motor tam açık, 0: durdu
var _flight_pitch := 1.0  # inişten önceki son perde


func setup(aircraft: Node2D, clock: RefCounted, engine: Dictionary, audio: Dictionary, cruise_speed: float) -> void:
	_aircraft = aircraft
	_clock = clock
	_base_db = float(audio["master_volume_db"]) + float(engine["volume_db"])
	_min_pitch = float(engine["min_pitch"])
	_max_pitch = float(engine["max_pitch"])
	_cruise_speed = cruise_speed
	_fade_seconds = float(audio["engine_fade_out_seconds"])
	player = AudioStreamPlayer.new()
	player.stream = SoundBank.get_loop(engine, int(audio["mix_rate"]))
	add_child(player)


func _process(delta: float) -> void:
	if player != null:
		update(delta)


func update(delta := 0.0) -> void:
	var volume := SfxPlayer.volume_percent
	var audible: bool = not _aircraft.is_disabled and _clock.multiplier > 0.0 and not SfxPlayer.muted and volume > 0
	var flying: bool = _aircraft.is_airborne()
	if audible and flying:
		_fade = 1.0
		_flight_pitch = lerpf(_min_pitch, _max_pitch, clampf(_aircraft.get_current_speed() / _cruise_speed, 0.0, 1.0))
	elif audible:
		_fade = maxf(0.0, _fade - delta / _fade_seconds)
	if not audible or _fade <= 0.0:
		if player.playing:
			player.stop()
		return
	player.volume_db = _base_db + linear_to_db(volume / 100.0 * _fade)
	player.pitch_scale = _flight_pitch * lerpf(SPOOL_DOWN_PITCH, 1.0, _fade)
	if not player.playing:
		player.play()


## Görev biterken ekran değişse de motor sesi sönerek dursun: çalar sahneden ayrılır ve sönünce silinir.
func release() -> void:
	if player == null or not player.playing or _aircraft.is_disabled:
		return
	var released := player
	player = null
	released.reparent(get_tree().root)
	var tween := released.create_tween().set_parallel()
	tween.tween_property(released, "volume_linear", 0.0, _fade_seconds)
	tween.tween_property(released, "pitch_scale", released.pitch_scale * SPOOL_DOWN_PITCH, _fade_seconds)
	tween.chain().tween_callback(released.queue_free)
