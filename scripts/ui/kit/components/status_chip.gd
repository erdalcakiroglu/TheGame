extends PanelContainer
## Durum etiketi (UI/UX v2.0 §15.3): hazır, bakımda, tedarikte, başarılı, başarısız vb.
## Durum yalnız renkle değil, ikon ve metinle birlikte gösterilir (§15.1).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")

enum Kind { READY, MAINTENANCE, SUPPLY, SUCCESS, FAILED, INFO, WARNING, NEUTRAL }

const STYLES := {
	Kind.READY: [UiTokens.ACCENT, "check"],
	Kind.MAINTENANCE: [UiTokens.WARNING, "maintenance"],
	Kind.SUPPLY: [UiTokens.INFO, "supply"],
	Kind.SUCCESS: [UiTokens.ACCENT, "check"],
	Kind.FAILED: [UiTokens.DANGER, "danger"],
	Kind.INFO: [UiTokens.INFO, "info"],
	Kind.WARNING: [UiTokens.WARNING, "warning"],
	Kind.NEUTRAL: [UiTokens.TEXT_MUTED, "info"],
}

var kind := Kind.NEUTRAL
var _icon: TextureRect
var _label: Label


## icon boşsa türün ikonu kullanılır (ör. görev derecesi renkte türü, ikonda "stats"ı kullanır).
static func make(chip_kind: Kind, label: String, icon := "") -> PanelContainer:
	var chip := new()
	chip.setup(chip_kind, label, icon)
	return chip


func _init() -> void:
	size_flags_vertical = Control.SIZE_SHRINK_CENTER   # satırda gerilmez
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS + 2))
	add_child(row)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.custom_minimum_size = Vector2.ONE * UiTokens.px(16)
	row.add_child(_icon)
	_label = Label.new()
	_label.theme_type_variation = "KitCaption"
	row.add_child(_label)


func setup(chip_kind: Kind, label: String, icon := "") -> void:
	kind = chip_kind
	var color := get_color()
	_label.text = label
	_label.add_theme_color_override("font_color", color)
	_icon.texture = UiIcons.texture(icon if icon != "" else STYLES[kind][1], color, 16)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.14)
	box.border_color = Color(color, 0.55)
	box.set_border_width_all(1)
	box.set_corner_radius_all(UiTokens.px(14))
	box.content_margin_left = UiTokens.px(10)
	box.content_margin_right = UiTokens.px(12)
	box.content_margin_top = UiTokens.px(4)
	box.content_margin_bottom = UiTokens.px(4)
	add_theme_stylebox_override("panel", box)


func get_color() -> Color:
	return STYLES[kind][0]


func get_text() -> String:
	return _label.text


func has_icon() -> bool:
	return _icon.texture != null
