extends Node3D
## Nehir suyu: yatak boyunca akan şerit. Yalnızca görünümdür. Kenarlar kıyı yamacının altında kalır.

const SHADER := preload("res://scripts/view3d/river.gdshader")
const ACROSS := [-1.0, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, 1.0]
const SOURCE_STEPS := 14  # kaynakta su bu kadar örnekte tam genişliğe ulaşır


func build(model: RefCounted, settings: Dictionary, waves: Texture2D) -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("waves", waves)
	for river in model.rivers:
		var instance := MeshInstance3D.new()
		instance.mesh = _ribbon(settings, river)
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)


## Şeridin i. noktasındaki su yüksekliği.
static func water_level(settings: Dictionary, river: Dictionary, i: int) -> float:
	var level := lerpf(-0.18, float(river["bed"][i]) + float(settings["depth"]), river["inland"][i])
	return level - smoothstep(-1.0, 1.0, float(i - int(river["mouth"])))


func _ribbon(settings: Dictionary, river: Dictionary) -> ArrayMesh:
	var path: PackedVector2Array = river["path"]
	var last := mini(path.size(), int(river["mouth"]) + 3)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var travelled := 0.0
	for i in last:
		if i > 0:
			travelled += path[i].distance_to(path[i - 1])
		var side := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).orthogonal().normalized()
		var taper := clampf(float(i) / SOURCE_STEPS, 0.05, 1.0)
		var half := float(river["width"][i]) * float(settings["half_width"]) * taper
		var level := water_level(settings, river, i)
		for across in ACROSS:
			var at: Vector2 = path[i] + side * half * float(across)
			# Denize giren şeridin kenarları ortasından önce suya dalar.
			var sink: float = (1.0 - smoothstep(0.0, 0.45, river["inland"][i])) * across * across
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(across, travelled))
			surface.set_uv2(Vector2(river["inland"][i], 0.0))
			surface.add_vertex(Vector3(at.x, level - sink, at.y))
	var columns := ACROSS.size()
	for i in last - 1:
		for k in columns - 1:
			var a := i * columns + k
			for index in [a, a + 1, a + columns, a + 1, a + columns + 1, a + columns]:
				surface.add_index(index)
	return surface.commit()
