extends RefCounted
## Görev içindeki hangar (KURALLAR §51): hangi uçak seçilebilir, görevde uçulup bırakılanlar ne durumda.
## Yalnızca görev süresince tutulur; kalıcı kayda görev bitince FleetRules işler.

## {uid, type_id, name, hp, repair_days, status}; status: "" | "damaged" | "lost"
var entries: Array = []
var current_uid := ""
var _flown := {}   # uid -> true: bu görevde kullanılıp bırakılan uçaklar


func _init(source: Array, uid: String) -> void:
	for item in source:
		var entry: Dictionary = (item as Dictionary).duplicate()
		entry["status"] = ""
		entries.append(entry)
	current_uid = uid


## Görev askıdayken filoya giren uçak hangara eklenir (KURALLAR §176); zaten varsa değişmez.
func add_entry(source: Dictionary) -> void:
	if source.is_empty() or not get_entry(str(source["uid"])).is_empty():
		return
	var entry: Dictionary = source.duplicate()
	entry["status"] = ""
	entries.append(entry)


func get_entry(uid: String) -> Dictionary:
	for entry in entries:
		if entry["uid"] == uid:
			return entry
	return {}


## Seçilemiyorsa nedeni: "lost" (düştü) veya "repair" (tamirde ya da bu görevde hasarlı bırakıldı); yoksa "".
func block_reason(uid: String) -> String:
	var entry := get_entry(uid)
	if entry.is_empty() or entry["status"] == "lost":
		return "lost"
	if uid != current_uid and (int(entry["repair_days"]) > 0 or entry["status"] == "damaged"):
		return "repair"
	return ""


## Şu anki uçağın yerine geçebilecek hazır uçaklar.
func spares() -> Array:
	return entries.filter(func(e): return e["uid"] != current_uid and block_reason(e["uid"]) == "")


## Şu anki uçağı bırakır (canı veya kaybı yazılır) ve verilen uçağı seçer.
func switch_to(uid: String, current_hp: int, current_max_hp: int, lost: bool) -> void:
	var entry := get_entry(current_uid)
	entry["hp"] = 0 if lost else current_hp
	entry["status"] = "lost" if lost else ("damaged" if current_hp < current_max_hp else "")
	_flown[current_uid] = true
	current_uid = uid


## Görev sonunda kayda işlenecek, şu an uçulmayan uçaklar: {uid, hp, lost}.
func get_previous_results() -> Array:
	var results: Array = []
	for uid in _flown:
		if uid == current_uid:
			continue
		var entry := get_entry(uid)
		results.append({"uid": uid, "hp": int(entry["hp"]), "lost": entry["status"] == "lost"})
	return results


## Görev kaydı (SAVE-01).
func to_save() -> Dictionary:
	return {"entries": entries.duplicate(true), "current_uid": current_uid, "flown": _flown.keys()}


func from_save(data: Dictionary) -> void:
	entries = []
	for item in data["entries"]:
		var entry: Dictionary = (item as Dictionary).duplicate()
		entry["hp"] = int(entry["hp"])
		entry["repair_days"] = int(entry["repair_days"])
		entries.append(entry)
	current_uid = str(data["current_uid"])
	_flown = {}
	for uid in data["flown"]:
		_flown[str(uid)] = true
