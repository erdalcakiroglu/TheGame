extends RefCounted
## Gün saati (data/view3d.json › daytime): güneşin açısı ve ışığın, göğün, pusun rengi.
## Yalnızca görünümdür; hava görünümünün (weather_3d.gd) renklerini değiştirir, kuralları etkilemez.

const OptionsService := preload("res://scripts/core/options_service.gd")

const RANDOM := "random"   # seçenek: gün saati her görevde seed'den belirlenir (KURALLAR §63)


## Seçili saat ("random" olabilir); kayıt yoksa veya tanınmıyorsa varsayılan.
static func current_id(settings: Dictionary) -> String:
	var fallback := str(settings["default"])
	var saved := OptionsService.load_daytime(fallback)
	return saved if saved == RANDOM or settings["levels"].any(func(level): return level["id"] == saved) else fallback


## Keşif örtüsü ışıktan etkilenmez; gün saatine göre elle koyulaştırılır.
static func shade_cover(settings: Dictionary, id: String, material: ShaderMaterial) -> void:
	for level in settings["levels"]:
		if level["id"] == id:
			var tint: Color = material.get_shader_parameter("tint")
			var scale := float(level["cover_scale"])
			material.set_shader_parameter("tint", Color(tint.r * scale, tint.g * scale, tint.b * scale, tint.a))


## Hava savunması görüş örtüsü de ışıktan etkilenmez; karanlıkta arazinin üstünde baskın kalmasın diye gün saatine
## göre soluklaşır (KURALLAR §66).
static func shade_danger(settings: Dictionary, id: String, material: ShaderMaterial) -> void:
	for level in settings["levels"]:
		if level["id"] == id:
			var color: Color = material.get_shader_parameter("color")
			var scale := float(level["danger_scale"])
			material.set_shader_parameter("color", Color(color.r * scale, color.g * scale, color.b * scale, color.a))


## Sensör yelpazesinin dolgusu için gün saatine göre saydamlık çarpanı (KURALLAR §66).
static func sensor_scale(settings: Dictionary, id: String) -> float:
	for level in settings["levels"]:
		if level["id"] == id:
			return float(level["sensor_scale"])
	return 1.0


## cloud_cover (0 … 1): kapalı havada gün saatinin renk tonu soluklaşır.
static func apply(settings: Dictionary, id: String, world: Node3D, cloud_cover: float) -> void:
	for level in settings["levels"]:
		if level["id"] != id:
			continue
		var strength := 1.0 - cloud_cover * 0.7
		var tint := func(key: String) -> Color: return Color.WHITE.lerp(Color.html(level[key]), strength)
		var sun: DirectionalLight3D = world.sun
		sun.rotation = Vector3(deg_to_rad(float(level["sun_pitch"])), deg_to_rad(float(level["sun_yaw"])), 0)
		sun.light_color *= tint.call("sun_tint")
		sun.light_energy *= float(level["sun_scale"])
		var sky: ProceduralSkyMaterial = world.sky_material
		sky.sky_top_color *= tint.call("sky_tint")
		sky.sky_horizon_color *= tint.call("horizon_tint")
		sky.ground_horizon_color *= tint.call("horizon_tint")
		sky.sky_cover_modulate *= tint.call("horizon_tint")
		var environment: Environment = world.environment
		sky.sun_angle_max = 8.0 + cloud_cover * 6.0
		sky.sun_curve = 0.11
		environment.fog_sun_scatter = 0.16 * strength if id != "night" else 0.0
		environment.fog_light_color *= tint.call("horizon_tint")
		environment.ambient_light_energy *= float(level["ambient_scale"])
		if id == "night":
			var night := ShaderMaterial.new()
			night.shader = preload("res://scripts/view3d/night_sky.gdshader")
			night.set_shader_parameter("moon_dir", sun.global_basis.z.normalized())
			night.set_shader_parameter("cover", cloud_cover)
			environment.sky.sky_material = night
			sky.sky_cover_modulate = Color("586984").lerp(Color("39455b"), cloud_cover)
			environment.fog_light_color = Color("394966")
		else:
			environment.sky.sky_material = sky
		if id == "morning" or id == "evening":
			var dawn := id == "morning"
			# Alçak güneşin nehir ve deniz üzerindeki parlak izini sınırla.
			sun.light_specular *= lerpf(0.28, 0.65, cloud_cover)
			var warmth := (1.0 - cloud_cover) * 0.48
			var horizon := Color("ffcfaa") if dawn else Color("ff885c")
			sky.sky_horizon_color = sky.sky_horizon_color.lerp(horizon, warmth)
			sky.sky_top_color = sky.sky_top_color.lerp(Color("547abc") if dawn else Color("514684"), warmth)
			sky.sky_curve = 0.22 if dawn else 0.18
			environment.fog_light_color = environment.fog_light_color.lerp(horizon, warmth * 0.64)
			environment.fog_sun_scatter += warmth * 0.32
			if not dawn:
				# Ufukta sıcak ışık, üstte ve gölgelerde daha serin bir ton.
				sky.ground_horizon_color = sky.ground_horizon_color.lerp(sky.sky_horizon_color, 0.88)
				sky.sun_angle_max += warmth * 12.0
				sky.sun_curve = 0.11 + warmth * 0.14
				environment.fog_sun_scatter += warmth * 0.22
				environment.ambient_light_color = Color("b9c8ff")
				environment.ambient_light_sky_contribution = 1.0 - warmth * 0.22
			var twilight := ShaderMaterial.new()
			twilight.shader = preload("res://scripts/view3d/twilight.gdshader")
			twilight.set_shader_parameter("sun_dir", sun.global_basis.z.normalized())
			twilight.set_shader_parameter("zenith", sky.sky_top_color)
			twilight.set_shader_parameter("horizon", sky.sky_horizon_color)
			twilight.set_shader_parameter("cover", cloud_cover)
			twilight.set_shader_parameter("dawn", dawn)
			environment.sky.sky_material = twilight
