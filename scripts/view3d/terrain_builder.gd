extends RefCounted
## 3D görünüm: yükseklik verisinden Terrain3D arazisi kurar ve dokuları (çimen, kaya, kum, kar) yerleştirir.

const TEXTURE_DIR := "res://assets/textures3d/"
const GRASS := 0
const ROCK := 1
const SAND := 2
const SNOW := 3
const FOREST_STEP := 28.0
const REGION_SIZE := 256   # Terrain3D bölgesi (hücre); resim bunun katına tamamlanır
const LAYERS := [["grass", 0.09], ["rock", 0.035], ["sand", 0.08], ["snow", 0.05]]   # ad, döşeme ölçeği


static func build(parent: Node, model: RefCounted, seed_value: int) -> Node3D:
	var terrain := create_terrain(parent, model.cell, REGION_SIZE)
	var maps := _maps(model, seed_value)
	terrain.data.import_images(maps, Vector3.ZERO, 0.0, 1.0)
	return terrain


## `ground`: katman adı → {saturation, brightness, tint}. Verilen katmanın dokusu yüklenirken rengi
## soldurulur ve tonlanır (paket haritalarında yaz zemini, KURALLAR §107). Boşsa dokular olduğu gibi kalır.
const GROUND_LAYER := 5   # arazinin ek görünürlük katmanı (KURALLAR §112: hava üssü kaplaması)


static func create_terrain(parent: Node, spacing: float, region: int, collisions := true, ground := {}) -> Node3D:
	var terrain: Node3D = ClassDB.instantiate("Terrain3D")
	terrain.free_editor_textures = false
	if not collisions:
		terrain.collision_mode = 0
	# Ek görünürlük katmanı: hava üssü kaplaması (Decal) yalnız araziye düşer; ağlar kurulmadan önce verilmeli.
	terrain.render_layers = int(terrain.render_layers) | (1 << (GROUND_LAYER - 1))
	parent.add_child(terrain)
	terrain.vertex_spacing = spacing
	terrain.region_size = region
	var material: Object = terrain.material
	material.world_background = 0   # harita dışında arazi çizilmez (deniz ayrı düzlemdir)
	material.auto_shader_enabled = false
	var assets: Object = terrain.assets
	for id in LAYERS.size():
		var asset: Resource = ClassDB.instantiate("Terrain3DTextureAsset")
		asset.name = LAYERS[id][0]
		var look: Dictionary = ground.get(LAYERS[id][0], {})
		asset.albedo_texture = _packed(LAYERS[id][0] + "_color", LAYERS[id][0] + "_height", look)
		asset.normal_texture = _packed(LAYERS[id][0] + "_normal", LAYERS[id][0] + "_rough")
		asset.uv_scale = float(look.get("uv_scale", LAYERS[id][1]))
		if look.has("normal_depth"):   # kabartma; küçükse zemin çakıllı görünmez (§134)
			asset.normal_depth = float(look.normal_depth)
		asset.detiling_rotation = 0.18 if id == ROCK else 0.35
		asset.detiling_shift = 0.32 if id == ROCK else 0.55
		if look.has("tint"):
			asset.albedo_color = Color(look.tint[0], look.tint[1], look.tint[2])
		elif id == ROCK:
			asset.albedo_color = Color(1.45, 1.38, 1.25)   # indirilen kaya dokusu koyu
		assets.set_texture_asset(id, asset)
	return terrain


## Renk resmine yüksekliği, normal resmine pürüzlülüğü dördüncü kanal olarak ekler (Terrain3D biçimi).
static func _packed(color_name: String, alpha_name: String, look := {}) -> ImageTexture:
	var color := _load(color_name)
	if look.has("saturation") or look.has("brightness"):
		color.adjust_bcs(look.get("brightness", 1.0), 1.0, look.get("saturation", 1.0))
	var alpha := _load(alpha_name)
	alpha.convert(Image.FORMAT_L8)
	color.convert(Image.FORMAT_RGBA8)
	var pixels := color.get_data()
	var extra := alpha.get_data()
	for i in extra.size():
		pixels[i * 4 + 3] = extra[i]
	var image := Image.create_from_data(color.get_width(), color.get_height(), false, Image.FORMAT_RGBA8, pixels)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _load(file_name: String) -> Image:
	# Dosya olduğu gibi okunur: hem editörde hem paketlenmiş exe'de çalışır.
	var image := Image.new()
	image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(TEXTURE_DIR + file_name + ".jpg"))
	return image


