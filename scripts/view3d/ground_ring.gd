extends MeshInstance3D
## Araziye serilen daire çizgisi: menzil halkası ve arama bölgesi. Yalnızca görünümdür.

const SEGMENTS := 180          # en az parça sayısı
const SEGMENT_LENGTH := 10.0   # büyük dairede parça bundan uzun olmaz: çizgi araziye gömülmez

var center := Vector2.INF
var radius := 0.0

var _terrain: RefCounted
const LINE_STEP := 5.0
var _hairline := false
var _width := 3.0
var _material := StandardMaterial3D.new()


func setup(terrain: RefCounted, color: Color, width: float) -> void:
	_terrain = terrain
	_width = width
	# Uzakta bir pikselden ince üçgen şeritler kesik görünür.
	_hairline = width < 1.0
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
	strip.surface_begin(Mesh.PRIMITIVE_LINE_STRIP if _hairline else Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	var segments := maxi(SEGMENTS, ceili(TAU * radius / (LINE_STEP if _hairline else SEGMENT_LENGTH)))
	for i in segments + 1:
		var direction := Vector2.from_angle(TAU * i / segments)
		if _hairline:
			_add_vertex(strip, center + direction * radius)
			continue
		for r in [radius - _width / 2.0, radius + _width / 2.0]:
			_add_vertex(strip, center + direction * r)
	strip.surface_end()


## Kamera konisinin kenar çizgisi: iki yan kenar ve yay. Her çağrıda yeniden üretir.
func show_sector(at: Vector2, new_radius: float, heading: float, half_angle: float) -> void:
	visible = true
	center = at
	radius = new_radius
	var path: Array[Vector2] = []
	var step := LINE_STEP if _hairline else SEGMENT_LENGTH
	var sides := maxi(24, ceili(new_radius / step))
	var arc := maxi(32, ceili(new_radius * half_angle * 2.0 / step))
	for i in sides:
		path.append(at.lerp(at + Vector2.from_angle(heading - half_angle) * new_radius, i / float(sides)))
	for i in arc:
		path.append(at + Vector2.from_angle(heading - half_angle + half_angle * 2.0 * i / arc) * new_radius)
	for i in sides + 1:
		path.append((at + Vector2.from_angle(heading + half_angle) * new_radius).lerp(at, i / float(sides)))
	var strip := mesh as ImmediateMesh
	strip.clear_surfaces()
	strip.surface_begin(Mesh.PRIMITIVE_LINE_STRIP if _hairline else Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i in path.size():
		if _hairline:
			_add_vertex(strip, path[i])
			continue
		var along := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var side := along.orthogonal().normalized() * _width / 2.0
		_add_vertex(strip, path[i] - side)
		_add_vertex(strip, path[i] + side)
	strip.surface_end()


func _add_vertex(strip: ImmediateMesh, point: Vector2) -> void:
	strip.surface_add_vertex(Vector3(point.x, _terrain.get_surface(point) + 4.0, point.y))
