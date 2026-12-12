extends RefCounted
## Örtü delikleri (KURALLAR §66): görünen hedeflerin ekrandaki yerini ve boyunu hesaplar, yarı saydam
## örtülerin gölgelendiricisine verir. Yalnızca görünümdür; keşif ve kurallar değişmez.

const SHADER := preload("res://scripts/view3d/overlay_clear.gdshader")
const UNION_SHADER := preload("res://scripts/view3d/overlay_clear_union.gdshader")   # üst üste binince koyulaşmaz
const MAX_HOLES := 16   # gölgelendiricideki dizi boyu

var _materials: Array[ShaderMaterial] = []
var _radius_scale := 1.6
var _min_radius := 28.0
var _feather := 0.4


## settings: data/view3d.json › overlay_clearing
func setup(settings: Dictionary) -> void:
	_radius_scale = float(settings["radius_scale"])
	_min_radius = float(settings["min_radius_px"])
	_feather = float(settings["feather"])


## Örtü için delikli malzeme üretir ve izlemeye alır. union: aynı malzemeli ağlar üst üste binince koyulaşmaz.
func make_material(color: Color, use_vertex_color := false, union := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = UNION_SHADER if union else SHADER
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("use_vertex_color", use_vertex_color)
	material.set_shader_parameter("feather", _feather)
	_materials.append(material)
	return material


## views: hedef görünümleri; first: önce yer verilecek hedef (saldırılan) ya da null.
func update(camera: Camera3D, views: Array, first: Node2D) -> void:
	var holes := compute(camera, views, first)
	var size := camera.get_viewport().get_visible_rect().size
	for material in _materials:
		material.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
		material.set_shader_parameter("hole_count", holes.size())
		material.set_shader_parameter("holes", PackedVector4Array(holes))


## Ekranda görünen, sağlam hedefler; saldırılan önce, sonra kameraya yakın olanlar. Döner: Vector4 listesi
## (x, y ekranın 0..1 oranı; z yarıçap, ekran yüksekliğinin oranı).
func compute(camera: Camera3D, views: Array, first: Node2D) -> Array[Vector4]:
	var size := camera.get_viewport().get_visible_rect().size
	var found := []
	for view in views:
		var target: Node2D = view.target
		if not view.visible or target.is_disabled:
			continue
		var aim: Vector3 = view.get_aim_point()
		if camera.is_position_behind(aim):
			continue
		var at := camera.unproject_position(aim)
		var edge := camera.unproject_position(aim + camera.global_basis.x * target.get_visual_size() * _radius_scale)
		var radius := maxf(at.distance_to(edge), _min_radius)
		if at.x < -radius or at.y < -radius or at.x > size.x + radius or at.y > size.y + radius:
			continue
		var rank := -1.0 if target == first else camera.global_position.distance_to(aim)
		found.append({"rank": rank, "hole": Vector4(at.x / size.x, at.y / size.y, radius / size.y, 0.0)})
	found.sort_custom(func(a, b): return a["rank"] < b["rank"])
	var holes: Array[Vector4] = []
	for item in found.slice(0, MAX_HOLES):
		holes.append(item["hole"])
	return holes