## [yükseklik, doku seçimi, renk tonu] resimleri. Resim bölge boyunun katına tamamlanır: haritanın kenarındaki
## değerler dışa doğru uzatılır. Tamamlanmazsa bölgenin artan kısmı deniz seviyesinde (0) kalır ve harita
## sınırında deniz köpüğünden bir çizgi görünür.
static func _maps(model: RefCounted, seed_value: int) -> Array[Image]:
	var side: int = model.size
	var height := Image.create_empty(side, side, false, Image.FORMAT_RF)
	var control := Image.create_empty(side, side, false, Image.FORMAT_RF)
	var tint := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var util: Object = ClassDB.instantiate("Terrain3DUtil")
	var patches := FastNoiseLite.new()
	patches.seed = seed_value + 2
	patches.frequency = 0.01
	patches.fractal_octaves = 4
	var moisture := FastNoiseLite.new()
	moisture.seed = seed_value + 31
	moisture.frequency = 0.0025
	moisture.fractal_octaves = 2
	# Orman zemini: kaba ızgarada ağaç yoğunluğu, ara değerlenerek yumuşak kenarlı koyuluk verir.
	var coarse := int(side * model.cell / FOREST_STEP) + 2
	var forest := PackedFloat32Array()
	forest.resize(coarse * coarse)
	for tree in model.layout._trees:
		var at := Vector2i(tree[0] / FOREST_STEP)
		forest[clampi(at.y, 0, coarse - 1) * coarse + clampi(at.x, 0, coarse - 1)] = 1.0
	var banks: PackedByteArray = model.river_influence
	for y in side:
		for x in side:
			var h: float = model.heights[y * side + x]
			var point: Vector2 = Vector2(x, y) * model.cell
			var right: float = model.heights[y * side + mini(x + 1, side - 1)]
			var down: float = model.heights[mini(y + 1, side - 1) * side + x]
			var slope: float = Vector2(right - h, down - h).length() / model.cell
			var noise := patches.get_noise_2dv(point)
			var base := GRASS
			var over := ROCK
			var blend := smoothstep(0.45, 0.95, slope + noise * 0.25)
			blend = maxf(blend, smoothstep(65.0, 120.0, h + noise * 30.0))
			var bank := 0.0 if banks.is_empty() else banks[y * side + x] / 255.0
			var shore: bool = h < 8.0 and model.coast[y * side + x] < 43.0 + noise * 18.0
			if shore:
				base = SAND
				over = ROCK if slope + noise * 0.14 > 0.45 else GRASS
				blend = smoothstep(2.5, 7.5, h + noise * 2.8) if over == GRASS else smoothstep(0.3, 0.75, slope)
			elif bank > 0.0 and h < 110.0:
				var gravel := smoothstep(0.29, 0.76, bank + noise * 0.16)
				over = SAND if slope < 0.44 else ROCK
				blend = maxf(blend, gravel)
			elif h > 125.0 + noise * 30.0 and slope < 1.5:
				base = ROCK
				over = SNOW
				blend = smoothstep(130.0, 175.0, h + noise * 30.0)
			var bits: int = util.enc_base(base) | util.enc_overlay(over) | util.enc_blend(int(clampf(blend, 0.0, 1.0) * 255.0))
			height.set_pixel(x, y, Color(h, 0, 0))
			control.set_pixel(x, y, Color(util.as_float(bits), 0, 0))
			var shade := 0.92 + noise * 0.22
			var color := Color(shade, shade, shade * 0.96)
			if base == GRASS:
				var damp := smoothstep(-0.55, 0.55, moisture.get_noise_2dv(point) + noise * 0.32 - slope * 0.35)
				var valley := (1.0 - smoothstep(8.0, 38.0, h)) * (1.0 - smoothstep(0.1, 0.5, slope))
				damp = clampf(damp + valley * 0.22 + bank * 1.6, 0.0, 1.0)
				var grass_tint := Color(1.04, 0.83, 0.69).lerp(Color(0.64, 0.91, 0.84), damp)
				color *= grass_tint.lerp(Color.WHITE, blend)
			if shore:
				var wet := 1.0 - smoothstep(0.2, 2.4, h + noise * 0.8)
				color *= Color.WHITE.lerp(Color(0.54, 0.58, 0.63), wet)
			elif bank > 0.0:
				color *= Color.WHITE.lerp(Color(0.56, 0.54, 0.49), bank)
			if h < 110.0:
				color = color.darkened(0.3 * model._sample(forest, coarse, point / FOREST_STEP - Vector2(0.5, 0.5)))
			color.a = 0.5   # pürüzlülük değiştirilmez
			tint.set_pixel(x, y, color)
	if not util is RefCounted:
		util.free()
	return [pad_to_regions(height), pad_to_regions(control), pad_to_regions(tint)]


## Kare resmi bölge boyunun katına büyütür; artan şerit en yakın kenar pikselini alır.
static func pad_to_regions(image: Image) -> Image:
	var side := image.get_width()
	var padded := ceili(side / float(REGION_SIZE)) * REGION_SIZE
	if padded == side:
		return image
	image.crop(padded, padded)
	for y in padded:
		for x in range(side if y < side else 0, padded):
			image.set_pixel(x, y, image.get_pixel(mini(x, side - 1), mini(y, side - 1)))
	return image
