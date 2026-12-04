extends MeshInstance3D
## Araziye serilen daire çizgisi: menzil halkası ve arama bölgesi. Yalnızca görünümdür.

const SEGMENTS := 180

var center := Vector2.INF
var radius := 0.0

var _terrain: RefCounted
var _width := 3.0
var _material := StandardMaterial3D.new()


func setup(terrain: RefCounted, color: Color, width: float) -> void:
	_terrain = terrain
	_width = width
	mesh = ImmediateMesh.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = color
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Merkez veya yarıçap değişmediyse yeniden üretmez.
func show_ring(at: Vector2, new_radius: float) -> void:
	visible = true
	if new_radius == radius and center != Vector2.INF and at.distance_to(center) < 1.0:
		return
	center = at
	radius = new_radius
	var strip := mesh as ImmediateMesh
	strip.clear_surfaces()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i in SEGMENTS + 1:
		var direction := Vector2.from_angle(TAU * i / SEGMENTS)
		for r in [radius - _width / 2.0, radius + _width / 2.0]:
			var point: Vector2 = center + direction * r
			strip.surface_add_vertex(Vector3(point.x, _terrain.get_surface(point) + 4.0, point.y))
	strip.surface_end()
