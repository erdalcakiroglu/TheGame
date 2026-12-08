extends RefCounted
## Üs durumunu diske yazar ve okur. Yazma önce geçici dosyaya yapılır (yarım kayıt kalmaz).
## Okunamayan kayıt silinmez: `.bak` olarak saklanır ve yeni oyun başlatılır; hata çağırana bildirilir.

const FleetState := preload("res://scripts/core/fleet_state.gd")

const DEFAULT_PATH := "user://save.json"

## Testler gerçek kayda dokunmamak için değiştirir.
static var path := DEFAULT_PATH


## Dönen sözlük: {state, status: "loaded" | "new" | "corrupt", errors}.
static func load_or_create(catalog: RefCounted) -> Dictionary:
	var errors := PackedStringArray()
	if FileAccess.file_exists(path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK:
			errors.append("JSON syntax error (line %d): %s" % [json.get_error_line(), json.get_error_message()])
		else:
			var state := FleetState.from_dict(json.data, catalog, errors)
			if state != null:
				return {"state": state, "status": "loaded", "errors": errors}
		if errors.is_empty():   # var olan kayıt yüklenemediyse sessizce "yeni oyun" sayılmaz
			errors.append("save could not be read")
		DirAccess.copy_absolute(path, path + ".bak")
	var fresh := FleetState.new_game(catalog)
	save(fresh)
	return {"state": fresh, "status": "new" if errors.is_empty() else "corrupt", "errors": errors}


## Yeni oyun: eski kayıt `.old` olarak saklanır, üzerine temiz kayıt yazılır.
static func reset(catalog: RefCounted) -> bool:
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".old")
	return save(FleetState.new_game(catalog))


static func save(state: RefCounted) -> bool:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save: %s" % temporary)
		return false
	file.store_string(JSON.stringify(state.to_dict(), "  "))
	file.close()
	if DirAccess.rename_absolute(temporary, path) != OK:
		push_error("Could not replace save: %s" % path)
		return false
	return true
