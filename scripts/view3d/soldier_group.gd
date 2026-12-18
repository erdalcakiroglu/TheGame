extends Node3D
## Bir yer hedefinin çevresindeki askerler (KURALLAR §58). Yalnızca görüntüdür: oyun durumunu okumaz, değiştirmez.
## Sakinken hedefin çevresinde kısa yaylar boyunca devriye yürür, uçlarda bekler. Yakına patlama düşünce ya da
## hedef hasar alınca hedeften uzağa koşar ve yere yatar. Yerleşim sıradan türetilir; rastgelelik yoktur.

const GOLDEN := 2.399963   # ardışık askerleri hedefin çevresine düzgün dağıtan açı (radyan)
const SKIN := Color(0.66, 0.5, 0.38)
const UNIFORM := Color(0.34, 0.37, 0.25)
const TROUSERS := Color(0.3, 0.32, 0.22)
const GEAR := Color(0.22, 0.24, 0.17)
const DARK := Color(0.08, 0.08, 0.08)
const SOLDIER_PATH := "res://assets/models/ground/soldier.glb"
## Blender modelinin malzemeleri (2.0 YER-5): ad → [renk, pürüzlülük]. Renk köşe rengine pişmiş ortam kapanmasıyla
## çarpılarak yazılır; ağ tek yüzeydir (pürüzlülük ortak).
const PAINT := {"uniform": [UNIFORM, 0.9], "gear": [GEAR, 0.85], "skin": [SKIN, 0.7], "dark": [DARK, 0.5],
	"boot": [Color(0.18, 0.14, 0.1), 0.8]}

static var _body_mesh: ArrayMesh
static var _leg_mesh: ArrayMesh

var _terrain: RefCounted
var _settings: Dictionary
var _obstacles: Array = []   # binalar: {position: Vector2, radius}
var _soldiers: Array = []   # her öğe: {node, legs, home_angle, arc, radius, t, dir, wait, pos, state, goal}
var _alarm := false
var _time := 0.0
var cover_slots: Array[Vector2] = []
var sheltered := 0


## center: hedefin dünyadaki zemin noktası (bu düğümün ebeveyni oradadır). size: hedefin görsel boyutu.
func setup(terrain: RefCounted, size: float, count: int, settings: Dictionary, scale_factor: float, obstacles: Array = []) -> void:
	_terrain = terrain
	_obstacles = obstacles
	_settings = settings
	_build_meshes()
	var origin := Vector2((get_parent() as Node3D).position.x, (get_parent() as Node3D).position.z)
	var ring: Array = settings["patrol_ring"]
	for i in count:
		var angle := i * GOLDEN + 0.4
		var radius := size * lerpf(float(ring[0]), float(ring[1]), fposmod(i * 0.618034, 1.0))
		# Deniz ve dik yamaç atlanır: devriye yayının iki ucu ve ortası yürünebilir olana dek döndürülür.
		var arc := 0.35 + 0.1 * (i % 3)
		var placed := false
		for attempt in 10:
			if [-0.5, 0.0, 0.5].all(func(k): return _walkable(origin + Vector2.from_angle(angle + k * arc) * radius)):
				placed = true
				break
			angle += 0.55
		if not placed:
			continue
		var node := Node3D.new()
		node.scale = Vector3.ONE * scale_factor
		var body := MeshInstance3D.new()
		body.mesh = _body_mesh
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(body)
		var legs: Array = []
		for side in [-1.0, 1.0]:
			var leg := MeshInstance3D.new()
			leg.mesh = _leg_mesh
			leg.position = Vector3(side * 0.11, 0.86, 0)
			leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(leg)
			legs.append(leg)
		add_child(node)
		_soldiers.append({"node": node, "legs": legs, "home": angle, "arc": arc, "radius": radius,
			"t": fposmod(i * 0.37, 1.0), "dir": 1.0 if i % 2 == 0 else -1.0, "wait": float(i % 4),
			"pos": origin + Vector2.from_angle(angle) * radius, "state": "patrol", "goal": Vector2.ZERO, "index": i})
	for soldier in _soldiers:
		_place(soldier, Vector2.ZERO, false)


## Karada, bina dışında ve eğimi yürünebilir mi (yükseklik farkı `max_slope` birimi aşmaz).
func _walkable(point: Vector2) -> bool:
	if _obstacles.any(func(o): return point.distance_to(o["position"]) < float(o["radius"]) + 3.0):
		return false
	var height: float = _terrain.get_height(point)
	if height < 0.8:
		return false
	var limit := float(_settings["max_slope"])
	for offset in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
		if absf(_terrain.get_height(point + offset) - height) > limit:
			return false
	return true


