extends Node3D
## Yol ağının 3D görüntüsü: her yol parçası araziye oturan bir şerit, iki yanı toprak dolgu; kavşaklar yuvarlak yama.
## Yalnızca görünümdür (KURALLAR §91). Köprünün tabliyesi köprü modelindedir, şerit çizilmez.

const SHADER := preload("res://scripts/view3d/road.gdshader")
const CHUNK := 40          # bir ağdaki nokta sayısı: kameranın görmediği parça çizilmez
const CORNERS := 18

var _planner: RefCounted
var _terrain: RefCounted
var _materials := {}


func build(planner: RefCounted, terrain: RefCounted, settings: Dictionary, wet := false) -> void:
	_planner = planner
	_terrain = terrain
	for kind in settings["widths"]:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("paved", kind == "main")
		material.set_shader_parameter("wet", wet)
		material.set_shader_parameter("half_width", planner.half_width(kind))
		_materials[kind] = material
	var reach := float(settings["draw_distance"])
	var joints := {}   # düğüm → en geniş yol türü
	for edge in planner.edges:
		if edge["bridge"] != null:
			continue
		for id in [edge["a"], edge["b"]]:
			if joints.get(id, "track") == "track":
				joints[id] = edge["kind"]
		var count: int = (edge["path"] as PackedVector2Array).size()
		var from := 0
		while from < count - 1:
			var to := mini(from + CHUNK, count - 1)
			_add(_strip(edge, from, to), str(edge["kind"]), reach)
			from = to
	for id in joints:
		if float(planner._levels[id]) == planner.NO_LEVEL:   # köprü ve saha ucunda yama yok
			_add(_patch(id, str(joints[id])), str(joints[id]), reach)


func _add(mesh: ArrayMesh, kind: String, reach: float) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _materials[kind]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = reach
	instance.visibility_range_end_margin = 100.0
	add_child(instance)


## Kesit: sol dolgu eteği, sol kenar, orta, sağ kenar, sağ dolgu eteği.
func _strip(edge: Dictionary, from: int, to: int) -> ArrayMesh:
	var path: PackedVector2Array = edge["path"]
	var half: float = _planner.half_width(str(edge["kind"]))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(from, to + 1):
		var side := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).orthogonal().normalized()
		var height: float = edge["heights"][i]
		var along: float = edge["along"][i]
		# Yüzey yönü elle verilir: parça sınırında ve kıvrımda gölge dikişi olmaz.
		var before := maxi(i - 1, 0)
		var after := mini(i + 1, path.size() - 1)
		var rise: float = (edge["heights"][after] - edge["heights"][before]) / maxf(edge["along"][after] - edge["along"][before], 0.1)
		var forward := Vector3(-side.y, 0, side.x) if Vector2(-side.y, side.x).dot(path[after] - path[before]) > 0.0 else Vector3(side.y, 0, -side.x)
		var up := (Vector3.UP - forward * rise).normalized()
		for column in 5:
			var across: float = [-1.0, -1.0, 0.0, 1.0, 1.0][column]
			var at := path[i] + side * half * across
			var y := height
			var uv := across
			if column == 0 or column == 4:
				var foot := _foot(at, side * across, height)
				at = foot[0]
				y = foot[1]
				uv = across * (1.0 + maxf(0.5, foot[2] / half))
			surface.set_uv(Vector2(uv, along))
			surface.set_normal((up + Vector3(side.x, 0, side.y) * signf(across) * 0.45).normalized() if column == 0 or column == 4 else up)
			surface.add_vertex(Vector3(at.x, y, at.y))
	for i in to - from:
		for k in 4:
			var a := i * 5 + k
			for index in [a, a + 1, a + 5, a + 1, a + 6, a + 5]:
				surface.add_index(index)
	return surface.commit()


## Dolgu eteği: kenardan dışa doğru 1'e 1,4 eğimle araziye iner, biraz altına girer. [konum, yükseklik, uzaklık]
func _foot(edge_at: Vector2, out: Vector2, height: float) -> Array:
	var distance := 2.0
	for step in 3:
		var drop: float = height - _terrain.get_surface(edge_at + out * distance)
		distance = clampf(drop * 1.4, 2.0, 40.0)
	var at := edge_at + out * distance
	return [at, minf(height, _terrain.get_surface(at)) - 1.0, distance]


func _patch(id: int, kind: String) -> ArrayMesh:
	var at: Vector2 = _planner.nodes[id]
	var height: float = _planner.node_height(id) + 0.06
	var half: float = _planner.half_width(kind)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	surface.set_uv(Vector2(0.3, -1.0))
	surface.add_vertex(Vector3(at.x, height, at.y))
	# Asfaltta yama yol genişliğinde biter (yolun üstünden toprak çizgisi geçmesin); toprak yolda kenarı araziye karışır.
	var rings := [[1.0, 0.8]] if kind == "main" else [[1.0, 0.84], [1.25, 1.0]]
	for ring in rings:
		for i in CORNERS:
			var out := Vector2.from_angle(TAU * i / CORNERS)
			var p: Vector2 = at + out * half * float(ring[0])
			surface.set_uv(Vector2(ring[1], -1.0))
			surface.add_vertex(Vector3(p.x, height if ring[0] == 1.0 else height - 0.12, p.y))
	for i in CORNERS:
		var n := (i + 1) % CORNERS
		var order := [0, 1 + i, 1 + n]
		if rings.size() > 1:
			order.append_array([1 + i, 1 + CORNERS + i, 1 + n, 1 + n, 1 + CORNERS + i, 1 + CORNERS + n])
		for index in order:
			surface.add_index(index)
	return surface.commit()
