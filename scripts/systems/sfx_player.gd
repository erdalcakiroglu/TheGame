extends Node
## Ses efekti çalıcı: sesleri katalogdan üretir (önbellekli) ve birkaç ses kanalı arasında sırayla çalar.
## Ses yalnızca geri bildirimdir; oyun sonuçlarını etkilemez. M tuşu sesi kapatır/açar (tüm ekranlarda ortak).

const SoundBank := preload("res://scripts/core/sound_bank.gd")
const InputSetup := preload("res://scripts/core/input_setup.gd")

static var muted := false

var _catalog: RefCounted
var _mix_rate := 22050
var _players: Array[AudioStreamPlayer] = []
var _next_voice := 0


func setup(catalog: RefCounted) -> void:
	_catalog = catalog
	InputSetup.register_actions()
	var audio: Dictionary = catalog.settings["audio_settings"]
	_mix_rate = int(audio["mix_rate"])
	for i in int(audio["voices"]):
		var player := AudioStreamPlayer.new()
		player.volume_db = float(audio["master_volume_db"])
		add_child(player)
		_players.append(player)


## Sesi çalar. Bilinmeyen ses veya kapalı ses false döner.
func play(sound_id: String) -> bool:
	if muted or _players.is_empty():
		return false
	var sound: Dictionary = _catalog.get_sound(sound_id)
	if sound.is_empty():
		push_warning("Bilinmeyen ses: %s" % sound_id)
		return false
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = SoundBank.get_stream(sound, _mix_rate)
	player.play()
	return true


## Verilen düğümün altındaki tüm düğmelere tıklama sesi bağlar.
func attach_buttons(root: Node) -> void:
	for child in root.get_children():
		if child is Button:
			(child as Button).pressed.connect(func(): play("click"))
		attach_buttons(child)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"mute_toggle"):
		muted = not muted
