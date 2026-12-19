extends RefCounted
var data_path := ""
var half_extent := HALF
const STEP := float(preload("res://scripts/data/content_packages.gd").STEP)
const HALF := Vector2(15360, 6144)
var regions := 0
var shore: ImageTexture

func load_regions(terrain: Node3D, mission := false) -> bool:
	var file := FileAccess.open(data_path, FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "GRT2":
		return false
	var width := file.get_32()
	var height := file.get_32()
	var side := file.get_32()
	var count := file.get_32()
	if Vector2(width,height) * STEP / 2 != half_extent or side != 512 or count < 1 or count > 160:
		return false
	var origin := Vector2i(width / (2 * side), height / (2 * side))
	var stride := side * side * 4
	var tiles := {}
	for i in count:
		var coords := file.get_buffer(8)
		if coords.size() != 8:
			return false
		var location := Vector2i(coords.decode_s32(0),coords.decode_s32(4))
		var size := file.get_32()
		if size <= 0 or size > stride * 3 or size > file.get_length() - file.get_position():
			return false
		var bytes := file.get_buffer(size).decompress(stride * 3, FileAccess.COMPRESSION_DEFLATE)
		if bytes.size() != stride * 3:
			return false
		# Görev koordinatları pozitif. Terrain3D bölge sınırını aşmamak
		# için dört kaynak parçasını tek bölgede birleştir.
		var tile := location + origin if mission else location
		var key := tile / 2 if mission else tile
		var span := side * 2 if mission else side
		if not tiles.has(key):
			var region: Resource = ClassDB.instantiate("Terrain3DRegion")
			region.region_size = span
			region.vertex_spacing = STEP
			region.location = key
			region.height_map = Image.create_empty(span, span, false, Image.FORMAT_RF)
			region.height_map.fill(Color(-35, 0, 0))
			region.control_map = Image.create_empty(span, span, false, Image.FORMAT_RF)
			region.color_map = Image.create_empty(span, span, false, Image.FORMAT_RGBA8)
			tiles[key] = region
		var target: Resource = tiles[key]
		var offset := (tile - key * 2) * side if mission else Vector2i.ZERO
		var layers := [target.height_map, target.control_map, target.color_map]
		for layer in 3:
			var image := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8 if layer == 2 else Image.FORMAT_RF,
				bytes.slice(layer * stride, (layer + 1) * stride))
			layers[layer].blit_rect(image, Rect2i(0, 0, side, side), offset)
		regions += 1
	for region in tiles.values():
		region.calc_height_range()
		terrain.data.add_region(region, false)
	var bytes_left := file.get_length() - file.get_position()
	var coast := file.get_buffer(bytes_left).decompress(width * height / 16,FileAccess.COMPRESSION_DEFLATE)
	if coast.size() != width * height / 16:
		return false
	shore = ImageTexture.create_from_image(Image.create_from_data(width/4,height/4,false,Image.FORMAT_R8,coast))
	terrain.data.update_maps(3,true,true)
	terrain.data.calc_height_range(true)
	return true

func build_sea(parent: Node, center := Vector2.ZERO) -> MeshInstance3D:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120000,120000)
	sea.mesh = plane
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/view3d/package_sea.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	var waves := NoiseTexture2D.new()
	waves.noise = noise
	waves.as_normal_map = true
	waves.seamless = true
	waves.bump_strength = 5
	water.set_shader_parameter("waves",waves)
	water.set_shader_parameter("shore",shore)
	water.set_shader_parameter("extent",half_extent*2.0)
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.set_shader_parameter("center", center)
	sea.position = Vector3(center.x, 0, center.y)
	parent.add_child(sea)
	return sea
