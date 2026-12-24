extends RefCounted
## Oyuncu seçenekleri (dil, ses seviyesi, görüntü kalitesi, gün saati, HUD ayarları, hareket). Oyun kaydından ayrıdır: "Yeni Oyun" seçenekleri sıfırlamaz.
## Dosya yoksa veya bozuksa verilen varsayılan kullanılır.

const DEFAULT_PATH := "user://options.json"

## Testler gerçek seçeneklere dokunmamak için değiştirir.
static var path := DEFAULT_PATH

## Testler beklenen metinlerin dilini sabitlemek için verir (ör. "tr"); oyunda boştur ve kayıtlı seçim geçerlidir.
static var forced_language := ""


## Oyun dili (L10N): seçilebilir diller arasında değilse veya hiç seçilmemişse varsayılan (game_settings › locale).
static func load_language(languages: Array, default_id: String) -> String:
	if forced_language != "" and languages.has(forced_language):
		return forced_language
	var value: Variant = _read().get("language")
	return value if typeof(value) == TYPE_STRING and languages.has(value) else default_id


static func save_language(id: String) -> void:
	_write("language", id)


static func load_volume_percent(default_percent: int) -> int:
	var value: Variant = _read().get("volume_percent")
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return default_percent
	return clampi(int(value), 0, 100)


static func save_volume_percent(percent: int) -> void:
	_write("volume_percent", clampi(percent, 0, 100))


static func load_quality(default_id: String) -> String:
	var value: Variant = _read().get("quality")
	return value if typeof(value) == TYPE_STRING else default_id


static func save_quality(id: String) -> void:
	_write("quality", id)


static func load_daytime(default_id: String) -> String:
	var value: Variant = _read().get("daytime")
	return value if typeof(value) == TYPE_STRING else default_id


static func save_daytime(id: String) -> void:
	_write("daytime", id)


## Yeni HUD ayarları (UI-07 / HUD-05): mod, renk teması ve ölçek (yüzde). Geçersiz değer varsayılana döner.
static func load_hud_mode(choices: Array, default_id: String) -> String:
	var value: Variant = _read().get("hud_mode")
	return value if typeof(value) == TYPE_STRING and choices.has(value) else default_id


static func save_hud_mode(id: String) -> void:
	_write("hud_mode", id)


static func load_hud_color(choices: Array, default_id: String) -> String:
	var value: Variant = _read().get("hud_color")
	return value if typeof(value) == TYPE_STRING and choices.has(value) else default_id


static func save_hud_color(id: String) -> void:
	_write("hud_color", id)


static func load_hud_scale(choices: Array, default_percent: int) -> int:
	var value: Variant = _read().get("hud_scale")
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return default_percent
	return int(value) if choices.has(int(value)) else default_percent


static func save_hud_scale(percent: int) -> void:
	_write("hud_scale", percent)


static func load_hud_minimap(choices: Array, default_id: String) -> String:
	var value: Variant = _read().get("hud_minimap")
	return value if typeof(value) == TYPE_STRING and choices.has(value) else default_id


static func save_hud_minimap(id: String) -> void:
	_write("hud_minimap", id)


## Hedef görüntüsü penceresi (KURALLAR §66): kapalı, otomatik (karanlıkta termal), kamera ya da termal.
static func load_hud_sensor(choices: Array, default_id: String) -> String:
	var value: Variant = _read().get("hud_sensor")
	return value if typeof(value) == TYPE_STRING and choices.has(value) else default_id


static func save_hud_sensor(id: String) -> void:
	_write("hud_sensor", id)


## Yardımcı çizgiler (KURALLAR §186): menzil yayları ile sensör ve kamera alanı. Varsayılan kapalı.
static func load_hud_guides(default_on: bool) -> bool:
	var value: Variant = _read().get("hud_guides")
	return value if typeof(value) == TYPE_BOOL else default_on


static func save_hud_guides(on: bool) -> void:
	_write("hud_guides", on)


## Yardımcı çizgilerin opaklığı (yüzde).
static func load_hud_guides_alpha(choices: Array, default_percent: int) -> int:
	var value: Variant = _read().get("hud_guides_alpha")
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		if choices.has(int(value)):
			return int(value)
	return default_percent


static func save_hud_guides_alpha(percent: int) -> void:
	_write("hud_guides_alpha", percent)


## Otomatik mühimmat seçimi (KURALLAR §169): hedefe göre uygun mühimmat kendiliğinden seçilir. Varsayılan açık.
static func load_auto_munition() -> bool:
	var value: Variant = _read().get("auto_munition")
	return value if typeof(value) == TYPE_BOOL else true


static func save_auto_munition(on: bool) -> void:
	_write("auto_munition", on)


## Hareketi azalt (UI-10, §25): arka plan hareketi, kendiliğinden dönen önizleme ve solma geçişleri kapanır.
static func load_reduced_motion() -> bool:
	var value: Variant = _read().get("reduced_motion")
	return value if typeof(value) == TYPE_BOOL else false


static func save_reduced_motion(on: bool) -> void:
	_write("reduced_motion", on)


static func _read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


## Diğer ayarlar korunur.
static func _write(key: String, value: Variant) -> void:
	var data := _read()
	data[key] = value
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write options: %s" % path)
		return
	file.store_string(JSON.stringify(data))
