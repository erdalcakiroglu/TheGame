extends RefCounted
## Büyütülmüş hedef üslerin ayrıntılı parçaları (KURALLAR §133): ana üssün (`airbase.glb`) ve ileri havaalanının
## (`airfield.glb`) Blender modellerinden parça öneki ile alınır. Malzeme başına tek yüzeyde birleşen ağ paylaşılır;
## ortalanır ve tabanı y = 0'a oturur. Ölçü model metresidir; boyut `piece` ile verilir. Yalnız görüntüdür.

const Models := preload("res://scripts/view3d/models.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")
const BaseModel := preload("res://scripts/view3d/base_model.gd")

const DIR := "res://assets/models/ground/"
## tür → dosya, modeldeki kök, parça öneki, ön yüzü -Z'ye getiren dönüş (derece).
const KINDS := {
	"hangar": {"file": "airbase", "node": "Airbase", "prefix": "Hangar2", "yaw": -90.0},
	"tower": {"file": "airbase", "node": "Airbase", "prefix": "Tower", "yaw": -90.0},
	"office": {"file": "airbase", "node": "Airbase", "prefix": "Barracks0", "yaw": 90.0},
	"warehouse": {"file": "airbase", "node": "Airbase", "prefix": "Barracks1", "yaw": 90.0},
	"firestation": {"file": "airbase", "node": "Airbase", "prefix": "Fire", "yaw": 90.0},
	"radar": {"file": "airbase", "node": "Airbase", "prefix": "Radar", "yaw": 0.0},
	"watchtower": {"file": "airbase", "node": "Airbase", "prefix": "Watch0", "yaw": 0.0},
	"floodlight": {"file": "airbase", "node": "Airbase", "prefix": "Flood0", "yaw": 0.0},
	"tank": {"file": "airfield", "node": "Airfield", "prefix": "TankA", "yaw": 0.0},
	"shelter": {"file": "airfield", "node": "Airfield", "prefix": "Has", "yaw": 0.0},
	"jet": {"file": "airfield", "node": "Airfield", "prefix": "Jet1", "yaw": 0.0},
}

static var _meshes := {}


## Parça kurar. `size` verilirse kutusu (en, yükseklik, boy) o ölçüye gerilir; `uniform` ≥ 0 ise oran korunur ve o
## eksen (0 en, 1 yükseklik, 2 boy) ölçüyü belirler. `size` verilmezse ana üssün ölçeği (2,5) kullanılır.
## Model yoksa null.
static func piece(kind: String, size := Vector3.ZERO, uniform := -1) -> Node3D:
	var mesh := _mesh(kind)
	if mesh == null:
		return null
	var node := Node3D.new()
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = mesh
	node.add_child(model)
	var box := mesh.get_aabb().size
	if size == Vector3.ZERO:
		model.scale = Vector3.ONE * TargetModels.UNIT
	elif uniform >= 0:
		model.scale = Vector3.ONE * (size[uniform] / box[uniform])
	else:
		model.scale = size / box
	if kind == "hangar":
		_door(node, box * model.scale)
	return node


## Model hangarın önü açıktır (ana üste kumaş kapı kodla çizilir): hedefte kapalı sürgülü kapı.
static func _door(node: Node3D, size: Vector3) -> void:
	var panel := Models.material(Color(0.33, 0.37, 0.38), 0.55, 0.35)
	var rib := Models.material(Color(0.2, 0.23, 0.24), 0.55, 0.35)
	var width := size.x * 0.9
	var height := size.y * 0.52
	var front := -size.z * 0.5 + size.z * 0.05
	for i in 6:
		var x := -width * 0.5 + width / 6.0 * (i + 0.5)
		Models.part(node, Models.box(Vector3(width / 6.0 * 0.96, height, 0.8)), Vector3(x, height * 0.5, front), panel)
		Models.part(node, Models.box(Vector3(0.6, height, 0.4)), Vector3(x, height * 0.5, front - 0.6), rib)


static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var spec: Dictionary = KINDS[kind]
	var path := DIR + str(spec.file) + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var source: Node3D = (load(path) as PackedScene).instantiate()
	var model: Node3D = source.get_node(str(spec.node))
	var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(float(spec.yaw))), Vector3.ZERO)
	var picked: Array = []
	var box := AABB()
	for child in model.get_children():
		var part := child as MeshInstance3D
		if part == null or part.mesh.get_surface_count() == 0 or not str(part.name).begins_with(str(spec.prefix)):
			continue
		var placed: Transform3D = turn * part.transform
		var part_box: AABB = placed * part.mesh.get_aabb()
		box = part_box if picked.is_empty() else box.merge(part_box)
		picked.append([part, placed])
	var ground := Transform3D(Basis.IDENTITY, Vector3(-box.get_center().x, -box.position.y, -box.get_center().z))
	var tools := {}
	for entry: Array in picked:
		var part: MeshInstance3D = entry[0]
		var source_mat := part.mesh.surface_get_material(0)
		var material := source_mat.resource_name if source_mat != null else "paint"
		if not tools.has(material):
			tools[material] = SurfaceTool.new()
		(tools[material] as SurfaceTool).append_from(part.mesh, 0, ground * (entry[1] as Transform3D))
	source.free()
	var paint: Dictionary = TargetModels.STRUCTURE_PAINT.merged(BaseModel.BUILDING_PAINT)
	var importer := ImporterMesh.new()
	for material in tools:
		var surface: ArrayMesh = (tools[material] as SurfaceTool).commit()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, surface.surface_get_arrays(0), [], {},
			_material(paint.get(material, paint["paint"])), str(material), surface.surface_get_format(0))
	importer.generate_lods(25.0, 60.0, [])
	_meshes[kind] = importer.get_mesh()
	return _meshes[kind]


static func _material(paint: Array) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TargetModels.KIT
	mat.set_shader_parameter("base", paint[0])
	mat.set_shader_parameter("roughness", paint[1])
	mat.set_shader_parameter("metallic", paint[2])
	mat.set_shader_parameter("surface", paint[3])
	mat.set_shader_parameter("unit", TargetModels.UNIT)
	mat.set_shader_parameter("to_root", Transform3D.IDENTITY)
	if paint.size() > 4:
		if paint[3] == TargetModels.SHEET:
			mat.set_shader_parameter("rib_axis", (paint[4] as Vector3) * TargetModels.UNIT)
		else:
			mat.set_shader_parameter("camo_green", paint[4][0])
			mat.set_shader_parameter("camo_dark", paint[4][1])
	return mat
