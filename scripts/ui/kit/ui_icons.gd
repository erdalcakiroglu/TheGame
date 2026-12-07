extends RefCounted
## Arayüz ikonları: projeye özgü, kodla çizilmiş çizgi ikonlar (harici ikon paketi ve lisans yok).
## Her ikon 24×24 birimlik SVG yoludur; `texture()` istenen renk ve boyutta doku üretir ve önbelleğe alır.
## Dokular 2 kat çözünürlükte üretilir; düğmelerde `icon_max_width` ile asıl boyuta indirilir (keskin görünür).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const OVERSAMPLE := 2.0

const PATHS := {
	"overview": "M4 4h7v7H4z M13 4h7v7h-7z M4 13h7v7H4z M13 13h7v7h-7z",
	"hangar": "M3 20V10l9-6 9 6v10 M7 20v-6h10v6",
	"mission": "M12 3a9 9 0 1 0 0.01 0 M12 7a5 5 0 1 0 0.01 0 M12 11a1 1 0 1 0 0.01 0",
	"maintenance": "M14.5 6.5a4 4 0 0 0 5 5l-9 9a2 2 0 0 1-3-3l9-9a4 4 0 0 0-2-2z",
	"market": "M3 5h3l2 10h10l2-7H7 M9 19a1 1 0 1 0 0.01 0 M17 19a1 1 0 1 0 0.01 0",
	"supply": "M2 7h11v9H2z M13 10h4l3 3v3h-7 M6 19a2 2 0 1 0 0.01 0 M17 19a2 2 0 1 0 0.01 0",
	"history": "M12 3a9 9 0 1 0 0.01 0 M12 7v5l3 2",
	"stats": "M5 20V11 M12 20V5 M19 20v-7 M3 20h18",
	"settings": "M12 9a3 3 0 1 0 0.01 0 M12 2v3 M12 19v3 M2 12h3 M19 12h3 M4.9 4.9l2.1 2.1 M17 17l2.1 2.1 M4.9 19.1L7 17 M17 7l2.1-2.1",
	"back": "M15 5l-7 7 7 7",
	"forward": "M9 5l7 7-7 7",
	"next_day": "M4 12h13 M12 6l6 6-6 6 M20 5v14",
	"check": "M5 12l5 5 9-10",
	"close": "M6 6l12 12 M18 6L6 18",
	"plus": "M12 5v14 M5 12h14",
	"minus": "M5 12h14",
	"warning": "M12 3l10 18H2z M12 10v5 M12 18v0.5",
	"danger": "M12 3a9 9 0 1 0 0.01 0 M9 9l6 6 M15 9l-6 6",
	"info": "M12 3a9 9 0 1 0 0.01 0 M12 11v6 M12 7.5v0.5",
	"credits": "M12 3a9 9 0 1 0 0.01 0 M15 9h-4a2 2 0 0 0 0 4h2a2 2 0 0 1 0 4H9 M12 6v2 M12 17v1",
	"calendar": "M4 6h16v14H4z M4 10h16 M8 3v5 M16 3v5",
	"aircraft": "M12 2l1.5 7 7.5 3v2l-7.5-1.5-0.5 5.5 3 2v1.5l-4-1-4 1V20l3-2-0.5-5.5L3 14v-2l7.5-3z",
	"play": "M7 4l12 8-12 8z",
	"weather": "M7 18h10a4 4 0 0 0 0-8 6 6 0 0 0-11.5 1.5A3.3 3.3 0 0 0 7 18z",
	"menu": "M4 7h16 M4 12h16 M4 17h16",
}

static var _cache := {}


static func has_icon(icon_name: String) -> bool:
	return PATHS.has(icon_name)


## İkon dokusu; bilinmeyen adda null döner (çağıran ikonsuz devam eder).
static func texture(icon_name: String, color: Color = UiTokens.TEXT_PRIMARY, reference_size := float(UiTokens.ICON)) -> Texture2D:
	if not PATHS.has(icon_name):
		return null
	var size := UiTokens.px(reference_size)
	var key := "%s|%s|%d" % [icon_name, color.to_html(), size]
	if _cache.has(key):
		return _cache[key]
	var svg := ("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24'>"
		+ "<path d='%s' fill='none' stroke='#%s' stroke-opacity='%.3f' stroke-width='2' stroke-linecap='round' "
		+ "stroke-linejoin='round'/></svg>") % [PATHS[icon_name], color.to_html(false), color.a]
	var image := Image.new()
	if image.load_svg_from_string(svg, size * OVERSAMPLE / 24.0) != OK:
		return null
	var tex := ImageTexture.create_from_image(image)
	_cache[key] = tex
	return tex
