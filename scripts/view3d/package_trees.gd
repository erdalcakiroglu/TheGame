extends RefCounted
## Her tür için gövde ve yapraklar tek yüzeyde birleşir. Örnek rengi tüm ağacı tonlar.
## Renkler yaz sonu Girit'inin mat, tozlu yeşilleri: zeytin gümüşi, selvi ve keçiboynuzu koyu, frigana gri-yeşil.
const TREES := ["olive", "cypress", "pine", "oak", "carob", "maple", "palm"]
const SHRUBS := ["maquis", "heather", "phrygana", "cushion", "dune"]
const LEAVES := {
	"olive": "727f58", "pine": "566f3e", "oak": "5a7339", "cypress": "36523b",
	"carob": "3f5b2f", "maple": "617f39", "palm": "55703a",
	"maquis": "75864a", "heather": "a99a80", "phrygana": "8e9474", "cushion": "8d9180", "dune": "9da78c"
}
## Uzak görünüm: taç yarıçapları ve tacın gövde üstündeki yüksekliği.
const FAR := {
	"olive": [Vector3(2.7, 2.0, 2.5), 1.0], "pine": [Vector3(4.3, 3.5, 4.1), 3.1],
	"oak": [Vector3(4.1, 3.5, 3.8), 1.0], "cypress": [Vector3(1.3, 5.9, 1.3), 1.0],
	"carob": [Vector3(3.4, 2.3, 3.2), 1.2], "maple": [Vector3(2.4, 2.4, 2.3), 2.8],
	"palm": [Vector3(1.6, 0.7, 1.6), 2.6]
}
var _rng := RandomNumberGenerator.new()
var _surface := SurfaceTool.new()
## Tacın ortası: verilirse yaprak öbeklerinin ışığı tek bir taç gibi hesaplanır (öbekler ayrı toplar gibi parlamaz).
var _crown := Vector3.INF
const CROWN_PULL := 0.7
## Yaprak kartı: ağaç taçları, yaprak dokulu ince dörtgenlerden kurulur (KURALLAR §150). 0 ise öbek dolu top olarak çizilir.
var _cards := 0


static func foliage_material() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.seed = 3151
	noise.frequency = 0.14
	noise.fractal_octaves = 3
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/package_foliage.gdshader")
	material.set_shader_parameter("foliage", texture)
	material.set_shader_parameter("leaf_card", leaf_card_texture())
	return material


