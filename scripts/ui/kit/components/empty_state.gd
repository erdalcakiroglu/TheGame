extends VBoxContainer
## Boş veya hata durumu (UI/UX v2.0 §15.3): ikon, başlık, açıklama ve varsa geri dönüş eylemi.
## Veri uydurmaz; yalnızca neden boş olduğunu söyler.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")

signal action

var _icon: TextureRect
var _title: Label
var _message: Label
var _button: Button


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = Label.new()
	_title.theme_type_variation = "KitPanelTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_message = Label.new()
	_message.theme_type_variation = "KitMuted"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(UiTokens.px(360), 0)
	add_child(_message)
	_button = ActionButton.make("", ActionButton.Kind.SECONDARY)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.visible = false
	_button.activated.connect(func(): action.emit())
	add_child(_button)


## positive: olumlu boş durum (ör. bakımda uçak yok) vurgu rengiyle; değilse nötr; error: tehlike rengi.
func setup(title: String, message := "", icon_name := "info", action_label := "", tone := "neutral") -> void:
	var color := UiTokens.TEXT_MUTED
	if tone == "positive":
		color = UiTokens.ACCENT
	elif tone == "error":
		color = UiTokens.DANGER
	_icon.texture = UiIcons.texture(icon_name, color, 40)
	_title.text = title
	_message.text = message
	_message.visible = message != ""
	_button.text = action_label
	_button.visible = action_label != ""


func get_title() -> String:
	return _title.text


func get_action_button() -> Button:
	return _button
