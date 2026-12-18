extends SceneTree
## Godot --headless --script tests/test_atmosphere.gd
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Flow := preload("res://scripts/core/scene_flow.gd")
const Save := preload("res://scripts/core/save_service.gd")
const Options := preload("res://scripts/core/options_service.gd")
var failures := 0


func _init() -> void:
	Save.path = "user://atmosphere_save.json"
	Options.path = "user://atmosphere_options.json"
	await process_frame
	var catalog := Catalog.new()
	if not catalog.load_all():
		quit(1)
		return
	catalog.settings["mission_seed"] = 71337
	Save.load_or_create(catalog)
	for weather in ["cloudy", "rain", "fog", "clear"]:
		Options.save_daytime({"clear": "evening", "rain": "night", "cloudy": "morning"}.get(weather, "noon"))
		var old := current_scene
		Flow.start_mission(self, catalog, {}, weather, "training_flight", "ac_1", "normal")
		for frame in 600:
			await process_frame
			if current_scene != old and current_scene and current_scene.is_node_ready() and current_scene.get("weather_3d") != null:
				break
		if current_scene == old or not current_scene or current_scene.get("weather_3d") == null:
			push_error(weather + " scene timeout")
			quit(1)
			return
		# Allow the queued loading overlay to leave before starting another mission.
		await process_frame
		var sky: Node = current_scene.weather_3d
		var env: Environment = current_scene.world.environment
		_check(weather + " haze", env.fog_height_density > 0 and env.fog_aerial_perspective > 0)
		_check(weather + " precipitation", (sky.rain != null) == (weather == "rain"))
		if weather in ["clear", "cloudy"]:
			var twilight := env.sky.sky_material as ShaderMaterial
			_check(weather + " sun alignment", twilight != null and twilight.get_shader_parameter("sun_dir").is_equal_approx(current_scene.world.sun.global_basis.z))
			_check(weather + " dawn palette", twilight != null and twilight.get_shader_parameter("dawn") == (weather == "cloudy"))
		if weather == "clear":
			_check("sunset", sky.cloud_material == null and env.fog_sun_scatter > 0.32
				and current_scene.world.sky_material.sun_angle_max > 8.0)
		else:
			var before: Vector2 = sky._drift
			sky._process(0.05)
			_check(weather + " cloud motion", sky._drift != before and sky.cloud_material.get_shader_parameter("drift") == sky._drift)
		if weather == "rain":
			var night := env.sky.sky_material as ShaderMaterial
			_check("moon alignment", night != null and night.get_shader_parameter("moon_dir").is_equal_approx(current_scene.world.sun.global_basis.z))
			_check("night runway", current_scene.world.base._halos.visible)
			var view: Node3D = current_scene.aircraft_view
			var halos := view.get_node("Body").find_children("NavHalo*", "MeshInstance3D", false, false)
			_check("night wing lights", halos.size() == 2 and halos.all(func(h): return h.scale.x > 1.0))
			view.night = false
			_check("day wing lights", halos.all(func(h): return h.scale == Vector3.ONE))
			var particles: GPUParticles3D = sky.rain
			var mat := particles.draw_pass_1.material as ShaderMaterial
			_check("wind alignment", mat.get_shader_parameter("fall").is_equal_approx(particles.process_material.direction))
			var drift: Vector2 = sky._drift
			current_scene._clock.multiplier = 0.0
			sky._process(0.05)
			_check("pause", sky._drift == drift and particles.speed_scale == 0.0)
	print("Atmosphere failures ", failures)
	quit(1 if failures else 0)


func _check(label: String, passed: bool) -> void:
	if not passed:
		failures += 1
	print("PASS " if passed else "FAIL ", label)
