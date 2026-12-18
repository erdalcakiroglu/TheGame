extends RefCounted
## Harita yerleşim denetimi (test yardımcısı): kurulmuş 3D görev sahnesindeki hedefler, savunmalar, kışla ve
## yatakhaneler ile devriye rotaları birbirine, üsse, pist koridoruna, nehirlere, kıyıya ve eğime göre ölçülür.
## Nesne izi, modelin ağlarından çıkarılan döndürülmüş dikdörtgendir (modelin kendi yönünde).
## Dönen her sorun: {kind, id, text}

const CampLayout := preload("res://scripts/view3d/camp_layout.gd")

const ROUTE_STEP := 10.0
const LAND_HEIGHT := 0.5       # bu yükseklikten aşağısı deniz ya da kıyı çizgisi
## Sınırlar (yerleşim aracı daha sıkı değerlerle arayıp bu değerlerle doğrular).
static var slope_limit := 0.35      # iz boyunca yükseklik farkı / iz köşegeni
static var overlap_tolerance := 1.0 # iki iz bu kadardan fazla iç içe girerse çakışma
static var target_gap := 10.0       # iki hedef yapısı arasında en az bu kadar boşluk kalır
static var pad_drop := 14.0         # beton zemin ayak izindeki en yüksek noktaya oturur; açıkta kalan kaide en çok bu kadar
static var river_bank := 1.5        # nehir yatağı ve kıyı şevi: orta çizgiden yarım genişliğin bu katına kadar (terrain_model)
## Suya ya da eğime göre ölçülmeyenler: deniz üssü kıyıdadır, köprü nehri aşar, gemi ve konvoy hareketlidir.
const NOT_ON_GROUND := ["naval", "bridge", "ship"]
const IN_MOUNTAIN := ["tunnel"]   # dağ deposu yamaca gömülüdür: eğim ve kaide ölçülmez (avlusu test_roads.gd'de)


