extends "res://scripts/ui/kit/components/overlay_panel.gd"
## Ayarlar katmanı (UI/UX v2.0 §25; UI-02 temel sürüm): ses, görüntü kalitesi, arayüz stili.
## Mevcut VolumeControl ve QualityControl aynen kullanılır (ayar kuralları ve kayıt yeri değişmez).
## Arayüz stili seçimi kaydedilir ve `ui_style_changed` ile bildirilir; ekranı açan taraf geçişi yapar.

signal quality_changed(id: String)
signal ui_style_changed(id: String)

const Texts := preload("res://scripts/core/texts.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const VolumeControl := preload("res://scripts/ui/volume_control.gd")
const QualityControl := preload("res://scripts/ui/quality_control.gd")

var volume_control: HBoxContainer
var quality_control: HBoxContainer
var style_buttons := {}   # stil kimliği -> düğme


## SfxPlayer.setup() sonrasında çağrılır (ses seviyesi o anda okunur).
func build() -> void:
	setup(Texts.t("settings.title"), Texts.t("settings.back"))
	volume_control = VolumeControl.new()
	(volume_control.get_child(0) as Label).visible = false   # bölüm başlığı yeterli
	_section(Texts.t("settings.audio"), volume_control)
	quality_control = QualityControl.new()
	if quality_control.get_child_count() > 0:
		(quality_control.get_child(0) as Label).visible = false
	for button: Button in quality_control.buttons.values():
		_style_toggle(button)
	quality_control.selected.connect(func(id: String): quality_changed.emit(id))
	_section(Texts.t("settings.display"), quality_control)

	var styles := HBoxContainer.new()
	styles.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	var group := ButtonGroup.new()
	var current := OptionsService.load_ui_style()
	for id in ["modern", "classic"]:
		var button := Button.new()
		button.text = Texts.t("settings.ui_" + id)
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_toggle(button)
		button.set_pressed_no_signal(id == current)
		button.pressed.connect(_on_style_pressed.bind(id))
		styles.add_child(button)
		style_buttons[id] = button
	var hint := Label.new()
	hint.theme_type_variation = "KitMuted"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = Texts.t("settings.ui_hint")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	box.add_child(styles)
	box.add_child(hint)
	_section(Texts.t("settings.interface"), box)


func _section(caption: String, content: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	var label := Label.new()
	label.theme_type_variation = "KitCaption"
	label.text = caption
	box.add_child(label)
	box.add_child(content)
	body.add_child(box)


func _style_toggle(button: Button) -> void:
	button.theme_type_variation = "KitSecondary"
	button.custom_minimum_size.y = UiTokens.px(UiTokens.BUTTON_HEIGHT)
	button.focus_mode = Control.FOCUS_ALL   # ayar ekranında klavyeyle gezilebilir


func _on_style_pressed(id: String) -> void:
	if OptionsService.load_ui_style() == id:
		return
	OptionsService.save_ui_style(id)
	ui_style_changed.emit(id)
