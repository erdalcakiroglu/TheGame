extends RefCounted
## Yeni HUD görsel değerleri (UI/UX v2.0 §4). Göstergeler dünyanın üzerinde durur: arka plan çok saydam,
## yazılar ince koyu kontur ile parlak gökyüzünde de okunur. Ölçüler 1080p referanstır (UiTokens.px).
## Ana HUD rengi oyuncu ayarıdır (dört tema); `primary` seçili temanın rengidir. Uyarı renkleri sabittir.
##
## HUD 2.0 renk rolleri (KURALLAR §184): `primary` ana veri (hız, irtifa, görev, süre); SECONDARY birim ve alan
## adları; NORMAL olağan durum (gövde, enerji, uçuş modu); REFERENCE sabit işaretçiler (yön ve ölçek okları, görev
## vurgusu); CRITICAL kritik durum; TRACK boş çubuk. Yazı tipi tek yerden gelir (`UiFonts`, `title_font`).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiFonts := preload("res://scripts/ui/kit/ui_fonts.gd")
const Texts := preload("res://scripts/core/texts.gd")

## Renk ve ölçüler `data/ui_theme.json` › `hud` bölümünden okunur (KURALLAR §145); buradakiler yedektir.
static var PRIMARY := Color("FFFFFF")      # varsayılan HUD rengi (beyaz tema)
static var SECONDARY := Color("BDD2E0")    # ikincil bilgi
static var CAUTION := Color("E4B76F")
static var CRITICAL := Color("FF9384")
static var SURFACE := Color("051728")
static var NORMAL := Color("88E3DA")       # olağan durum: gövde, enerji, uçuş modu
static var REFERENCE := Color("FFC477")    # sabit işaretçiler ve görev vurgusu
static var TRACK := Color("456175")        # boş gösterge çubuğu
static var ALERT := Color("201E29")        # kritik uyarı bandının zemini
static var OUTLINE := Color(0.0, 0.03, 0.05, 0.85)

## Renk temaları (§4): askerî yeşil, buz mavisi, kehribar, beyaz.
static var COLORS := {"green": Color("9DECC8"), "ice": Color("7EDCF9"), "amber": Color("F3C477"), "white": Color("FFFFFF")}
const COLOR_IDS := ["green", "ice", "amber", "white"]
## Tab ile dönen modlar; "cinematic" (B) bunların dışında geçici bir durumdur, kaydedilmez (§6).
## Ayar yoksa kullanılan değerler (görev HUD'u ve Ayarlar ekranı aynı değerleri okur).
const DEFAULT_MODE_ID := "standard"
const DEFAULT_COLOR_ID := "white"   # `ui_theme.json › hud.default_theme` ile aynı olmalı (test_modern_hud denetler)
const DEFAULT_SCALE := 100
const DEFAULT_MINIMAP_ID := "normal"
const DEFAULT_SENSOR_ID := "auto"
const MODES := ["minimal", "standard", "detailed"]
const SCALES := [75, 100, 125, 150]   # yüzde (§4: %75–150)
## Mini harita (§5.6): kapalı, normal, büyük; değer radarın yarıçapı (tuval birimi). N kapat/aç.
const MINIMAP_IDS := ["off", "normal", "large"]
const SENSOR_IDS := ["off", "auto", "camera", "thermal"]   # hedef görüntüsü penceresi
## Yardımcı çizgiler (menzil yayları, sensör ve kamera alanı): kapalı / açık ve opaklık yüzdesi (KURALLAR §186).
const GUIDE_IDS := ["off", "on"]
const DEFAULT_GUIDES_ID := "off"
const GUIDE_ALPHAS := [40, 70, 100]
const DEFAULT_GUIDE_ALPHA := 100
const COMPACT_BUTTON := Vector2(30, 22)   # dar sütun düğmesi (1080p referans)
const MINIMAP_RADIUS := {"normal": 92.0, "large": 124.0}

