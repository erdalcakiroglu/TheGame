extends RefCounted
## Oyun metinleri: game_settings.json içindeki `locale` değerine göre data/locales/<locale>.json okunur.
## Kullanım: Texts.t("anahtar", [argümanlar]). Eksik anahtar "[anahtar]" olarak görünür (sessizce gizlenmez).

static var _table: Dictionary = {}
static var _loaded_locale := ""


## Dil dosyasını yükler. Başarısızsa hata mesajı döner, başarılıysa boş string.
static func load_locale(locale: String) -> String:
	if _loaded_locale == locale and not _table.is_empty():
		return ""
	var path := "res://data/locales/%s.json" % locale
	if not FileAccess.file_exists(path):
		return "Dil dosyası bulunamadı: %s" % path
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return "Dil dosyası geçersiz JSON: %s" % path
	_table = parsed
	_loaded_locale = locale
	return ""


## Yüklü dil (ör. "tr"); yüklenmemişse boş.
static func current() -> String:
	return _loaded_locale


## Metin olmayan değerler (ör. bilgi kartı satırları: [[başlık, değer], ...]); yoksa null.
static func value(key: String) -> Variant:
	return _table.get(key)


static func has_key(key: String) -> bool:
	return _table.has(key)


static func t(key: String, args: Array = []) -> String:
	if not _table.has(key):
		return "[%s]" % key
	var text: String = _table[key]
	return text % args if not args.is_empty() else text
