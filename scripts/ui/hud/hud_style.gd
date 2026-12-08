extends RefCounted
## Yeni HUD görsel değerleri (UI/UX v2.0 §4). Göstergeler dünyanın üzerinde durur: arka plan çok saydam,
## yazılar ince koyu kontur ile parlak gökyüzünde de okunur. Ölçüler 1080p referanstır (UiTokens.px).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const PRIMARY := Color("9DECC8")      # varsayılan HUD rengi (askerî yeşil)
const SECONDARY := Color("B4C8C9")    # ikincil bilgi
const CAUTION := Color("E4B76F")
const CRITICAL := Color("E16B6B")
const SURFACE := Color("101B24")
const OUTLINE := Color(0.0, 0.03, 0.05, 0.85)

const EDGE := 28                     # ekran kenar boşluğu
const VALUE_SIZE := 34               # ana sayılar
const TEXT_SIZE := 17                # normal HUD metni
const SMALL_SIZE := 13               # ikincil metin
const PANEL_ALPHA := 0.35


static func px(value: float) -> int:
	return UiTokens.px(value)


## Konturlu HUD yazısı. size: 1080p referans punto.
static func label(text := "", size := TEXT_SIZE, color := PRIMARY) -> Label:
	var item := Label.new()
	item.text = text
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size", px(size))
	item.add_theme_color_override("font_color", color)
	item.add_theme_color_override("font_outline_color", OUTLINE)
	item.add_theme_constant_override("outline_size", maxi(2, px(5)))
	return item


## Yerel kontrast için çok saydam, ince kenarlı zemin.
static func panel_box(alpha := PANEL_ALPHA, border := true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(SURFACE, alpha)
	if border:
		box.border_color = Color(PRIMARY, 0.18)
		box.set_border_width_all(1)
	box.set_corner_radius_all(px(6))
	box.content_margin_left = px(12)
	box.content_margin_right = px(12)
	box.content_margin_top = px(8)
	box.content_margin_bottom = px(8)
	return box


## Kenarlara bağlanan yerleşim kutusu (anchor: Control.LayoutPreset).
static func anchored(preset: int) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	for side in ["left", "right", "top", "bottom"]:
		box.add_theme_constant_override("margin_" + side, px(EDGE))
	return box


## Küçük HUD düğmesi (zaman hızı, mühimmat, yükseklik): ince çerçeve, seçiliyken dolu.
static func style_button(button: Button, color := PRIMARY) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", px(SMALL_SIZE + 2))
	button.custom_minimum_size.y = px(34)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(px(5))
		box.content_margin_left = px(10)
		box.content_margin_right = px(10)
		box.content_margin_top = px(3)
		box.content_margin_bottom = px(3)
		box.set_border_width_all(1)
		var on := state.begins_with("pressed") or state == "hover_pressed"
		box.bg_color = Color(color, 0.28) if on else Color(SURFACE, 0.55 if state == "hover" else 0.4)
		box.border_color = Color(color, 0.9 if on else (0.5 if state == "hover" else 0.25))
		if state == "disabled":
			box.border_color = Color(SECONDARY, 0.15)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", SECONDARY)
	button.add_theme_color_override("font_hover_color", PRIMARY)
	button.add_theme_color_override("font_pressed_color", PRIMARY)
	button.add_theme_color_override("font_hover_pressed_color", PRIMARY)
	button.add_theme_color_override("font_disabled_color", Color(SECONDARY, 0.4))
	button.add_theme_color_override("font_outline_color", OUTLINE)
	button.add_theme_constant_override("outline_size", maxi(1, px(3)))