static var EDGE := 28                     # ekran kenar boşluğu
static var VALUE_SIZE := 40               # ana sayılar
static var TEXT_SIZE := 19                # normal HUD metni
static var SMALL_SIZE := 16               # ikincil metin
static var PANEL_ALPHA := 0.84
static var TITLE_SPACING := 2             # başlık yazılarında harf aralığı (1080p referans piksel)
static var SHADE_ALPHA := 0.72            # üst ve alt kenar karartması (parlak gökyüzünde okunurluk)
static var SHADE_TOP := 150
static var SHADE_BOTTOM := 220
static var _title_font: Font
static var TAPE_ALPHA := 0.36             # hız, irtifa ve yön şeridinin zemini
static var MIN_TEXT_PIXELS := 11.0        # küçük yazının ekrandaki en küçük boyu (gerçek piksel); ölçek bunun altına indirmez
const DEFAULT := Color(0, 0, 0, 0)   # renk parametresi verilmezse seçili ana renk

static var primary := PRIMARY


static func _static_init() -> void:
	var data: Dictionary = UiTokens.read_theme().get("hud", {})
	var colors: Dictionary = data.get("colors", {})
	PRIMARY = _color(data.get("themes", {}).get(str(data.get("default_theme", DEFAULT_COLOR_ID))), PRIMARY)
	NORMAL = _color(colors.get("normal"), NORMAL)
	REFERENCE = _color(colors.get("reference"), REFERENCE)
	TRACK = _color(colors.get("track"), TRACK)
	ALERT = _color(colors.get("alert"), ALERT)
	TITLE_SPACING = int(data.get("title_spacing", TITLE_SPACING))
	var shade: Dictionary = data.get("shade", {})
	SHADE_ALPHA = float(shade.get("alpha", SHADE_ALPHA))
	SHADE_TOP = int(shade.get("top", SHADE_TOP))
	SHADE_BOTTOM = int(shade.get("bottom", SHADE_BOTTOM))
	SECONDARY = _color(colors.get("secondary"), SECONDARY)
	CAUTION = _color(colors.get("caution"), CAUTION)
	CRITICAL = _color(colors.get("critical"), CRITICAL)
	SURFACE = _color(colors.get("surface"), SURFACE)
	for id: String in COLOR_IDS:
		COLORS[id] = _color(data.get("themes", {}).get(id), COLORS[id])
	EDGE = int(data.get("edge", EDGE))
	VALUE_SIZE = int(data.get("value_size", VALUE_SIZE))
	TEXT_SIZE = int(data.get("text_size", TEXT_SIZE))
	SMALL_SIZE = int(data.get("small_size", SMALL_SIZE))
	PANEL_ALPHA = float(data.get("panel_alpha", PANEL_ALPHA))
	TAPE_ALPHA = float(data.get("tape_alpha", TAPE_ALPHA))
	MIN_TEXT_PIXELS = float(data.get("min_text_pixels", MIN_TEXT_PIXELS))
	primary = PRIMARY


static func _color(value: Variant, fallback: Color) -> Color:
	return Color(value) if value is String and Color.html_is_valid(value) else fallback


static func px(value: float) -> int:
	return UiTokens.px(value)


static func color_of(id: String) -> Color:
	return COLORS.get(id, PRIMARY)


## Başlık yazı tipi: arayüzün yazı tipi, harf aralığı açılmış (görev adı, uçuş modu, alan adları).
static func title_font() -> Font:
	if _title_font == null:
		var font := FontVariation.new()
		font.base_font = UiFonts.regular()
		font.spacing_glyph = px(TITLE_SPACING)
		_title_font = font
	return _title_font


## Büyük harfli başlık metni; Türkçede i → İ, ı → I.
static func upper(text: String) -> String:
	if Texts.current() == "tr":
		text = text.replace("i", "İ").replace("ı", "I")
	return text.to_upper()


## Baş harfler ("Çok alçak" → "ÇA"); dar düğmelerde tam ad yerine yazılır, tam ad ipucunda kalır.
static func initials(text: String) -> String:
	var result := ""
	for word in text.split(" ", false):
		result += upper(word.substr(0, 1))
	return result


