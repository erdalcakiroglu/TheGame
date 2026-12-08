extends RefCounted
## Oyun metinleri: game_settings.json içindeki `locale` değerine göre data/locales/<locale>.json okunur.
## Kullanım: Texts.t("anahtar", [argümanlar]). Eksik anahtar "[anahtar]" olarak görünür (sessizce gizlenmez).

static var _table: Dictionary = {}
static var _loaded_locale := ""
static var _other_tables: Dictionary = {}   # in_languages() önbelleği: dil -> tablo


## Dil dosyasını yükler. Başarısızsa hata mesajı döner, başarılıysa boş string.
static func load_locale(locale: String) -> String:
	if _loaded_locale == locale and not _table.is_empty():
		return ""
	var path := "res://data/locales/%s.json" % locale
	if not FileAccess.file_exists(path):
		return "Language file not found: %s" % path
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return "Language file is invalid JSON: %s" % path
	_table = parsed
	_loaded_locale = locale
	return ""


## Yüklü dil (ör. "tr"); yüklenmemişse boş.
static func current() -> String:
	return _loaded_locale


## Metin olmayan değerler (ör. bilgi kartı satırları: [[başlık, değer], ...]); yoksa null.
static func value(key: String) -> Variant:
	return _table.get(key)


## Pusula yönü kısaltması (seçili dilde): açı 45°'lik dilimlere yuvarlanır (0 = kuzey, saat yönünde).
static func compass(degrees: float) -> String:
	var points := t("compass.points").split(" ")
	return points[int(round(fposmod(degrees, 360.0) / 45.0)) % points.size()] if points.size() == 8 else "?"


## Bir anahtarın verilen dillerdeki metinleri (dil kimliği -> metin). Dil dosyaları bir kez okunur; yüklü dili değiştirmez.
static func in_languages(key: String, languages: Array) -> Dictionary:
	var found := {}
	for id in languages:
		if not _other_tables.has(id):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/locales/%s.json" % id))
			_other_tables[id] = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
		if typeof(_other_tables[id].get(key)) == TYPE_STRING:
			found[id] = _other_tables[id][key]
	return found


static func has_key(key: String) -> bool:
	return _table.has(key)


static func t(key: String, args: Array = []) -> String:
	if not _table.has(key):
		return "[%s]" % key
	var text: String = _table[key]
	return text % args if not args.is_empty() else text
