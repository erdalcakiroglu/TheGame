extends RefCounted
## 3D denemesi: Bayraktar TB2 görünümlü, kodla üretilen model. Ölçüler metredir
## (kanat açıklığı 12 m, boy 6,5 m); burnu -Z yönündedir. Yalnızca görünümdür.
## "Propeller" (döner) ve "Gear" (iniş takımı) düğümleri sahne tarafından kullanılır.

const Models := preload("res://scripts/proto3d/models.gd")
const SKIN_SHADER := preload("res://scripts/proto3d/aircraft_skin.gdshader")

const RING := 28
## Gövde kesitleri: [z, yarı genişlik, üst, alt, merkez yüksekliği]
const FUSELAGE := [
	[-2.90, 0.015, 0.015, 0.015, -0.04], [-2.80, 0.15, 0.12, 0.12, -0.04], [-2.55, 0.27, 0.24, 0.21, -0.02],
	[-2.05, 0.37, 0.38, 0.29, 0.01], [-1.35, 0.42, 0.46, 0.33, 0.03], [-0.55, 0.50, 0.40, 0.35, 0.03],
	[0.35, 0.50, 0.37, 0.33, 0.04], [1.15, 0.36, 0.30, 0.26, 0.05], [1.75, 0.20, 0.19, 0.18, 0.05],
	[1.95, 0.13, 0.13, 0.13, 0.05],
]
## Kanat kesitleri (sağ yarı): [x, hücum kenarı z, veter, yükseklik, kalınlık oranı]
const WING := [
	[0.25, -0.72, 1.55, 0.17, 0.17], [0.55, -0.50, 1.20, 0.19, 0.15], [1.15, -0.40, 0.98, 0.21, 0.14],
	[3.40, -0.30, 0.78, 0.27, 0.13], [5.65, -0.19, 0.52, 0.34, 0.12], [5.90, -0.13, 0.40, 0.35, 0.11],
	[6.00, 0.00, 0.17, 0.355, 0.08],
]


static func build() -> Node3D:
	var root := Node3D.new()
	var skin := _skin(Color(0.60, 0.63, 0.66))
	var light := _skin(Color(0.68, 0.70, 0.72))
	var dark := Models.material(Color(0.045, 0.048, 0.055), 0.35, 0.5)
	var metal := Models.material(Color(0.32, 0.33, 0.35), 0.3, 0.85)
	var glass := Models.material(Color(0.02, 0.05, 0.09), 0.04, 0.9)
	_add(root, _fuselage(), skin)
	for side in [-1.0, 1.0]:
		var wing: Array = []
		for s in WING:
			wing.append(_section(Vector3(side * s[0], s[3], s[1]), Vector3(0, 0, s[2]), Vector3.UP, s[4]))
		_add(root, _loft(wing), skin)
		_add(root, _tube([[Vector3(side * 1.15, 0.17, -0.25), 0.02], [Vector3(side * 1.15, 0.17, 0.0), 0.095],
			[Vector3(side * 1.15, 0.18, 0.9), 0.105], [Vector3(side * 1.15, 0.2, 2.6), 0.07],
			[Vector3(side * 1.15, 0.2, 3.42), 0.06], [Vector3(side * 1.15, 0.2, 3.55), 0.015]]), light)
		# Ters V kuyruk: iki kirişten yukarıda ortada birleşir.
		var foot := Vector3(side * 1.17, 0.19, 2.86)
		var apex := Vector3(0, 1.12, 3.08)
		var across := (apex - foot).cross(Vector3.BACK).normalized()
		_add(root, _loft([_section(foot, Vector3(0, 0, 0.66), across, 0.09),
			_section(foot.lerp(apex, 0.5), Vector3(0, 0, 0.54), across, 0.09),
			_section(apex, Vector3(0, 0, 0.42), across, 0.09)]), skin)
		# Kanat altı askı noktaları ve mühimmat
		for x in [1.75, 2.45]:
			var at := Vector3(side * x, -0.02, 0.0)
			Models.part(root, Models.box(Vector3(0.05, 0.2, 0.42)), at + Vector3(0, 0.12, 0.05), metal)
			_munition(root, at + Vector3(0, -0.08, 0), light, dark)
		# Kanat ucu seyir ışığı
		var lamp := Models.material(Color(1.0, 0.1, 0.08) if side < 0 else Color(0.1, 1.0, 0.25), 0.2)
		lamp.emission_enabled = true
		lamp.emission = lamp.albedo_color
		lamp.emission_energy_multiplier = 2.5
		_ball(root, Vector3(side * 5.99, 0.355, 0.05), 0.035, lamp)
		# Gövde yanı hava girişi
		_add(root, _tube([[Vector3(side * 0.44, -0.06, 0.22), 0.09], [Vector3(side * 0.47, -0.06, 0.55), 0.10],
			[Vector3(side * 0.34, -0.05, 1.15), 0.02]]), skin)
		Models.part(root, _disc(0.075), Vector3(side * 0.44, -0.06, 0.215), dark, Vector3(PI / 2.0, 0, 0))
	# Burun altı elektro-optik kamera küresi
	Models.part(root, Models.cylinder(0.15, 0.17, 0.16), Vector3(0, -0.32, -1.95), metal)
	_ball(root, Vector3(0, -0.50, -1.95), 0.23, Models.material(Color(0.16, 0.17, 0.19), 0.28, 0.55))
	for lens in [[Vector3(-0.07, -0.50, -2.155), 0.085], [Vector3(0.09, -0.47, -2.15), 0.055], [Vector3(0.07, -0.59, -2.13), 0.035]]:
		Models.part(root, _disc(lens[1]), lens[0], glass, Vector3(PI / 2.0, 0, 0))
	# Antenler ve burun sensör çubuğu
	for z in [-0.9, 0.7]:
		Models.part(root, Models.box(Vector3(0.02, 0.2, 0.13)), Vector3(0, 0.5, z), dark, Vector3(-0.25, 0, 0))
	_ball(root, Vector3(0, 0.45, -1.4), 0.09, light)
	Models.part(root, Models.cylinder(0.008, 0.012, 0.35, 6), Vector3(0.17, -0.02, -2.9), metal, Vector3(PI / 2.0, 0, 0))
	root.add_child(_propeller(dark, metal))
	root.add_child(_gear(metal, dark))
	return root


