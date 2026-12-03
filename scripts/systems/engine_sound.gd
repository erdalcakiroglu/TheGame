extends Node
## Motor sesi: araç havadayken döngüsel ses çalar, perdesi hıza göre değişir. Yalnızca okur;
## oyun duraklatılınca, araç yerde veya devre dışıyken ve ses kapalıyken susar.

const SoundBank := preload("res://scripts/core/sound_bank.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

var player: AudioStreamPlayer

var _aircraft: Node2D
var _clock: RefCounted
var _base_db := 0.0
var _min_pitch := 1.0
var _max_pitch := 1.0
var _cruise_speed := 1.0


func setup(aircraft: Node2D, clock: RefCounted, engine: Dictionary, audio: Dictionary, cruise_speed: float) -> void:
	_aircraft = aircraft
	_clock = clock
	_base_db = float(audio["master_volume_db"]) + float(engine["volume_db"])
	_min_pitch = float(engine["min_pitch"])
	_max_pitch = float(engine["max_pitch"])
	_cruise_speed = cruise_speed
	player = AudioStreamPlayer.new()
	player.stream = SoundBank.get_loop(engine, int(audio["mix_rate"]))
	add_child(player)


func _process(_delta: float) -> void:
	if player != null:
		update()


func update() -> void:
	var volume := SfxPlayer.volume_percent
	var running: bool = _aircraft.is_airborne() and not _aircraft.is_disabled and _clock.multiplier > 0.0 \
		and not SfxPlayer.muted and volume > 0
	if not running:
		if player.playing:
			player.stop()
		return
	player.volume_db = _base_db + linear_to_db(volume / 100.0)
	player.pitch_scale = lerpf(_min_pitch, _max_pitch, clampf(_aircraft.get_current_speed() / _cruise_speed, 0.0, 1.0))
	if not player.playing:
		player.play()