static func audit(scene: Node, map: Dictionary) -> Array:
	var issues: Array = []
	var terrain: RefCounted = scene.terrain
	var boxes: Array = boxes_of(scene)
	var world_size := Vector2(map["world_size"][0], map["world_size"][1])
	var base: Vector2 = scene._aircraft.get_base_position()
	var heading := deg_to_rad(float(map.get("runway_heading_deg", 0.0)))
	var forward := Vector2(sin(heading), -cos(heading))
	var runway := float(map["runway_length"])
	var base_flat := float(scene._view_settings["base_flat_radius"])
	# 1. Kışla ve yatakhaneler yerleşebilmeli.
	for object in scene._ground_objects:
		var wanted: int = object.get_buildings().size()
		var got: int = scene.camp_spots.filter(func(s): return s["target"] == object.instance_id).size()
		if got < wanted:
			issues.append({"kind": "camp", "id": object.instance_id, "text": "%d binadan %d yerleşti" % [wanted, got]})
	# 2. Duran izler birbirine girmez.
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var a: Dictionary = boxes[i]
			var b: Dictionary = boxes[j]
			if a["moving"] or b["moving"]:
				continue
			var depth := overlap(a, b)
			if depth > overlap_tolerance:
				issues.append({"kind": "overlap", "id": a["id"], "other": b["id"],
					"text": "%s ↔ %s: %.0f iç içe" % [a["id"], b["id"], depth]})
			elif a["shape"] != "camp" and b["shape"] != "camp" and not a["defense"] and not b["defense"] and depth > -target_gap:
				issues.append({"kind": "crowded", "id": a["id"], "other": b["id"],
					"text": "%s ↔ %s: arada %.0f boşluk" % [a["id"], b["id"], -depth]})
	# 3. Zemin: kara, eğim, nehir, harita sınırı, üs ve pist koridoru.
	for box in boxes:
		var id: String = box["id"]
		var points: Array = grid(box, 5, 0.9)
		var on_ground: bool = not NOT_ON_GROUND.has(box["shape"])
		if on_ground and not box["moving"]:
			var wet := points.filter(func(p): return terrain.get_height(p) < LAND_HEIGHT).size()
			if wet > 0:
				issues.append({"kind": "water", "id": id, "text": "izin %d/%d noktası suda" % [wet, points.size()]})
			var low := INF
			var high := -INF
			for p in points:
				low = minf(low, terrain.get_surface(p))
				high = maxf(high, terrain.get_surface(p))
			var slope := (high - low) / maxf(1.8 * (box["half"] as Vector2).length(), 1.0)
			if IN_MOUNTAIN.has(box["shape"]):
				pass
			elif slope > slope_limit:
				issues.append({"kind": "slope", "id": id, "text": "yükseklik farkı %.1f, eğim %.2f" % [high - low, slope]})
			elif box["shape"] != "camp" and not box["defense"]:
				var bottom := INF
				for p in grid(box, 5, 1.0):
					bottom = minf(bottom, terrain.get_surface(p))
				var drop := pad_top(terrain, box["origin"], box["size"]) - bottom
				if drop > pad_drop:
					issues.append({"kind": "pad", "id": id, "text": "kaide %.1f açıkta" % drop})
			var river := river_hit(terrain, box)
			if river != "":
				issues.append({"kind": "river", "id": id, "text": river})
		for corner in grid(box, 2, 1.0):
			if corner.x < 0.0 or corner.y < 0.0 or corner.x > world_size.x or corner.y > world_size.y:
				issues.append({"kind": "bounds", "id": id, "text": str(box["center"])})
				break
		var reach: float = (box["half"] as Vector2).length()
		var at: Vector2 = box["center"]
		if at.distance_to(base) < base_flat + reach:
			issues.append({"kind": "base", "id": id, "text": "üsse %.0f" % at.distance_to(base)})
		var along := (at - base).dot(forward)
		var across := absf((at - base).cross(forward))
		if along > -0.35 * runway - 400.0 - reach and along < 0.65 * runway + 100.0 + reach and across < 80.0 + reach:
			issues.append({"kind": "runway", "id": id, "text": "eksenden %.0f, boyuna %.0f" % [across, along]})
	# 4. Devriye ve hareket rotaları: zemin doğru, duran izlerin içinden geçmez.
	for object in scene._ground_objects:
		if object.patrol_speed <= 0.0:
			continue
		var own: Dictionary = {}
		for box in boxes:
			if box["id"] == object.instance_id:
				own = box
		var ship: bool = object.get_shape() == "ship"
		var radius: float = minf(own["half"].x, own["half"].y) if not own.is_empty() else 10.0
		var from: Vector2 = object._patrol_from
		var to: Vector2 = object._patrol_to
		var steps := int(from.distance_to(to) / ROUTE_STEP) + 1
		var wrong := 0
		var crossed := {}
		for s in steps + 1:
			var p := from.lerp(to, float(s) / steps)
			var land: bool = terrain.get_height(p) >= LAND_HEIGHT
			if land == ship:
				wrong += 1
			for box in boxes:
				if box["moving"] or str(box["owner"]) == object.instance_id:
					continue
				if distance_to_box(box, p) < radius:
					crossed[box["id"]] = true
		if wrong > 0:
			issues.append({"kind": "route_ground", "id": object.instance_id, "text": "%d noktada yanlış zemin" % wrong})
		for other in crossed:
			issues.append({"kind": "route_cross", "id": object.instance_id, "other": other,
				"text": "rota %s içinden geçer" % other})
	return issues


## Sahnedeki bütün izler: {id, owner, shape, moving, center, u, v (birim eksenler), half}
static func boxes_of(scene: Node) -> Array:
	var result: Array = []
	var scale_factor := float(scene._view_settings["model_scale"])
	for object in scene._ground_objects:
		var view: Node3D = scene.target_views.get(object.instance_id)
		if view == null:
			continue   # gemideki savunma: gemiyle birlikte
		var box := model_box(view.get("_model"))
		if box.is_empty():
			continue
		box["id"] = object.instance_id
		box["owner"] = object.instance_id
		box["shape"] = object.get_shape()
		box["moving"] = object.patrol_speed > 0.0 or object.is_moving()
		box["defense"] = scene._air_defenses.has(object)
		box["origin"] = object.position
		box["size"] = object.get_visual_size()
		result.append(box)
	for spot in scene.camp_spots:
		var yaw := float(spot["yaw"])
		var half: Vector2 = (CampLayout.FOOTPRINT[str(spot["kind"])] * scale_factor + Vector2.ONE * scale_factor) / 2.0
		result.append({"id": "%s:%s" % [spot["target"], spot["kind"]], "owner": spot["target"], "shape": "camp", "moving": false, "defense": false,
			"center": spot["position"], "u": Vector2(cos(yaw), -sin(yaw)), "v": Vector2(sin(yaw), cos(yaw)), "half": half})
	return result


