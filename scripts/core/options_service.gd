extends RefCounted
## Oyuncu seçenekleri (şimdilik ses seviyesi). Oyun kaydından ayrıdır: "Yeni Oyun" seçenekleri sıfırlamaz.
## Dosya yoksa veya bozuksa verilen varsayılan kullanılır.

const DEFAULT_PATH := "user://options.json"

## Testler gerçek seçeneklere dokunmamak için değiştirir.
static var path := DEFAULT_PATH


static func load_volume_percent(default_percent: int) -> int:
	if not FileAccess.file_exists(path):
		return default_percent
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return default_percent
	var value: Variant = (json.data as Dictionary).get("volume_percent")
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return default_percent
	return clampi(int(value), 0, 100)


static func save_volume_percent(percent: int) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Seçenekler yazılamadı: %s" % path)
		return
	file.store_string(JSON.stringify({"volume_percent": clampi(percent, 0, 100)}))
