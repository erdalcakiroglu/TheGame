extends RefCounted
## Yer hedeflerinin çevresindeki kışla ve yatakhanelerin yerleşimi (KURALLAR §58). Yalnızca görüntüdür.
## Bina hedefin çevresinde düz ve kuru bir yere, kapısı hedefe bakacak biçimde oturur. Deniz, nehir, dik yamaç,
## üs, diğer hedefler ve diğer binalar atlanır. Yerleşim sıradan türetilir; rastgelelik yoktur.

const GOLDEN := 2.399963
const ATTEMPTS := 18

## Bina türlerinin taban ölçüsü (metre; uzun kenar, derinlik). Model ölçüleriyle aynıdır (target_models.gd).
const FOOTPRINT := {"barracks": Vector2(16.0, 5.6), "dormitory": Vector2(13.0, 6.0)}


## objects: yer nesneleri (hedefler ve savunmalar). Dönen her öğe:
## {target: instance_id, kind, position: Vector2, yaw, floor, bottom, radius}
## ratio: hedeflerin çizim büyütmesi (gerçek ölçekli haritada araç ölçeği / eski model ölçeği; eski haritada 1).
static func plan(terrain: RefCounted, objects: Array, settings: Dictionary, scale_factor: float, ratio := 1.0) -> Array:
	if ratio != 1.0:   # halka, aralık ve basamak payı hedefle birlikte büyür
		settings = settings.duplicate()
		settings["spacing"] = float(settings["spacing"]) * ratio
		settings["max_step"] = float(settings["max_step"]) * ratio
		settings["size_ratio"] = ratio
	var placed: Array = []
	for object in objects:
		var kinds: Array = object.get_buildings()
		var size: float = object.get_visual_size() * ratio
		for k in kinds.size():
			var kind := str(kinds[k])
			var foot: Vector2 = FOOTPRINT[kind] * scale_factor
			# Önce yakın halka, yer yoksa daha geniş halka denenir (kalabalık kıyı tesisleri).
			for ring in settings["rings"]:
				var angle := k * GOLDEN + 1.1
				var spot := {}
				for attempt in ATTEMPTS:
					spot = _try(terrain, object, size, float(ring), foot, angle, objects, placed, settings)
					if not spot.is_empty():
						break
					angle += 0.37
				if not spot.is_empty():
					spot["kind"] = kind
					placed.append(spot)
					break
	return placed


## Kışlaların kurulabileceği halka: yerleri belli olmadan önce ağaçsız bırakılacak daireler ([merkez, yarıçap, "camp"]).
static func clearing(objects: Array, settings: Dictionary, scale_factor: float, ratio := 1.0) -> Array:
	var discs: Array = []
	var outer := 0.0
	for ring in settings["rings"]:
		outer = maxf(outer, float(ring))
	for object in objects:
		var reach := 0.0
		for kind in object.get_buildings():
			reach = maxf(reach, (FOOTPRINT[str(kind)] as Vector2).length() * scale_factor)
		if reach > 0.0:
			discs.append([object.position, object.get_visual_size() * ratio * outer + reach, "camp"])
	return discs


static func _try(terrain: RefCounted, object: Node2D, size: float, ring: float, foot: Vector2, angle: float,
		objects: Array, placed: Array, settings: Dictionary) -> Dictionary:
	var radius := foot.length() / 2.0
	var center: Vector2 = object.position + Vector2.from_angle(angle) * (size * ring + foot.y / 2.0)
	if center.distance_to(terrain.base_position) < float(settings["base_clearance"]):
		return {}
	for other in objects:
		if other != object and center.distance_to(other.position) < other.get_visual_size() * float(settings.get("size_ratio", 1.0)) * 2.3 + radius:
			return {}
	for spot in placed:
		if center.distance_to(spot["position"]) < radius + float(spot["radius"]) + float(settings["spacing"]):
			return {}
	# Nehir yatağı ve kıyı şevi (yarım genişliğin `river_clearance` katı) atlanır.
	for river in terrain.rivers:
		var path: PackedVector2Array = river["path"]
		var widths: PackedFloat32Array = river["width"]
		for n in mini(int(river["mouth"]), path.size()):
			if center.distance_to(path[n]) < widths[n] * float(settings["river_clearance"]) + radius:
				return {}
	# Kapı (+Z) hedefe bakar; uzun kenar hedefin çevresine teğettir.
	var to_target: Vector2 = (object.position - center).normalized()
	var yaw := atan2(to_target.x, to_target.y)
	var along := Vector2(cos(yaw), -sin(yaw))   # yerel +X
	var lowest := INF
	var highest := -INF
	for x in [-0.5, 0.0, 0.5]:
		for z in [-0.5, 0.0, 0.5]:
			var point: Vector2 = center + along * (x * foot.x) + to_target * (z * foot.y)
			var height: float = terrain.get_height(point)
			if height < 1.5:   # deniz ya da kıyı
				return {}
			var surface: float = terrain.get_surface(point)
			lowest = minf(lowest, surface)
			highest = maxf(highest, surface)
	if highest - lowest > float(settings["max_step"]):
		return {}
	return {"target": object.instance_id, "position": center, "yaw": yaw,
		"floor": highest, "bottom": lowest, "radius": radius}
