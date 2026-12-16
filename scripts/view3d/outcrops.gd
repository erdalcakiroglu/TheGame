extends RefCounted
## Kırıklı kaya yüzeyleri. Aynı ağın boyutları, eğimi ve rengi örnek başına değişir.

static func mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector2(-0.92, -0.44), Vector2(-0.46, -0.93), Vector2(0.64, -0.74),
		Vector2(1, -0.18), Vector2(0.79, 0.69), Vector2(-0.28, 0.92), Vector2(-1, 0.43)]
	var rings := []
	for layer in 4:
		var ring := PackedVector3Array()
		for p: Vector2 in rim:
			var q := p * float([0.84, 1.0, 0.86, 0.63][layer])
			var y := float([-1.35, 0.04, 0.61, 0.94][layer]) + p.x * 0.18 - p.y * 0.08
			ring.append(Vector3(q.x + 0.08 * layer, y, q.y))
		rings.append(ring)
	for layer in 3:
		var a: PackedVector3Array = rings[layer]
		var b: PackedVector3Array = rings[layer + 1]
		for i in rim.size():
			var j := (i + 1) % rim.size()
			_face(tool, a[i], a[j], b[i], 0.56 + layer * 0.16)
			_face(tool, b[i], a[j], b[j], 0.60 + layer * 0.16)
	for i in range(1, rim.size() - 1):
		_face(tool, rings[3][0], rings[3][i], rings[3][i + 1], 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/view3d/outcrops.gdshader")
	var stone := Image.new()
	stone.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://assets/textures3d/rock_color.jpg"))
	stone.generate_mipmaps()
	mat.set_shader_parameter("stone", ImageTexture.create_from_image(stone))
	tool.set_material(mat)
	var result := tool.commit()
	result.resource_name = "Outcrops"
	return result


static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, light: float) -> void:
	tool.set_normal((c - a).cross(b - a).normalized())
	tool.set_color(Color(light, light, light))
	for v in [a, b, c]:
		tool.add_vertex(v)