## Yaprak kartı dokusu: saydam zeminde, kenarı düzensiz bir yaprak kümesi. Parlaklık yapraktan yaprağa değişir.
static func leaf_card_texture() -> ImageTexture:
	const SIZE := 128
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.6, 0.6, 0.6, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 90817
	for i in 46:
		var at := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * SIZE * 0.4
		var along := Vector2.from_angle(rng.randf() * TAU)
		var half := Vector2(rng.randf_range(9.0, 14.0), rng.randf_range(4.0, 6.0))
		var tone := rng.randf_range(0.45, 1.0)
		var reach := int(ceil(half.x))
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var offset := Vector2(x, y)
				var q := Vector2(offset.dot(along), offset.dot(along.orthogonal())) / half
				var pixel := Vector2i(int(at.x) + x, int(at.y) + y)
				if q.length_squared() <= 1.0 and pixel.x >= 0 and pixel.y >= 0 and pixel.x < SIZE and pixel.y < SIZE:
					var vein := 1.0 - 0.25 * absf(q.y)   # yaprağın ortası açık, kenarı koyu
					image.set_pixel(pixel.x, pixel.y, Color(tone * vein, tone * vein, tone * vein, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## far: uzak görünüm (tek taç, ışıksız malzeme); middle: ara uzaklık (gövde ve altı taç parçası, en çok 158 üçgen).
func build(kind: String, material: Material, far := false, middle := false) -> ArrayMesh:
	_rng.seed = kind.hash()
	_crown = Vector3.INF
	_cards = 0 if far or kind in SHRUBS or kind == "palm" else (3 if middle else 6)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(Vector2.ZERO)
	_surface.set_uv2(Vector2.ZERO)   # ilk köşede verilmezse ağın biçimine girmez
	var leaf := Color(LEAVES[kind]).srgb_to_linear()
	var bark := Color("775641").srgb_to_linear()
	var shrub := kind in ["maquis", "heather"]
	if far:
		var radii: Vector3 = FAR[kind][0]
		_tuft(Vector3.UP * (radii.y + FAR[kind][1]), radii, leaf, 5, 3)
	elif middle:
		var radii: Vector3 = FAR[kind][0]
		var top: float = radii.y + FAR[kind][1]
		var trunk := Color("8a7458").srgb_to_linear() if kind == "palm" else bark
		_limb(Vector3.DOWN, Vector3.UP * (top - radii.y * 0.55), 0.24 if kind in ["palm", "cypress"] else 0.5, 0.2, trunk)
		if kind in ["cypress", "palm"]:
			_tuft(Vector3.UP * top, radii, leaf * 0.9, 8, 4)
		elif kind == "pine":
			# Kızılçam: tepede yayvan, basık şemsiye; altı boş.
			_crown = Vector3.UP * (top - radii.y * 0.4)
			for i in 6:
				var p := Vector3.RIGHT.rotated(Vector3.UP, i * 1.05 + _rng.randf_range(-0.2, 0.2)) * radii.x * (0.3 if i == 0 else 0.55)
				p.y = top + radii.y * _rng.randf_range(0.0, 0.3)
				_tuft(p, Vector3(radii.x * 0.48, radii.y * 0.3, radii.z * 0.48) * _rng.randf_range(0.85, 1.1),
					leaf * _rng.randf_range(0.8, 1.12), 6, 3)
		else:
			# Düzensiz bulut taç: alttaki parçalar koyu, üsttekiler açık; dış çizgisi top gibi düz değil.
			_crown = Vector3.UP * (top - radii.y * 0.25)
			_tuft(Vector3.UP * top, radii * 0.78, leaf * 0.86, 7, 4)   # dolu çekirdek: parçalar arasından gökyüzü görünmez
			for i in 7:
				var height := float(i) / 6.0
				var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + _rng.randf_range(-0.3, 0.3)) \
					* radii.x * _rng.randf_range(0.5, 0.72) * (1.0 - height * 0.55)
				p.y = top + radii.y * (height - 0.35) * 0.8
				_tuft(p, radii * Vector3(1.0, 0.75, 1.0) * _rng.randf_range(0.3, 0.42), leaf * (0.8 + height * 0.28), 6, 3)
	elif kind == "phrygana":
		# Frigana: diz boyu, yuvarlak, gri-yeşil yastıklar.
		for i in 4:
			var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (0.55 if i > 0 else 0.0)
			_tuft(p + Vector3.UP * 0.2, Vector3(0.6, 0.38, 0.58) * _rng.randf_range(0.75, 1.15), leaf * _rng.randf_range(0.85, 1.12), 6, 3)
	elif kind == "cushion":
		# Dağ üstü dikenli yastık çalıları: toprağa yapışık, basık.
		for i in 3:
			var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.1) * (0.62 if i > 0 else 0.0)
			_tuft(p + Vector3.UP * 0.08, Vector3(0.85, 0.3, 0.8) * _rng.randf_range(0.7, 1.1), leaf * _rng.randf_range(0.88, 1.1), 7, 3)
	elif kind == "dune":
		# Kum zambağı: ince yaprak öbeği ve beyaz çiçekler.
		_tuft(Vector3.UP * 0.12, Vector3(0.42, 0.28, 0.42), leaf, 6, 3)
		for i in 3:
			var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.1) * 0.2 + Vector3.UP * 0.4
			_tuft(p, Vector3(0.13, 0.1, 0.13), Color("efece0").srgb_to_linear(), 5, 2)
	elif kind == "carob":
		# Keçiboynuzu: kısa kalın gövde, yere yakın, sık ve koyu geniş taç.
		var top := Vector3(0.1, 1.4, -0.05)
		_limb(Vector3.DOWN, top, 0.72, 0.5, bark)
		_crown = top + Vector3.UP * 0.9
		for i in 7:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
			var p := top + axis * 1.5 + Vector3.UP * _rng.randf_range(0.9, 1.5)
			_tuft(p, Vector3(1.7, 1.2, 1.6) * _rng.randf_range(0.85, 1.1), leaf * _rng.randf_range(0.8, 1.1), 8, 5)
		_tuft(top + Vector3.UP * 2.1, Vector3(2.3, 1.5, 2.2), leaf, 9, 5)
	elif kind == "maple":
		# Girit akçaağacı: dağ yamacında küçük, yuvarlak taçlı ağaç.
		var fork := Vector3(0.1, 2.8, 0.05)
		_limb(Vector3.DOWN, fork, 0.45, 0.3, bark)
		_crown = fork + Vector3.UP * 1.2
		for i in 5:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i * 2.5)
			var tip := fork + axis * 1.4 + Vector3.UP * (1.0 + i * 0.2)
			_limb(fork, tip, 0.2, 0.08, bark)
			_tuft(tip, Vector3(1.4, 1.15, 1.3) * _rng.randf_range(0.85, 1.1), leaf * _rng.randf_range(0.82, 1.12), 8, 5)
		_tuft(fork + Vector3.UP * 2.6, Vector3(1.6, 1.3, 1.5), leaf, 9, 5)
	elif kind == "palm":
		# Girit hurması (Phoenix theophrasti): öbek hâlinde çok gövdeli, sarkık yapraklı.
		var trunk := Color("8a7458").srgb_to_linear()
		for stem in 3:
			var lean := Vector3.RIGHT.rotated(Vector3.UP, stem * 2.1) * (0.3 + stem * 0.18)
			var top := lean * 1.4 + Vector3.UP * (3.6 - stem * 0.8)
			_limb(Vector3.DOWN, top, 0.2, 0.15, trunk)
			for i in 11:
				var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 11 + stem)
				var dir := (out + Vector3.UP * (-0.3 if i % 2 == 0 else 0.35)).normalized()
				var turn := Basis(Vector3.UP, atan2(-dir.z, dir.x)) * Basis(Vector3.BACK, asin(dir.y))
				_tuft(top + dir * 0.85, Vector3(0.95, 0.09, 0.28), leaf * _rng.randf_range(0.8, 1.12), 6, 3, turn)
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
		_crown = fork + Vector3.UP * (1.1 if olive else 1.9)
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
func _tuft(center: Vector3, radii: Vector3, color: Color, sides: int, rows: int, turn := Basis()) -> void:
	if _cards > 0:
		_leaf_cards(center, radii, color)
		# Kartların arkası boş kalmasın: ortada küçük, koyu bir çekirdek.
		radii *= 0.62
		color *= 0.6
		sides = 5
		rows = 2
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
			var point := center + turn * (radii * unit * jitter)
			var normal := turn * (unit / radii).normalized()
			if _crown != Vector3.INF:
				normal = normal.lerp((point - _crown).normalized(), CROWN_PULL).normalized()
			points.append(point)
			normals.append(normal)
			colors.append(color * (0.87 + 0.45 * normal.y) * lerpf(1.0, jitter, 0.5))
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


