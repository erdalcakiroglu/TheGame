extends RefCounted
## JSON dosyasını okuyup Dictionary döndürür. Hata olursa açık mesaj verir, boş Dictionary döner.
## (Tam katalog doğrulaması 0.0.4'te CatalogLoader ile gelecek.)

static func load_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("JSON dosyası bulunamadı: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSON geçersiz veya kök nesne değil: %s" % path)
		return {}
	return parsed
