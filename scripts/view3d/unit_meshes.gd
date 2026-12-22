extends RefCounted
## Yalnız görüntü olan kara birliklerinin ağları (KURALLAR §91, §92): Blender modelindeki parçalar malzeme başına tek
## yüzeyde birleşir; böylece bir araç birkaç çizim çağrısıyla, batarya tek MultiMesh ile çizilir. Burun -Z yönündedir,
## zemin y = 0, ölçü model birimidir. Ağlar paylaşılır; malzemeler ortak yer malzemesidir (ground_kit.gdshader).

const Models := preload("res://scripts/view3d/models.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")

const DIR := "res://assets/models/ground/"
## Toprak siper ve kum torbaları.
const BERM_PAINT := {
	"paint": [Color(0.4, 0.35, 0.24), 1.0, 0.0, TargetModels.EARTH],
	"soil": [Color(0.4, 0.35, 0.24), 1.0, 0.0, TargetModels.EARTH],
	"bag": [Color(0.55, 0.5, 0.38), 0.95, 0.0, TargetModels.CANVAS],
}
## tür → dosya, modeldeki kök, parça öneki, merkez işaretçisi, gövde dönüşü (burun -Z olsun), boya tablosu.
const KINDS := {
	# Tanklar (KURALLAR §165): gerçek tipler; diziliş "tank" der, tipi birlik seçer (scenery_view.gd).
	"tank_m60": {"file": "armor", "node": "TankM60", "origin": "TankM60Origin", "paint": "convoy"},
	"tank_leopard": {"file": "armor", "node": "TankLeopard", "origin": "TankLeopardOrigin", "paint": "convoy"},
	"tank_abrams": {"file": "armor", "node": "TankAbrams", "origin": "TankAbramsOrigin", "paint": "convoy"},
	"howitzer": {"file": "armor", "node": "Howitzer", "origin": "HowitzerOrigin", "paint": "convoy"},
	"berm": {"file": "armor", "node": "Berm", "origin": "BermOrigin", "paint": "berm"},
	"truck": {"file": "convoy", "node": "Convoy", "prefix": "TruckA", "origin": "TruckAAxis", "yaw": PI / 2.0, "paint": "convoy"},
	"tanker": {"file": "convoy", "node": "Convoy", "prefix": "Tanker", "origin": "TankerAxis", "yaw": PI / 2.0, "paint": "convoy"},
	"armored": {"file": "convoy", "node": "Convoy", "prefix": "Lead", "origin": "LeadAxis", "yaw": PI / 2.0, "paint": "convoy"},
	"crates": {"file": "tunnel", "node": "Tunnel", "prefix": "Crate", "origin": "CrateAxis", "paint": "structure"},
	"net": {"file": "tunnel", "node": "Tunnel", "prefix": "Net", "origin": "NetAxis", "paint": "structure"},
}

static var _meshes := {}


## pitch: namlu yükselişi (radyan), turret: kule dönüşü (radyan). Model dosyası yoksa null.
static func mesh(kind: String, pitch := 0.0, turret := 0.0) -> ArrayMesh:
	var key := "%s|%.3f|%.3f" % [kind, pitch, turret]
	if not _meshes.has(key):
		_meshes[key] = _build(KINDS[kind], pitch, turret)
	return _meshes[key]


static func _paint(table: String) -> Dictionary:
	match table:
		"convoy":
			return TargetModels.CONVOY_PAINT
		"berm":
			return BERM_PAINT
	return TargetModels.STRUCTURE_PAINT


static func _build(spec: Dictionary, pitch: float, turret: float) -> ArrayMesh:
	var path := DIR + str(spec["file"]) + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var source: Node3D = (load(path) as PackedScene).instantiate()
	var model: Node3D = source.get_node(str(spec["node"]))
	var origin: Vector3 = (model.get_node(str(spec["origin"])) as Node3D).position
	var place := Transform3D(Basis(Vector3.UP, float(spec.get("yaw", 0.0))).scaled(Vector3.ONE * TargetModels.UNIT), Vector3.ZERO) \
		* Transform3D(Basis(), -origin)
	var on_turret := _about(model, "TurretRing", Basis(Vector3.UP, turret))
	var on_gun := on_turret * _about(model, "GunTrunnion", Basis(Vector3.RIGHT, pitch))
	var prefix := str(spec.get("prefix", ""))
	var tools := {}
	for child in model.get_children():
		var part := child as MeshInstance3D
		if part == null or part.mesh.get_surface_count() == 0 or not str(part.name).begins_with(prefix):
			continue
		var source_mat := part.mesh.surface_get_material(0)
		var material := source_mat.resource_name if source_mat != null else "paint"
		if not tools.has(material):
			tools[material] = SurfaceTool.new()
		var posed := Transform3D.IDENTITY
		if prefix == "":
			posed = on_turret if str(part.name).begins_with("Turret") else (on_gun if str(part.name).begins_with("Gun") else posed)
		(tools[material] as SurfaceTool).append_from(part.mesh, 0, place * posed * part.transform)
	source.free()
	var paint := _paint(str(spec["paint"]))
	var importer := ImporterMesh.new()
	for material in tools:
		var piece: ArrayMesh = (tools[material] as SurfaceTool).commit()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, piece.surface_get_arrays(0), [], {}, _material(paint.get(material, paint["paint"])),
			str(material), piece.surface_get_format(0))
	importer.generate_lods(25.0, 60.0, [])   # uzakta az üçgen
	return importer.get_mesh()


static func _about(model: Node3D, marker: String, turn: Basis) -> Transform3D:
	for node in model.get_children():   # ikinci modelin işaretçisi "TurretRing_001" gibi ek alır
		if str(node.name).begins_with(marker):
			var at: Vector3 = (node as Node3D).position
			return Transform3D(turn, at - turn * at)
	return Transform3D.IDENTITY


static func _material(paint: Array) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TargetModels.KIT
	mat.set_shader_parameter("base", paint[0])
	mat.set_shader_parameter("roughness", paint[1])
	mat.set_shader_parameter("metallic", paint[2])
	mat.set_shader_parameter("surface", paint[3])
	mat.set_shader_parameter("unit", TargetModels.UNIT)
	mat.set_shader_parameter("to_root", Transform3D.IDENTITY)
	if paint.size() > 4 and paint[3] != TargetModels.SHEET:
		mat.set_shader_parameter("camo_green", paint[4][0])
		mat.set_shader_parameter("camo_dark", paint[4][1])
	return mat
