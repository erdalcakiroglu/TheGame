extends RefCounted
## Arayüz fontu: Inter (kullanıcı kararı, 20 Aralık 2026; SIL OFL, `assets/fonts/LICENSE.txt`). Dosya yolları ve
## eş genişlikli rakam seçimi `data/ui_theme.json` içindedir. Dosya yüklenemezse Godot'nun gömülü fontu kullanılır.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

static var _regular: Font
static var _bold: Font


static func regular() -> Font:
	if _regular == null:
		_regular = _make(UiTokens.FONT_REGULAR)
	return _regular


static func bold() -> Font:
	if _bold == null:
		_bold = _make(UiTokens.FONT_BOLD)
	return _bold


## Gerçekte yüklenen font ailesi (rapor ve test için).
static func loaded_family() -> String:
	var font := regular() as FontVariation
	return font.base_font.get_font_name() if font != null and font.base_font != null else ""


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


static func _make(path: String) -> Font:
	var font := FontVariation.new()
	var file := load(path) as Font if ResourceLoader.exists(path) else null
	font.base_font = file if file != null else ThemeDB.fallback_font
	font.fallbacks = [ThemeDB.fallback_font]   # dosyada olmayan karakter de çizilir
	if UiTokens.TABULAR_NUMBERS:   # sayaç ve tablolarda rakamlar kaymaz
		font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	return font