func count() -> int:
	return _soldiers.size()


func prone_count() -> int:
	return _soldiers.filter(func(s): return s["state"] == "prone").size()


func clear_path(start: Vector2, end: Vector2, margin := 0.0) -> bool:
	var steps := maxi(1, ceili(start.distance_to(end) / 4.0))
	var side := start.direction_to(end).orthogonal() * margin
	for i in steps + 1:
		var p := start.lerp(end, float(i) / steps)
		if not _walkable(p) or (margin > 0 and (not _walkable(p - side) or not _walkable(p + side))):
			return false
	return true


## Her siper noktası bir kişiliktir. Ulaşılamıyorsa normal kaçış uygulanır.
func alarm() -> void:
	if _alarm:
		return
	_alarm = true
	var origin := Vector2((get_parent() as Node3D).position.x, (get_parent() as Node3D).position.z)
	var flee := float(_settings["flee_distance"])
	var available := cover_slots.duplicate()
	for soldier in _soldiers:
		var away: Vector2 = (soldier["pos"] as Vector2) - origin
		away = away.normalized() if away.length() > 0.1 else Vector2.RIGHT
		# Koşu yönü hafif sapar; denize ve dik yamaca koşulmaz (yoksa olduğu yerde yatar).
		var start: Vector2 = soldier["pos"]
		var goal: Vector2 = start
		for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var direction := away.rotated((int(soldier["index"]) % 3 - 1) * 0.35 + turn)
			var candidate: Vector2 = start + direction * flee
			if clear_path(start, candidate):
				goal = candidate
				break
		var nearest := flee
		var chosen := -1
		for i in available.size():
			var distance := start.distance_to(available[i])
			if distance < nearest and away.dot(available[i] - start) > 0 and clear_path(start, available[i]):
				nearest = distance
				chosen = i
		if chosen >= 0:
			goal = available.pop_at(chosen)
			sheltered += 1
		soldier["goal"] = goal
		soldier["state"] = "run"


func update(game_delta: float) -> void:
	if game_delta <= 0.0:
		return
	_time += game_delta
	var origin := Vector2((get_parent() as Node3D).position.x, (get_parent() as Node3D).position.z)
	for soldier in _soldiers:
		var moving := false
		var facing := Vector2.ZERO
		match soldier["state"]:
			"patrol":
				if soldier["wait"] > 0.0:
					soldier["wait"] -= game_delta
				else:
					var length: float = float(soldier["arc"]) * float(soldier["radius"])
					soldier["t"] += soldier["dir"] * float(_settings["walk_speed"]) * game_delta / length
					if soldier["t"] >= 1.0 or soldier["t"] <= 0.0:
						soldier["t"] = clampf(soldier["t"], 0.0, 1.0)
						soldier["dir"] *= -1.0
						soldier["wait"] = float(_settings["pause_seconds"]) * (1.0 + int(soldier["index"]) % 3 * 0.5)
					var angle: float = soldier["home"] + (soldier["t"] - 0.5) * soldier["arc"]
					var next: Vector2 = origin + Vector2.from_angle(angle) * float(soldier["radius"])
					facing = next - soldier["pos"]
					soldier["pos"] = next
					moving = true
			"run":
				var to: Vector2 = soldier["goal"] - soldier["pos"]
				var step: float = float(_settings["run_speed"]) * game_delta
				if to.length() <= step:
					soldier["pos"] = soldier["goal"]
					soldier["state"] = "prone"
				else:
					soldier["pos"] += to.normalized() * step
					facing = to
					moving = true
		_place(soldier, facing, moving)


func _place(soldier: Dictionary, facing: Vector2, moving: bool) -> void:
	var node: Node3D = soldier["node"]
	var at: Vector2 = soldier["pos"]
	var parent := (get_parent() as Node3D).position
	node.position = Vector3(at.x, _terrain.get_surface(at), at.y) - parent
	if facing.length() > 0.001:
		node.rotation.y = atan2(-facing.x, -facing.y)
	var prone: bool = soldier["state"] == "prone"
	node.rotation.x = -PI / 2.0 * 0.92 if prone else 0.0   # yüzüstü yatar
	if prone:
		node.position.y += 0.25 * node.scale.y
	var swing := sin(_time * (11.0 if soldier["state"] == "run" else 6.5) + int(soldier["index"])) * (0.6 if moving else 0.0)
	soldier["legs"][0].rotation.x = swing
	soldier["legs"][1].rotation.x = -swing