## Modelin görünen ağlarını modelin kendi eksenlerinde saran dikdörtgen (yatay düzlemde).
static func model_box(model: Node3D) -> Dictionary:
	if model == null:
		return {}
	var xf := model.global_transform
	var inverse := xf.affine_inverse()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if not _shown(node, model):
			continue
		var mesh := node as MeshInstance3D
		var aabb := mesh.get_aabb()
		var to_model := inverse * mesh.global_transform
		for i in 8:
			var p: Vector3 = to_model * aabb.get_endpoint(i)
			low = Vector2(minf(low.x, p.x), minf(low.y, p.z))
			high = Vector2(maxf(high.x, p.x), maxf(high.y, p.z))
	if low.x == INF:
		return {}
	var ax := Vector2(xf.basis.x.x, xf.basis.x.z)
	var az := Vector2(xf.basis.z.x, xf.basis.z.z)
	var mid := (low + high) / 2.0
	var center3: Vector3 = xf * Vector3(mid.x, 0.0, mid.y)
	return {"center": Vector2(center3.x, center3.z), "u": ax.normalized(), "v": az.normalized(),
		"half": Vector2((high.x - low.x) / 2.0 * ax.length(), (high.y - low.y) / 2.0 * az.length())}


static func _shown(node: Node, top: Node) -> bool:
	while node != null and node != top:
		if node is Node3D and not (node as Node3D).visible:
			return false
		node = node.get_parent()
	return true


## İki dikdörtgenin iç içe girme derinliği (ayırıcı eksen sınaması); ayrıksa 0 ya da eksi.
static func overlap(a: Dictionary, b: Dictionary) -> float:
	var depth := INF
	var gap: Vector2 = b["center"] - a["center"]
	for axis in [a["u"], a["v"], b["u"], b["v"]]:
		var ra: float = _radius(a, axis)
		var rb: float = _radius(b, axis)
		depth = minf(depth, ra + rb - absf(gap.dot(axis)))
	return depth


static func _radius(box: Dictionary, axis: Vector2) -> float:
	return absf(box["half"].x * (box["u"] as Vector2).dot(axis)) + absf(box["half"].y * (box["v"] as Vector2).dot(axis))


## Noktanın dikdörtgene yatay uzaklığı (içindeyse 0).
static func distance_to_box(box: Dictionary, p: Vector2) -> float:
	var d: Vector2 = p - box["center"]
	var x: float = maxf(absf(d.dot(box["u"])) - box["half"].x, 0.0)
	var y: float = maxf(absf(d.dot(box["v"])) - box["half"].y, 0.0)
	return Vector2(x, y).length()


## İz üzerinde n x n nokta (share: kenarlara ne kadar yaklaşılacağı).
static func grid(box: Dictionary, n: int, share: float) -> Array:
	var points: Array = []
	for i in n:
		for j in n:
			var x: float = (-1.0 + 2.0 * i / (n - 1)) * share * box["half"].x
			var y: float = (-1.0 + 2.0 * j / (n - 1)) * share * box["half"].y
			points.append(box["center"] + box["u"] * x + box["v"] * y)
	return points


## İz bir nehrin yatağına giriyorsa açıklama, girmiyorsa boş metin.
static func river_hit(terrain: RefCounted, box: Dictionary) -> String:
	for river in terrain.rivers:
		var path: PackedVector2Array = river["path"]
		var widths: PackedFloat32Array = river["width"]
		for n in mini(int(river["mouth"]), path.size()):
			var d := distance_to_box(box, path[n])
			if d < widths[n] * river_bank:
				return "nehir izden %.0f uzakta (kıyı şevi %.0f)" % [d, widths[n] * river_bank]
	return ""


## Hedefin beton zemininin yüksekliği: görev sahnesindeki gibi ayak izindeki en yüksek nokta (mission_scene_3d._pad_point).
static func pad_top(terrain: RefCounted, at: Vector2, size: float) -> float:
	var top: float = terrain.get_surface(at)
	for x in range(-4, 5):
		for z in range(-4, 5):
			top = maxf(top, terrain.get_surface(at + Vector2(x * size / 4.0, z * size * 0.85 / 4.0)))
	return top
