extends HBoxContainer
## Ses seviyesi ayarı (ana menü ve görev ekranı). Yalnızca ses seçeneğini değiştirir.

const Texts := preload("res://scripts/core/texts.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")

var slider: HSlider
var value_label: Label


## SfxPlayer.setup() çağrıldıktan sonra kullanılır (kayıtlı seviye o anda okunur).
func _init() -> void:
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = Texts.t("audio.volume")
	add_child(title)
	slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.custom_minimum_size = Vector2(110, 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE   # ok tuşları harita kaydırmada kalsın
	slider.set_value_no_signal(SfxPlayer.volume_percent)
	slider.value_changed.connect(func(value: float): SfxPlayer.set_volume(int(value)))
	add_child(slider)
	value_label = Label.new()
	value_label.custom_minimum_size = Vector2(52, 0)
	add_child(value_label)
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	value_label.text = Texts.t("audio.muted") if SfxPlayer.muted else Texts.t("audio.percent", [int(slider.value)])
