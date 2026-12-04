// Deniz: hava durumuna göre kabaran, rüzgar yönünde ilerleyen dalgalar. Sığ yerde saydamlaşır,
// kıyıda ve sert havada dalga tepelerinde köpürür. Yalnızca görünümdür.
shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear;
uniform sampler2D coast : repeat_disable, filter_linear;   // kıyıya uzaklık (karada +, denizde -)
uniform float world_size = 2048.0;
uniform vec3 deep_color : source_color = vec3(0.012, 0.09, 0.16);
uniform vec3 shallow_color : source_color = vec3(0.05, 0.36, 0.40);
uniform float wave_height = 0.3;     // en yüksek tepe (birim)
uniform float wave_length = 150.0;   // en uzun dalganın boyu
uniform float whitecaps = 0.0;       // 0 … 1: tepe köpüğü
uniform float choppiness = 0.55;     // küçük dalga dokusunun gücü
uniform vec2 wind = vec2(1.0, 0.0);  // dalgaların ilerlediği yön
uniform vec2 focus;                  // sık ağın ortası
uniform vec2 reach = vec2(650.0, 880.0);   // ağın yükselip alçalması bu uzaklıkta söner ve biter

varying vec3 world;
varying float shelter;   // kıyıya yakın dalga küçülür

// Dört dalganın toplamı: x = yükseklik, yz = eğim. Evre bükülür; sırtlar düz çizgi ve düzenli desen olmaz.
vec3 swell(vec2 at, float time) {
	vec3 result = vec3(0.0);
	vec4 turns = vec4(0.0, 0.62, -0.47, 1.25);
	vec4 lengths = wave_length * vec4(1.0, 0.71, 0.53, 0.37);
	vec4 shares = vec4(0.42, 0.27, 0.19, 0.12);
	for (int i = 0; i < 4; i++) {
		float turn = turns[i];
		vec2 direction = vec2(wind.x * cos(turn) - wind.y * sin(turn), wind.x * sin(turn) + wind.y * cos(turn));
		float k = TAU / lengths[i];
		float bend = 2.2 * sin(dot(at, vec2(0.0113, 0.0071)) * (1.0 + float(i) * 0.37) + float(i) * 1.7)
			+ 1.7 * sin(dot(at, vec2(-0.0064, 0.0127)) * (1.0 + float(i) * 0.23) + float(i) * 4.1);
		float phase = k * (dot(direction, at) - sqrt(30.0 / k) * time) + bend;
		result.x += shares[i] * sin(phase);
		result.yz += direction * shares[i] * k * cos(phase);
	}
	return result * wave_height;
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shelter = clamp(-texture(coast, at.xz / world_size).r / 90.0, 0.08, 1.0);
	// Ağın seyrek dış bölgesinde yüzey düz kalır; oradaki dalga yalnızca ışık ve köpükle görünür.
	VERTEX.y += swell(at.xz, TIME).x * shelter * (1.0 - smoothstep(reach.x, reach.y, distance(at.xz, focus)));
	NORMAL = vec3(0.0, 1.0, 0.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
	world = at;
}

void fragment() {
	float far = smoothstep(1800.0, 4200.0, length(VERTEX));   // çok uzakta ayrıntı titreşmesin
	vec3 wave = swell(world.xz, TIME) * shelter * (1.0 - far);
	float crest = wave.x / max(wave_height, 0.001);
	NORMAL = normalize((VIEW_MATRIX * vec4(-wave.y, 1.0, -wave.z, 0.0)).xyz);
	TANGENT = normalize((VIEW_MATRIX * vec4(1.0, wave.y, 0.0, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(0.0, wave.z, 1.0, 0.0)).xyz);
	vec2 a = world.xz / 170.0 - wind * TIME * 0.014;
	vec2 b = world.xz / 61.0 - vec2(wind.x - wind.y * 0.6, wind.y + wind.x * 0.6) * TIME * 0.022;
	vec3 ripple_a = texture(waves, a).rgb;
	vec3 ripple_b = texture(waves, b).rgb;
	NORMAL_MAP = normalize(ripple_a + ripple_b - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = choppiness;
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float water_depth = max(0.0, VERTEX.z - behind.z / behind.w);
	float deep = smoothstep(0.0, 28.0, water_depth);
	float surf = 2.2 + whitecaps * 4.0;
	float foam = (1.0 - smoothstep(0.0, surf, water_depth)) * (0.6 + 0.4 * sin(water_depth * 2.2 - TIME * 1.6));
	// Tepe köpüğü: dalga sırtlarında, rüzgara dik uzayan parça parça şeritler.
	vec2 across = vec2(dot(world.xz, wind) / 26.0 - TIME * 0.5, dot(world.xz, vec2(-wind.y, wind.x)) / 75.0);
	float streaks = texture(waves, across * 0.5).r * 0.6 + texture(waves, across * 1.7).g * 0.4;
	float caps = smoothstep(0.2, 0.62, crest) * smoothstep(0.5, 0.6, streaks);
	foam = clamp(foam + whitecaps * caps * 1.4 * (1.0 - far), 0.0, 1.0);
	// Sert havada sırtlar açık, çukurlar koyu görünür.
	vec3 body = mix(shallow_color, deep_color, deep) * (1.0 + crest * whitecaps * 0.9);
	ALBEDO = mix(body, vec3(0.92, 0.95, 0.96), foam);
	EMISSION = vec3(0.12, 0.13, 0.14) * foam * whitecaps;   // kapalı havada köpük griye boğulmasın
	ALPHA = clamp(0.35 + smoothstep(0.0, 14.0, water_depth) * 0.65 + foam, 0.0, 1.0);
	ROUGHNESS = mix(0.07 + whitecaps * 0.15, 0.75, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
