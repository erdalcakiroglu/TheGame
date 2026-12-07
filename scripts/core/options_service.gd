extends RefCounted
## Oyuncu seçenekleri (ses seviyesi, görüntü kalitesi, gün saati, arayüz stili). Oyun kaydından ayrıdır: "Yeni Oyun" seçenekleri sıfırlamaz.
## Dosya yoksa veya bozuksa verilen varsayılan kullanılır.

const DEFAULT_PATH := "user://options.json"

## Testler gerçek seçeneklere dokunmamak için değiştirir.
static var path := DEFAULT_PATH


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


## Arayüz stili (2.0): "classic" eski ekranlar, "modern" yeni ekranlar. Yeni arayüz onaylanana kadar varsayılan klasiktir.
const UI_STYLES := ["classic", "modern"]
const UI_STYLE_DEFAULT := "classic"


static func load_ui_style() -> String:
	var value: Variant = _read().get("ui_style")
	return value if typeof(value) == TYPE_STRING and UI_STYLES.has(value) else UI_STYLE_DEFAULT


static func save_ui_style(id: String) -> void:
	if UI_STYLES.has(id):
		_write("ui_style", id)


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
		push_warning("Seçenekler yazılamadı: %s" % path)
		return
	file.store_string(JSON.stringify(data))