## Harf aralığı açık başlık yazısı.
static func title(text := "", size := TEXT_SIZE, color := DEFAULT) -> Label:
	var item := label(text, size, color)
	item.add_theme_font_override("font", title_font())
	return item


## Konturlu HUD yazısı. size: 1080p referans punto. Renk verilmezse ana renk (tema değişince yenilenir).
static func label(text := "", size := TEXT_SIZE, color := DEFAULT) -> Label:
	var item := Label.new()
	item.text = text
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size", px(size))
	item.add_theme_color_override("font_color", primary if color == DEFAULT else color)
	item.add_theme_color_override("font_outline_color", OUTLINE)
	item.add_theme_constant_override("outline_size", maxi(2, px(3)))
	return item


## Yerel kontrast için çok saydam, ince kenarlı zemin.
static func panel_box(alpha := -1.0, border := true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(SURFACE, PANEL_ALPHA if alpha < 0.0 else alpha)
	if border:
		box.border_color = Color(primary, 0.18)
		box.set_border_width_all(1)
	box.set_corner_radius_all(px(6))
	box.content_margin_left = px(8)
	box.content_margin_right = px(8)
	box.content_margin_top = px(3)
	box.content_margin_bottom = px(3)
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
## Renk verilmezse ana renk kullanılır ve tema değişince `recolor` ile yenilenir.
static func style_button(button: Button, color := DEFAULT) -> void:
	button.set_meta(&"hud_button", color)
	var tint := primary if color == DEFAULT else color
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
		box.bg_color = Color(tint, 0.28) if on else Color(SURFACE, 0.55 if state == "hover" else 0.4)
		box.border_color = Color(tint, 0.9 if on else (0.5 if state == "hover" else 0.25))
		if state == "disabled":
			box.border_color = Color(SECONDARY, 0.15)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", SECONDARY)
	button.add_theme_color_override("font_hover_color", tint)
	button.add_theme_color_override("font_pressed_color", tint)
	button.add_theme_color_override("font_hover_pressed_color", tint)
	button.add_theme_color_override("font_disabled_color", Color(SECONDARY, 0.4))
	button.add_theme_color_override("font_outline_color", OUTLINE)
	button.add_theme_constant_override("outline_size", maxi(1, px(3)))
	if button.has_meta(&"hud_compact"):   # dar sütun düğmesi (yükseklik kademeleri)
		button.add_theme_font_size_override("font_size", px(SMALL_SIZE - 3))
		button.custom_minimum_size = Vector2(px(COMPACT_BUTTON.x), px(COMPACT_BUTTON.y))
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var box := button.get_theme_stylebox(state) as StyleBoxFlat
			box.content_margin_left = px(4)
			box.content_margin_right = px(4)
			box.content_margin_top = 0
			box.content_margin_bottom = 0


## Ana rengi değiştirir; kökün altındaki ana renkli yazı, düğme, çerçeve ve şeritler yenilenir.
static func recolor(root: Node, new_color: Color) -> void:
	var old := primary
	primary = new_color
	if old != new_color:
		_recolor_node(root, old)


static func _recolor_node(node: Node, old: Color) -> void:
	if node is Button and node.has_meta(&"hud_button"):
		if node.get_meta(&"hud_button") == DEFAULT:
			style_button(node as Button)
	elif node is Label:
		var item := node as Label
		if item.has_theme_color_override("font_color") and item.get_theme_color("font_color") == old:
			item.add_theme_color_override("font_color", primary)
	elif node is PanelContainer and (node as Control).has_theme_stylebox_override("panel"):
		var box := (node as Control).get_theme_stylebox("panel") as StyleBoxFlat
		if box != null and box.border_width_left > 0 and Color(box.border_color, 1.0) == Color(old, 1.0):
			box.border_color = Color(primary, box.border_color.a)
	if node.has_meta(&"hud_tape"):
		node.set("color", primary)
		(node as CanvasItem).queue_redraw()
	for child in node.get_children():
		_recolor_node(child, old)
