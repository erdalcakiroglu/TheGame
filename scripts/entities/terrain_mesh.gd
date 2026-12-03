extends RefCounted
## Arazi çizimi için üçgen toplayıcı: binlerce şekil tek bir ağda (mesh) birleşir ve tek seferde çizilir.
## Ekleme sırası çizim sırasıdır. Yalnızca görünümdür.

var _points := PackedVector2Array()
var _colors := PackedColorArray()


func triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_points.append(a)
	_points.append(b)
	_points.append(c)
	for i in 3:
		_colors.append(color)


## Basit (kendini kesmeyen) çokgen.
func polygon(points: PackedVector2Array, color: Color) -> void:
	var indices := Geometry2D.triangulate_polygon(points)
	for i in range(0, indices.size(), 3):
		triangle(points[indices[i]], points[indices[i + 1]], points[indices[i + 2]], color)


func circle(center: Vector2, radius: float, color: Color, segments := 10) -> void:
	var previous := center + Vector2(radius, 0)
	for i in range(1, segments + 1):
		var next := center + Vector2.from_angle(TAU * i / segments) * radius
		triangle(center, previous, next, color)
		previous = next


## Genişliği baştan sona değişen şerit (nehir). Köşeler dairelerle yuvarlatılır.
func strip(path: PackedVector2Array, start_width: float, end_width: float, color: Color) -> void:
	for i in path.size() - 1:
		var w0 := lerpf(start_width, end_width, float(i) / (path.size() - 1)) / 2.0
		var w1 := lerpf(start_width, end_width, float(i + 1) / (path.size() - 1)) / 2.0
		var side := (path[i + 1] - path[i]).orthogonal().normalized()
		triangle(path[i] + side * w0, path[i + 1] + side * w1, path[i + 1] - side * w1, color)
		triangle(path[i] + side * w0, path[i + 1] - side * w1, path[i] - side * w0, color)
		circle(path[i + 1], w1, color, 8)


func is_empty() -> bool:
	return _points.is_empty()


func triangle_count() -> int:
	return _points.size() / 3


func build() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
