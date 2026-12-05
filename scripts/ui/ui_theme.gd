extends RefCounted
## "Komuta ekranı" arayüz teması: koyu zemin, camgöbeği-yeşil çerçeveler, açık/kapalı durumu belirgin düğmeler.
## Godot'nun varsayılan temasına bir kez işlenir; tüm ekranlar ve açılır pencereler aynı görünümü alır.
## Yalnızca görünümdür; hiçbir oyun değeri veya kuralı içermez.

const ACCENT := Color(0.36, 0.92, 0.76)
const TEXT := Color(0.86, 0.95, 0.93)
const TEXT_DISABLED := Color(0.45, 0.53, 0.54)
const PANEL_BG := Color(0.035, 0.085, 0.105, 0.93)
const CARD_BG := Color(0.06, 0.13, 0.155, 0.95)

static var _applied := false


static func apply() -> void:
	if _applied:
		return
	_applied = true
	ThemeDB.get_default_theme().merge_with(build())


static func build() -> Theme:
	var theme := Theme.new()
	theme.set_stylebox("panel", "PanelContainer", _box(PANEL_BG, Color(ACCENT, 0.45), 8))
	theme.set_stylebox("panel", "PopupMenu", _box(PANEL_BG, Color(ACCENT, 0.6), 6))
	theme.set_stylebox("panel", "TooltipPanel", _box(PANEL_BG, Color(ACCENT, 0.6), 6))
	# Liste satırı kartı
	theme.set_type_variation("CardPanel", "PanelContainer")
	theme.set_stylebox("panel", "CardPanel", _box(CARD_BG, Color(ACCENT, 0.25), 8))

	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, _box(Color(0.07, 0.19, 0.2), Color(ACCENT, 0.55), 6))
		theme.set_stylebox("hover", type, _box(Color(0.1, 0.29, 0.29), ACCENT, 6))
		theme.set_stylebox("pressed", type, _box(Color(0.14, 0.43, 0.38), ACCENT, 6))
		theme.set_stylebox("hover_pressed", type, _box(Color(0.17, 0.49, 0.43), ACCENT, 6))
		theme.set_stylebox("disabled", type, _box(Color(0.07, 0.09, 0.1, 0.7), Color(0.4, 0.47, 0.48, 0.3), 6))
		theme.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), Color(1.0, 0.85, 0.4, 0.8), 6, false))
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, Color.WHITE)
		theme.set_color("font_pressed_color", type, Color.WHITE)
		theme.set_color("font_focus_color", type, TEXT)
		theme.set_color("font_disabled_color", type, TEXT_DISABLED)
	# Ekranın asıl eylemi (ör. görevi başlat)
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", _box(Color(0.12, 0.38, 0.32), ACCENT, 8))
	theme.set_stylebox("hover", "PrimaryButton", _box(Color(0.17, 0.52, 0.43), Color.WHITE, 8))

	theme.set_color("font_color", "Label", TEXT)
	theme.set_type_variation("HeaderLabel", "Label")
	theme.set_color("font_color", "HeaderLabel", ACCENT)

	theme.set_stylebox("background", "ProgressBar", _box(Color(0.02, 0.05, 0.06), Color(ACCENT, 0.35), 0))
	theme.set_stylebox("fill", "ProgressBar", _box(Color(0.16, 0.55, 0.46), Color(ACCENT, 0.8), 0))
	theme.set_stylebox("slider", "HSlider", _box(Color(0.02, 0.05, 0.06), Color(ACCENT, 0.45), 3))
	theme.set_stylebox("grabber_area", "HSlider", _box(Color(0.16, 0.55, 0.46), ACCENT, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box(Color(0.22, 0.7, 0.58), Color.WHITE, 3))

	# Açılır pencereler: gövde ve başlık çubuklu çerçeve
	theme.set_stylebox("panel", "AcceptDialog", _box(PANEL_BG, Color(0, 0, 0, 0), 8))
	var border := _box(Color(0.06, 0.17, 0.18), Color(ACCENT, 0.8), 0)
	border.expand_margin_top = 32.0
	border.expand_margin_left = 6.0
	border.expand_margin_right = 6.0
	border.expand_margin_bottom = 6.0
	theme.set_stylebox("embedded_border", "Window", border)
	theme.set_stylebox("embedded_unfocused_border", "Window", border)
	theme.set_color("title_color", "Window", ACCENT)
	return theme


## Görüşü kapatmaması gereken görev içi paneller için küçük yazılı, dar boşluklu tema.
static func compact() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 12
	theme.set_stylebox("panel", "PanelContainer", _box(PANEL_BG, Color(ACCENT, 0.45), 6))
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, _box(Color(0.07, 0.19, 0.2), Color(ACCENT, 0.55), 3))
		theme.set_stylebox("hover", type, _box(Color(0.1, 0.29, 0.29), ACCENT, 3))
		theme.set_stylebox("pressed", type, _box(Color(0.14, 0.43, 0.38), ACCENT, 3))
		theme.set_stylebox("hover_pressed", type, _box(Color(0.17, 0.49, 0.43), ACCENT, 3))
		theme.set_stylebox("disabled", type, _box(Color(0.07, 0.09, 0.1, 0.7), Color(0.4, 0.47, 0.48, 0.3), 3))
		theme.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), Color(1.0, 0.85, 0.4, 0.8), 3, false))
	theme.set_constant("separation", "VBoxContainer", 2)
	return theme


static func _box(fill: Color, border: Color, margin: int, draw_center := true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = draw_center
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(margin)
	return box
