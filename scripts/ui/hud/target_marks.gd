extends RefCounted
## Hedef işaretlerinin ekrandaki yerleşimi (KURALLAR §121). Gerçek ölçekli haritada hedefler birkaç piksel
## kalır ve bir üsteki hedeflerin işaretleri üst üste biner; burada birbirine yakın işaretler yan yana bir sıraya
## açılır. Hem çizim (target_reticle.gd) hem tıklama (mission_scene_3d.gd › target_at) aynı yerleşimi kullanır.
## Yalnızca ekran hesabıdır; oyun durumunu okumaz ve değiştirmez.

const PASSES := 6   # açılan sıralar birbirine değerse kümeler birleştirilir; en çok bu kadar tur


## anchors: hedeflerin ekrandaki nişan noktaları. settings: data/view3d.json › target_marks.
## Döner: her hedef için işaretin ekrandaki yeri (anchors ile aynı sırada).
static func layout(anchors: Array, settings: Dictionary) -> Array:
	var lift := float(settings["lift"])
	var spacing := float(settings["spacing"])
	var row_max := maxi(int(settings["row_max"]), 1)
	var groups: Array = []
	for index in anchors.size():
		groups.append([index])
	var places: Array = []
	for turn in PASSES:
		places = _place(anchors, groups, lift, spacing, row_max)
		var merged := _merge(groups, places, spacing)
		if merged.size() == groups.size():
			break
		groups = merged
	return places


## Verilen noktaya en yakın işaret, `radius` içindeyse sırası; yoksa -1.
static func nearest(places: Array, screen: Vector2, radius: float) -> int:
	var best := -1
	var best_distance := radius
	for index in places.size():
		var distance := screen.distance_to(places[index])
		if distance <= best_distance:
			best = index
			best_distance = distance
	return best


## Hedefin simgesi: önce üs parçasının listesi, sonra biçimi; eşleşme yoksa "diamond".
static func icon_for(part: String, shape: String, settings: Dictionary) -> String:
	var icons: Dictionary = settings["icons"]
	var pieces := part.split("/")
	if pieces.size() >= 2 and icons.has(pieces[1]):
		return str(icons[pieces[1]])
	return str(icons.get(shape, "diamond"))


## Tek hedef kendi noktasının `lift` üstünde durur; küme soldan sağa, `row_max` taşarsa üst üste sıralara dizilir.
static func _place(anchors: Array, groups: Array, lift: float, spacing: float, row_max: int) -> Array:
	var places: Array = []
	places.resize(anchors.size())
	for group in groups:
		if group.size() == 1:
			places[group[0]] = anchors[group[0]] + Vector2(0, -lift)
			continue
		var order: Array = group.duplicate()
		order.sort_custom(func(a, b):
			return anchors[a].x < anchors[b].x if anchors[a].x != anchors[b].x else (anchors[a].y < anchors[b].y if anchors[a].y != anchors[b].y else a < b))
		var center := Vector2.ZERO
		var top := INF
		for index in order:
			center += anchors[index]
			top = minf(top, anchors[index].y)
		center /= float(order.size())
		var rows := ceili(float(order.size()) / float(row_max))
		for slot in order.size():
			var row := slot / row_max
			var in_row := mini(row_max, order.size() - row * row_max)
			var column := slot % row_max
			places[order[slot]] = Vector2(center.x + (float(column) - float(in_row - 1) / 2.0) * spacing,
				top - lift - float(rows - 1 - row) * spacing)
	return places


## İşaretleri `spacing`ten yakın duran kümeleri birleştirir.
static func _merge(groups: Array, places: Array, spacing: float) -> Array:
	var owner: Array = []
	owner.resize(places.size())
	for g in groups.size():
		for index in groups[g]:
			owner[index] = g
	var parent: Array = range(groups.size())
	var find := func(node: int) -> int:
		while parent[node] != node:
			node = parent[node]
		return node
	for a in places.size():
		for b in range(a + 1, places.size()):
			if owner[a] != owner[b] and (places[a] as Vector2).distance_to(places[b]) < spacing:
				var root_a: int = find.call(owner[a])
				var root_b: int = find.call(owner[b])
				if root_a != root_b:
					parent[maxi(root_a, root_b)] = mini(root_a, root_b)
	var merged := {}
	for g in groups.size():
		var root: int = find.call(g)
		if not merged.has(root):
			merged[root] = []
		merged[root].append_array(groups[g])
	return merged.values()
