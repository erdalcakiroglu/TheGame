extends RefCounted
## Olay kaydı: oyun zamanı, nesne kimliği, olay türü ve sonuç. Test ve tekrar için kullanılır.

const SCHEMA_VERSION := 1

var entries: Array = []


func record(game_time: float, subject_id: String, event_type: String, data: Dictionary = {}) -> void:
	entries.append({"time": snappedf(game_time, 0.01), "subject": subject_id, "event": event_type, "data": data})


func count_of(event_type: String) -> int:
	var n := 0
	for entry in entries:
		if entry["event"] == event_type:
			n += 1
	return n


func to_json() -> String:
	return JSON.stringify({"schema_version": SCHEMA_VERSION, "entries": entries}, "  ")


## Geçici dosyaya yazıp yerine taşır (kayıt bozulmasını azaltır).
func save(path: String) -> bool:
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write event log: %s" % tmp_path)
		return false
	file.store_string(to_json())
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp_path, path) == OK
