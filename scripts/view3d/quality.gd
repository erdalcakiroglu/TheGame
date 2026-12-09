extends RefCounted
## Görüntü kalitesi (data/view3d.json › quality): 3D çözünürlüğü, kenar yumuşatma (MSAA ya da SMAA/FXAA), gölgeler, bitki sıklığı ve parlama.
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
		viewport.msaa_3d = msaa_mode(int(level.get("msaa", 0)))
		viewport.screen_space_aa = screen_aa_mode(str(level.get("screen_aa", "none")))
		sun.shadow_enabled = bool(level["shadows"])
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(level["shadow_splits"]) >= 4 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = float(level["shadow_distance"])
		RenderingServer.directional_shadow_atlas_set_size(int(level["shadow_size"]), true)


## Örnek sayısından Godot'nun MSAA kipine: 0 kapalı, 2, 4, 8.
static func msaa_mode(samples: int) -> Viewport.MSAA:
	match samples:
		2: return Viewport.MSAA_2X
		4: return Viewport.MSAA_4X
		8: return Viewport.MSAA_8X
	return Viewport.MSAA_DISABLED


## Ekran üzerinde kenar yumuşatma: none, fxaa, smaa (SMAA, MSAA'ya yakın görüntüyü çok daha ucuza verir).
static func screen_aa_mode(id: String) -> Viewport.ScreenSpaceAA:
	match id:
		"fxaa": return Viewport.SCREEN_SPACE_AA_FXAA
		"smaa": return Viewport.SCREEN_SPACE_AA_SMAA
	return Viewport.SCREEN_SPACE_AA_DISABLED
