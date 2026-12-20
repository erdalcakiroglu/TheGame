extends RefCounted
## Görüntü kalitesi (data/view3d.json › quality): 3D çözünürlüğü, kenar yumuşatma (MSAA ya da SMAA/FXAA), gölgeler, bitki sıklığı ve parlama.
## Yalnızca görünümü etkiler; arayüz her kademede tam çözünürlükte çizilir.

const OptionsService := preload("res://scripts/core/options_service.gd")
const AUTO := "auto"
const PROFILES := ["low", "medium", "high", "ultra"]
const WINDOW_SECONDS := 2.0
var automatic := false
var active := "medium"
var _warmup := 0.0
var _seconds := 0.0
var _frames := 0
var _trend := 0
var _upgrade_delay := 0.0


func select(id: String) -> void:
	automatic = id == AUTO
	active = "medium" if automatic else id
	_reset_samples()
	_upgrade_delay = 0.0


func _reset_samples() -> void:
	_warmup = 2.0
	_seconds = 0.0
	_frames = 0
	_trend = 0


## Yükleme ve duraklatma sürelerini sayma. Geçişler oyuncunun kayıtlı seçimini değiştirmez.
func sample(seconds: float) -> bool:
	if not automatic or seconds <= 0.0 or seconds > 0.5:
		return false
	if _warmup > 0.0:
		_warmup -= seconds
		return false
	_upgrade_delay = maxf(0.0, _upgrade_delay - seconds)
	_seconds += seconds
	_frames += 1
	if _seconds < WINDOW_SECONDS:
		return false
	var fps := _frames / _seconds
	_seconds = 0.0
	_frames = 0
	var index := PROFILES.find(active)
	if fps < 50.0 and index > 0:
		_trend = mini(0, _trend) - 1
	elif fps > (100.0 if active == "high" else 78.0) and index < PROFILES.size() - 1 and _upgrade_delay <= 0.0:
		_trend = maxi(0, _trend) + 1
	else:
		_trend = 0
	if _trend > -2 and _trend < 3:
		return false
	active = PROFILES[index + signi(_trend)]
	_upgrade_delay = 30.0 if _trend < 0 else 0.0
	_reset_samples()
	return true


## Kayıtlı kademe; kayıt yoksa veya tanınmıyorsa varsayılan.
static func current_id(settings: Dictionary) -> String:
	var preference := selected_id(settings)
	return str(settings["default"]) if preference == AUTO else preference


static func selected_id(settings: Dictionary) -> String:
	var fallback := str(settings["default"])
	var saved := OptionsService.load_quality(fallback)
	return saved if saved == AUTO or settings["levels"].any(func(level): return level["id"] == saved) else fallback


static func apply(settings: Dictionary, id: String, viewport: Viewport, world: Node3D) -> void:
	var sun: DirectionalLight3D = world.sun
	for level in settings["levels"]:
		if level["id"] != id:
			continue
		world.environment.glow_enabled = bool(level["glow"])
		world.environment.ssao_enabled = bool(level["ssao"])
		world.environment.ssao_radius = 1.8
		world.environment.ssao_intensity = 1.1
		world.environment.adjustment_enabled = id != "low"
		world.environment.adjustment_contrast = 1.025
		world.environment.adjustment_saturation = 1.04
		world.vegetation.set_density(float(level["vegetation"]))
		world.vegetation.lod_distance = float(level["tree_lod"])
		if world.terrain_node.mesh_size != int(level["terrain_mesh"]):
			world.terrain_node.mesh_size = int(level["terrain_mesh"])
		viewport.scaling_3d_scale = float(level["render_scale"])
		# Düşük çözünürlükte çizilen görüntü keskinleştirilerek büyütülür (KURALLAR §149); tam çözünürlükte gerekmez.
		var upscale: Dictionary = settings.get("upscale", {})
		var sharpen: bool = str(upscale.get("mode", "")) == "fsr" and float(level["render_scale"]) < 1.0
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sharpen else Viewport.SCALING_3D_MODE_BILINEAR
		viewport.fsr_sharpness = float(upscale.get("sharpness", 0.2))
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
