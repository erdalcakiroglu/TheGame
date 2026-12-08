extends Node
## Ses efekti çalıcı: sesleri katalogdan üretir (önbellekli) ve birkaç ses kanalı arasında sırayla çalar.
## Ses yalnızca geri bildirimdir; oyun sonuçlarını etkilemez. M tuşu sesi kapatır/açar (tüm ekranlarda ortak).

const SoundBank := preload("res://scripts/core/sound_bank.gd")
const InputSetup := preload("res://scripts/core/input_setup.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

signal played(sound_id: String)

static var muted := false
static var volume_percent := -1   # -1: henüz seçeneklerden okunmadı

var silent := false   # görev kaydı yüklenirken: durum geri kurulur, ses çalmaz
var _base_db := 0.0

var _catalog: RefCounted
var _mix_rate := 22050
var _players: Array[AudioStreamPlayer] = []
var _next_voice := 0


func setup(catalog: RefCounted) -> void:
	_catalog = catalog
	InputSetup.register_actions()
	var audio: Dictionary = catalog.settings["audio_settings"]
	_mix_rate = int(audio["mix_rate"])
	_base_db = float(audio["master_volume_db"])
	if volume_percent < 0:
		volume_percent = OptionsService.load_volume_percent(int(audio["default_volume_percent"]))
	for i in int(audio["voices"]):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


## Sesi çalar. Bilinmeyen ses veya kapalı ses false döner.
func play(sound_id: String) -> bool:
	if silent or muted or volume_percent == 0 or _players.is_empty():
		return false
	var sound: Dictionary = _catalog.get_sound(sound_id)
	if sound.is_empty():
		push_warning("Unknown sound: %s" % sound_id)
		return false
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = SoundBank.get_stream(sound, _mix_rate)
	player.volume_db = _base_db + linear_to_db(volume_percent / 100.0)
	player.play()
	played.emit(sound_id)
	return true


## Ses seviyesini değiştirir ve seçeneklere yazar.
static func set_volume(percent: int) -> void:
	volume_percent = clampi(percent, 0, 100)
	OptionsService.save_volume_percent(volume_percent)


## Verilen düğümün altındaki tüm düğmelere tıklama sesi bağlar.
func attach_buttons(root: Node) -> void:
	for child in root.get_children():
		if child is Button:
			(child as Button).pressed.connect(func(): play("click"))
		attach_buttons(child)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"mute_toggle"):
		muted = not muted