static func _fuselage() -> ArrayMesh:
	var rings: Array = []
	for i in FUSELAGE.size() - 1:
		for k in 4:
			rings.append(_fuselage_ring(i, k / 4.0))
	rings.append(_fuselage_ring(FUSELAGE.size() - 2, 1.0))
	return _loft(rings)


## Verilen kesitler arasını yumuşatarak (Catmull-Rom) ara kesit üretir.
static func _fuselage_ring(index: int, t: float) -> PackedVector3Array:
	var values: Array = []
	for column in 5:
		var p0: float = FUSELAGE[maxi(index - 1, 0)][column]
		var p1: float = FUSELAGE[index][column]
		var p2: float = FUSELAGE[index + 1][column]
		var p3: float = FUSELAGE[mini(index + 2, FUSELAGE.size() - 1)][column]
		var value := cubic_interpolate(p1, p2, p0, p3, t)
		if column == 0:
			value = lerpf(p1, p2, t)
		elif column < 4:
			value = maxf(value, 0.01)
		values.append(value)
	var ring := PackedVector3Array()
	for j in RING:
		var angle := TAU * j / RING
		var c := cos(angle)
		var s := sin(angle)
		# Köşeleri hafif dolgun elips: gövde yanları düzleşir.
		ring.append(Vector3(signf(c) * pow(absf(c), 0.85) * values[1],
			values[4] + signf(s) * pow(absf(s), 0.85) * (values[2] if s > 0 else values[3]), values[0]))
	return ring


