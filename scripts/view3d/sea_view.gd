extends MeshInstance3D
## Deniz yüzeyi: kameranın önünde sık, uzakta seyrek bir ağ; kamerayı izler. Yalnızca görünümdür.

const SHADER := preload("res://scripts/view3d/water.gdshader")
const CELL := 12.0        # sık bölgedeki ağ aralığı
const NEAR := 900.0       # sık bölgenin yarı genişliği
const FAR := 14000.0
const AHEAD := 450.0      # sık bölge kameranın bu kadar ilerisine ortalanır

var material := ShaderMaterial.new()
var shore_rocks := 0


func build(model: RefCounted, waves: Texture2D) -> void:
	var side: int = model.size
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RF, model.coast.to_byte_array())
	material.shader = SHADER
	material.set_shader_parameter("waves", waves)
	material.set_shader_parameter("coast", ImageTexture.create_from_image(image))
	material.set_shader_parameter("world_size", side * float(model.cell))
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _grid()
	_build_shore(model)


## Kıyı çizgisindeki küçük kayalıklar yalnızca görseldir.
func _build_shore(model: RefCounted) -> void:
	var clusters := FastNoiseLite.new()
	clusters.frequency = 0.003
	var rng := RandomNumberGenerator.new()
	rng.seed = 7193 + model.size
	var stride := maxi(1, roundi(20.0 / model.cell))
	var chunks := {}
	for y in range(1, model.size - 1, stride):
		for x in range(1, model.size - 1, stride):
			var index: int = y * model.size + x
			if absf(model.coast[index]) > 12.0:
				continue
			var center := Vector2(x, y) * float(model.cell)
			if clusters.get_noise_2dv(center) < 0.23 or center.distance_to(model.base_position) < 300.0:
				continue
			for i in 4:
				var p := center + Vector2(rng.randf_range(-11, 11), rng.randf_range(-11, 11))
				var h: float = model.get_height(p)
				if h < -2.8 or h > 2.0:
					continue
				var radius := rng.randf_range(2.4, 7.0)
				var scale3 := Vector3(radius, radius * rng.randf_range(0.36, 0.75), radius * 0.72)
				var basis3 := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(scale3)
				var key := Vector2i((p / 512.0).floor())
				if not chunks.has(key):
					chunks[key] = []
				chunks[key].append(Transform3D(basis3, Vector3(p.x, h - 0.3, p.y)))
	var rock := SphereMesh.new()
	rock.radial_segments = 6
	rock.rings = 2
	rock.radius = 1.0
	rock.height = 2.0
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("82796a")
	stone.vertex_color_use_as_albedo = true
	stone.roughness = 0.62
	rock.material = stone
	for key in chunks:
		var group := MultiMeshInstance3D.new()
		# Deniz ağı kamerayı izler, kayalar dünya koordinatlarında kalır.
		group.top_level = true
		group.visibility_range_end = 1900.0
		group.visibility_range_end_margin = 100.0
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = rock
		multi.instance_count = chunks[key].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i, chunks[key][i])
			multi.set_instance_color(i, Color.WHITE * rng.randf_range(0.55, 1.0))
		shore_rocks += multi.instance_count
		group.multimesh = multi
		add_child(group)


## state: data/view3d.json › weather › <hava> › sea. wind_to sıfırsa yön değişmez.
func set_state(state: Dictionary, wind_to: Vector2) -> void:
	material.set_shader_parameter("wave_height", float(state["wave_height"]))
	material.set_shader_parameter("wave_length", float(state["wave_length"]))
	material.set_shader_parameter("whitecaps", float(state["whitecaps"]))
	material.set_shader_parameter("choppiness", float(state["choppiness"]))
	material.set_shader_parameter("deep_color", Color.html(state["deep_color"]))
	material.set_shader_parameter("shallow_color", Color.html(state["shallow_color"]))
	if wind_to != Vector2.ZERO:
		material.set_shader_parameter("wind", wind_to.normalized())


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var ahead := -camera.global_basis.z
	var middle := Vector2(camera.global_position.x, camera.global_position.z) \
		+ Vector2(ahead.x, ahead.z).normalized() * AHEAD
	middle = middle.snapped(Vector2(CELL, CELL))   # ağ noktaları suyun üstünde kaymaz
	global_position = Vector3(middle.x, 0, middle.y)
	material.set_shader_parameter("focus", middle)


func _grid() -> ArrayMesh:
	var steps := PackedFloat32Array()
	var at := 0.0
	var step := CELL
	while at < FAR:
		steps.append(at)
		if at >= NEAR:
			step *= 1.6
		at += step
	steps.append(FAR)
	var line := PackedFloat32Array()
	for i in range(steps.size() - 1, 0, -1):
		line.append(-steps[i])
	line.append_array(steps)
	var count := line.size()
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in line:
		for x in line:
			vertices.append(Vector3(x, 0, z))
	for row in count - 1:
		for column in count - 1:
			var a := row * count + column
			indices.append_array([a, a + 1, a + count, a + 1, a + count + 1, a + count])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
