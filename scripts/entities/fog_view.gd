extends Node2D
## Sisin görünümü: her sis karesi bir piksel olan küçük bir resim haritanın üzerine büyütülerek çizilir.
## Gölgelendirici (shader) kenarı yumuşatıp bulut dokusu verir. Yalnızca sis durumunu okur.

const FOG_SHADER := preload("res://scripts/entities/fog.gdshader")

var _fog: RefCounted
var _image: Image
var _texture: ImageTexture
var _color := Color.WHITE


func setup(fog: RefCounted, color: Color) -> void:
	_fog = fog
	_color = color
	_image = Image.create(fog.columns, fog.rows, false, Image.FORMAT_RGBA8)
	_fill_image()
	_texture = ImageTexture.create_from_image(_image)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shader_material := ShaderMaterial.new()
	shader_material.shader = FOG_SHADER
	shader_material.set_shader_parameter("cells", Vector2(fog.columns, fog.rows))
	material = shader_material
	fog.changed.connect(_refresh)
	queue_redraw()


func _fill_image() -> void:
	var clear := Color(_color, 0.0)   # saydam kare de aynı renkte: yumuşatmada kenar kararmaz
	for y in _fog.rows:
		for x in _fog.columns:
			_image.set_pixel(x, y, _color if _fog.is_fogged_cell(x, y) else clear)


func _refresh() -> void:
	_fill_image()
	_texture.update(_image)
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(0, 0, _fog.columns * _fog.cell_size, _fog.rows * _fog.cell_size), false)
