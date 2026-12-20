extends RefCounted
## Tasarım değerleri (UI/UX v2.0 §15). Yalnızca görünümdür; hiçbir oyun değeri veya kuralı içermez.
## Ölçüler belgedeki 1920×1080 referansıyla yazılır, `px()` ile 1280×720 taban görüntüye ölçeklenir
## (canvas_items germesi sayesinde 1080p ekranda belgedeki boyutta görünür).

const REF_SCALE := 720.0 / 1080.0

## Değerler `data/ui_theme.json` dosyasından okunur (KURALLAR §142); buradakiler dosya okunamazsa kullanılan yedektir.
const THEME_PATH := "res://data/ui_theme.json"

# Renkler (§15.1)
static var BG_BASE := Color("0B121B")
static var SURFACE_1 := Color("15232E")
static var SURFACE_2 := Color("192B36")
static var SURFACE_BORDER := Color("344854")
static var ACCENT := Color("69DCC2")
static var ACTION_FILL := Color("286E5E")
static var TEXT_PRIMARY := Color("E4EDF4")
static var TEXT_MUTED := Color("AFC2CF")
static var WARNING := Color("E4B76F")
static var DANGER := Color("E16B6B")
static var INFO := Color("7EBCE3")

# Yazı boyutları, 1080p referans (§15.2)
static var FONT_LOGO := 60
static var FONT_SCREEN_TITLE := 36
static var FONT_PANEL_TITLE := 24
static var FONT_BODY := 19
static var FONT_SMALL := 16
static var FONT_KPI := 38

# Ölçüler, 1080p referans
static var SPACE_XS := 4
static var SPACE_S := 8
static var SPACE_M := 12
static var SPACE_L := 16
static var SPACE_XL := 24
static var SPACE_XXL := 32
static var RADIUS := 8
static var BUTTON_HEIGHT := 48
static var ICON := 22
static var SCREEN_EDGE := 28
static var TOP_BAR := 72
static var NAV_WIDTH := 240
static var NAV_COMPACT := 76
static var ACTION_BAR := 72
## Taban görüntü genişliği bunun altına inerse (ör. %150 arayüz ölçeği) sol menü ikonlu dar biçime geçer.
static var COMPACT_WIDTH := 1100.0

# Hareket (§25): saniye
static var HOVER_SECONDS := 0.12
static var PANEL_SECONDS := 0.2

## Yazı tipi dosyaları (`ui_fonts.gd` okur).
static var FONT_REGULAR := "res://assets/fonts/Inter-Regular.ttf"
static var FONT_BOLD := "res://assets/fonts/Inter-Bold.ttf"
static var TABULAR_NUMBERS := true


static func _static_init() -> void:
	var data := read_theme()
	for key: String in data.get("colors", {}):
		var value: Variant = data.colors[key]
		if value is String and Color.html_is_valid(value):
			_apply(key.to_upper(), Color(value))
	for group: Array in [["font_size", "FONT_"], ["space", "SPACE_"], ["size", ""], ["motion", ""]]:
		for key: String in data.get(group[0], {}):
			var value: Variant = data[group[0]][key]
			if value is float and value >= 0.0:
				_apply(str(group[1]) + key.to_upper(), value)
	var font: Dictionary = data.get("font", {})
	FONT_REGULAR = str(font.get("regular", FONT_REGULAR))
	FONT_BOLD = str(font.get("bold", FONT_BOLD))
	TABULAR_NUMBERS = bool(font.get("tabular_numbers", TABULAR_NUMBERS))


static func read_theme() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(THEME_PATH))
	return parsed if parsed is Dictionary else {}


## Yalnız burada tanımlı adlar değişir; dosyadaki bilinmeyen anahtar yok sayılır.
static func _apply(name: String, value: Variant) -> void:
	var script: GDScript = load("res://scripts/ui/kit/ui_tokens.gd")
	var current: Variant = script.get(name)
	if current != null:
		script.set(name, int(value) if current is int else value)



## 1080p referans pikseli taban görüntü pikseline çevirir.
static func px(reference: float) -> int:
	return maxi(1, roundi(reference * REF_SCALE))


## WCAG kontrast oranı (1..21). Saydam renkler zemine karışmış kabul edilmez; düz renk verin.
static func contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var channels := [c.r, c.g, c.b]
	var linear: Array[float] = []
	for v: float in channels:
		linear.append(v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
