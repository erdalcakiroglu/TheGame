extends RefCounted
## Yeni arayüz teması (UI/UX v2.0 §15). Eski `ui_theme.gd` gibi Godot'nun global temasına İŞLENMEZ:
## yalnızca yeni ekranların kök düğümüne `theme` olarak verilir, böylece eski ekranlar değişmeden kalır.
## Tür adları "Kit" ile başlar (ör. `KitPrimary`); bileşenler `theme_type_variation` ile bunları seçer.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiFonts := preload("res://scripts/ui/kit/ui_fonts.gd")

const BUTTON_TYPES := ["KitPrimary", "KitSecondary", "KitIcon", "KitNav", "KitMenuItem", "KitLink"]

static var _theme: Theme


## Paylaşılan tema (bir kez kurulur).
static func get_theme() -> Theme:
	if _theme == null:
		_theme = build()
	return _theme


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = UiFonts.regular()
	t.default_font_size = UiTokens.px(UiTokens.FONT_BODY)

	# Yazılar
	t.set_color("font_color", "Label", UiTokens.TEXT_PRIMARY)
	_label(t, "KitLogo", UiFonts.bold(), UiTokens.px(UiTokens.FONT_LOGO), UiTokens.TEXT_PRIMARY)
	_label(t, "KitScreenTitle", UiFonts.bold(), UiTokens.px(UiTokens.FONT_SCREEN_TITLE), UiTokens.TEXT_PRIMARY)
	_label(t, "KitPanelTitle", UiFonts.bold(), UiTokens.px(UiTokens.FONT_PANEL_TITLE), UiTokens.TEXT_PRIMARY)
	_label(t, "KitBody", UiFonts.regular(), UiTokens.px(UiTokens.FONT_BODY), UiTokens.TEXT_PRIMARY)
	_label(t, "KitMuted", UiFonts.regular(), UiTokens.px(UiTokens.FONT_SMALL), UiTokens.TEXT_MUTED)
	_label(t, "KitCaption", UiFonts.bold(), UiTokens.px(UiTokens.FONT_SMALL), UiTokens.TEXT_MUTED)
	_label(t, "KitKPI", UiFonts.bold(), UiTokens.px(UiTokens.FONT_KPI), UiTokens.TEXT_PRIMARY)
	_label(t, "KitAccent", UiFonts.bold(), UiTokens.px(UiTokens.FONT_BODY), UiTokens.ACCENT)

	# Yüzeyler
	t.set_stylebox("panel", "PanelContainer", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))
	_panel(t, "KitSurface", _box(UiTokens.SURFACE_1, Color(0, 0, 0, 0), 0, UiTokens.px(UiTokens.SPACE_L)))
	_panel(t, "KitSurface2", _box(UiTokens.SURFACE_2, Color(0, 0, 0, 0), 0, UiTokens.px(UiTokens.SPACE_L)))
	_panel(t, "KitCard", _box(UiTokens.SURFACE_1, UiTokens.SURFACE_BORDER, 1, UiTokens.px(UiTokens.SPACE_M)))
	_panel(t, "KitCardHover", _box(UiTokens.SURFACE_2, UiTokens.TEXT_MUTED.darkened(0.25), 1, UiTokens.px(UiTokens.SPACE_M)))
	_panel(t, "KitCardSelected", _box(UiTokens.SURFACE_2, UiTokens.ACCENT, 2, UiTokens.px(UiTokens.SPACE_M)))
	_panel(t, "KitCardDisabled", _box(UiTokens.SURFACE_1.darkened(0.25), UiTokens.SURFACE_BORDER.darkened(0.3), 1, UiTokens.px(UiTokens.SPACE_M)))
	var top := _box(UiTokens.SURFACE_1, UiTokens.SURFACE_BORDER, 0, UiTokens.px(UiTokens.SPACE_L), 0)
	top.border_width_bottom = 1
	_vertical(top, UiTokens.px(UiTokens.SPACE_S))
	_panel(t, "KitTopBar", top)
	var nav := _box(UiTokens.SURFACE_1.darkened(0.15), UiTokens.SURFACE_BORDER, 0, UiTokens.px(UiTokens.SPACE_M), 0)
	nav.border_width_right = 1
	_panel(t, "KitNavRail", nav)
	var bar := _box(UiTokens.SURFACE_1, UiTokens.SURFACE_BORDER, 0, UiTokens.px(UiTokens.SPACE_L), 0)
	bar.border_width_top = 1
	_vertical(bar, UiTokens.px(UiTokens.SPACE_S))
	_panel(t, "KitActionBar", bar)
	_panel(t, "KitToast", _box(UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, 1, UiTokens.px(UiTokens.SPACE_M)))

	# Düğmeler: normal, hover, focus, pressed (seçili), disabled
	var m := UiTokens.px(UiTokens.SPACE_M)
	var m_wide := UiTokens.px(UiTokens.SPACE_XL)
	_button(t, "KitPrimary", UiTokens.ACTION_FILL, UiTokens.ACCENT, UiTokens.ACTION_FILL.lightened(0.15),
		UiTokens.ACTION_FILL.darkened(0.25), m_wide, UiTokens.TEXT_PRIMARY, Color.WHITE)
	_button(t, "KitSecondary", UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, UiTokens.SURFACE_2.lightened(0.08),
		UiTokens.ACTION_FILL.darkened(0.2), m_wide, UiTokens.TEXT_PRIMARY, UiTokens.ACCENT)
	_button(t, "KitIcon", UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, UiTokens.SURFACE_2.lightened(0.08),
		UiTokens.ACTION_FILL.darkened(0.2), m, UiTokens.TEXT_PRIMARY, UiTokens.ACCENT)
	# Sol menü: düz; seçili satırda solda vurgu çizgisi
	var nav_normal := _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, m)
	var nav_hover := _box(UiTokens.SURFACE_2, Color(0, 0, 0, 0), 0, m)
	var nav_pressed := _box(UiTokens.SURFACE_2, UiTokens.ACCENT, 0, m)
	nav_pressed.border_width_left = 3
	t.set_type_variation("KitNav", "Button")
	t.set_stylebox("normal", "KitNav", nav_normal)
	t.set_stylebox("hover", "KitNav", nav_hover)
	t.set_stylebox("pressed", "KitNav", nav_pressed)
	t.set_stylebox("hover_pressed", "KitNav", nav_pressed)
	t.set_stylebox("disabled", "KitNav", nav_normal)
	t.set_stylebox("focus", "KitNav", _focus())
	_button_colors(t, "KitNav", UiTokens.TEXT_MUTED, UiTokens.ACCENT)
	t.set_constant("h_separation", "KitNav", UiTokens.px(UiTokens.SPACE_M))
	t.set_constant("icon_max_width", "KitNav", UiTokens.px(UiTokens.ICON))

	# Ana menü satırı (§17): çerçevesiz; üzerine gelince/odakta yarı saydam zemin, solda vurgu çizgisi, vurgu rengi metin.
	var item_normal := _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, UiTokens.px(UiTokens.SPACE_L))
	var item_active := _box(Color(UiTokens.SURFACE_2, 0.85), UiTokens.ACCENT, 0, UiTokens.px(UiTokens.SPACE_L))
	item_active.border_width_left = 3
	t.set_type_variation("KitMenuItem", "Button")
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "KitMenuItem", item_normal)
	for state in ["hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(state, "KitMenuItem", item_active)
	t.set_color("font_color", "KitMenuItem", UiTokens.TEXT_PRIMARY)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "KitMenuItem", UiTokens.ACCENT)
	t.set_color("font_disabled_color", "KitMenuItem", UiTokens.TEXT_MUTED.darkened(0.3))
	t.set_color("icon_normal_color", "KitMenuItem", Color(0, 0, 0, 0))   # ok işareti yalnız etkin satırda
	for state in ["icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(state, "KitMenuItem", UiTokens.ACCENT)
	t.set_font("font", "KitMenuItem", UiFonts.bold())
	t.set_font_size("font_size", "KitMenuItem", UiTokens.px(UiTokens.FONT_BODY))
	t.set_constant("icon_max_width", "KitMenuItem", UiTokens.px(UiTokens.ICON))
	# Metin bağlantısı ("Tüm filoyu gör ›"): zeminsiz, vurgu renginde
	var link := _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, UiTokens.px(UiTokens.SPACE_XS))
	var link_hover := _box(Color(UiTokens.SURFACE_2, 0.9), Color(0, 0, 0, 0), 0, UiTokens.px(UiTokens.SPACE_XS))
	t.set_type_variation("KitLink", "Button")
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "KitLink", link)
	for state in ["hover", "pressed", "hover_pressed"]:
		t.set_stylebox(state, "KitLink", link_hover)
	t.set_stylebox("focus", "KitLink", _focus())
	_button_colors(t, "KitLink", UiTokens.ACCENT, UiTokens.TEXT_PRIMARY)
	t.set_font_size("font_size", "KitLink", UiTokens.px(UiTokens.FONT_SMALL))
	t.set_constant("icon_max_width", "KitLink", UiTokens.px(16))
	t.set_constant("h_separation", "KitLink", UiTokens.px(UiTokens.SPACE_XS))
	# Tam ekran üstü katman paneli (ayarlar, kontroller)
	_panel(t, "KitOverlay", _box(UiTokens.SURFACE_1, UiTokens.SURFACE_BORDER, 1, UiTokens.px(UiTokens.SPACE_XL)))

	# Kaydırıcı: ince iz, vurgu dolgu, yuvarlak tutamak
	var track := _box(UiTokens.SURFACE_2, Color(0, 0, 0, 0), 0, 0)
	track.content_margin_top = UiTokens.px(3)
	track.content_margin_bottom = UiTokens.px(3)
	var filled := _box(UiTokens.ACCENT, Color(0, 0, 0, 0), 0, 0)
	filled.content_margin_top = UiTokens.px(3)
	filled.content_margin_bottom = UiTokens.px(3)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _dot(UiTokens.px(18), UiTokens.TEXT_PRIMARY))
	t.set_icon("grabber_highlight", "HSlider", _dot(UiTokens.px(18), UiTokens.ACCENT))
	t.set_icon("grabber_disabled", "HSlider", _dot(UiTokens.px(18), UiTokens.TEXT_MUTED))
	t.set_stylebox("focus", "HSlider", _focus())

	# Diğer kontroller
	t.set_stylebox("normal", "Button", _box(UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, 1, m))
	t.set_stylebox("hover", "Button", _box(UiTokens.SURFACE_2.lightened(0.08), UiTokens.TEXT_MUTED, 1, m))
	t.set_stylebox("pressed", "Button", _box(UiTokens.ACTION_FILL.darkened(0.2), UiTokens.ACCENT, 1, m))
	t.set_stylebox("disabled", "Button", _box(UiTokens.SURFACE_1, UiTokens.SURFACE_BORDER.darkened(0.3), 1, m))
	t.set_stylebox("focus", "Button", _focus())
	_button_colors(t, "Button", UiTokens.TEXT_PRIMARY, UiTokens.ACCENT)
	t.set_stylebox("background", "ProgressBar", _box(UiTokens.SURFACE_2, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(UiTokens.ACCENT, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("panel", "TooltipPanel", _box(UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, 1, UiTokens.px(UiTokens.SPACE_S)))
	t.set_color("font_color", "TooltipLabel", UiTokens.TEXT_PRIMARY)
	t.set_stylebox("panel", "PopupMenu", _box(UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, 1, UiTokens.px(UiTokens.SPACE_S)))
	t.set_color("font_color", "PopupMenu", UiTokens.TEXT_PRIMARY)
	t.set_color("color", "HSeparator", UiTokens.SURFACE_BORDER)
	var line := StyleBoxLine.new()
	line.color = UiTokens.SURFACE_BORDER
	t.set_stylebox("separator", "HSeparator", line)
	var grabber := _box(UiTokens.SURFACE_BORDER, Color(0, 0, 0, 0), 0, 0)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", _box(UiTokens.TEXT_MUTED, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("grabber", "HScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "HScrollBar", _box(UiTokens.TEXT_MUTED, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("scroll", "HScrollBar", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))
	# Açılır pencereler
	t.set_stylebox("panel", "AcceptDialog", _box(UiTokens.SURFACE_1, Color(0, 0, 0, 0), 0, UiTokens.px(UiTokens.SPACE_L)))
	# AcceptDialog düğme boyutunu bu sabitlerden yeniden yazar (düğmedeki custom_minimum_size yetmez).
	t.set_constant("buttons_min_width", "AcceptDialog", UiTokens.px(160))
	t.set_constant("buttons_min_height", "AcceptDialog", UiTokens.px(UiTokens.BUTTON_HEIGHT))
	t.set_constant("buttons_separation", "AcceptDialog", UiTokens.px(UiTokens.SPACE_L))
	var border := _box(UiTokens.SURFACE_2, UiTokens.SURFACE_BORDER, 1, 0)
	border.expand_margin_top = float(UiTokens.px(44))
	border.expand_margin_left = 2.0
	border.expand_margin_right = 2.0
	border.expand_margin_bottom = 2.0
	t.set_stylebox("embedded_border", "Window", border)
	t.set_stylebox("embedded_unfocused_border", "Window", border)
	t.set_color("title_color", "Window", UiTokens.TEXT_PRIMARY)
	t.set_font("title_font", "Window", UiFonts.bold())
	t.set_font_size("title_font_size", "Window", UiTokens.px(UiTokens.FONT_PANEL_TITLE))
	return t


static func _label(t: Theme, type: String, font: Font, size: int, color: Color) -> void:
	t.set_type_variation(type, "Label")
	t.set_font("font", type, font)
	t.set_font_size("font_size", type, size)
	t.set_color("font_color", type, color)


static func _panel(t: Theme, type: String, box: StyleBoxFlat) -> void:
	t.set_type_variation(type, "PanelContainer")
	t.set_stylebox("panel", type, box)


static func _button(t: Theme, type: String, fill: Color, border: Color, hover: Color, pressed: Color, margin: int,
		font: Color, pressed_font: Color) -> void:
	t.set_type_variation(type, "Button")
	# Yükseklik BUTTON_HEIGHT en küçük boyutundan gelir; dikey iç boşluk yalnız taşmayı önler.
	var vertical := UiTokens.px(UiTokens.SPACE_XS)
	t.set_stylebox("normal", type, _vertical(_box(fill, border, 1, margin), vertical))
	t.set_stylebox("hover", type, _vertical(_box(hover, border.lightened(0.2), 1, margin), vertical))
	var down := _vertical(_box(pressed, UiTokens.ACCENT, 2, margin), vertical)
	t.set_stylebox("pressed", type, down)
	t.set_stylebox("hover_pressed", type, down)
	t.set_stylebox("disabled", type, _vertical(_box(UiTokens.SURFACE_1, UiTokens.SURFACE_BORDER.darkened(0.3), 1, margin), vertical))
	t.set_stylebox("focus", type, _focus())
	_button_colors(t, type, font, pressed_font)
	t.set_font("font", type, UiFonts.bold())
	t.set_constant("h_separation", type, UiTokens.px(UiTokens.SPACE_S))
	t.set_constant("icon_max_width", type, UiTokens.px(UiTokens.ICON))


static func _button_colors(t: Theme, type: String, font: Color, pressed_font: Color) -> void:
	t.set_color("font_color", type, font)
	t.set_color("font_hover_color", type, UiTokens.TEXT_PRIMARY.lightened(0.3))
	t.set_color("font_focus_color", type, font)
	t.set_color("font_pressed_color", type, pressed_font)
	t.set_color("font_hover_pressed_color", type, pressed_font)
	t.set_color("font_disabled_color", type, UiTokens.TEXT_MUTED.darkened(0.35))
	t.set_color("icon_normal_color", type, font)
	t.set_color("icon_hover_color", type, UiTokens.TEXT_PRIMARY)
	t.set_color("icon_focus_color", type, font)
	t.set_color("icon_pressed_color", type, pressed_font)
	t.set_color("icon_hover_pressed_color", type, pressed_font)
	t.set_color("icon_disabled_color", type, UiTokens.TEXT_MUTED.darkened(0.35))


## Klavye odağı: içi boş, 2 px vurgu çerçevesi (yalnız renk değil, belirgin çizgi).
static func _focus() -> StyleBoxFlat:
	var box := _box(Color(0, 0, 0, 0), UiTokens.ACCENT.lightened(0.25), 2, 0)
	box.draw_center = false
	box.expand_margin_left = 2.0
	box.expand_margin_right = 2.0
	box.expand_margin_top = 2.0
	box.expand_margin_bottom = 2.0
	return box


## Kenarı yumuşatılmış dolu daire (kaydırıcı tutamağı).
static func _dot(diameter: int, color: Color) -> Texture2D:
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var radius := diameter / 2.0
	for y in diameter:
		for x in diameter:
			var distance := Vector2(x + 0.5 - radius, y + 0.5 - radius).length()
			image.set_pixel(x, y, Color(color, clampf(radius - distance, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func _vertical(box: StyleBoxFlat, margin: int) -> StyleBoxFlat:
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	return box


static func _box(fill: Color, border: Color, border_width: int, margin: int, radius := -1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS) if radius < 0 else radius)
	box.set_content_margin_all(margin)
	box.anti_aliasing = true
	return box
