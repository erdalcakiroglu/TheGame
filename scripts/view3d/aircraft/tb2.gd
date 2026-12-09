extends RefCounted
## Bayraktar TB2 görünümü: kanat 12 m, boy 6,5 m, yükseklik 2,2 m; çift kuyruk kirişi, ters V kuyruk, itici pervane.
## Gövde Blender'da kurulan modelden gelir (tools/blender/tb2_model.py → MODEL_PATH); model yoksa eski kod
## çizimine düşülür. Pervane, mühimmat istasyonları, seyir ışıkları ve gövde yazısı koddan eklenir.
## Hareket (TB2-3): kumanda yüzeyleri menteşe ekseninde, tekerler dingilde döner; çakarlar yanıp söner.
## Bunları sahne (aircraft_view.gd) gövdenin "controls", "wheels", "lights" bilgilerinden okur.

const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Models := preload("res://scripts/view3d/models.gd")

const MODEL_PATH := "res://assets/models/aircraft/tb2.glb"
const MODEL_GROUND := 0.95   # tb2_model.py GROUND ile aynı
const STATIONS := [1.55, 2.2]   # kanat altı istasyonları (m); tb2_model.py STATIONS, STATION_Y, STATION_Z ile aynı
const STATION_Y := -0.15
const STATION_Z := 0.22
# Kumanda yüzeyi → [tür, taraf]. Menteşe uçları modelde "<ad>HingeA" ve "<ad>HingeB" noktalarıdır.
const CONTROLS := {"AileronL": ["aileron", -1.0], "AileronR": ["aileron", 1.0],
	"RuddervatorL": ["tail", -1.0], "RuddervatorR": ["tail", 1.0]}
const WHEELS := ["Nose", "MainL", "MainR"]   # modelde "Spin<ad>" dönme merkezi, "<ad>Tire/Hub/Bolts*" parçaları
const STROBES := [Vector3(-6.0, 0.54, 0.13), Vector3(6.0, 0.54, 0.13)]    # kanat ucu beyaz çakar
const BEACONS := [Vector3(0, 1.37, 3.31), Vector3(0, -0.345, 0.35)]       # kuyruk ve karın kırmızı döner ışığı

const FUSELAGE := [
	[-2.90, 0.015, 0.015, 0.015, -0.04], [-2.80, 0.15, 0.12, 0.12, -0.04], [-2.55, 0.27, 0.24, 0.21, -0.02],
	[-2.05, 0.37, 0.38, 0.29, 0.01], [-1.35, 0.42, 0.46, 0.33, 0.03], [-0.55, 0.50, 0.40, 0.35, 0.03],
	[0.35, 0.50, 0.37, 0.33, 0.04], [1.15, 0.36, 0.30, 0.26, 0.05], [1.75, 0.20, 0.19, 0.18, 0.05],
	[1.95, 0.13, 0.13, 0.13, 0.05],
]
const WING := [
	[0.25, -0.72, 1.55, 0.17, 0.17], [0.55, -0.50, 1.20, 0.19, 0.15], [1.15, -0.40, 0.98, 0.21, 0.14],
	[3.40, -0.30, 0.78, 0.27, 0.13], [5.65, -0.19, 0.52, 0.34, 0.12], [5.90, -0.13, 0.40, 0.35, 0.11],
	[6.00, 0.00, 0.17, 0.355, 0.08],
]


static func build(title: String) -> Node3D:
	if ResourceLoader.exists(MODEL_PATH):
		return _build_model(title)
	return _build_code(title)


