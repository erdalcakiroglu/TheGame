extends Node3D
## Jet uçağın kanatları çevresinde oluşan çok hafif buhar bulutu (KURALLAR §148). Yalnız görüntüdür.
## Arkaya doğru açılan, basık, iki ucu açık bir koni; yumuşaklığı gölgelendiriciden gelir. Gövde ölçeğinde kurulur,
## uçak görünümünün çocuğudur (onunla döner). Belirme ve akış oyun zamanıyla ilerler: duraklatınca donar.

const RINGS := 12
const SEGMENTS := 40
const SHADER := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color;
uniform float strength = 0.0;
uniform float flow = 0.0;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float angle = UV.x * TAU;
	float along = UV.y;
	float wisp = noise(vec3(cos(angle) * 4.0, sin(angle) * 4.0, along * 3.0 - flow));
	float fade = smoothstep(0.0, 0.45, along) * (1.0 - smoothstep(0.55, 1.0, along));
	float soft = mix(0.35, 1.0, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * strength * fade * soft * mix(0.45, 1.0, wisp);
}
"

var settings := {}     # data/view3d.json › jet_vapor: min_speed, fade_seconds, alpha, color, length, width, height
var strength := 0.0    # 0 görünmez, 1 tam
var light := 1.0       # ortam ışığı: bulut kendi ışığını yaymaz, karanlıkta ve yağmurda soluklaşır
var _flow := 0.0
var _mesh := MeshInstance3D.new()
var _material := ShaderMaterial.new()


func _init() -> void:
	var shader := Shader.new()
	shader.code = SHADER
	_material.shader = shader
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	visible = false


## bounds: gövde sınır kutusu; wing_height: kanat uçlarının yüksekliği (ikisi de gövde ölçeğinde).
func shape(bounds: AABB, wing_height: float) -> void:
	clear()
	if settings.is_empty():
		_mesh.mesh = null
		return
	_apply_tint()
	var length := bounds.size.z * float(settings["length"])
	var half_width := bounds.size.x * 0.5 * float(settings["width"])
	var front := bounds.get_center().z - length * 0.25   # gövde ortasının biraz önünden kanat arkasına
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS + 1:
		var along := float(ring) / RINGS
		var radius := half_width * lerpf(0.25, 1.0, sqrt(along))
		for segment in SEGMENTS + 1:
			var angle := TAU * segment / SEGMENTS
			tool.set_uv(Vector2(float(segment) / SEGMENTS, along))
			tool.add_vertex(Vector3(cos(angle) * radius, wing_height + sin(angle) * radius * float(settings["height"]),
				front + length * along))
	for ring in RINGS:
		for segment in SEGMENTS:
			var a := ring * (SEGMENTS + 1) + segment
			var b := a + SEGMENTS + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(index)
	tool.generate_normals()
	_mesh.mesh = tool.commit()


## Gün saati ve havaya göre ışık (1 açık öğle).
func set_light(value: float) -> void:
	light = value
	_apply_tint()


func _apply_tint() -> void:
	if settings.is_empty():
		return
	var color := Color(str(settings["color"])) * lerpf(0.35, 1.0, light)
	_material.set_shader_parameter("tint", Color(color, float(settings["alpha"]) * light))


func clear() -> void:
	strength = 0.0
	visible = false


## active: bulut yumuşakça belirir; kapalıyken söner.
func advance(active: bool, game_delta: float) -> void:
	if game_delta <= 0.0 or settings.is_empty():
		return
	strength = move_toward(strength, 1.0 if active else 0.0, game_delta / float(settings["fade_seconds"]))
	visible = strength > 0.0
	_flow = fmod(_flow + game_delta * 1.5, 256.0)
	_material.set_shader_parameter("strength", strength)
	_material.set_shader_parameter("flow", _flow)
