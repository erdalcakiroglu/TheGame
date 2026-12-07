extends Button
## Ortak eylem düğmesi (UI/UX v2.0 §15.3): birincil, ikincil veya ikon düğmesi.
## - Ekranlar `pressed` yerine `activated` sinyaline bağlanır: çift tıklama veya tekrar komutu kısa kilit
##   süresince tek eyleme indirgenir (ör. iki kez sipariş verilmez).
## - Devre dışı düğmenin nedeni ipucu metninde ve `get_block_reason()` ile verilir; ekran bunu düğmenin
##   yanında da yazar (yalnız soluk renk yetmez).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")

enum Kind { PRIMARY, SECONDARY, ICON }

const TYPES := {Kind.PRIMARY: "KitPrimary", Kind.SECONDARY: "KitSecondary", Kind.ICON: "KitIcon"}
const LOCK_MSEC := 400

signal activated

var kind := Kind.PRIMARY
var _locked_until := 0
var _reason := ""


static func make(label: String, button_kind := Kind.PRIMARY, icon_name := "") -> Button:
	var button := new()
	button.setup(label, button_kind, icon_name)
	return button


func setup(label: String, button_kind := Kind.PRIMARY, icon_name := "") -> void:
	kind = button_kind
	theme_type_variation = TYPES[kind]
	focus_mode = Control.FOCUS_ALL
	var height := UiTokens.px(UiTokens.BUTTON_HEIGHT)
	if kind == Kind.ICON:
		text = ""
		tooltip_text = label
		custom_minimum_size = Vector2(height, height)
		icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		text = label
		custom_minimum_size = Vector2(0, height)
	set_icon_name(icon_name)


func _ready() -> void:
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)


func set_icon_name(icon_name: String) -> void:
	icon = UiIcons.texture(icon_name, Color.WHITE) if icon_name != "" else null


## Boş neden: düğme etkin. Dolu neden: devre dışı ve ipucu metni nedeni söyler.
func set_blocked(reason: String) -> void:
	_reason = reason
	disabled = reason != ""
	if kind != Kind.ICON or reason != "":
		tooltip_text = reason


func get_block_reason() -> String:
	return _reason


func _on_pressed() -> void:
	var now := Time.get_ticks_msec()
	if disabled or now < _locked_until:
		return
	_locked_until = now + LOCK_MSEC
	activated.emit()
