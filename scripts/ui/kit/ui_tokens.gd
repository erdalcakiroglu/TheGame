extends RefCounted
## Tasarım değerleri (UI/UX v2.0 §15). Yalnızca görünümdür; hiçbir oyun değeri veya kuralı içermez.
## Ölçüler belgedeki 1920×1080 referansıyla yazılır, `px()` ile 1280×720 taban görüntüye ölçeklenir
## (canvas_items germesi sayesinde 1080p ekranda belgedeki boyutta görünür).

const REF_SCALE := 720.0 / 1080.0

# Renkler (§15.1)
const BG_BASE := Color("0B121B")
const SURFACE_1 := Color("15232E")
const SURFACE_2 := Color("192B36")
const SURFACE_BORDER := Color("344854")
const ACCENT := Color("69DCC2")
const ACTION_FILL := Color("286E5E")
const TEXT_PRIMARY := Color("E4EDF4")
const TEXT_MUTED := Color("9CB1BF")
const WARNING := Color("E4B76F")
const DANGER := Color("E16B6B")
const INFO := Color("7EBCE3")

# Yazı boyutları, 1080p referans (§15.2)
const FONT_LOGO := 60
const FONT_SCREEN_TITLE := 36
const FONT_PANEL_TITLE := 24
const FONT_BODY := 18
const FONT_SMALL := 15
const FONT_KPI := 38

# Ölçüler, 1080p referans
const SPACE_XS := 4
const SPACE_S := 8
const SPACE_M := 12
const SPACE_L := 16
const SPACE_XL := 24
const SPACE_XXL := 32
const RADIUS := 8
const BUTTON_HEIGHT := 48
const ICON := 22
const SCREEN_EDGE := 28
const TOP_BAR := 72
const NAV_WIDTH := 240
const NAV_COMPACT := 76
const ACTION_BAR := 72
## Taban görüntü genişliği bunun altına inerse (ör. %150 arayüz ölçeği) sol menü ikonlu dar biçime geçer.
const COMPACT_WIDTH := 1100.0

# Hareket (§25): saniye
const HOVER_SECONDS := 0.12
const PANEL_SECONDS := 0.2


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