static func _build_meshes() -> void:
	if _body_mesh != null:
		return
	if ResourceLoader.exists(SOLDIER_PATH):   # Blender modeli: gövde ve tek bacak (kalça eklemi "LegHip")
		var source: Node3D = (load(SOLDIER_PATH) as PackedScene).instantiate()
		_body_mesh = _merge(source.get_node("Soldier"), Vector3.ZERO)
		var leg: Node3D = source.get_node("SoldierLeg")
		_leg_mesh = _merge(leg, (leg.get_node("LegHip") as Node3D).position)
		source.free()
		return
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(body, Vector3(0.44, 0.58, 0.26), Vector3(0, 1.17, 0), UNIFORM)        # gövde
	_box(body, Vector3(0.46, 0.3, 0.3), Vector3(0, 1.22, 0.01), GEAR)           # yelek
	_box(body, Vector3(0.3, 0.36, 0.14), Vector3(0, 1.2, 0.2), GEAR)            # sırt çantası
	_box(body, Vector3(0.2, 0.22, 0.22), Vector3(0, 1.6, 0), SKIN)              # baş
	_box(body, Vector3(0.28, 0.12, 0.3), Vector3(0, 1.74, 0), GEAR)             # miğfer
	for side in [-1.0, 1.0]:
		_box(body, Vector3(0.12, 0.5, 0.12), Vector3(side * 0.28, 1.14, -0.08), UNIFORM)   # kollar öne
	_box(body, Vector3(0.06, 0.08, 0.78), Vector3(0.12, 1.05, -0.32), DARK)     # tüfek
	_box(body, Vector3(0.4, 0.14, 0.24), Vector3(0, 0.86, 0), TROUSERS)         # kalça
	_body_mesh = _commit(body)
	var leg := SurfaceTool.new()
	leg.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(leg, Vector3(0.16, 0.72, 0.18), Vector3(0, -0.36, 0), TROUSERS)
	_box(leg, Vector3(0.17, 0.14, 0.28), Vector3(0, -0.79, -0.04), DARK)       # bot
	_leg_mesh = _commit(leg)


## Modeldeki parçaları tek yüzeyli ağda birleştirir (asker başına az çizim çağrısı): malzemenin rengi pişmiş ortam
## kapanmasıyla çarpılıp köşe rengine yazılır. origin ağın yeni sıfır noktasıdır.
static func _merge(holder: Node3D, origin: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for child in holder.get_children():
		var part := child as MeshInstance3D
		if part == null or part.mesh.get_surface_count() == 0:
			continue
		var source_mat := part.mesh.surface_get_material(0)
		var color: Color = PAINT.get(source_mat.resource_name if source_mat != null else "", PAINT["uniform"])[0]
		var arrays := part.mesh.surface_get_arrays(0)
		var place := Transform3D(Basis(), -origin) * part.transform
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var shades: Variant = arrays[Mesh.ARRAY_COLOR]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		var order: Array = Array(indices) if indices != null else range(points.size())
		for i in order:
			var ao: float = (shades as PackedColorArray)[i].r if shades != null else 1.0
			surface.set_color(Color(color.r * ao, color.g * ao, color.b * ao))
			surface.set_normal((place.basis * normals[i]).normalized())
			surface.add_vertex(place * points[i])
	return _commit(surface)


static func _commit(surface: SurfaceTool) -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true   # renkler sRGB yazıldı
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	return surface.commit()


## Renkli kutu: altı yüz, düz normaller.
static func _box(surface: SurfaceTool, size: Vector3, center: Vector3, color: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.FORWARD], [Vector3.LEFT, Vector3.UP, Vector3.BACK],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.RIGHT], [Vector3.FORWARD, Vector3.UP, Vector3.LEFT],
	]
	for face in faces:
		var normal: Vector3 = face[0]
		var up: Vector3 = face[1]
		var right: Vector3 = face[2]
		var c: Vector3 = center + normal * h
		var corners := []
		for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			corners.append(c + right * (k[0] * h) + up * (k[1] * h))
		for index in [0, 2, 1, 0, 3, 2]:
			surface.set_color(color)
			surface.set_normal(normal)
			surface.add_vertex(corners[index])
