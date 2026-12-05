extends RefCounted
## Görüntü kalitesi (data/view3d.json › quality): 3D çözünürlüğü, gölgeler, bitki sıklığı ve parlama.
## Yalnızca görünümü etkiler; arayüz her kademede tam çözünürlükte çizilir.

const OptionsService := preload("res://scripts/core/options_service.gd")


## Kayıtlı kademe; kayıt yoksa veya tanınmıyorsa varsayılan.
static func current_id(settings: Dictionary) -> String:
	var fallback := str(settings["default"])
	var saved := OptionsService.load_quality(fallback)
	return saved if settings["levels"].any(func(level): return level["id"] == saved) else fallback


static func apply(settings: Dictionary, id: String, viewport: Viewport, world: Node3D) -> void:
	var sun: DirectionalLight3D = world.sun
	for level in settings["levels"]:
		if level["id"] != id:
			continue
		world.environment.glow_enabled = bool(level["glow"])
		world.vegetation.set_density(float(level["vegetation"]))
		viewport.scaling_3d_scale = float(level["render_scale"])
		sun.shadow_enabled = bool(level["shadows"])
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(level["shadow_splits"]) >= 4 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = float(level["shadow_distance"])
		RenderingServer.directional_shadow_atlas_set_size(int(level["shadow_size"]), true)
