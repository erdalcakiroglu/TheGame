extends "res://scripts/ui/kit/components/overlay_panel.gd"
## Görev içi Esc menüsü (UI/UX v2.0 §6–7): Devam, Kontroller, Görevi Bırak ve ayarlar (ses, görüntü).
## Oyunu kendisi durdurmaz; açan HUD oyun saatini durdurur, kapanınca (`closed`) eski hıza döndürür.
## Görevi bırakma eski onay penceresinden geçer.

signal controls_requested
signal abandon_chosen
signal save_exit_chosen

const Texts := preload("res://scripts/core/texts.gd")

var controls_button: Button
var abandon_button: Button
var save_button: Button
var _settings: VBoxContainer


func build() -> void:
	setup(Texts.t("hud2.paused"), Texts.t("hud2.resume"), 640)
	back_button.kind = ActionButton.Kind.PRIMARY
	back_button.theme_type_variation = "KitPrimary"
	back_button.set_icon_name("play")
	save_button = ActionButton.make(Texts.t("save.save_exit"), ActionButton.Kind.SECONDARY, "back")
	save_button.activated.connect(func(): save_exit_chosen.emit())
	body.add_child(save_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	body.add_child(actions)
	controls_button = ActionButton.make(Texts.t("hud2.controls"), ActionButton.Kind.SECONDARY, "info")
	controls_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_button.activated.connect(func(): controls_requested.emit())
	actions.add_child(controls_button)
	abandon_button = ActionButton.make(Texts.t("hud.abandon"), ActionButton.Kind.SECONDARY, "danger")
	abandon_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	abandon_button.add_theme_color_override("font_color", UiTokens.DANGER)
	abandon_button.activated.connect(func(): abandon_chosen.emit())
	actions.add_child(abandon_button)
	_settings = VBoxContainer.new()
	_settings.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
	body.add_child(_settings)


## Kaydedilemiyorsa (uçak düştü) düğme gerekçesiyle kapanır; boş gerekçe açar.
func set_save_blocked(reason: String) -> void:
	save_button.set_blocked(reason)


## Ayar bölümü ekler (ses, görüntü kalitesi); bölüm başlığı denetimin kendi başlığının yerine geçer.
func add_setting(caption: String, control: Control) -> void:
	if control.get_child_count() > 0 and control.get_child(0) is Label:
		(control.get_child(0) as Label).visible = false
	for child in control.get_children():
		if child is Button:
			(child as Button).theme_type_variation = "KitSecondary"
			(child as Button).custom_minimum_size.y = UiTokens.px(UiTokens.BUTTON_HEIGHT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	var label := Label.new()
	label.theme_type_variation = "KitCaption"
	label.text = caption
	box.add_child(label)
	box.add_child(control)
	_settings.add_child(box)