static func _build_model(title: String) -> Node3D:
	var root := Kit.root(MODEL_GROUND)
	var skin := _paint(Color(0.64, 0.67, 0.70))
	var materials := {
		"skin": skin,
		"skin_light": _paint(Color(0.70, 0.72, 0.74)),
		"camera": Models.material(Color(0.66, 0.67, 0.69), 0.36, 0.35),
		"dark": Kit.dark(),
		"metal": Models.material(Color(0.66, 0.68, 0.71), 0.34, 0.55),
		"rubber": Models.material(Color(0.03, 0.03, 0.035), 0.85, 0.0),
		"glass": Models.material(Color(0.02, 0.05, 0.09), 0.04, 0.9),
		"red": Models.material(Color(0.72, 0.06, 0.07), 0.5, 0.0),
		"white": Models.material(Color(0.93, 0.93, 0.92), 0.5, 0.0),
	}
	var model: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
	model.name = "Model"
	root.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) if mesh.mesh.get_surface_count() > 0 else null
		mesh.material_override = materials.get(source.resource_name if source != null else "", skin)
	# Sahne iniş takımını gövdenin doğrudan çocuğu olarak arar (havada gizler).
	var gear := model.get_node("Gear")
	for node in [gear] + gear.find_children("*", "", true, false):
		node.owner = null
	model.remove_child(gear)
	root.add_child(gear)
	var hull: MeshInstance3D = model.get_node("Fuselage")
	Kit.side_names(root, hull.mesh, title, 0.0, -1.55, 0.17, Color(0.07, 0.08, 0.1))
	var light: Material = materials["skin_light"]
	for side in [-1.0, 1.0]:
		for x in STATIONS:
			Kit.munition(root, Vector3(side * x, STATION_Y, STATION_Z), 0.28, light)
			# Pilon modelde (mühimmat atılınca da kalır); istasyonun kendi askısı gizlenir.
			var station: Node3D = root.get_child(root.get_child_count() - 1)
			station.get_child(0).visible = false
	Kit.lamps(root, Vector3(5.99, 0.538, 0.03))
	Kit.propeller(root, Vector3(0, 0.175, 1.30), 0.8, 2, true, materials["metal"])
	root.set_meta("controls", _controls(model))
	root.set_meta("wheels", _wheels(gear))
	root.set_meta("lights", _lights(root))
	root.set_meta("smooth_motion", true)
	return root


## Kumanda yüzeylerini menteşe noktasındaki döndürücüye taşır. Parça yerinde kalır (döndürücü × parça = birim):
## boya ve isabet izi gövdeyle aynı koordinatta çalışmaya devam eder.
## Her kayıt: pivot, axis (menteşe yönü), sign (+ açı firar kenarını "up" yönüne götürür), kind, side.
static func _controls(model: Node3D) -> Array:
	var result := []
	for name: String in CONTROLS:
		var part: Node3D = model.get_node_or_null(name)
		if part == null:
			continue
		var a: Vector3 = model.get_node(name + "HingeA").position
		var b: Vector3 = model.get_node(name + "HingeB").position
		var axis := (b - a).normalized()
		var side: float = CONTROLS[name][1]
		var up := Vector3.UP
		if CONTROLS[name][0] == "tail":   # ters V: yüzeyin dış ve yukarı yönü
			up = axis.cross(Vector3.BACK).normalized()
			if up.x * side < 0.0:
				up = -up
		var pivot := _pivot(model, [part], a, name + "Pivot")
		result.append({"pivot": pivot, "axis": axis, "sign": signf(axis.cross(Vector3.BACK).dot(up)),
			"kind": CONTROLS[name][0], "side": side})
	return result


## Teker parçalarını dingil merkezindeki döndürücüye taşır. Her kayıt: pivot, radius (m, gövde ölçeği).
static func _wheels(gear: Node3D) -> Array:
	var result := []
	for name: String in WHEELS:
		var marker: Node3D = gear.get_node_or_null("Spin" + name)
		if marker == null:
			continue
		var parts: Array = []
		for suffix in ["Tire", "Hub", "BoltsA", "BoltsB"]:
			var part := gear.get_node_or_null(name + suffix)
			if part != null:
				parts.append(part)
		var tire: MeshInstance3D = gear.get_node(name + "Tire")
		result.append({"pivot": _pivot(gear, parts, marker.position, "Wheel" + name),
			"radius": tire.get_aabb().size.y / 2.0})
	return result


