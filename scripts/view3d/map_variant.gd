extends RefCounted
## 3D'de büyütülmüş harita (KURALLAR §42): dünya her yönden `margin` kadar genişler, yazılı her konum
## birlikte kaydırılır ve yeni yeryüzü şekilleri eklenir. Veri dosyalarındaki koordinatlar 2D sistemde
## kalır; mesafeler değişmez. Ekler `data/view3d.json` › `maps` altındadır.


static func margin(settings: Dictionary, map_id: String) -> float:
	return float((settings.get("maps", {}) as Dictionary).get(map_id, {}).get("margin", 0.0))


static func map_data(source: Dictionary, settings: Dictionary) -> Dictionary:
	var extra: Dictionary = (settings.get("maps", {}) as Dictionary).get(str(source["id"]), {})
	var result := source.duplicate(true)
	if extra.is_empty():
		return result
	var shift := float(extra["margin"])
	for axis in 2:
		result["world_size"][axis] = float(source["world_size"][axis]) + shift * 2.0
	for spawn in result["spawn_points"]:
		spawn["position"] = _moved(spawn["position"], shift)
	var visual: Dictionary = result["visual"]
	for key in ["ridges", "forests", "rivers"]:
		var list: Array = (visual.get(key, []) as Array)
		list.append_array((extra.get(key, []) as Array).duplicate(true))
		visual[key] = list
	# Eklenen dağların üzerinden geçecek nehirlere 3D'de ayrı güzergah verilir.
	var courses: Dictionary = extra.get("river_courses", {})
	for index in courses:
		visual["rivers"][int(index)]["points"] = (courses[index] as Array).duplicate(true)
	# Nehirlerin eski ağzı artık karanın içinde kaldığı için uçlar yeni kıyıya uzatılır.
	var extensions: Array = extra.get("river_extensions", [])
	for i in extensions.size():
		(visual["rivers"][i]["points"] as Array).append_array((extensions[i] as Array).duplicate(true))
	for item in (visual["ridges"] as Array) + (visual["rivers"] as Array):
		item["points"] = (item["points"] as Array).map(func(p): return _moved(p, shift))
	for item in (visual["forests"] as Array) + (visual.get("islands", []) as Array):
		item["position"] = _moved(item["position"], shift)
	return result


static func mission_data(source: Dictionary, settings: Dictionary) -> Dictionary:
	var result := source.duplicate(true)
	var shift := margin(settings, str(source["map_id"]))
	if shift == 0.0:
		return result
	for key in ["object_spawns", "air_defense_spawns", "fog_zones", "scenery"]:
		for item in result.get(key, []):
			item["position"] = _moved(item["position"], shift)
			if item.has("patrol"):
				item["patrol"]["to"] = _moved(item["patrol"]["to"], shift)
	return result


static func _moved(point: Array, shift: float) -> Array:
	return [float(point[0]) + shift, float(point[1]) + shift]
