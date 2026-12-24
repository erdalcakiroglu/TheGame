extends RefCounted
## Paket haritasının servis yollarından (KURALLAR §147, §172) trafik ağı (§180): RoadTraffic'in beklediği biçimde
## düğümler ve yollar. Yol ağzına bağlanan kol, bağlandığı yolu orada böler. Köprü ve tünel ayrı yoldur: yıkık köprüden
## geçilmez, tüneldeki araç çizilmez. Yalnız görüntü içindir; oyun kuralını etkilemez.

const JOIN := 2.0   # bu kadar yakın uçlar aynı düğümdür (birim)

var edges: Array = []   # {a, b, path, along, heights, kind, bridge, convoy, tunnel}
var nodes: PackedVector2Array = []
var _half := {}


func half_width(kind: String) -> float:
	return float(_half.get(kind, 1.5))


## paths: sık örneklenmiş yol çizgileri (dünya konumu); classes: aynı sırada "motorway" | "road" | "track".
## tunnels: [[ağız, ağız]] (Vector2); bridges: [{from, to, object}] (object: köprü hedefi ya da null).
func build(paths: Array, classes: Array, tunnels: Array, bridges: Array, height: Callable, style: Dictionary) -> void:
	var lift := float(style.get("lift", 0.4))
	var wide := float(style.get("width", 5.0)) / 2.0
	_half = {"motorway": wide, "track": wide, "road": float(style.get("road_width", 3.0)) / 2.0}
	var ends: Array = []
	for path: PackedVector2Array in paths:
		ends.append(path[0])
		ends.append(path[path.size() - 1])
	for index in paths.size():
		var path: PackedVector2Array = paths[index]
		var box := Rect2(path[0], Vector2.ZERO)
		for point in path:
			box = box.expand(point)
		box = box.grow(JOIN)
		var cuts := {0: true, path.size() - 1: true}
		for k in ends.size():
			if k / 2 == index or not box.has_point(ends[k]):
				continue
			var best := -1
			var nearest := JOIN
			for i in path.size():
				var distance := path[i].distance_to(ends[k])
				if distance < nearest:
					nearest = distance
					best = i
			if best > 0 and best < path.size() - 1:
				cuts[best] = true
		var marks: Array = cuts.keys()
		marks.sort()
		var kind := str(classes[index]) if index < classes.size() else "track"
		for m in marks.size() - 1:
			var piece := path.slice(marks[m], marks[m + 1] + 1)
			var heights := PackedFloat32Array()
			for point in piece:
				heights.append(float(height.call(point)) + lift)
			_add(piece, heights, kind)
	for tunnel: Array in tunnels:
		_link(tunnel[0], tunnel[1], height, lift, null, true)
	for bridge: Dictionary in bridges:
		_link(bridge["from"], bridge["to"], height, lift, bridge.get("object"), false)


func _add(path: PackedVector2Array, heights: PackedFloat32Array, kind: String, bridge: Node2D = null, tunnel := false) -> void:
	var along := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		along.append(along[i - 1] + path[i].distance_to(path[i - 1]))
	if along[along.size() - 1] < 0.5:
		return
	edges.append({"a": _node(path[0]), "b": _node(path[path.size() - 1]), "path": path, "along": along, "heights": heights,
		"kind": kind, "bridge": bridge, "convoy": null, "tunnel": tunnel})


## Köprü ya da tünel: iki ucuna en yakın yol uçlarını birleştirir; uç bulunamazsa bağ kurulmaz.
func _link(from: Vector2, to: Vector2, height: Callable, lift: float, bridge: Node2D, tunnel: bool) -> void:
	var a := _nearest(from)
	var b := _nearest(to)
	if a < 0 or b < 0 or a == b:
		return
	var path := PackedVector2Array([nodes[a], nodes[b]])
	_add(path, PackedFloat32Array([float(height.call(path[0])) + lift, float(height.call(path[1])) + lift]), "motorway", bridge, tunnel)


func _nearest(at: Vector2, reach := 10.0) -> int:
	var best := -1
	for i in nodes.size():
		if nodes[i].distance_to(at) < reach:
			reach = nodes[i].distance_to(at)
			best = i
	return best


func _node(at: Vector2) -> int:
	for i in nodes.size():
		if nodes[i].distance_to(at) < JOIN:
			return i
	nodes.append(at)
	return nodes.size() - 1
