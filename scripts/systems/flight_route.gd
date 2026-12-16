extends RefCounted
## Uçuş noktaları keşif görünürlüğünden bağımsızdır. Gruplar aynı aşamada paralel ilerler.
const RADIUS := 185.0
var groups: Array
var stops: Array = []
var total := 0
var capacity := 0
var cargo := 0
var stage := 1
var revision := 0
var counts := {}
var _inside := {}
var _was_flying := false


func _init(mission: Dictionary) -> void:
	groups = mission["route"]
	capacity = int(mission.get("capacity", 0))
	cargo = capacity
	for g in groups.size():
		var group: Dictionary = groups[g]
		total += int(group["need"])
		for i in group["points"].size():
			var p: Array = group["points"][i]
			stops.append({"id": "%d:%d" % [g, i], "number": stops.size() + 1, "group": g, "index": i, "at": Vector2(p[0], p[1])})


func done_in(g: int) -> int:
	var n := 0
	for stop in stops:
		if stop.group == g:
			n += int(counts.get(stop.id, 0))
	return n


func progress() -> Vector2i:
	var done := 0
	for n in counts.values():
		done += int(n)
	return Vector2i(done, total)


func available(stop: Dictionary) -> bool:
	var group: Dictionary = groups[stop.group]
	if int(group.get("stage", 1)) != stage or int(counts.get(stop.id, 0)) >= int(group.get("units", 1)):
		return false
	var done := done_in(stop.group)
	return done < int(group.need) and (not group.get("ordered", false) or stop.index == done)


func _next_stage() -> void:
	for g in groups.size():
		if done_in(g) < int(groups[g].need):
			stage = int(groups[g].get("stage", 1))
			return


func update(at: Vector2, flying: bool) -> void:
	if not flying:
		if _was_flying:
			cargo = capacity
			_inside.clear()
			revision += 1
		_was_flying = false
		return
	_was_flying = true
	for stop in stops:
		if at.distance_squared_to(stop.at) > RADIUS * RADIUS:
			_inside.erase(stop.id)
			continue
		if _inside.has(stop.id):
			continue
		_inside[stop.id] = true
		if not available(stop):
			continue
		var units := int(groups[stop.group].get("units", 1))
		var previous := int(counts.get(stop.id, 0))
		var amount := mini(cargo, units - previous) if capacity > 0 else 1
		if amount > 0:
			counts[stop.id] = previous + amount
			cargo -= amount if capacity > 0 else 0
			_next_stage()
			revision += 1


func snapshot() -> Dictionary:
	return {"counts": counts.duplicate(), "cargo": cargo, "inside": _inside.duplicate(), "flying": _was_flying}


func restore(data: Dictionary, resume: bool) -> void:
	var saved: Variant = data.get("counts", {})
	if typeof(saved) != TYPE_DICTIONARY:
		return
	counts.clear()
	stage = 1
	for stop in stops:
		if not available(stop):
			continue
		var value: Variant = saved.get(stop.id, 0)
		if typeof(value) in [TYPE_INT, TYPE_FLOAT] and value > 0 and value <= int(groups[stop.group].get("units", 1)):
			counts[stop.id] = int(value)
			_next_stage()
	cargo = clampi(int(data.get("cargo", capacity)), 0, capacity) if resume else capacity
	_inside = data.get("inside", {}).duplicate() if resume else {}
	_was_flying = resume and bool(data.get("flying", false))
	revision += 1


func caption(stop: Dictionary) -> String:
	var group: Dictionary = groups[stop.group]
	if group.has("label"):
		var key := str(group.label)
		if key.length() > 1:
			return str(stop.number)
		return key.to_upper() + str(stop.index + 1)
	return str(stop.index + 1) if group.get("ordered", false) else str(stop.number)