## Öbeğin çevresine dağılmış yaprak kartları. Kart yüzü dışa ve yukarı bakar (yukarıdan uçarken dolu görünür);
## ışık tacın ortasına göre hesaplanır. UV.x = 2 kartı, UV2 doku koordinatını bildirir.
func _leaf_cards(center: Vector3, radii: Vector3, color: Color) -> void:
	var middle := _crown if _crown != Vector3.INF else center
	for i in _cards:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.35, 1), _rng.randf_range(-1, 1)).normalized()
		var at := center + radii * dir * _rng.randf_range(0.45, 0.8)
		var out := (at - middle).normalized()
		var face := (out * 0.8 + Vector3.UP * 0.5 + dir * 0.6).normalized()
		var side := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized().rotated(face, _rng.randf() * TAU)
		var lift := face.cross(side)
		var half := (radii.x + radii.z) * 0.5 * _rng.randf_range(0.62, 0.9)
		var shade := color * _rng.randf_range(0.85, 1.15)
		var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for corner: Vector2 in corners:
			var point: Vector3 = at + (side * corner.x + lift * corner.y) * half
			var normal := (point - middle).normalized().lerp(face, 0.35).normalized()
			_surface.set_uv(Vector2(2, 0))
			_surface.set_uv2(corner * 0.5 + Vector2(0.5, 0.5))
			_vertex(point, normal, shade * (0.87 + 0.45 * normal.y))
	_surface.set_uv2(Vector2.ZERO)
