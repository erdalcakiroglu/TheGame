extends RefCounted
## Her tür için gövde ve yapraklar tek yüzeyde birleşir. Örnek rengi tüm ağacı tonlar.
const LEAVES := {
	"olive": "93a675", "pine": "577941", "oak": "77913e",
	"cypress": "406746", "maquis": "9caa50", "heather": "bca387"
}
var _rng := RandomNumberGenerator.new()
var _surface := SurfaceTool.new()


static func foliage_material() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.seed = 3151
	noise.frequency = 0.14
	noise.fractal_octaves = 3
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/girit_foliage.gdshader")
	material.set_shader_parameter("foliage", texture)
	return material


func build(kind: String, material: Material, far := false) -> ArrayMesh:
	_rng.seed = kind.hash()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(Vector2.ZERO)
	var leaf := Color(LEAVES[kind]).srgb_to_linear()
	var bark := Color("775641").srgb_to_linear()
	var shrub := kind in ["maquis", "heather"]
	if far:
		var radii: Vector3 = {"olive": Vector3(2.7, 2.0, 2.5), "pine": Vector3(4.3, 3.5, 4.1),
			"oak": Vector3(4.1, 3.5, 3.8), "cypress": Vector3(1.3, 5.9, 1.3)}[kind]
		_tuft(Vector3.UP * (radii.y + (3.1 if kind == "pine" else 1.0)), radii, leaf, 5, 3)
	elif shrub:
		for i in 5:
			var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.65
			var color := leaf if kind != "heather" or i < 3 else Color("b47a9a").srgb_to_linear()
			_tuft(p + Vector3.UP * 0.57, Vector3(0.99, _rng.randf_range(0.7, 1.2), 0.88), color, 6, 4)
	elif kind == "cypress":
		_limb(Vector3.DOWN, Vector3.UP * 9, 0.34, 0.1, bark)
		for i in 9:
			var r := 1.4 - pow(float(i)/8, 2) * 0.97
			var p := Vector3(0.14 * sin(i * 2.4), 2.4 + i * 1.17, 0.13 * cos(i * 2.4))
			_tuft(p, Vector3(r, 2.1, r), leaf * (0.72 + i * 0.055), 9, 5)
	else:
		var pine := kind == "pine"
		var olive := kind == "olive"
		var height := 1.75 if olive else (5.6 if pine else 3.4)
		var width := 0.54 if olive else 0.64
		var bend := Vector3(0.28, height * 0.52, -0.15)
		var fork := Vector3(-0.08, height, 0.17)
		_limb(Vector3.DOWN, bend, width, width * 0.72, bark)
		_limb(bend, fork, width * 0.76, width * 0.51, bark)
		for i in 6:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
			var spread := (1.45 if olive else 2.55) * _rng.randf_range(0.72, 1.06)
			var joint := fork + axis * spread * 0.57 + Vector3.UP * (0.25 + i * 0.135)
			_limb(fork, joint, width * 0.41, 0.12, bark)
			for side in [-1, 1]:
				var tip := joint + axis.rotated(Vector3.UP, side * 0.72) * spread * 0.72
				tip.y += _rng.randf_range(0.5, 1.35) * (1.0 if olive else 1.75)
				_limb(joint, tip, 0.14, 0.043, bark)
				var size := _rng.randf_range(0.88, 1.18) * (1.09 if olive else 1.78)
				_tuft(tip, Vector3(1.15, 0.69 if pine else 1.0, 1.0) * size, leaf * _rng.randf_range(0.79,1.16), 8, 5)
		_tuft(fork + Vector3.UP * (2.38 if olive else 3.75), Vector3(1.45, 1.1, 1.4) * (1.0 if olive else 1.65), leaf, 9, 5)
	_surface.set_material(material)
	_surface.index()
	return _surface.commit()


func _vertex(point: Vector3, normal: Vector3, color: Color) -> void:
	_surface.set_normal(normal)
	_surface.set_color(Color(color.r, color.g, color.b))
	_surface.add_vertex(point)


func _limb(start: Vector3, end: Vector3, base: float, tip: float, color: Color) -> void:
	_surface.set_uv(Vector2.ZERO)
	var spin := Basis(Quaternion(Vector3.UP, (end - start).normalized()))
	for i in 7:
		var n := spin * Vector3.RIGHT.rotated(Vector3.UP, -TAU * i / 7)
		var m := spin * Vector3.RIGHT.rotated(Vector3.UP, -TAU * (i + 1) / 7)
		var shade := color * (0.69 if i % 2 == 0 else 1.09)
		_vertex(start + n * base, n, shade)
		_vertex(start + m * base, m, shade)
		_vertex(end + n * tip, n, shade)
		_vertex(end + n * tip, n, shade)
		_vertex(start + m * base, m, shade)
		_vertex(end + m * tip, m, shade)


## Düzensiz taç konturu, ışık alan uçlar ve koyu alt yapraklar.
func _tuft(center: Vector3, radii: Vector3, color: Color, sides: int, rows: int) -> void:
	_surface.set_uv(Vector2.RIGHT)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for row in rows + 1:
		var angle := PI * (float(row) / rows - 0.5)
		for i in sides:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, -TAU * (i + 0.37 * row) / sides)
			var unit := axis * cos(angle) + Vector3.UP * sin(angle)
			var jitter := _rng.randf_range(0.74, 1.2) if row > 0 and row < rows else 1.0
			points.append(center + radii * unit * jitter)
			normals.append((unit / radii).normalized())
			colors.append(color * (0.87 + 0.45 * unit.y) * jitter)
	for row in rows:
		for i in sides:
			var a := row * sides + i
			var b := row * sides + (i + 1) % sides
			if row > 0:
				for j in [a, b, a + sides]:
					_vertex(points[j], normals[j], colors[j])
			if row < rows - 1:
				for j in [a + sides, b, b + sides]:
					_vertex(points[j], normals[j], colors[j])