## Kanat profili: hücum kenarı noktasından veter boyunca; `up` kalınlık yönüdür.
static func _section(leading: Vector3, chord: Vector3, up: Vector3, thickness: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var half := RING / 2
	for j in RING:
		var upper := j <= half
		var x := (1.0 - cos(PI * (float(j) / half if upper else float(RING - j) / half))) / 2.0
		var y := 5.0 * thickness * (0.2969 * sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * pow(x, 3) - 0.1015 * pow(x, 4))
		var camber := 0.07 * x * (1.0 - x)
		ring.append(leading + chord * x + up * (camber + (y if upper else -y)) * chord.length())
	return ring


## Yuvarlak kesitli çubuk: [[merkez, yarıçap], ...], eksen kabaca Z boyuncadır.
static func _tube(points: Array, sides := 14) -> ArrayMesh:
	var rings: Array = []
	for point in points:
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU * j / sides
			ring.append(point[0] + Vector3(cos(angle), sin(angle), 0) * point[1])
		rings.append(ring)
	return _loft(rings)


## Kesit halkalarını birleştirip uçları kapatır; yüzeylerin dışa bakmasını kendisi sağlar.
static func _loft(rings: Array) -> ArrayMesh:
	var count: int = rings[0].size()
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var along := 0.0
	for r in rings.size():
		if r > 0:
			along += _centre(rings[r]).distance_to(_centre(rings[r - 1]))
		var around := 0.0
		for j in count + 1:   # son nokta ilkinin kopyası: doku dikişi
			if j > 0:
				around += rings[r][j % count].distance_to(rings[r][j - 1])
			vertices.append(rings[r][j % count])
			uvs.append(Vector2(along, around))
	var row := count + 1
	for r in rings.size() - 1:
		for j in count:
			var a := r * row + j
			indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	for end in [0, rings.size() - 1]:
		var middle := vertices.size()
		vertices.append(_centre(rings[end]))
		uvs.append(Vector2.ZERO)
		for j in count:
			var a: int = end * row + j
			indices.append_array([middle, a, a + 1] if end == 0 else [middle, a + 1, a])
	var volume := 0.0
	for i in range(0, indices.size(), 3):
		volume += vertices[indices[i]].dot(vertices[indices[i + 1]].cross(vertices[indices[i + 2]]))
	if volume > 0.0:   # Godot'da ön yüz saat yönündedir
		for i in range(0, indices.size(), 3):
			var swap := indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = swap
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in vertices.size():
		surface.set_smooth_group(0)
		surface.set_uv(uvs[i])
		surface.add_vertex(vertices[i])
	for index in indices:
		surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


static func _centre(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in ring:
		sum += point
	return sum / ring.size()


static func _propeller(dark: Material, metal: Material) -> Node3D:
	var propeller := Node3D.new()
	propeller.name = "Propeller"
	propeller.position = Vector3(0, 0.05, 2.07)
	_add(propeller, _tube([[Vector3(0, 0, -0.12), 0.13], [Vector3(0, 0, 0.08), 0.11], [Vector3(0, 0, 0.24), 0.015]]), metal)
	for side in [-1.0, 1.0]:
		var blade: Array = []
		for s in [[0.08, 0.09, 0.10], [0.30, 0.15, 0.09], [0.60, 0.12, 0.07], [0.78, 0.05, 0.06]]:
			blade.append(_section(Vector3(-s[1] / 2.0 * side, side * s[0], 0), Vector3(side * s[1], 0, s[1] * 0.35),
				Vector3.BACK, s[2]))
		_add(propeller, _loft(blade), dark)
	var blur := StandardMaterial3D.new()   # dönen pervanenin soluk izi
	blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	blur.albedo_color = Color(0.1, 0.11, 0.12, 0.13)
	var disc := Models.part(propeller, _disc(0.78), Vector3.ZERO, blur, Vector3(PI / 2.0, 0, 0))
	disc.name = "Blur"
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return propeller


## Üç tekerlekli iniş takımı; havadayken sahne bu düğümü gizler.
static func _gear(metal: Material, dark: Material) -> Node3D:
	var gear := Node3D.new()
	gear.name = "Gear"
	for leg in [[Vector3(0, -0.25, -1.45), Vector3(0, -0.92, -1.55)], [Vector3(-0.35, -0.18, 0.35), Vector3(-0.85, -0.92, 0.4)],
			[Vector3(0.35, -0.18, 0.35), Vector3(0.85, -0.92, 0.4)]]:
		var down: Vector3 = leg[1] - leg[0]
		var strut := Models.part(gear, Models.cylinder(0.035, 0.035, down.length(), 8), leg[0] + down / 2.0, metal)
		strut.quaternion = Quaternion(Vector3.UP, -down.normalized())
		Models.part(gear, Models.cylinder(0.17, 0.17, 0.11, 18), leg[1], dark, Vector3(0, 0, PI / 2.0))
		Models.part(gear, Models.cylinder(0.07, 0.07, 0.125, 12), leg[1], metal, Vector3(0, 0, PI / 2.0))
	return gear


static func _munition(parent: Node3D, at: Vector3, body: Material, dark: Material) -> void:
	_add(parent, _tube([[at + Vector3(0, 0, -0.52), 0.01], [at + Vector3(0, 0, -0.42), 0.065],
		[at + Vector3(0, 0, 0.42), 0.075], [at + Vector3(0, 0, 0.50), 0.04]], 10), body)
	Models.part(parent, Models.cylinder(0.078, 0.078, 0.05, 10), at + Vector3(0, 0, -0.30), dark, Vector3(PI / 2.0, 0, 0))
	for turn in [PI / 4.0, -PI / 4.0]:
		Models.part(parent, Models.box(Vector3(0.32, 0.012, 0.14)), at + Vector3(0, 0, 0.38), dark, Vector3(0, 0, turn))


static func _skin(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SKIN_SHADER
	material.set_shader_parameter("paint", color)
	return material


static func _add(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	return Models.part(parent, mesh, Vector3.ZERO, material)


static func _ball(parent: Node3D, at: Vector3, radius: float, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	Models.part(parent, mesh, at, material)


static func _disc(radius: float) -> CylinderMesh:
	return Models.cylinder(radius, radius, 0.012, 24)
