extends MeshInstance3D
## Keşfedilmemiş alanın 3D örtüsü: görevin sis bölgelerinde araziyi izleyen yarı saydam bir tabaka.
## Açılan kareler tabakadan silinir; arazinin gizlediği yerler örtülü kalır. Sis durumunu yalnızca okur.

const SHADER := preload("res://scripts/view3d/fog_3d.gdshader")
const STEP := 12.0    # örtü ağının aralığı
const LIFT := 15.0    # ağaç tepelerinin üstünde durur

var veil_quads := 0
var shown_fogged := 0   # resme son yazılan sisli kare sayısı

var _fog: RefCounted
var _texture: ImageTexture
var _dirty := false


func setup(fog: RefCounted, terrain: RefCounted, color: Color) -> void:
	_fog = fog
	_texture = ImageTexture.create_from_image(_image())
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("cells", _texture)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.021
	noise.fractal_octaves = 4
	var mist := NoiseTexture2D.new()
	mist.width = 256
	mist.height = 256
	mist.seamless = true
	mist.noise = noise
	material.set_shader_parameter("mist", mist)
	material.set_shader_parameter("extent", Vector2(fog.columns, fog.rows) * fog.cell_size)
	material.set_shader_parameter("tint", Color(color.darkened(0.22), 0.8))
	material.render_priority = -1   # halkalar ve görüş örtüsü sisin üstünde çizilir
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shown_fogged > 0:
		mesh = _build_mesh(terrain)
	fog.changed.connect(func(): _dirty = true)


## Kare başına en çok bir kez resmi yeniler.
func update() -> void:
	if _dirty:
		_dirty = false
		_texture.update(_image())


## Her sis karesi bir piksel (255 = sisli).
func _image() -> Image:
	var pixels: PackedByteArray = _fog.get_cells().duplicate()
	shown_fogged = 0
	for i in pixels.size():
		if pixels[i] == 1:
			pixels[i] = 255
			shown_fogged += 1
	return Image.create_from_data(_fog.columns, _fog.rows, false, Image.FORMAT_L8, pixels)


## Yalnızca başta sisli olan yerler (ve yumuşak kenar için komşuları) ağa eklenir.
func _build_mesh(terrain: RefCounted) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var extent: Vector2 = Vector2(_fog.columns, _fog.rows) * _fog.cell_size
	var heights := {}
	veil_quads = 0
	for row in int(extent.y / STEP):
		for column in int(extent.x / STEP):
			if not _near_fog(Vector2(column + 0.5, row + 0.5) * STEP):
				continue
			veil_quads += 1
			for offset in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key: Vector2i = Vector2i(column, row) + offset
				var point := Vector2(key) * STEP
				if not heights.has(key):
					heights[key] = terrain.get_surface(point) + LIFT
				surface.add_vertex(Vector3(point.x, heights[key], point.y))
	return surface.commit()


func _near_fog(point: Vector2) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if not _fog.is_revealed(point + Vector2(dx, dy) * _fog.cell_size):
				return true
	return false
