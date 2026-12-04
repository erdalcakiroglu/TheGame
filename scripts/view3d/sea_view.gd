extends MeshInstance3D
## Deniz yüzeyi: kameranın önünde sık, uzakta seyrek bir ağ; kamerayı izler. Yalnızca görünümdür.

const SHADER := preload("res://scripts/view3d/water.gdshader")
const CELL := 12.0        # sık bölgedeki ağ aralığı
const NEAR := 900.0       # sık bölgenin yarı genişliği
const FAR := 14000.0
const AHEAD := 450.0      # sık bölge kameranın bu kadar ilerisine ortalanır

var material := ShaderMaterial.new()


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
