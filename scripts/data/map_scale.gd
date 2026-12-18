extends RefCounted
## Harita ölçeği (data/maps.json › isteğe bağlı `scale`, KURALLAR §62): haritanın ve o haritadaki görevlerin yazılı
## bütün konumları ve yeryüzü ölçüleri bu sayıyla çarpılır; harita tek sayıyla büyütülür ya da küçültülür.
## Üs yapıları (pist boyu, üs yarıçapı), savunma menzilleri ve uçak hızları değişmez: ölçek büyüdükçe uçuş uzar.
## Katalog yüklenirken bir kez uygulanır; oyunun geri kalanı yalnızca ölçeklenmiş değerleri görür.


static func of(map: Dictionary) -> float:
	var value: Variant = map.get("scale", 1.0)
	return float(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] and float(value) > 0.0 else 1.0


## Haritayı yerinde ölçekler: dünya boyutu, üs noktası, kıyılar, adalar, sırtlar, ormanlar ve nehirler.
static func apply_map(map: Dictionary) -> void:
	var scale := of(map)
	if is_equal_approx(scale, 1.0):
		return
	if _is_point(map.get("world_size")):
		map["world_size"] = _scaled(map["world_size"], scale)
	for spawn in _list(map.get("spawn_points")):
		_scale_point(spawn, "position", scale)
	var visual: Variant = map.get("visual")
	if typeof(visual) != TYPE_DICTIONARY:
		return
	for island in _list(visual.get("islands")):
		_scale_point(island, "position", scale)
		_scale_number(island, "radius", scale)
	for forest in _list(visual.get("forests")):
		_scale_point(forest, "position", scale)
		_scale_number(forest, "radius", scale)
	for key in ["ridges", "rivers", "coastlines"]:
		for item in _list(visual.get(key)):
			if typeof(item) == TYPE_DICTIONARY and typeof(item.get("points")) == TYPE_ARRAY:
				item["points"] = (item["points"] as Array).map(func(p): return _scaled(p, scale) if _is_point(p) else p)
	for ridge in _list(visual.get("ridges")):
		if typeof(ridge) == TYPE_DICTIONARY and _is_point(ridge.get("size_range")):
			ridge["size_range"] = _scaled(ridge["size_range"], scale)


## Görevi yerinde ölçekler: hedef, savunma ve devriye konumları ile sis bölgeleri. Menzile bağlı değerler
## (`activation_range`) değişmez.
static func apply_mission(mission: Dictionary, scale: float) -> void:
	if is_equal_approx(scale, 1.0):
		return
	for key in ["object_spawns", "air_defense_spawns", "fog_zones", "scenery"]:
		for item in _list(mission.get(key)):
			_scale_point(item, "position", scale)
			if typeof(item) == TYPE_DICTIONARY and typeof(item.get("patrol")) == TYPE_DICTIONARY:
				_scale_point(item["patrol"], "to", scale)
	for zone in _list(mission.get("fog_zones")):
		_scale_number(zone, "radius", scale)


static func _list(value: Variant) -> Array:
	return value if typeof(value) == TYPE_ARRAY else []


static func _is_point(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and (value as Array).size() == 2 \
		and (value as Array).all(func(n): return typeof(n) in [TYPE_INT, TYPE_FLOAT])


static func _scaled(point: Array, scale: float) -> Array:
	return [float(point[0]) * scale, float(point[1]) * scale]


static func _scale_point(item: Variant, key: String, scale: float) -> void:
	if typeof(item) == TYPE_DICTIONARY and _is_point(item.get(key)):
		item[key] = _scaled(item[key], scale)


static func _scale_number(item: Variant, key: String, scale: float) -> void:
	if typeof(item) == TYPE_DICTIONARY and typeof(item.get(key)) in [TYPE_INT, TYPE_FLOAT]:
		item[key] = float(item[key]) * scale
