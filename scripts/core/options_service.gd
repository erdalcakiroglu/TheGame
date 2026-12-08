extends RefCounted
## Oyuncu seçenekleri (ses seviyesi, görüntü kalitesi, gün saati, arayüz stili, yeni HUD ayarları). Oyun kaydından ayrıdır: "Yeni Oyun" seçenekleri sıfırlamaz.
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
		push_warning("Seçenekler yazılamadı: %s" % path)
		return
	file.store_string(JSON.stringify(data))
