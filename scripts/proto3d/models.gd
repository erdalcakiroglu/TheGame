extends RefCounted
## 3D denemesi: geçici modeller (uçak, ağaç, hava savunması, bina). Gerçek modellerin yerini tutar.

const MapView := preload("res://scripts/entities/map_view.gd")


static func material(color: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	return result


static func part(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.rotation = rotation
	instance.material_override = mat
	parent.add_child(instance)
	return instance


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func cylinder(top: float, bottom: float, height: float, sides := 16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	return mesh


## Uzun düz kanatlı, V kuyruklu insansız uçak; burnu -Z yönünde. Ölçek görünürlük için abartılıdır.
static func aircraft() -> Node3D:
	var root := Node3D.new()
	var skin := material(Color(0.72, 0.75, 0.78), 0.35, 0.35)
	var dark := material(Color(0.08, 0.09, 0.1), 0.3, 0.2)
	var body := CapsuleMesh.new()
	body.radius = 1.5
	body.height = 15.0
	part(root, body, Vector3.ZERO, skin, Vector3(PI / 2.0, 0, 0))
	part(root, box(Vector3(30, 0.28, 2.6)), Vector3(0, 0.7, -0.2), skin)
	for side in [-1.0, 1.0]:
		part(root, box(Vector3(0.24, 0.7, 2.0)), Vector3(side * 15.0, 1.0, -0.2), skin)
		part(root, box(Vector3(0.28, 5.2, 1.6)), Vector3(side * 1.7, 2.2, 6.6), skin, Vector3(0, 0, -side * PI / 4.6))
	var ball := SphereMesh.new()
	ball.radius = 0.85
	ball.height = 1.7
	part(root, ball, Vector3(0, -1.5, -4.8), dark)
	var propeller := Node3D.new()
	propeller.name = "Propeller"
	propeller.position = Vector3(0, 0, 7.8)
	part(propeller, box(Vector3(6.0, 0.35, 0.18)), Vector3.ZERO, dark)
	root.add_child(propeller)
	return root


## İğne yapraklı ağaç: gövde ve üst üste üç koni, tek ağ.
static func tree_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var layers := [[0.45, 0.6, 3.0, 1.5, Color(0.17, 0.11, 0.07)], [0.0, 3.4, 5.0, 4.4, Color(0.05, 0.15, 0.06)],
		[0.0, 2.7, 4.4, 6.6, Color(0.065, 0.18, 0.07)], [0.0, 1.9, 3.8, 8.8, Color(0.08, 0.21, 0.085)]]
	for i in layers.size():
		var surface := SurfaceTool.new()
		surface.append_from(cylinder(layers[i][0], layers[i][1], layers[i][2], 8), 0,
			Transform3D(Basis(), Vector3(0, layers[i][3], 0)))
		surface.commit(mesh)
		var mat := material(layers[i][4], 0.95)
		mat.vertex_color_use_as_albedo = true   # ağaçtan ağaca ton farkı
		mesh.surface_set_material(i, mat)
	return mesh


static func building() -> Node3D:
	var root := Node3D.new()
	part(root, box(Vector3(26, 9, 16)), Vector3(0, 4.5, 0), material(Color(0.52, 0.47, 0.38)))
	part(root, box(Vector3(27, 1.2, 17)), Vector3(0, 9.4, 0), material(Color(0.25, 0.27, 0.29), 0.5, 0.4))
	part(root, box(Vector3(10, 6, 10)), Vector3(20, 3, 6), material(Color(0.4, 0.42, 0.4)))
	return root


## Hava savunması: taban, direk ve dönen anten.
static func air_defense(mast_height: float) -> Node3D:
	var root := Node3D.new()
	var olive := material(Color(0.2, 0.24, 0.14), 0.7, 0.2)
	part(root, box(Vector3(14, 3, 10)), Vector3(0, 1.5, 0), olive)
	part(root, cylinder(0.6, 0.8, mast_height), Vector3(0, mast_height / 2.0, 0), olive)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, mast_height + 1.0, 0)
	part(dish, box(Vector3(9, 4.5, 0.8)), Vector3.ZERO, material(Color(0.55, 0.57, 0.55), 0.4, 0.5))
	root.add_child(dish)
	for side in [-1.0, 1.0]:
		part(root, cylinder(0.55, 0.55, 8.0, 10), Vector3(side * 4.0, 5.0, 2.0), olive, Vector3(-PI / 3.5, 0, 0))
	return root
