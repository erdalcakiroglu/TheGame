extends RefCounted
## Arayüz fontu: Consolas (kullanıcı kararı, 8 Aralık 2026). Consolas Microsoft lisanslıdır ve oyunla dağıtılamaz;
## bu yüzden dosya olarak eklenmez, Godot `SystemFont` ile kurulu sistemden okunur. Bulunamazsa sırayla
## yedek eşit genişlikli fontlar, en sonda Godot'nun gömülü varsayılan fontu kullanılır.

const FAMILIES := ["Consolas", "Cascadia Mono", "Cascadia Code", "Courier New", "monospace"]

static var _regular: Font
static var _bold: Font


static func regular() -> Font:
	if _regular == null:
		_regular = _make(400)
	return _regular


static func bold() -> Font:
	if _bold == null:
		_bold = _make(700)
	return _bold


## Gerçekte yüklenen font ailesi (rapor ve test için); sistem fontu yoksa boş.
static func loaded_family() -> String:
	var font := regular()
	return font.get_font_name() if font != null else ""


## Metindeki her karakteri font (veya yedekleri) çizebiliyor mu.
static func covers(text: String) -> bool:
	var font := regular()
	for i in text.length():
		var code := text.unicode_at(i)
		if code == 32:
			continue
		if not font.has_char(code):
			return false
	return true


static func _make(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FAMILIES)
	font.font_weight = weight
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.hinting = TextServer.HINTING_LIGHT
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	font.fallbacks = [ThemeDB.fallback_font]   # Consolas yoksa bile her karakter çizilir
	return font