static func _pivot(parent: Node3D, parts: Array, at: Vector3, name: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = name
	pivot.position = at
	parent.add_child(pivot)
	for part: Node3D in parts:
		for node in [part] + part.find_children("*", "", true, false):
			node.owner = null
		part.get_parent().remove_child(part)
		pivot.add_child(part)
		part.position -= at
	return pivot


## Kanat ucu beyaz çakarlar ve kırmızı döner ışıklar: kendi ışığı yok, parlayan nokta ve hale.
## Başlangıçta sönüktür; sahne yakıp söndürür. Her kayıt: node, kind ("strobe" | "beacon").
static func _lights(root: Node3D) -> Array:
	var result := []
	for at: Vector3 in STROBES:
		result.append({"node": _flash(root, at, Color(1.0, 0.97, 0.9), 1.1), "kind": "strobe"})
	for at: Vector3 in BEACONS:
		result.append({"node": _flash(root, at, Color(1.0, 0.12, 0.08), 0.8), "kind": "beacon"})
	return result


static func _flash(parent: Node3D, at: Vector3, color: Color, size: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Flash%d" % parent.get_child_count()
	node.position = at
	node.visible = false
	parent.add_child(node)
	var core := Models.material(color, 0.3)
	core.emission_enabled = true
	core.emission = color
	core.emission_energy_multiplier = 6.0
	Kit.ball(node, Vector3.ZERO, 0.035, core)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.albedo_texture = texture
	halo.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var glow := Models.part(node, quad, Vector3.ZERO, halo)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## TB2 boyası: açık gri, seyrek panel çizgisi (kompozit gövde), pişmiş ortam kapanması.
static func _paint(color: Color) -> ShaderMaterial:
	var paint := Kit.skin(color)
	paint.set_shader_parameter("panel_size", Vector2(1.35, 0.95))
	paint.set_shader_parameter("line_dark", 0.22)
	paint.set_shader_parameter("roughness", 0.36)
	paint.set_shader_parameter("metallic", 0.12)
	paint.set_shader_parameter("ao_strength", 1.0)
	return paint


## Blender modeli bulunamazsa kullanılan eski kod çizimi.
static func _build_code(title: String) -> Node3D:
	var root := Kit.root(1.09)
	var skin := Kit.skin(Color(0.60, 0.63, 0.66))
	var light := Kit.skin(Color(0.68, 0.70, 0.72))
	var dark := Kit.dark()
	var hull := Kit.fuselage(FUSELAGE)
	Kit.add(root, hull, skin)
	Kit.side_names(root, hull, title, 0.02, -1.3, 0.17, Color(0.07, 0.08, 0.1))
	for side in [-1.0, 1.0]:
		Kit.wing(root, WING, side, skin)
		Kit.add(root, Kit.tube([[Vector3(side * 1.15, 0.17, -0.25), 0.02], [Vector3(side * 1.15, 0.17, 0.0), 0.095],
			[Vector3(side * 1.15, 0.18, 0.9), 0.105], [Vector3(side * 1.15, 0.2, 2.6), 0.07],
			[Vector3(side * 1.15, 0.2, 3.42), 0.06], [Vector3(side * 1.15, 0.2, 3.55), 0.015]]), light)
		# Ters V kuyruk: iki kirişten yukarıda ortada birleşir.
		var foot := Vector3(side * 1.17, 0.19, 2.86)
		var apex := Vector3(0, 1.12, 3.08)
		Kit.fin(root, [[foot, 0.66, 0.09], [foot.lerp(apex, 0.5), 0.54, 0.09], [apex, 0.42, 0.09]], skin)
		for x in [1.75, 2.45]:
			Kit.munition(root, Vector3(side * x, -0.1, 0.0), 0.2, light)
		# Gövde yanı hava girişi
		Kit.add(root, Kit.tube([[Vector3(side * 0.44, -0.06, 0.22), 0.09], [Vector3(side * 0.47, -0.06, 0.55), 0.10],
			[Vector3(side * 0.34, -0.05, 1.15), 0.02]]), skin)
		Models.part(root, Kit.disc(0.075), Vector3(side * 0.44, -0.06, 0.215), dark, Vector3(PI / 2.0, 0, 0))
	Kit.lamps(root, Vector3(5.99, 0.355, 0.05))
	Kit.turret(root, Vector3(0, -0.50, -1.95), 0.23, Color(0.16, 0.17, 0.19))
	for z in [-0.9, 0.7]:
		Models.part(root, Models.box(Vector3(0.02, 0.2, 0.13)), Vector3(0, 0.5, z), dark, Vector3(-0.25, 0, 0))
	Kit.ball(root, Vector3(0, 0.45, -1.4), 0.09, light)
	var probe := Models.part(root, Models.cylinder(0.008, 0.012, 0.35, 6), Vector3(0.17, -0.02, -2.9), Kit.metal(),
		Vector3(PI / 2.0, 0, 0))
	probe.name = "Probe"
	Kit.propeller(root, Vector3(0, 0.05, 2.07), 0.78, 2, true, Kit.metal())
	Kit.gear(root, [[Vector3(0, -0.25, -1.45), Vector3(0, -0.92, -1.55)], [Vector3(-0.35, -0.18, 0.35), Vector3(-0.85, -0.92, 0.4)],
		[Vector3(0.35, -0.18, 0.35), Vector3(0.85, -0.92, 0.4)]], 0.17)
	return root
